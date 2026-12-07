// The look of the island: renderer, terrain, water, sky, sun and moon, fog and post-processing.
import * as THREE from 'three';
import { Sky } from 'three/addons/objects/Sky.js';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { GTAOPass } from 'three/addons/postprocessing/GTAOPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { FXAAPass } from 'three/addons/postprocessing/FXAAPass.js';
import { W, HS, B_WATER } from './sim.js';
import { Noise } from './noise.js';

export const QUALITY = {
  high: { pr: 2, ao: true, bloom: true, shadow: 2048, label: 'High' },
  medium: { pr: 1.5, ao: false, bloom: true, shadow: 2048, label: 'Medium' },
  low: { pr: 1, ao: false, bloom: false, shadow: 1024, label: 'Low' },
};

const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

export class World {
  constructor(canvas, sim, quality) {
    this.sim = sim;
    this.canvas = canvas;
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance' });
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.0;
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFShadowMap;
    this.scene = new THREE.Scene();
    this.camera = new THREE.PerspectiveCamera(42, 1, 0.3, 3000);
    
    this.time = 0;
    this.flash = 0;
    this.dayk = 1;
    this._envT = 99;
    this._buildSky();
    this._buildLights();
    this._buildTerrain();
    this._buildWater();
    this._buildStars();
    this.setQuality(quality);
  }

  // ---------------------------------------------------------------- quality and post-processing
  setQuality(name) {
    this.qname = QUALITY[name] ? name : 'medium';
    const q = QUALITY[this.qname];
    this.q = q;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, q.pr));
    this.sun.shadow.mapSize.set(q.shadow, q.shadow);
    if (this.sun.shadow.map) { this.sun.shadow.map.dispose(); this.sun.shadow.map = null; }
    const w = this.canvas.clientWidth || window.innerWidth, h = this.canvas.clientHeight || window.innerHeight;
    if (this.composer) this.composer.dispose();
    this.composer = new EffectComposer(this.renderer);
    this.composer.addPass(new RenderPass(this.scene, this.camera));
    this.ao = null;
    if (q.ao) {
      this.ao = new GTAOPass(this.scene, this.camera, w, h);
      this.ao.output = GTAOPass.OUTPUT.Default;
      this.ao.blendIntensity = 0.9;
      this.ao.updateGtaoMaterial({ radius: 0.9, distanceExponent: 1.2, thickness: 1.5, scale: 1.0 });
      this.composer.addPass(this.ao);
    }
    this.bloom = null;
    if (q.bloom) {
      this.bloom = new UnrealBloomPass(new THREE.Vector2(w, h), 0.16, 0.4, 1.2);
      this.composer.addPass(this.bloom);
    }
    this.composer.addPass(new OutputPass());
    this.fxaa = new FXAAPass();
    this.composer.addPass(this.fxaa);
    this.resize();
  }

  resize() {
    const w = this.canvas.clientWidth || window.innerWidth, h = this.canvas.clientHeight || window.innerHeight;
    this.renderer.setSize(w, h, false);
    this.composer.setPixelRatio(this.renderer.getPixelRatio());
    this.composer.setSize(w, h);
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
  }

  // ---------------------------------------------------------------- sky, sun, moon, stars
  _buildSky() {
    this.sky = new Sky();
    this.sky.scale.setScalar(2500);
    const u = this.sky.material.uniforms;
    u.turbidity.value = 4;
    u.rayleigh.value = 1.4;
    u.mieCoefficient.value = 0.004;
    u.mieDirectionalG.value = 0.82;
    this.scene.add(this.sky);
    this.skyScene = new THREE.Scene();
    this.skyForEnv = new Sky();
    this.skyForEnv.scale.setScalar(100);
    this.skyScene.add(this.skyForEnv);
    this.pmrem = new THREE.PMREMGenerator(this.renderer);
    this.scene.fog = new THREE.FogExp2(0xbfd8e8, 0.0045);
  }

  _buildLights() {
    this.sun = new THREE.DirectionalLight(0xfff1dc, 2.6);
    this.sun.castShadow = true;
    const s = this.sun.shadow;
    s.camera.left = -38; s.camera.right = 38; s.camera.top = 38; s.camera.bottom = -38;
    s.camera.near = 1; s.camera.far = 220;
    s.bias = -0.0004; s.normalBias = 0.035; s.radius = 3;
    this.scene.add(this.sun, this.sun.target);
    this.hemi = new THREE.HemisphereLight(0xcfe6ff, 0x5a4a32, 0.9);
    this.scene.add(this.hemi);
  }

  _buildStars() {
    const n = 900, pos = new Float32Array(n * 3), sz = new Float32Array(n);
    let seed = 7;
    const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
    for (let i = 0; i < n; i++) {
      const u = rnd() * Math.PI * 2, v = 0.05 + rnd() * 0.95, r = Math.sqrt(1 - v * v);
      pos.set([Math.cos(u) * r * 1500, v * 1500, Math.sin(u) * r * 1500], i * 3);
      sz[i] = 1 + rnd() * 2.5;
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    g.setAttribute('size', new THREE.BufferAttribute(sz, 1));
    this.starMat = new THREE.ShaderMaterial({
      transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false,
      uniforms: { alpha: { value: 0 }, time: { value: 0 } },
      vertexShader: `attribute float size; uniform float time; varying float tw;
        void main(){ vec4 mv = modelViewMatrix * vec4(position,1.0); gl_Position = projectionMatrix * mv;
        tw = 0.65 + 0.35 * sin(time * 1.7 + position.x * 0.37 + position.z * 0.11); gl_PointSize = size * 1.6; }`,
      fragmentShader: `uniform float alpha; varying float tw;
        void main(){ float d = length(gl_PointCoord - 0.5); float a = smoothstep(0.5, 0.0, d);
        gl_FragColor = vec4(vec3(0.9,0.95,1.0) * a * alpha * tw * 2.0, 1.0); }`,
    });
    this.stars = new THREE.Points(g, this.starMat);
    this.stars.frustumCulled = false;
    this.scene.add(this.stars);
  }

  // ---------------------------------------------------------------- terrain
  _buildTerrain() {
    const sim = this.sim, R = 2, N = W * R + 1, detail = new Noise(sim.seedValue + 99);
    // the playable island plus a sea floor around it
    const pos = new Float32Array(N * N * 3), col = new Float32Array(N * N * 3);
    const c = new THREE.Color(), c2 = new THREE.Color();
    const pal = {
      deep: new THREE.Color(0x0b3a4a), wet: new THREE.Color(0x8a7a55), sand: new THREE.Color(0xe2cf9a),
      grass: new THREE.Color(0x6fa64a), lush: new THREE.Color(0x4f8a3a), forest: new THREE.Color(0x355f2c),
      dry: new THREE.Color(0x9aa15a), rock: new THREE.Color(0x8a8378), dark: new THREE.Color(0x5f5a55), snow: new THREE.Color(0xf4f7fb),
    };
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
      const x = i / R, z = j / R;
      let h = sim.heightAt(x, z);
      const n1 = detail.fbm(x, z, 0.18, 3);
      const k = (j * N + i) * 3;
      pos[k] = x; pos[k + 1] = h; pos[k + 2] = z;
      const hh = h / HS, mo = sim.moist[sim.cell(x, z)];
      // colours blend smoothly with height and moisture, with a little noise so nothing is flat
      if (hh < 0) c.copy(pal.wet).lerp(pal.deep, smooth(0, -0.25, hh));
      else {
        c.copy(pal.sand);
        c2.copy(pal.dry).lerp(pal.grass, smooth(0.35, 0.55, mo)).lerp(pal.lush, smooth(0.5, 0.7, mo) * 0.7);
        c2.lerp(pal.forest, smooth(0.5, 0.62, mo) * smooth(0.06, 0.12, hh));
        c.lerp(c2, smooth(0.03, 0.07, hh));
        c.lerp(pal.rock, smooth(0.27, 0.36, hh));
        c.lerp(pal.dark, smooth(0.42, 0.52, hh) * 0.6);
        c.lerp(pal.snow, smooth(0.58, 0.66, hh + n1 * 0.03));
      }
      c.offsetHSL(0, 0, n1 * 0.035);
      col[k] = c.r; col[k + 1] = c.g; col[k + 2] = c.b;
    }
    const idx = [];
    for (let j = 0; j < N - 1; j++) for (let i = 0; i < N - 1; i++) {
      const a = j * N + i, b = a + 1, d = a + N, e = d + 1;
      if ((i + j) % 2) idx.push(a, d, b, b, d, e); else idx.push(a, d, e, a, e, b);
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    g.setIndex(idx);
    g.computeVertexNormals();
    this.terrainMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.92, metalness: 0, flatShading: true });
    this.terrain = new THREE.Mesh(g, this.terrainMat);
    this.terrain.receiveShadow = true;
    this.terrain.castShadow = true;
    this.scene.add(this.terrain);
    // the sea floor beyond the island
    const floor = new THREE.Mesh(new THREE.PlaneGeometry(3000, 3000), new THREE.MeshStandardMaterial({ color: 0x0a3442, roughness: 1 }));
    floor.rotation.x = -Math.PI / 2;
    floor.position.set(W / 2, -9, W / 2);
    this.scene.add(floor);
  }

  // ---------------------------------------------------------------- water
  _buildWater() {
    // depth comes from the island's own heights, so the sea is clear over sand and deep blue offshore
    const sim = this.sim, data = new Uint16Array(W * W);
    for (let i = 0; i < W * W; i++) data[i] = THREE.DataUtils.toHalfFloat(sim.heights[i] * HS);
    const tex = new THREE.DataTexture(data, W, W, THREE.RedFormat, THREE.HalfFloatType);
    tex.magFilter = THREE.LinearFilter; tex.minFilter = THREE.LinearFilter; tex.needsUpdate = true;
    this.waterU = {
      time: { value: 0 }, heightTex: { value: tex }, sunDir: { value: new THREE.Vector3(0, 1, 0) },
      sunColor: { value: new THREE.Color(1, 0.95, 0.85) }, skyColor: { value: new THREE.Color(0.6, 0.8, 1) },
      deep: { value: new THREE.Color(0x05384f) }, shallow: { value: new THREE.Color(0x2fb6b0) },
      fogColor: { value: new THREE.Color() }, fogDensity: { value: 0.0045 }, light: { value: 1 },
    };
    const mat = new THREE.ShaderMaterial({
      uniforms: this.waterU, transparent: true, depthWrite: true,
      vertexShader: `varying vec3 wp; varying float vdist;
        void main(){ vec4 w = modelMatrix * vec4(position,1.0); wp = w.xyz; vec4 mv = viewMatrix * w; vdist = -mv.z; gl_Position = projectionMatrix * mv; }`,
      fragmentShader: `uniform float time; uniform sampler2D heightTex; uniform vec3 sunDir, sunColor, skyColor, deep, shallow, fogColor;
        uniform float fogDensity, light; varying vec3 wp; varying float vdist;
        float wave(vec2 p, vec2 d, float f, float s){ return sin(dot(p, d) * f + time * s); }
        void main(){
          vec2 uv = (wp.xz - 0.5) / ${W - 1}.0;
          float ground = (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) ? texture2D(heightTex, uv).r : -9.0;
          float depth = max(0.0, -ground);
          // small waves for the surface normal
          vec2 p = wp.xz;
          float dx = 0.0, dz = 0.0;
          vec2 dirs[4]; dirs[0]=vec2(0.8,0.6); dirs[1]=vec2(-0.6,0.8); dirs[2]=vec2(0.3,-0.95); dirs[3]=vec2(-0.9,-0.2);
          float fr[4]; fr[0]=0.9; fr[1]=1.6; fr[2]=2.9; fr[3]=4.7;
          for(int i=0;i<4;i++){ float a = cos(dot(p, dirs[i]) * fr[i] + time * (1.0 + float(i)*0.4)) * 0.035 / (1.0 + float(i)*0.6);
            dx += dirs[i].x * a * fr[i]; dz += dirs[i].y * a * fr[i]; }
          float calm = exp(-vdist * 0.012);  // far water is smooth, so no stripes
          vec3 n = normalize(vec3(-dx * calm, 1.0, -dz * calm));
          vec3 v = normalize(cameraPosition - wp);
          float fres = pow(1.0 - max(dot(n, v), 0.0), 4.0) * 0.85 + 0.04;
          vec3 water = mix(shallow, deep, smoothstep(0.0, 4.5, depth));
          water *= light;
          vec3 col = mix(water, skyColor, fres);
          vec3 h = normalize(sunDir + v);
          col += sunColor * pow(max(dot(n, h), 0.0), 180.0) * 2.5 * step(0.0, sunDir.y);
          // surf where the sea meets the land
          float foamBand = smoothstep(0.55, 0.0, depth) * step(0.001, depth + 0.3);
          float ripple = 0.5 + 0.5 * sin(depth * 18.0 - time * 2.2 + sin(p.x * 0.7) * 2.0 + sin(p.y * 0.6));
          float foam = foamBand * smoothstep(0.35, 0.9, ripple + foamBand * 0.4);
          col = mix(col, vec3(0.95, 0.98, 1.0) * max(light, 0.25), foam * 0.85);
          float alpha = mix(0.55, 0.96, smoothstep(0.0, 2.0, depth)) + foam * 0.3;
          float f = 1.0 - exp(-fogDensity * fogDensity * vdist * vdist);
          col = mix(col, fogColor, clamp(f, 0.0, 1.0));
          gl_FragColor = vec4(col, clamp(alpha, 0.0, 1.0));
        }`,
    });
    this.water = new THREE.Mesh(new THREE.PlaneGeometry(3000, 3000, 1, 1), mat);
    this.water.rotation.x = -Math.PI / 2;
    this.water.position.set(W / 2, 0.02, W / 2);
    this.water.renderOrder = 1;
    this.scene.add(this.water);
  }

  // ---------------------------------------------------------------- the day
  updateDay(phase, raining, target, dt) {
    // phase 0..1 through the day; daylight from just after 0 to about 0.8
    const dayk = Math.min(1, Math.max(0, 1.8 * Math.sin(Math.PI * (phase - 0.03) / 0.78)));
    this.dayk = dayk;
    const ang = Math.PI * Math.min(1, Math.max(0, (phase - 0.0) / 0.82));
    const elev = Math.sin(ang) * 0.95 - 0.05;
    const sunDir = new THREE.Vector3(Math.cos(ang) * 0.85, Math.max(elev, -0.3), 0.45).normalize();
    const night = 1 - dayk;
    // the sky shader shows the sun's position; at night a dim moonlight takes over the directional light
    const u = this.sky.material.uniforms, ue = this.skyForEnv.material.uniforms;
    u.sunPosition.value.copy(sunDir);
    u.turbidity.value = raining ? 12 : 4;
    u.rayleigh.value = raining ? 3 : 1.4 + 1.2 * (1 - Math.min(1, elev * 3 + 0.4));
    ue.sunPosition.value.copy(sunDir); ue.turbidity.value = u.turbidity.value; ue.rayleigh.value = u.rayleigh.value;
    const moon = new THREE.Vector3(-0.5, 0.75, -0.35).normalize();
    const lightDir = dayk > 0.08 ? sunDir : moon;
    this.sun.position.copy(target).addScaledVector(lightDir, 90);
    this.sun.target.position.copy(target);
    const wet = raining ? 0.45 : 1;
    this.sun.intensity = (dayk > 0.08 ? 0.3 + 1.6 * dayk : 0.7) * wet + this.flash * 5;
    this.sun.color.setRGB(1, 0.78 + 0.2 * dayk, 0.6 + 0.35 * dayk);
    if (dayk <= 0.08) this.sun.color.setRGB(0.55, 0.65, 1.0);
    this.hemi.intensity = (0.42 + 0.18 * dayk) * (raining ? 0.8 : 1) + this.flash * 2;
    this.hemi.color.setRGB(0.45 + 0.45 * dayk, 0.58 + 0.37 * dayk, 1.0);
    this.hemi.groundColor.setRGB(0.2 + 0.2 * dayk, 0.18 + 0.15 * dayk, 0.15 + 0.1 * dayk);
    // fog and water pick up the colour of the sky near the horizon
    const fog = new THREE.Color().setRGB(0.05, 0.08, 0.16).lerp(new THREE.Color(raining ? 0x9aa8b4 : 0xc6dcea), dayk);
    if (phase > 0.68 && phase < 0.82) fog.lerp(new THREE.Color(0xf0a070), Math.sin((phase - 0.68) / 0.14 * Math.PI) * 0.45);
    this.scene.fog.color.copy(fog);
    this.scene.fog.density = raining ? 0.008 : 0.0032;
    this.waterU.fogColor.value.copy(fog);
    this.waterU.fogDensity.value = this.scene.fog.density;
    this.waterU.skyColor.value.copy(fog).lerp(new THREE.Color(0x9fc9e8), 0.4 * dayk);
    this.waterU.sunDir.value.copy(sunDir);
    this.waterU.light.value = 0.4 + 0.6 * dayk;
    this.starMat.uniforms.alpha.value = Math.max(0, 1 - dayk * 3) * (raining ? 0.2 : 1);
    this.stars.position.copy(this.camera.position);
    this.sky.position.copy(this.camera.position);
    this.renderer.toneMappingExposure = 1.0 - 0.08 * dayk + this.flash * 0.8;
    this.flash = Math.max(0, this.flash - dt * 3);
    // image-based light from the sky, refreshed now and then
    this._envT += dt;
    if (this._envT > 3) {
      this._envT = 0;
      if (this.envRT) this.envRT.dispose();
      this.envRT = this.pmrem.fromScene(this.skyScene, 0.02);
      this.scene.environment = this.envRT.texture;
      this.scene.environmentIntensity = 0.08 + 0.22 * dayk;
    }
  }

  render(dt) {
    this.time += dt;
    this.waterU.time.value = this.time;
    this.starMat.uniforms.time.value = this.time;
    this.composer.render(dt);
  }
}
