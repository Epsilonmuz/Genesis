// The look of the island: renderer, painted sky, light through the day, terrain, stylized water and the camera lens.
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { W, HS } from './sim.js';
import { Noise } from './noise.js';

export const QUALITY = {
  high: { pr: 2, msaa: 4, bloom: false, lens: true, shadow: 2048, grass: 42000, label: 'High' },
  medium: { pr: 1.6, msaa: 4, bloom: false, lens: true, shadow: 2048, grass: 22000, label: 'Medium' },
  low: { pr: 1.25, msaa: 0, bloom: false, lens: false, shadow: 1024, grass: 8000, label: 'Low' },
};

const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const C = (h) => new THREE.Color(h);

// the colours of the day, keyed by the day's phase (0 dawn … 0.8 sunset … 1 night)
const SKY = [
  { p: 0.00, zen: C('#22305e'), hor: C('#f4a07a'), sun: C('#ff9a5a'), si: 1.0, hs: C('#8e9cd0'), hg: C('#4a3a40'), hi: 0.75 },
  { p: 0.08, zen: C('#4e86d4'), hor: C('#ffd9b8'), sun: C('#ffd2a0'), si: 2.2, hs: C('#b8d0f0'), hg: C('#6a5a44'), hi: 0.85 },
  { p: 0.22, zen: C('#3f8be0'), hor: C('#cfe8f6'), sun: C('#fff3e2'), si: 2.9, hs: C('#c4def8'), hg: C('#6e6048'), hi: 0.9 },
  { p: 0.55, zen: C('#3a86de'), hor: C('#d2eaf7'), sun: C('#fff6ea'), si: 3.0, hs: C('#c6dff8'), hg: C('#6e6048'), hi: 0.9 },
  { p: 0.70, zen: C('#5a7cc0'), hor: C('#ffc890'), sun: C('#ffb060'), si: 2.7, hs: C('#e2c4b0'), hg: C('#6e4a30'), hi: 0.8 },
  { p: 0.78, zen: C('#3b4a8c'), hor: C('#ff8a5a'), sun: C('#ff7030'), si: 1.8, hs: C('#b49ab8'), hg: C('#5a3a38'), hi: 0.72 },
  { p: 0.84, zen: C('#1a2352'), hor: C('#6c4e7e'), sun: C('#9fb2ff'), si: 0.7, hs: C('#5a6aa8'), hg: C('#24202e'), hi: 0.72 },
  { p: 0.92, zen: C('#0b1430'), hor: C('#22305a'), sun: C('#a8bcff'), si: 0.8, hs: C('#5a70b0'), hg: C('#1c1c2a'), hi: 0.75 },
  { p: 1.00, zen: C('#22305e'), hor: C('#f4a07a'), sun: C('#ff9a5a'), si: 1.0, hs: C('#8e9cd0'), hg: C('#4a3a40'), hi: 0.75 },
];

// the lens: tilt-shift blur toward the top and bottom of the picture, colour grading and a soft vignette
const LensShader = {
  uniforms: { tDiffuse: { value: null }, res: { value: new THREE.Vector2(1, 1) }, blur: { value: 6 }, focus: { value: 0.52 }, band: { value: 0.16 },
    sat: { value: 1.12 }, contrast: { value: 1.05 }, vig: { value: 0.32 }, warm: { value: new THREE.Vector3(1.02, 1.0, 0.97) }, flash: { value: 0 } },
  vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }',
  fragmentShader: `uniform sampler2D tDiffuse; uniform vec2 res; uniform float blur, focus, band, sat, contrast, vig, flash; uniform vec3 warm; varying vec2 vUv;
    void main(){
      float k = smoothstep(band, band + 0.34, abs(vUv.y - focus));
      vec3 col = texture2D(tDiffuse, vUv).rgb;
      if (k > 0.01 && blur > 0.0) {
        vec3 acc = col; float wsum = 1.0;
        for (int i = 0; i < 12; i++) {
          float fi = float(i);
          float a = fi * 2.39996; float r = sqrt((fi + 0.5) / 12.0);
          vec2 o = vec2(cos(a), sin(a)) * r * blur * k / res;
          acc += texture2D(tDiffuse, vUv + o).rgb; wsum += 1.0;
        }
        col = acc / wsum;
      }
      float l = dot(col, vec3(0.299, 0.587, 0.114));
      col = mix(vec3(l), col, sat);
      col = (col - 0.5) * contrast + 0.5;
      col *= warm;
      vec2 d = vUv - 0.5; d.x *= res.x / res.y;
      col *= 1.0 - vig * smoothstep(0.35, 1.05, length(d));
      col += flash * vec3(0.7, 0.75, 0.9);
      gl_FragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
    }`,
};

export class World {
  constructor(canvas, sim, quality) {
    this.sim = sim;
    this.canvas = canvas;
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance' });
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.NeutralToneMapping;
    this.renderer.toneMappingExposure = 1.0;
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFShadowMap;
    this.scene = new THREE.Scene();
    this.camera = new THREE.PerspectiveCamera(34, 1, 0.5, 4000);
    this.time = 0;
    this.flash = 0;
    this.dayk = 1;
    this.shadowSize = 30;
    this._envT = 99;
    this.listeners = [];
    this._buildSky();
    this._buildLights();
    this._buildTerrain();
    this._buildWater();
    this._buildStars();
    this.setQuality(quality);
  }

  // ---------------------------------------------------------------- quality and post-processing
  setQuality(name) {
    this.qname = QUALITY[name] ? name : 'high';
    const q = (this.q = QUALITY[this.qname]);
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, q.pr));
    this.sun.shadow.mapSize.set(q.shadow, q.shadow);
    if (this.sun.shadow.map) { this.sun.shadow.map.dispose(); this.sun.shadow.map = null; }
    const w = this.canvas.clientWidth || window.innerWidth, h = this.canvas.clientHeight || window.innerHeight;
    if (this.composer) this.composer.dispose();
    const rt = new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType, samples: q.msaa });
    this.composer = new EffectComposer(this.renderer, rt);
    this.composer.addPass(new RenderPass(this.scene, this.camera));
    this.composer.addPass(new OutputPass());
    this.bloom = q.bloom ? new UnrealBloomPass(new THREE.Vector2(w, h), 0.18, 0.45, 0.86) : null;
    if (this.bloom) this.composer.addPass(this.bloom);
    this.lens = new ShaderPass(LensShader);
    this.composer.addPass(this.lens);
    this.resize();
    for (const f of this.listeners) f(q);
  }

  resize() {
    const w = this.canvas.clientWidth || window.innerWidth, h = this.canvas.clientHeight || window.innerHeight;
    this.renderer.setSize(w, h, false);
    this.composer.setPixelRatio(this.renderer.getPixelRatio());
    this.composer.setSize(w, h);
    this.lens.uniforms.res.value.set(w * this.renderer.getPixelRatio(), h * this.renderer.getPixelRatio());
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
  }

  // ---------------------------------------------------------------- painted sky dome, stars, light
  _buildSky() {
    this.skyU = {
      zen: { value: new THREE.Color() }, hor: { value: new THREE.Color() }, sunDir: { value: new THREE.Vector3(0, 1, 0) },
      sunCol: { value: new THREE.Color() }, moonDir: { value: new THREE.Vector3(-0.5, 0.7, -0.4).normalize() }, night: { value: 0 },
    };
    const mat = new THREE.ShaderMaterial({
      uniforms: this.skyU, side: THREE.BackSide, depthWrite: false, fog: false,
      vertexShader: 'varying vec3 vDir; void main(){ vDir = normalize(position); vec4 p = projectionMatrix * modelViewMatrix * vec4(position,1.0); gl_Position = p.xyww; }',
      fragmentShader: `uniform vec3 zen, hor, sunDir, sunCol, moonDir; uniform float night; varying vec3 vDir;
        void main(){
          vec3 d = normalize(vDir);
          float h = max(d.y, 0.0);
          vec3 col = mix(hor, zen, pow(smoothstep(-0.02, 0.6, h), 0.7));
          col = mix(col, hor * 0.85, smoothstep(0.0, -0.25, d.y));
          float s = max(dot(d, sunDir), 0.0);
          col += sunCol * (pow(s, 6.0) * 0.28 + pow(s, 64.0) * 0.5) * (1.0 - night);
          col += sunCol * smoothstep(0.9993, 0.9997, s) * 2.5 * (1.0 - night);
          float m = max(dot(d, moonDir), 0.0);
          col += vec3(0.85, 0.9, 1.0) * (smoothstep(0.9988, 0.9992, m) * 1.4 + pow(m, 30.0) * 0.12) * night;
          gl_FragColor = vec4(col, 1.0);
        }`,
    });
    this.sky = new THREE.Mesh(new THREE.SphereGeometry(1500, 32, 16), mat);
    this.sky.frustumCulled = false;
    this.sky.renderOrder = -1;
    this.scene.add(this.sky);
    // a copy of the sky for image-based light
    this.envScene = new THREE.Scene();
    this.envScene.add(new THREE.Mesh(new THREE.SphereGeometry(10, 24, 12), mat));
    this.pmrem = new THREE.PMREMGenerator(this.renderer);
    this.scene.fog = new THREE.Fog(0xcfe8f6, 120, 420);
  }

  _buildLights() {
    this.sun = new THREE.DirectionalLight(0xfff1dc, 2.8);
    this.sun.castShadow = true;
    const s = this.sun.shadow;
    s.camera.near = 1; s.camera.far = 260;
    s.bias = -0.0003; s.normalBias = 0.04; s.radius = 2.5;
    this.scene.add(this.sun, this.sun.target);
    this.hemi = new THREE.HemisphereLight(0xcfe6ff, 0x5a4a32, 0.9);
    this.scene.add(this.hemi);
  }

  _buildStars() {
    const n = 1200, pos = new Float32Array(n * 3), sz = new Float32Array(n);
    let seed = 7;
    const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
    for (let i = 0; i < n; i++) {
      const u = rnd() * Math.PI * 2, v = 0.04 + rnd() * 0.96, r = Math.sqrt(1 - v * v);
      pos.set([Math.cos(u) * r * 1400, v * 1400, Math.sin(u) * r * 1400], i * 3);
      sz[i] = 1 + rnd() * rnd() * 3.5;
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    g.setAttribute('size', new THREE.BufferAttribute(sz, 1));
    this.starMat = new THREE.ShaderMaterial({
      transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false,
      uniforms: { alpha: { value: 0 }, time: { value: 0 }, px: { value: 1 } },
      vertexShader: `attribute float size; uniform float time, px; varying float tw;
        void main(){ vec4 mv = modelViewMatrix * vec4(position,1.0); gl_Position = projectionMatrix * mv;
        tw = 0.6 + 0.4 * sin(time * 1.7 + position.x * 0.37 + position.z * 0.11); gl_PointSize = size * px; }`,
      fragmentShader: `uniform float alpha; varying float tw;
        void main(){ float d = length(gl_PointCoord - 0.5); float a = smoothstep(0.5, 0.0, d);
        gl_FragColor = vec4(vec3(0.9,0.95,1.0) * a * alpha * tw * 1.6, 1.0); }`,
    });
    this.stars = new THREE.Points(g, this.starMat);
    this.stars.frustumCulled = false;
    this.scene.add(this.stars);
  }

  // ---------------------------------------------------------------- terrain
  _buildTerrain() {
    const sim = this.sim, R = 3, N = W * R + 1, detail = new Noise(sim.seedValue + 99), patch = new Noise(sim.seedValue + 31);
    const pos = new Float32Array(N * N * 3), col = new Float32Array(N * N * 3);
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
      const x = i / R, z = j / R, k = (j * N + i) * 3;
      pos[k] = x; pos[k + 1] = sim.heightAt(x, z) + detail.fbm(x, z, 0.9, 2) * 0.06; pos[k + 2] = z;
    }
    const idx = [];
    for (let j = 0; j < N - 1; j++) for (let i = 0; i < N - 1; i++) {
      const a = j * N + i, b = a + 1, d = a + N, e = d + 1;
      if ((i + j) % 2) idx.push(a, d, b, b, d, e); else idx.push(a, d, e, a, e, b);
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    g.setIndex(idx);
    g.computeVertexNormals();
    const nor = g.attributes.normal;
    const pal = {
      floor: C('#2f8f9a'), wet: C('#c8b07c'), sand: C('#f3dfa6'), meadow: C('#a6cf55'), grass: C('#78b84a'), lush: C('#55a043'),
      forest: C('#3f8a3c'), dry: C('#c2bb62'), hill: C('#8ea45a'), cliff: C('#b39a7a'), rock: C('#9c968e'), dark: C('#77726e'), snow: C('#f6f9fc'), dirt: C('#c4a06a'),
    };
    const c = new THREE.Color(), c2 = new THREE.Color();
    this.groundColor = (x, z, out) => {
      const h = sim.heightAt(x, z), hh = h / HS, mo = sim.moist[sim.cell(x, z)];
      const n1 = detail.fbm(x, z, 0.22, 3), n2 = patch.fbm(x, z, 0.07, 2);
      if (hh < 0) out.copy(pal.wet).lerp(pal.floor, smooth(0.0, -0.18, hh));
      else {
        out.copy(pal.sand);
        c2.copy(pal.dry).lerp(pal.meadow, smooth(0.3, 0.45, mo + n2 * 0.15)).lerp(pal.grass, smooth(0.42, 0.56, mo + n2 * 0.1)).lerp(pal.lush, smooth(0.52, 0.64, mo) * 0.8);
        c2.lerp(pal.forest, smooth(0.5, 0.62, mo + n2 * 0.08) * smooth(0.06, 0.12, hh) * 0.9);
        c2.lerp(pal.hill, smooth(0.24, 0.33, hh + n1 * 0.04));
        out.lerp(c2, smooth(0.035, 0.07, hh + n1 * 0.01));
        out.lerp(pal.rock, smooth(0.38, 0.46, hh + n1 * 0.05));
        out.lerp(pal.dark, smooth(0.48, 0.56, hh) * 0.5);
        out.lerp(pal.snow, smooth(0.58, 0.64, hh + n1 * 0.05));
      }
      out.offsetHSL(n2 * 0.012, 0, n1 * 0.05);
      // trodden earth around each camp
      let dc = 99;
      for (const t of sim.tribes) dc = Math.min(dc, Math.hypot(t.cx - x, t.cz - z));
      if (dc < 5) out.lerp(pal.dirt, smooth(4.2, 2.2, dc + n1 * 1.5) * 0.85);
      return out;
    };
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
      const x = i / R, z = j / R, v = j * N + i;
      this.groundColor(x, z, c);
      // steep slopes show bare earth and rock
      const slope = 1 - nor.getY(v), h = pos[v * 3 + 1];
      if (h > 0.25) c.lerp(h / HS > 0.3 ? pal.rock : pal.cliff, smooth(0.28, 0.5, slope));
      col[v * 3] = c.r; col[v * 3 + 1] = c.g; col[v * 3 + 2] = c.b;
    }
    g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    this.terrainMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.95, metalness: 0 });
    this.terrain = new THREE.Mesh(g, this.terrainMat);
    this.terrain.receiveShadow = true;
    this.terrain.castShadow = true;
    this.scene.add(this.terrain);
    const floor = new THREE.Mesh(new THREE.PlaneGeometry(4000, 4000), new THREE.MeshStandardMaterial({ color: 0x1d6f80, roughness: 1 }));
    floor.rotation.x = -Math.PI / 2;
    floor.position.set(W / 2, -7, W / 2);
    this.scene.add(floor);
  }

  // ---------------------------------------------------------------- water
  _buildWater() {
    // a fine depth map of the sea around the island: clear over sand, banded foam at the shore, deep blue beyond
    const sim = this.sim, S = 384, data = new Uint16Array(S * S);
    for (let j = 0; j < S; j++) for (let i = 0; i < S; i++) data[j * S + i] = THREE.DataUtils.toHalfFloat(sim.heightAt((i + 0.5) / S * W, (j + 0.5) / S * W));
    const tex = new THREE.DataTexture(data, S, S, THREE.RedFormat, THREE.HalfFloatType);
    tex.magFilter = THREE.LinearFilter; tex.minFilter = THREE.LinearFilter; tex.needsUpdate = true;
    this.waterU = {
      time: { value: 0 }, heightTex: { value: tex }, sunDir: { value: new THREE.Vector3(0, 1, 0) },
      sunColor: { value: new THREE.Color(1, 0.95, 0.85) }, skyColor: { value: new THREE.Color(0.6, 0.8, 1) },
      fogColor: { value: new THREE.Color() }, fogNear: { value: 120 }, fogFar: { value: 420 }, light: { value: 1 },
    };
    const mat = new THREE.ShaderMaterial({
      uniforms: this.waterU, transparent: true, depthWrite: true,
      vertexShader: `varying vec3 wp; varying float vdist;
        void main(){ vec4 w = modelMatrix * vec4(position,1.0); wp = w.xyz; vec4 mv = viewMatrix * w; vdist = -mv.z; gl_Position = projectionMatrix * mv; }`,
      fragmentShader: `uniform float time, fogNear, fogFar, light; uniform sampler2D heightTex; uniform vec3 sunDir, sunColor, skyColor, fogColor;
        varying vec3 wp; varying float vdist;
        float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
        float noise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
          return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
        void main(){
          vec2 uv = wp.xz / ${W}.0;
          float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
          float ground = mix(-9.0, texture2D(heightTex, clamp(uv, 0.0, 1.0)).r, inside);
          float depth = max(0.0, -ground);
          vec2 p = wp.xz;
          // gentle ripples for the light
          float n1 = noise(p * 0.55 + vec2(time * 0.35, time * 0.2)), n2 = noise(p * 1.3 - vec2(time * 0.25, -time * 0.4));
          float calm = exp(-vdist * 0.01);
          vec3 n = normalize(vec3((n1 - 0.5) * 0.2 * calm, 1.0, (n2 - 0.5) * 0.2 * calm));
          vec3 v = normalize(cameraPosition - wp);
          vec3 shallow = vec3(0.36, 0.88, 0.82), mid = vec3(0.10, 0.62, 0.74), deep = vec3(0.05, 0.36, 0.58), far = vec3(0.04, 0.27, 0.48);
          vec3 water = mix(shallow, mid, smoothstep(0.0, 1.4, depth));
          water = mix(water, deep, smoothstep(1.2, 4.5, depth));
          water = mix(water, far, smoothstep(5.0, 9.0, depth));
          // light dancing on the sand in the shallows
          vec2 q = p * 0.9;
          float ca = abs(sin(q.x + time * 0.8 + sin(q.y * 1.3 + time * 0.5) * 1.5) + sin(q.y * 1.1 - time * 0.7 + sin(q.x * 0.9) * 1.4));
          float caustic = pow(smoothstep(1.4, 2.0, ca), 2.0) * (1.0 - smoothstep(0.2, 2.2, depth));
          water += caustic * 0.22;
          water *= light;
          float fres = pow(1.0 - max(dot(n, v), 0.0), 5.0) * 0.6 + 0.02;
          vec3 col = mix(water, skyColor * (0.6 + 0.4 * light), fres);
          vec3 hv = normalize(sunDir + v);
          float spec = pow(max(dot(n, hv), 0.0), 220.0);
          float glint = step(0.92, noise(p * 3.0 + time * 0.6)) * pow(max(dot(n, hv), 0.0), 30.0);
          col += sunColor * (spec * 2.0 + glint * 0.8) * light * light * step(0.0, sunDir.y);
          // surf: a bright edge at the shore, and soft bands rolling in
          float br = noise(p * 0.8 + time * 0.1);
          float edge = 1.0 - smoothstep(0.0, 0.12 + br * 0.06, depth);
          float bands = smoothstep(0.82, 0.96, fract(depth * 1.6 - time * 0.22 + br * 0.4)) * (1.0 - smoothstep(0.2, 1.4, depth)) * smoothstep(0.45, 0.65, br + 0.2);
          float foam = clamp(edge * 0.95 + bands * 0.75, 0.0, 1.0) * inside;
          col = mix(col, vec3(0.98, 1.0, 1.0) * max(light, 0.3), foam);
          float alpha = mix(0.45, 0.97, smoothstep(0.0, 1.6, depth)) + foam * 0.4;
          float f = smoothstep(fogNear, fogFar, vdist);
          col = mix(col, fogColor, f);
          gl_FragColor = vec4(col, clamp(alpha, 0.0, 1.0));
        }`,
    });
    this.water = new THREE.Mesh(new THREE.PlaneGeometry(4000, 4000, 1, 1), mat);
    this.water.rotation.x = -Math.PI / 2;
    this.water.position.set(W / 2, 0.0, W / 2);
    this.water.renderOrder = 1;
    this.scene.add(this.water);
  }

  // ---------------------------------------------------------------- the day
  _palette(phase) {
    let a = SKY[0], b = SKY[1];
    for (let i = 0; i < SKY.length - 1; i++) if (phase >= SKY[i].p && phase <= SKY[i + 1].p) { a = SKY[i]; b = SKY[i + 1]; break; }
    const t = smooth(0, 1, (phase - a.p) / (b.p - a.p));
    const o = this._pal || (this._pal = { zen: new THREE.Color(), hor: new THREE.Color(), sun: new THREE.Color(), hs: new THREE.Color(), hg: new THREE.Color() });
    for (const k of ['zen', 'hor', 'sun', 'hs', 'hg']) o[k].copy(a[k]).lerp(b[k], t);
    o.si = a.si + (b.si - a.si) * t; o.hi = a.hi + (b.hi - a.hi) * t;
    return o;
  }

  updateDay(phase, raining, target, dt, camDist = 40) {
    const dayk = Math.min(1, Math.max(0, 1.8 * Math.sin(Math.PI * (phase - 0.03) / 0.78)));
    this.dayk = dayk;
    const ang = Math.PI * Math.min(1, Math.max(0, phase / 0.82));
    const elev = Math.sin(ang) * 0.9 + 0.02;
    const sunDir = new THREE.Vector3(Math.cos(ang) * 0.8, Math.max(elev, -0.2), 0.5).normalize();
    const moon = this.skyU.moonDir.value;
    const night = smooth(0.25, 0.0, dayk);
    const pal = this._palette(phase);
    const wet = raining ? 1 : 0;
    const grey = new THREE.Color(0x8d9aa8);
    this.skyU.zen.value.copy(pal.zen).lerp(grey, wet * 0.6 * (0.3 + 0.7 * dayk));
    this.skyU.hor.value.copy(pal.hor).lerp(grey, wet * 0.6 * (0.3 + 0.7 * dayk));
    this.skyU.sunDir.value.copy(sunDir);
    this.skyU.sunCol.value.copy(pal.sun).multiplyScalar(1 - wet * 0.8);
    this.skyU.night.value = night;
    // the sun lights the day; the moon takes over at night
    const lightDir = dayk > 0.1 ? sunDir : moon;
    this.sun.position.copy(target).addScaledVector(lightDir, 120);
    this.sun.target.position.copy(target);
    this.sun.color.copy(pal.sun);
    this.sun.intensity = pal.si * (raining ? 0.4 : 1) + this.flash * 6;
    this.hemi.color.copy(pal.hs);
    this.hemi.groundColor.copy(pal.hg);
    this.hemi.intensity = pal.hi * (raining ? 0.85 : 1) + this.flash * 2;
    // the shadow follows what you look at, tight enough to stay crisp
    const size = Math.min(70, Math.max(16, camDist * 0.75));
    if (Math.abs(size - this.shadowSize) > 1) {
      this.shadowSize = size;
      const sc = this.sun.shadow.camera;
      sc.left = -size; sc.right = size; sc.top = size; sc.bottom = -size; sc.updateProjectionMatrix();
    }
    const fog = this.skyU.hor.value;
    this.scene.fog.color.copy(fog);
    this.scene.fog.near = raining ? 40 : 110 + camDist * 0.8;
    this.scene.fog.far = raining ? 220 : 420 + camDist * 2;
    this.waterU.fogColor.value.copy(fog);
    this.waterU.fogNear.value = this.scene.fog.near; this.waterU.fogFar.value = this.scene.fog.far;
    this.waterU.skyColor.value.copy(fog).lerp(this.skyU.zen.value, 0.35);
    this.waterU.sunDir.value.copy(lightDir);
    this.waterU.sunColor.value.copy(pal.sun).multiplyScalar(dayk > 0.1 ? 1 : 0.5);
    this.waterU.light.value = 0.14 + 0.86 * dayk;
    this.starMat.uniforms.alpha.value = night * (raining ? 0.15 : 1);
    this.starMat.uniforms.px.value = this.renderer.getPixelRatio() * 1.3;
    this.stars.position.copy(this.camera.position);
    this.sky.position.copy(this.camera.position);
    this.renderer.toneMappingExposure = 1.0 + 0.15 * night;
    this.lens.uniforms.flash.value = this.flash * 0.5;
    this.lens.uniforms.warm.value.set(1.0 + 0.03 * dayk, 1.0, 0.97 + 0.08 * night);
    this.flash = Math.max(0, this.flash - dt * 3);
    // image-based light from the painted sky, refreshed now and then
    this._envT += dt;
    if (this._envT > 2) {
      this._envT = 0;
      if (this.envRT) this.envRT.dispose();
      this.envRT = this.pmrem.fromScene(this.envScene, 0.04);
      this.scene.environment = this.envRT.texture;
      this.scene.environmentIntensity = 0.25 + 0.25 * dayk;
    }
  }

  // the tilt-shift lens: stronger when far away, so the island reads like a model
  setLens(camDist, sheetOpen) {
    const u = this.lens.uniforms;
    u.blur.value = this.q.lens ? Math.min(7, Math.max(1.2, camDist * 0.1)) * this.renderer.getPixelRatio() : 0;
    u.focus.value = sheetOpen ? 0.74 : 0.5;
    u.band.value = sheetOpen ? 0.12 : 0.2 + Math.max(0, 40 - camDist) * 0.006;
  }

  render(dt) {
    this.time += dt;
    this.waterU.time.value = this.time;
    this.starMat.uniforms.time.value = this.time;
    this.composer.render(dt);
  }
}
