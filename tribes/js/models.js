// What lives on the island: trees, grass, rocks and berries as instanced meshes, camps that grow into villages,
// clouds, birds, fireflies, fish, and the animated people (KayKit characters).
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import * as SkeletonUtils from 'three/addons/utils/SkeletonUtils.js';
import { FOOD, WOOD, STONE, ORE, FISH, TECHS, INTENTS, W, HS } from './sim.js';
import * as ART from './art.js';

const CHARS = 'assets/kaykit/characters/';
const CHAR_MODELS = ['Rogue_Hooded', 'Barbarian', 'Knight', 'Mage'];
const HIDE = ['Shield', 'Sword', 'Crossbow', 'Knife', 'Throwable', 'Mug', 'Axe', 'Spellbook', 'Wand', 'Staff'];
const STAGE_SCALE = [0.42, 0.62, 0.84, 1.0, 0.96];

export class Assets {
  constructor() { this.chars = {}; this.loader = new GLTFLoader(); }
  async load(onProgress) {
    let done = 0;
    await Promise.all(CHAR_MODELS.map((n) => this.loader.loadAsync(CHARS + n + '.glb').then((g) => { this.chars[n] = g; onProgress && onProgress(++done / CHAR_MODELS.length); })));
    for (const g of Object.values(this.chars)) for (const clip of g.animations) clip.name = clip.name.replace(/^.*\|/, '');
  }
}

// plants bend in the wind: a few lines added to the standard material's vertex shader
function windMaterial(amount, windRef, extra = {}) {
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.86, metalness: 0, ...extra });
  m.onBeforeCompile = (sh) => {
    sh.uniforms.uTime = windRef.time; sh.uniforms.uWind = windRef.wind;
    sh.vertexShader = 'uniform float uTime; uniform float uWind;\n' + sh.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>
      #ifdef USE_INSTANCING
        vec3 ip = vec3(instanceMatrix[3][0], instanceMatrix[3][1], instanceMatrix[3][2]);
      #else
        vec3 ip = vec3(0.0);
      #endif
      float hgt = max(position.y, 0.0);
      float gust = 0.6 + 0.4 * sin(uTime * 0.35 + ip.x * 0.05 - ip.z * 0.04);
      float sw = (sin(uTime * 1.6 * uWind + ip.x * 0.45 + ip.z * 0.3) + 0.35 * sin(uTime * 3.7 + ip.z * 0.9)) * gust;
      transformed.x += sw * ${amount.toFixed(3)} * hgt * hgt * uWind;
      transformed.z += sw * ${(amount * 0.6).toFixed(3)} * hgt * hgt * uWind;`);
  };
  return m;
}

const rnd = (seed) => { let s = seed % 2147483647 || 1; return () => ((s = (s * 16807) % 2147483647) / 2147483647); };
const hashi = (i) => { const s = Math.sin(i * 91.7 + 13.3) * 43758.5453; return s - Math.floor(s); };

export class IslandView {
  constructor(scene, sim, world) {
    this.scene = scene; this.sim = sim; this.world = world;
    this.wind = { time: { value: 0 }, wind: { value: 1 } };
    this.groups = {};
    this.camps = [];
    this.built = new Set();
    this.hutStyle = [];
    this.fans = [];
    this.clouds = [];
    this.birds = [];
    const plain = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.9, metalness: 0 });
    const inst = (name, geo, mat, max = 2500, cast = true) => {
      const im = new THREE.InstancedMesh(geo, mat, max);
      im.count = 0; im.castShadow = cast; im.receiveShadow = true;
      im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      im.frustumCulled = false;
      this.groups[name] = im; scene.add(im);
      return im;
    };
    const leaves = windMaterial(0.045, this.wind);
    for (let v = 0; v < 4; v++) inst('broad' + v, ART.broadleaf(v), leaves);
    for (let v = 0; v < 2; v++) inst('pine' + v, ART.pine(v), windMaterial(0.03, this.wind));
    inst('palm', ART.palm(), windMaterial(0.025, this.wind));
    inst('stump', ART.stump(), plain);
    for (let v = 0; v < 2; v++) inst('rock' + v, ART.rock(v), plain);
    inst('bush', ART.bush(), windMaterial(0.15, this.wind));
    inst('berry', ART.berry(), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.3, emissive: 0x300008 }), 6000);
    inst('ore', ART.crystal(), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.25, metalness: 0.1, emissive: 0x3a1680, emissiveIntensity: 0.6 }));
    // fish swim in small circles under the surface
    const fishGeo = new THREE.IcosahedronGeometry(0.16, 1); fishGeo.scale(1, 0.35, 2.2);
    inst('fish', fishGeo, new THREE.MeshBasicMaterial({ color: 0x0e4a5a, transparent: true, opacity: 0.55, depthWrite: false }), 600, false);
    this.groups.fish.renderOrder = 0;
    this.fishList = [];
    this._buildGrass();
    this._buildClouds();
    this._buildBirds();
    this._buildFireflies();
    this._buildCamps();
    this.syncResources();
    world.listeners.push((q) => this.setGrass(q.grass));
    this.setGrass(world.q.grass);
  }

  // ---------------------------------------------------------------- grass and flowers
  _buildGrass() {
    const sim = this.sim, r = rnd(sim.seedValue * 13 + 5), max = 42000, fmax = 2600;
    const grass = new THREE.InstancedMesh(ART.grassTuft(), windMaterial(1.4, this.wind, { roughness: 1, side: THREE.DoubleSide }), max);
    grass.receiveShadow = true; grass.castShadow = false; grass.frustumCulled = false;
    const cols = ['#ff7aa2', '#ffd84a', '#ffffff', '#b58cff', '#ff9a4a'];
    const flowers = cols.map((c) => { const m = new THREE.InstancedMesh(ART.flower(c), windMaterial(2.0, this.wind), Math.ceil(fmax / cols.length)); m.frustumCulled = false; m.count = 0; this.scene.add(m); return m; });
    const m = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), s = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0), c = new THREE.Color();
    let n = 0, tries = 0, fl = 0;
    while (n < max && tries < max * 12) {
      tries++;
      const x = 1 + r() * (W - 2), z = 1 + r() * (W - 2), h = sim.heightAt(x, z), hh = h / HS;
      if (hh < 0.045 || hh > 0.42) continue;
      const mo = sim.moist[sim.cell(x, z)];
      if (r() > 0.35 + mo * 0.8 - Math.max(0, hh - 0.28) * 4) continue;
      const slope = Math.abs(sim.heightAt(x + 0.5, z) - sim.heightAt(x - 0.5, z)) + Math.abs(sim.heightAt(x, z + 0.5) - sim.heightAt(x, z - 0.5));
      if (slope > 1.1) continue;
      if (sim.tribes.some((t) => Math.hypot(t.cx - x, t.cz - z) < 3.4)) continue;
      const sc = 0.75 + r() * 0.8;
      q.setFromAxisAngle(up, r() * 6.28); p.set(x, h - 0.02, z); s.set(sc, sc * (0.8 + r() * 0.6), sc);
      m.compose(p, q, s);
      if (fl < fmax && r() < 0.07 && mo < 0.6) { const f = flowers[fl % cols.length]; f.setMatrixAt(f.count++, m); fl++; continue; }
      grass.setMatrixAt(n, m);
      this.world.groundColor(x, z, c).offsetHSL(0.01 * (r() - 0.5), 0.05, 0.03 + (r() - 0.5) * 0.08);
      grass.setColorAt(n, c);
      n++;
    }
    grass.count = n;
    this.grassMax = n;
    this.grass = grass;
    this.flowers = flowers;
    this.scene.add(grass);
  }
  setGrass(count) { this.grass.count = Math.min(this.grassMax, count); }

  // ---------------------------------------------------------------- sky life
  _buildClouds() {
    const mat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1, emissive: 0xffffff, emissiveIntensity: 0.12, transparent: true, opacity: 0.95 });
    const r = rnd(5);
    for (let i = 0; i < 11; i++) {
      const c = new THREE.Mesh(ART.cloud(i), mat);
      c.position.set(-40 + r() * 176, 26 + r() * 10, -30 + r() * 156);
      c.scale.setScalar(1.6 + r() * 1.4);
      c.rotation.y = r() * 6.28;
      c.castShadow = true;
      this.scene.add(c);
      this.clouds.push(c);
    }
    this.cloudMat = mat;
  }
  _buildBirds() {
    const bodyM = new THREE.MeshStandardMaterial({ color: 0xf6f4ee, roughness: 0.8 });
    const wingG = new THREE.BufferGeometry();
    wingG.setAttribute('position', new THREE.Float32BufferAttribute([0, 0, 0.12, 0, 0, -0.14, 0.75, 0.02, -0.08], 3));
    wingG.computeVertexNormals();
    const wingM = new THREE.MeshStandardMaterial({ color: 0xeeeae2, roughness: 0.8, side: THREE.DoubleSide });
    const tipM = new THREE.MeshStandardMaterial({ color: 0x3a3a40, side: THREE.DoubleSide });
    const r = rnd(21);
    for (let i = 0; i < 9; i++) {
      const g = new THREE.Group();
      const body = new THREE.Mesh(new THREE.IcosahedronGeometry(0.12, 1).scale(0.8, 0.7, 2.2), bodyM); g.add(body);
      const wl = new THREE.Mesh(wingG, wingM), wr = new THREE.Mesh(wingG, wingM); wr.scale.x = -1;
      const tip = new THREE.Mesh(new THREE.BufferGeometry().copy(wingG).scale(0.3, 1, 1).translate(0.52, 0.016, 0), tipM);
      wl.add(tip); wr.add(tip.clone());
      g.add(wl, wr);
      for (const o of [body, wl, wr]) o.castShadow = true;
      g.scale.setScalar(1.3);
      this.scene.add(g);
      this.birds.push({ g, wl, wr, a: r() * 6.28, rad: 8 + r() * 14, h: 11 + r() * 9, sp: 0.25 + r() * 0.2, ph: r() * 6, cx: W / 2 + (r() - 0.5) * 30, cz: W / 2 + (r() - 0.5) * 30 });
    }
  }
  _buildFireflies() {
    const sim = this.sim, n = 260, pos = new Float32Array(n * 3), ph = new Float32Array(n), r = rnd(77);
    let k = 0;
    for (const nd of sim.nodes) { if (k >= n) break; if (nd.t === WOOD && r() < 0.5) { pos.set([nd.x + (r() - 0.5) * 3, sim.heightAt(nd.x, nd.z) + 0.6 + r() * 1.6, nd.z + (r() - 0.5) * 3], k * 3); ph[k++] = r() * 6.28; } }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    g.setAttribute('ph', new THREE.BufferAttribute(ph, 1));
    g.setDrawRange(0, k);
    this.flyMat = new THREE.ShaderMaterial({
      transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
      uniforms: { time: { value: 0 }, alpha: { value: 0 }, scale: { value: 300 } },
      vertexShader: `attribute float ph; uniform float time, scale; varying float b;
        void main(){ vec3 p = position + vec3(sin(time*0.7+ph)*0.6, sin(time*1.1+ph*2.0)*0.3, cos(time*0.6+ph)*0.6);
          vec4 mv = modelViewMatrix * vec4(p,1.0); gl_Position = projectionMatrix * mv; b = 0.5 + 0.5 * sin(time * 2.5 + ph * 3.0); gl_PointSize = scale * 0.12 / -mv.z; }`,
      fragmentShader: `uniform float alpha; varying float b; void main(){ float d = length(gl_PointCoord - 0.5); gl_FragColor = vec4(vec3(0.75, 1.0, 0.45) * smoothstep(0.5, 0.0, d) * alpha * b * 2.0, 1.0); }`,
    });
    this.flies = new THREE.Points(g, this.flyMat);
    this.flies.frustumCulled = false;
    this.scene.add(this.flies);
  }

  // ---------------------------------------------------------------- camps
  _buildCamps() {
    const sim = this.sim;
    for (const t of sim.tribes) {
      const root = new THREE.Group();
      root.position.set(t.cx, sim.heightAt(t.cx, t.cz), t.cz);
      this.scene.add(root);
      const place = (o, x, z, ry = 0) => { o.position.set(x, sim.heightAt(t.cx + x, t.cz + z) - root.position.y - 0.03, z); o.rotation.y = ry; root.add(o); return o; };
      const camp = { root, place, huts: [] };
      place(ART.banner(t.color), 1.5, 0.5);
      place(ART.firePit(), 0, 0);
      camp.wood = place(ART.logPile(), -1.7, 1.3, 0.6);
      camp.stone = place(ART.stonePile(), -1.9, -1.0);
      camp.food = place(ART.foodBasket(), 1.0, -1.6);
      camp.light = new THREE.PointLight(0xff9a40, 0, 16, 1.6);
      camp.light.position.set(0, 1.0, 0);
      root.add(camp.light);
      // a column of golden light while the tribe is praying
      const beam = new THREE.Mesh(new THREE.CylinderGeometry(0.9, 0.5, 44, 24, 1, true),
        new THREE.MeshBasicMaterial({ color: 0xffd47a, transparent: true, opacity: 0.25, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide, fog: false }));
      beam.position.y = 22; beam.visible = false;
      root.add(beam);
      camp.beam = beam;
      this.camps.push(camp);
      this.hutStyle.push('');
    }
    this.syncHuts();
  }

  syncResources() {
    const sim = this.sim, m = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), sc = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0);
    const n = {}; for (const k in this.groups) n[k] = 0;
    const put = (g, x, y, z, rot, sx, sy = sx, sz = sx) => {
      const im = this.groups[g];
      if (n[g] >= im.instanceMatrix.count) return;
      q.setFromAxisAngle(up, rot); p.set(x, y, z); sc.set(sx, sy, sz);
      m.compose(p, q, sc); im.setMatrixAt(n[g]++, m);
    };
    this.fishList.length = 0;
    sim.nodes.forEach((nd, i) => {
      const full = Math.min(1, Math.max(0, nd.amt / nd.max)), h = sim.heightAt(nd.x, nd.z), rot = hashi(i) * 6.28, hv = hashi(i + 0.5);
      if (nd.t === WOOD) {
        if (full > 0.1) {
          const s = (0.62 + 0.38 * full) * (0.9 + 0.3 * hv), hh = h / HS;
          if (hh < 0.07) put('palm', nd.x, h - 0.05, nd.z, rot, s * 1.1);
          else if (hh > 0.24 || hv > 0.82) put('pine' + (i % 2), nd.x, h - 0.05, nd.z, rot, s * 1.25);
          else put('broad' + (hv < 0.06 ? 3 : i % 3), nd.x, h - 0.05, nd.z, rot, s * 1.15);
        } else put('stump', nd.x, h - 0.03, nd.z, rot, 1.4);
      } else if (nd.t === STONE) {
        const s = 1.05 * (0.45 + 0.55 * full) * (0.8 + 0.35 * hv);
        put('rock' + (i % 2), nd.x, h - 0.08, nd.z, rot, s, s * (0.9 + hv * 0.5), s);
      } else if (nd.t === FOOD) {
        const s = 0.55 + 0.6 * full;
        put('bush', nd.x, h - 0.04, nd.z, rot, s);
        const berries = Math.round(8 * full);
        for (let b = 0; b < berries; b++) {
          const a = b * 2.4 + i;
          put('berry', nd.x + Math.cos(a) * 0.3 * s, h + (0.3 + 0.14 * Math.sin(a * 1.7)) * s, nd.z + Math.sin(a) * 0.3 * s, 0, 1);
        }
      } else if (nd.t === ORE) {
        const s = 0.7 + 0.8 * full;
        put('ore', nd.x, h - 0.05, nd.z, rot, s);
      } else if (full > 0.05) {
        for (let k = 0; k < 1 + Math.round(2 * full); k++) this.fishList.push({ x: nd.x, z: nd.z, r: 0.4 + k * 0.35, ph: hashi(i + k) * 6.28, sp: 0.6 + k * 0.2 });
      }
    });
    for (const k in this.groups) { if (k === 'fish') continue; this.groups[k].count = n[k]; this.groups[k].instanceMatrix.needsUpdate = true; }
    sim.nodesDirty = false;
  }

  syncHuts() {
    const sim = this.sim;
    sim.tribes.forEach((t, k) => {
      const camp = this.camps[k], style = t.tech.has('tools') ? 'hut' : 'tent';
      if (this.hutStyle[k] !== style) { for (const h of camp.huts) camp.root.remove(h); camp.huts = []; this.hutStyle[k] = style; }
      for (let n = camp.huts.length; n < t.huts; n++) {
        const a = n * 2.4 + 0.6, r = 4.2 + 0.8 * (n % 3);
        const hut = style === 'tent' ? ART.tent(t.color) : ART.hut(t.color, n);
        hut.scale.setScalar(style === 'tent' ? 1.15 : 1.0);
        camp.place(hut, Math.cos(a) * r, Math.sin(a) * r, -a - Math.PI / 2);
        camp.huts.push(hut);
      }
      this._techBuildings(k);
    });
    sim.hutsDirty = false;
  }

  _techBuildings(k) {
    const sim = this.sim, t = sim.tribes[k], camp = this.camps[k];
    const ids = [...t.tech.keys()];
    if (t.tech.size >= 4) ids.push('well');
    for (const id of ids) {
      const key = k + ':' + id;
      if (this.built.has(key) || id === 'fire') continue;
      this.built.add(key);
      const a = 4 + (id === 'well' ? 6.6 : TECHS.findIndex((e) => e.id === id) * 1.05);
      let r = id === 'well' ? 3.4 : 8.5, x = Math.cos(a) * r, z = Math.sin(a) * r;
      if (!sim.land(t.cx + x, t.cz + z)) { r = 6.5; x = Math.cos(a) * r; z = Math.sin(a) * r; }
      const b = ART.building(id, t.color);
      camp.place(b, x, z, -a - Math.PI / 2);
      if (b.userData.fan) this.fans.push(b.userData.fan);
    }
  }

  update(dt, speed, dayk, raining, time, target) {
    const sim = this.sim;
    this.wind.time.value = time;
    this.wind.wind.value = raining ? 2.0 : 1;
    for (const c of this.clouds) { c.position.x += dt * 1.0 * Math.max(speed, 0.3); if (c.position.x > 160) c.position.x = -60; }
    const grey = raining ? 0.55 : 1;
    const ck = Math.max(dayk, 0.12);
    this.cloudMat.color.setRGB(grey * ck + 0.08, grey * ck + 0.09, grey * ck + 0.16);
    this.cloudMat.emissiveIntensity = 0.12 * dayk;
    for (const f of this.fans) f.rotation.z += dt * 1.4 * Math.max(speed, 0.2);
    // birds circle over the island by day
    for (const b of this.birds) {
      b.a += dt * b.sp;
      const x = b.cx + Math.cos(b.a) * b.rad, z = b.cz + Math.sin(b.a) * b.rad;
      b.g.position.set(x, b.h + Math.sin(b.a * 3) * 0.6, z);
      b.g.rotation.set(0, -b.a, 0.35);
      const flap = Math.sin(time * 7 + b.ph) * 0.6;
      b.wl.rotation.z = flap; b.wr.rotation.z = -flap;
      b.g.visible = dayk > 0.2 && !raining;
    }
    this.flyMat.uniforms.time.value = time;
    this.flyMat.uniforms.alpha.value = Math.max(0, 1 - dayk * 2.5) * (raining ? 0.2 : 1);
    this.flyMat.uniforms.scale.value = this.world.renderer.domElement.height;
    // fish
    const fish = this.groups.fish, m = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), s = new THREE.Vector3(1, 1, 1), up = new THREE.Vector3(0, 1, 0);
    let n = 0;
    for (const f of this.fishList) {
      if (n >= 600) break;
      const a = time * f.sp + f.ph;
      p.set(f.x + Math.cos(a) * f.r, -0.18, f.z + Math.sin(a) * f.r);
      q.setFromAxisAngle(up, -a); m.compose(p, q, s); fish.setMatrixAt(n++, m);
    }
    fish.count = n; fish.instanceMatrix.needsUpdate = true;
    sim.tribes.forEach((t, k) => {
      const camp = this.camps[k], lit = t.tech.has('fire');
      camp.light.intensity = lit ? (2.2 + 0.5 * Math.sin(time * 9 + k) + 0.3 * Math.sin(time * 23)) * (0.3 + 2.6 * (1 - dayk)) : 0;
      const praying = sim.prayers.find((p) => p.tribe === k);
      camp.beam.visible = !!praying;
      if (praying) camp.beam.material.opacity = 0.18 + 0.12 * Math.sin(time * 3);
      const st = t.stock;
      camp.wood.scale.setScalar(0.4 + Math.min(1, st[1] / 30) * 0.9);
      camp.stone.scale.setScalar(0.4 + Math.min(1, st[2] / 30) * 0.9);
      camp.food.scale.setScalar(0.6 + Math.min(1, st[0] / 25) * 0.6);
    });
  }
}

// ---------------------------------------------------------------- people
export class PeopleView {
  constructor(scene, sim, assets) {
    this.scene = scene; this.sim = sim; this.a = assets; this.nodes = new Map(); this.cheer = new Map();
    this.carryMats = [0xe8384f, 0x8a5a2b, 0x9a948c, 0x8a5cff, 0x7fd0e8].map((c) => new THREE.MeshStandardMaterial({ color: c, roughness: 0.7 }));
    this.carryGeo = new THREE.IcosahedronGeometry(0.2, 1);
  }

  _make(pp) {
    const kind = pp.id % 5 === 0 ? 'Mage' : ['Rogue_Hooded', 'Barbarian', 'Knight'][pp.tribe];
    const g = this.a.chars[kind];
    const model = SkeletonUtils.clone(g.scene);
    model.scale.setScalar(0.64);
    const tc = new THREE.Color(this.sim.tribes[pp.tribe].color);
    let axe = null;
    model.traverse((o) => {
      if (!o.isMesh) return;
      o.castShadow = true; o.receiveShadow = true; o.frustumCulled = false;
      if (HIDE.some((h) => o.name.includes(h))) { if (o.name === '1H_Axe') axe = o; o.visible = false; }
      if (/Cape|Hat|Hood/.test(o.name) && o.material) { o.material = o.material.clone(); o.material.color = tc.clone().lerp(new THREE.Color(1, 1, 1), 0.2); }
    });
    const root = new THREE.Group();
    root.add(model);
    const mixer = new THREE.AnimationMixer(model);
    const actions = {};
    for (const clip of g.animations) actions[clip.name] = mixer.clipAction(clip);
    const carry = new THREE.Mesh(this.carryGeo, this.carryMats[0]);
    carry.position.y = 1.6; carry.visible = false; carry.castShadow = true;
    root.add(carry);
    root.position.set(pp.x, this.sim.heightAt(pp.x, pp.z), pp.z);
    root.rotation.y = -pp.hd + Math.PI / 2;
    this.scene.add(root);
    const n = { root, model, mixer, actions, current: null, axe, carry };
    this.nodes.set(pp.id, n);
    return n;
  }

  _play(n, name) {
    if (n.current === name) return;
    const next = n.actions[name] || n.actions.Idle;
    if (!next) return;
    next.reset().fadeIn(0.25).play();
    if (n.current && n.actions[n.current]) n.actions[n.current].fadeOut(0.25);
    n.current = name;
  }

  update(dt, speed, now) {
    const sim = this.sim, seen = new Set();
    for (const pp of sim.people) {
      if (!pp.alive) continue;
      seen.add(pp.id);
      const n = this.nodes.get(pp.id) || this._make(pp);
      const goal = new THREE.Vector3(pp.x, sim.heightAt(pp.x, pp.z), pp.z);
      const moved = n.root.position.distanceTo(goal) > 0.004 && speed > 0;
      n.root.position.lerp(goal, Math.min(1, dt * 10));
      let dr = (-pp.hd + Math.PI / 2) - n.root.rotation.y;
      dr = Math.atan2(Math.sin(dr), Math.cos(dr));
      n.root.rotation.y += dr * Math.min(1, dt * 8);
      n.root.scale.setScalar(STAGE_SCALE[sim.stage(pp)]);
      let want = 'Idle';
      if ((this.cheer.get(pp.id) || 0) > now) want = 'Cheer';
      else if (moved) want = pp.fear > 0.4 ? 'Running_A' : 'Walking_A';
      else if (pp.working) {
        if (pp.intent === 1 || pp.intent === 2) want = '1H_Melee_Attack_Chop';
        else if (pp.target >= 0 && sim.nodes[pp.target] && sim.nodes[pp.target].t === FISH) want = 'Interact';
        else want = 'PickUp';
      } else if (pp.intent === 4) want = 'Use_Item';
      else if (pp.intent === 5) want = sim.night() > 0.5 ? 'Lie_Idle' : 'Sit_Floor_Idle';
      this._play(n, want);
      n.mixer.timeScale = Math.min(speed, 2.5);
      n.mixer.update(dt);
      if (n.axe) n.axe.visible = pp.intent === 1 && pp.working;
      n.carry.visible = pp.carryA > 0.05;
      if (n.carry.visible) n.carry.material = this.carryMats[Math.max(0, pp.carryT)];
    }
    for (const [id, n] of this.nodes) {
      if (!seen.has(id)) { this.scene.remove(n.root); n.mixer.stopAllAction(); this.nodes.delete(id); }
    }
  }

  cheerNear(x, z, secs, now) {
    for (const pp of this.sim.people) if (pp.alive && Math.abs(pp.x - x) < 12 && Math.abs(pp.z - z) < 12) this.cheer.set(pp.id, now + secs);
  }
}

export { INTENTS };
