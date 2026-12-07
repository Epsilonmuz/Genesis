// KayKit models on the island: resources as instanced meshes, camps and buildings, and animated people.
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import * as SkeletonUtils from 'three/addons/utils/SkeletonUtils.js';
import { FOOD, WOOD, STONE, ORE, FISH, TECHS, INTENTS } from './sim.js';

const ENV = 'assets/kaykit/env/';
const CHARS = 'assets/kaykit/characters/';
const ENV_MODELS = ['tree_single_A', 'tree_single_B', 'tree_single_A_cut', 'rock_single_A', 'rock_single_C', 'rock_single_E',
  'cloud_big', 'cloud_small', 'tent', 'flag_blue', 'flag_green', 'flag_red', 'resource_lumber', 'resource_stone', 'sack', 'barrel',
  'crate_A_big', 'weaponrack', 'bucket_arrows', 'building_grain'];
for (const c of ['blue', 'green', 'red']) for (const b of ['home_A', 'home_B', 'lumbermill', 'market', 'windmill', 'blacksmith', 'well']) ENV_MODELS.push(`building_${b}_${c}`);
const CHAR_MODELS = ['Rogue_Hooded', 'Barbarian', 'Knight', 'Mage'];
const KIT = ['blue', 'green', 'red'];
const HIDE = ['Shield', 'Sword', 'Crossbow', 'Knife', 'Throwable', 'Mug', 'Axe', 'Spellbook', 'Wand', 'Staff'];
const STAGE_SCALE = [0.42, 0.62, 0.84, 1.0, 0.96];

export class Assets {
  constructor() { this.env = {}; this.chars = {}; this.loader = new GLTFLoader(); }
  async load(onProgress) {
    const total = ENV_MODELS.length + CHAR_MODELS.length;
    let done = 0;
    const tick = () => onProgress && onProgress(++done / total);
    await Promise.all([
      ...ENV_MODELS.map((n) => this.loader.loadAsync(ENV + n + '.gltf').then((g) => { this.env[n] = g.scene; tick(); })),
      ...CHAR_MODELS.map((n) => this.loader.loadAsync(CHARS + n + '.glb').then((g) => { this.chars[n] = g; tick(); })),
    ]);
    for (const g of Object.values(this.chars)) for (const clip of g.animations) clip.name = clip.name.replace(/^.*\|/, '');
  }
  // a copy of a whole model, scaled for the island, casting and receiving shadows
  model(name, scale) {
    const m = this.env[name].clone(true);
    m.scale.setScalar(scale);
    m.traverse((o) => { if (o.isMesh) { o.castShadow = true; o.receiveShadow = true; } });
    return m;
  }
  // the first mesh of a model (geometry with its node transform baked in, and material), for instancing
  mesh(name) {
    let found = null;
    this.env[name].updateMatrixWorld(true);
    this.env[name].traverse((o) => { if (o.isMesh && !found) found = o; });
    const geo = found.geometry.clone();
    geo.applyMatrix4(found.matrixWorld);
    return { geo, mat: found.material };
  }
}

// trees bend in the wind: a few lines added to the standard material's vertex shader
function windMaterial(base, amount, windRef) {
  const m = base.clone();
  m.onBeforeCompile = (sh) => {
    sh.uniforms.uTime = windRef.time; sh.uniforms.uWind = windRef.wind;
    sh.vertexShader = 'uniform float uTime; uniform float uWind;\n' + sh.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>
      #ifdef USE_INSTANCING
        vec3 ip = vec3(instanceMatrix[3][0], instanceMatrix[3][1], instanceMatrix[3][2]);
      #else
        vec3 ip = vec3(0.0);
      #endif
      float hgt = max(position.y, 0.0);
      float sw = sin(uTime * 1.3 * uWind + ip.x * 0.35 + ip.z * 0.27) + 0.35 * sin(uTime * 3.1 + ip.z);
      transformed.x += sw * ${amount.toFixed(3)} * hgt * hgt * uWind;
      transformed.z += sw * ${(amount * 0.6).toFixed(3)} * hgt * hgt * uWind;`);
  };
  return m;
}

export class IslandView {
  constructor(scene, sim, assets) {
    this.scene = scene; this.sim = sim; this.a = assets;
    this.wind = { time: { value: 0 }, wind: { value: 1 } };
    this.groups = {};
    this.camps = [];
    this.built = new Set();
    this.hutStyle = [];
    this.fans = [];
    this.clouds = [];
    const max = 3000;
    const inst = (name, geo, mat, cast = true) => {
      const im = new THREE.InstancedMesh(geo, mat, max);
      im.count = 0; im.castShadow = cast; im.receiveShadow = true;
      im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      im.frustumCulled = false;
      this.groups[name] = im; scene.add(im);
      return im;
    };
    for (const [g, n, sway] of [['treeA', 'tree_single_A', 0.05], ['treeB', 'tree_single_B', 0.05], ['stump', 'tree_single_A_cut', 0],
      ['rockA', 'rock_single_A', 0], ['rockC', 'rock_single_C', 0], ['rockE', 'rock_single_E', 0]]) {
      const { geo, mat } = assets.mesh(n);
      inst(g, geo, sway ? windMaterial(mat, sway, this.wind) : mat);
    }
    // berry bushes: a leafy ball with red berries
    const bush = new THREE.IcosahedronGeometry(0.42, 1);
    bush.scale(1, 0.75, 1);
    inst('bush', bush, windMaterial(new THREE.MeshStandardMaterial({ color: 0x3f7f35, roughness: 0.85, flatShading: true }), 0.12, this.wind));
    inst('berry', new THREE.IcosahedronGeometry(0.09, 0), new THREE.MeshStandardMaterial({ color: 0xd8204a, roughness: 0.35, emissive: 0x400010 }));
    inst('ore', new THREE.OctahedronGeometry(0.28, 0), new THREE.MeshStandardMaterial({ color: 0x8a5cff, roughness: 0.25, metalness: 0.3, emissive: 0x2a1060, flatShading: true }));
    inst('fish', new THREE.CircleGeometry(0.45, 20).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0x9fe8ff, transparent: true, opacity: 0.22, depthWrite: false }), false);
    this._buildClouds();
    this._buildCamps();
    this.syncResources();
  }

  _buildClouds() {
    const mat = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 1, transparent: true, opacity: 0.92 });
    let s = 5;
    const rnd = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    for (let i = 0; i < 12; i++) {
      const { geo } = this.a.mesh(i % 2 ? 'cloud_small' : 'cloud_big');
      const c = new THREE.Mesh(geo, mat);
      c.position.set(-40 + rnd() * 176, 30 + rnd() * 10, -20 + rnd() * 136);
      c.scale.setScalar(4 + rnd() * 3);
      c.rotation.y = rnd() * 6.28;
      c.castShadow = true;
      this.scene.add(c);
      this.clouds.push(c);
    }
    this.cloudMat = mat;
  }

  _buildCamps() {
    const sim = this.sim;
    for (const t of sim.tribes) {
      const root = new THREE.Group();
      root.position.set(t.cx, sim.heightAt(t.cx, t.cz), t.cz);
      this.scene.add(root);
      const flag = this.a.model('flag_' + KIT[t.id], 3.2);
      flag.position.set(1.4, 0, 0.4);
      root.add(flag);
      const pile = (name, x, z, sc) => { const m = this.a.model(name, sc); m.position.set(x, 0, z); root.add(m); return m; };
      const camp = { root, flag, wood: pile('resource_lumber', -1.6, 1.2, 2.2), stone: pile('resource_stone', -1.8, -1.0, 2.2), food: pile('sack', 0.9, -1.5, 2.4), huts: [] };
      // a ring of stones for the fire pit
      const ring = new THREE.Group();
      const sm = new THREE.MeshStandardMaterial({ color: 0x77736d, roughness: 0.9, flatShading: true });
      for (let i = 0; i < 8; i++) {
        const st = new THREE.Mesh(new THREE.DodecahedronGeometry(0.16, 0), sm);
        st.position.set(Math.cos(i * 0.785) * 0.45, 0.06, Math.sin(i * 0.785) * 0.45);
        st.castShadow = true; ring.add(st);
      }
      root.add(ring);
      camp.light = new THREE.PointLight(0xff9a40, 0, 14, 1.6);
      camp.light.position.set(0, 1.0, 0);
      root.add(camp.light);
      // a column of golden light while the tribe is praying
      const beam = new THREE.Mesh(new THREE.CylinderGeometry(0.9, 0.4, 40, 20, 1, true),
        new THREE.MeshBasicMaterial({ color: 0xffd47a, transparent: true, opacity: 0.25, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide, fog: false }));
      beam.position.y = 20; beam.visible = false;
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
      q.setFromAxisAngle(up, rot); p.set(x, y, z); sc.set(sx, sy, sz);
      m.compose(p, q, sc); this.groups[g].setMatrixAt(n[g]++, m);
    };
    sim.nodes.forEach((nd, i) => {
      const full = Math.min(1, Math.max(0, nd.amt / nd.max)), h = sim.heightAt(nd.x, nd.z), rot = (i % 17) * 0.37;
      if (nd.t === WOOD) {
        if (full > 0.1) { const s = 2.1 * (0.6 + 0.4 * full) * (0.9 + 0.05 * (i % 5)); put(i % 2 ? 'treeB' : 'treeA', nd.x, h - 0.05, nd.z, rot, s); }
        else put('stump', nd.x, h - 0.05, nd.z, rot, 2.1);
      } else if (nd.t === STONE) {
        const s = 2.6 * (0.45 + 0.55 * full);
        put(['rockA', 'rockC', 'rockE'][i % 3], nd.x, h - 0.02, nd.z, rot, s, s * 1.4, s);
      } else if (nd.t === FOOD) {
        const s = 0.45 + 0.55 * full;
        put('bush', nd.x, h + 0.22 * s, nd.z, rot, s);
        const berries = Math.round(6 * full);
        for (let b = 0; b < berries; b++) {
          const a = b * 2.4 + i;
          put('berry', nd.x + Math.cos(a) * 0.3 * s, h + (0.22 + 0.12 * Math.sin(a * 1.7)) * s + 0.05, nd.z + Math.sin(a) * 0.3 * s, 0, 1);
        }
      } else if (nd.t === ORE) {
        const s = 0.5 + 0.7 * full;
        put('ore', nd.x, h + 0.25 * s, nd.z, rot, s, s * 1.6, s);
      } else {
        const s = 0.5 + 0.7 * full;
        put('fish', nd.x, 0.06, nd.z, 0, s, 1, s);
      }
    });
    for (const k in this.groups) { this.groups[k].count = n[k]; this.groups[k].instanceMatrix.needsUpdate = true; }
    sim.nodesDirty = false;
  }

  syncHuts() {
    const sim = this.sim;
    sim.tribes.forEach((t, k) => {
      const camp = this.camps[k], style = t.tech.has('tools') ? 'home' : 'tent';
      if (this.hutStyle[k] !== style) { for (const h of camp.huts) camp.root.remove(h); camp.huts = []; this.hutStyle[k] = style; }
      for (let n = camp.huts.length; n < t.huts; n++) {
        const a = n * 2.4 + 0.6, r = 3.8 + 0.7 * (n % 3), hx = t.cx + Math.cos(a) * r, hz = t.cz + Math.sin(a) * r;
        const hut = style === 'tent' ? this.a.model('tent', 3.4) : this.a.model(`building_home_${n % 2 ? 'B' : 'A'}_${KIT[k]}`, 2.5);
        hut.position.set(Math.cos(a) * r, sim.heightAt(hx, hz) - camp.root.position.y - 0.05, Math.sin(a) * r);
        hut.rotation.y = -a + Math.PI / 2;
        camp.root.add(hut); camp.huts.push(hut);
      }
      this._techBuildings(k);
    });
    sim.hutsDirty = false;
  }

  _techBuildings(k) {
    const sim = this.sim, t = sim.tribes[k], camp = this.camps[k], c = KIT[k];
    for (const id of t.tech.keys()) {
      const key = k + ':' + id;
      if (this.built.has(key) || id === 'fire') continue;
      this.built.add(key);
      const a = 4 + TECHS.findIndex((e) => e.id === id) * 1.05;
      let r = 8, wx = t.cx + Math.cos(a) * r, wz = t.cz + Math.sin(a) * r;
      if (!sim.land(wx, wz)) { r = 6; wx = t.cx + Math.cos(a) * r; wz = t.cz + Math.sin(a) * r; }
      const node = new THREE.Group();
      node.position.set(Math.cos(a) * r, sim.heightAt(wx, wz) - camp.root.position.y - 0.05, Math.sin(a) * r);
      node.rotation.y = -a - Math.PI / 2;
      camp.root.add(node);
      const add = (name, sc, x = 0, z = 0) => { const m = this.a.model(name, sc); m.position.set(x, 0, z); node.add(m); return m; };
      if (id === 'farming') {
        add('building_grain', 2.4);
        const mill = add('building_windmill_' + c, 2.4, 2.6, 0);
        mill.traverse((o) => { if (/fan/i.test(o.name)) this.fans.push(o); });
      } else if (id === 'granary') add('building_market_' + c, 2.4);
      else if (id === 'metal') { add('building_blacksmith_' + c, 2.4); camp.forge = node; }
      else if (id === 'tools') add('building_lumbermill_' + c, 2.4);
      else if (id === 'baskets') { add('barrel', 2.4, -0.6); add('crate_A_big', 2.4, 0.6, 0.2); add('sack', 2.4); }
      else if (id === 'spears') { add('weaponrack', 2.6); add('bucket_arrows', 2.6, 1, 0.3); }
    }
    if (t.tech.size >= 4 && !this.built.has(k + ':well')) {
      this.built.add(k + ':well');
      const well = this.a.model('building_well_' + c, 2.2);
      well.position.set(-3.2, sim.heightAt(t.cx - 3.2, t.cz + 2.2) - camp.root.position.y - 0.05, 2.2);
      camp.root.add(well);
    }
  }

  update(dt, speed, dayk, raining, time) {
    const sim = this.sim;
    this.wind.time.value = time;
    this.wind.wind.value = raining ? 2.2 : 1;
    for (const c of this.clouds) { c.position.x += dt * 1.2 * Math.max(speed, 0.3); if (c.position.x > 150) c.position.x = -55; }
    const grey = raining ? 0.5 : 1;
    this.cloudMat.color.setRGB(0.25 + (grey - 0.25) * dayk, 0.27 + (grey - 0.27) * dayk, 0.38 + (grey - 0.38) * dayk);
    for (const f of this.fans) f.rotateZ(dt * 1.5 * Math.max(speed, 0.2));
    sim.tribes.forEach((t, k) => {
      const camp = this.camps[k], lit = t.tech.has('fire');
      camp.light.intensity = lit ? (1.5 + 0.4 * Math.sin(time * 9 + k) + 0.3 * Math.sin(time * 23)) * (0.4 + 2.6 * (1 - dayk)) : 0;
      const praying = sim.prayers.find((p) => p.tribe === k);
      camp.beam.visible = !!praying;
      if (praying) camp.beam.material.opacity = 0.18 + 0.12 * Math.sin(time * 3);
      const st = t.stock;
      camp.wood.scale.setScalar(2.2 * (0.3 + Math.min(1, st[1] / 30)));
      camp.stone.scale.setScalar(2.2 * (0.3 + Math.min(1, st[2] / 30)));
      camp.food.scale.setScalar(2.4 * (0.4 + Math.min(1, st[0] / 25)));
    });
  }
}

// ---------------------------------------------------------------- people
export class PeopleView {
  constructor(scene, sim, assets) {
    this.scene = scene; this.sim = sim; this.a = assets; this.nodes = new Map(); this.cheer = new Map();
    this.carryMats = [0xd8204a, 0x8a5a2b, 0x8a8378, 0x8a5cff, 0xbfe9ff].map((c) => new THREE.MeshStandardMaterial({ color: c, roughness: 0.7 }));
    this.carryGeo = new THREE.BoxGeometry(0.34, 0.26, 0.26);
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
      if (/Cape|Hat|Hood/.test(o.name) && o.material) { o.material = o.material.clone(); o.material.color = tc.clone().lerp(new THREE.Color(1, 1, 1), 0.25); }
    });
    const root = new THREE.Group();
    root.add(model);
    const mixer = new THREE.AnimationMixer(model);
    const actions = {};
    for (const clip of g.animations) actions[clip.name] = mixer.clipAction(clip);
    const carry = new THREE.Mesh(this.carryGeo, this.carryMats[0]);
    carry.position.y = 1.62; carry.visible = false; carry.castShadow = true;
    root.add(carry);
    root.position.set(pp.x, this.sim.heightAt(pp.x, pp.z), pp.z);
    root.rotation.y = -pp.hd + Math.PI / 2;
    this.scene.add(root);
    const n = { root, model, mixer, actions, current: null, axe, carry, phase: Math.random() * 10 };
    this.nodes.set(pp.id, n);
    return n;
  }

  _play(n, name) {
    if (n.current === name) return;
    const next = n.actions[name] || n.actions.Idle;
    if (!next) return;
    if (/Death/.test(name)) { next.setLoop(THREE.LoopOnce, 1); next.clampWhenFinished = true; }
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
