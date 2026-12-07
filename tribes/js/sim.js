// Genesis Tribes simulation: the island, its resources, three tribes, and every person's life and brain.
// Pure and deterministic (no graphics), so it runs the same in the browser and in the Node tests.
import { RNG, clamp, lerp } from './rng.js';
import { Noise } from './noise.js';
import { Brain } from './brain.js';

export const W = 96;            // island grid (cells, 1 unit each)
export const HS = 14;           // height scale
export const DAY = 60;          // seconds per day
export const FOOD = 0, WOOD = 1, STONE = 2, ORE = 3, FISH = 4;
export const RES_NAMES = ['Berries', 'Wood', 'Stone', 'Ore', 'Fish'];
export const B_WATER = 0, B_BEACH = 1, B_GRASS = 2, B_FOREST = 3, B_HILLS = 4, B_MOUNTAIN = 5, B_SNOW = 6;
export const BIOME_NAMES = ['Sea', 'Beach', 'Grassland', 'Forest', 'Hills', 'Mountains', 'Snow'];
export const INTENTS = ['Forage', 'Chop wood', 'Mine', 'Go home', 'Eat', 'Rest', 'Explore'];
export const TECHS = [
  { id: 'fire', name: 'Fire', desc: 'Cooked food feeds more and nights are warmer.' },
  { id: 'tools', name: 'Stone tools', desc: 'Chopping and mining are 50% faster.' },
  { id: 'baskets', name: 'Baskets', desc: 'Each person carries twice as much.' },
  { id: 'spears', name: 'Fishing spears', desc: 'Fishing is twice as productive.' },
  { id: 'granary', name: 'Granary', desc: 'Stored food no longer spoils.' },
  { id: 'farming', name: 'Farming', desc: 'Berries near home regrow three times faster.' },
  { id: 'metal', name: 'Metalwork', desc: 'Ore tools make every gathering 40% faster.' },
  { id: 'boats', name: 'Boats', desc: 'Fishers paddle out to richer water: fishing 50% better.' },
  { id: 'medicine', name: 'Medicine', desc: 'Herbs cure fevers, the starving hold on longer and children live longer.' },
  { id: 'writing', name: 'Writing', desc: 'Stories outlive their tellers: children learn twice as fast by the fire and ideas come quicker.' },
];
// sparks: small inventions a mind makes from its own practice, one ladder per skill (forage, wood, stone, fishing)
export const SPARKS = [
  ['Picking with both hands', 'Shaking the branches', 'Knowing which berries ripen first', 'Carrying fruit in leaves', 'Drying berries in the sun'],
  ['Cutting with the grain', 'A two-handed swing', 'Splitting logs with wedges', 'Felling trees downhill', 'Stacking wood to dry'],
  ['Striking along the cracks', 'Levering rocks loose', 'Hammering with a heavier stone', 'Reading the rock face', 'Rolling stones on logs'],
  ['Fishing at dawn', 'Following the birds to the fish', 'Fish traps of stones', 'Wading in silently', 'Reading the tide'],
];
const SPARK_KIND = [0, 1, 2, 4];
// a tribe's age follows how many ideas it knows
export const AGES = [[0, 'Age of Wanderers'], [1, 'Age of Fire'], [3, 'Age of Tools'], [5, 'Age of Harvest'], [7, 'Age of Metal'], [8, 'Age of Legends']];
const REQ = { fire: 'gather 15 wood', tools: 'gather 12 stone and 12 wood', baskets: 'gather 30 wood', spears: 'catch 12 fish',
  granary: 'know Stone tools and gather 25 stone', farming: 'gather 40 food and grow skilled foragers', metal: 'know Stone tools and store 6 ore',
  boats: 'know Fishing spears, catch 25 fish and gather 40 wood', medicine: 'know Fire, gather 60 food and have an elder', writing: 'know five ideas' };
// a human life, in days: baby, child, teenager, adult, elder
export const STAGES = ['baby', 'child', 'teenager', 'adult', 'elder'];
export const STAGE_AGE = [0, 1, 3.5, 5.5, 15];
const PLASTICITY = [1.8, 1.6, 1.3, 1.0, 0.45];   // how strongly each stage of life learns
const IMITATE = [0, 0.55, 0.2, 0.05, 0.05];       // how often each stage copies a role model instead of choosing
const FIRST_GATHER = ['Picked their first berries', 'Cut their first tree', 'Broke their first stone', 'Found their first ore', 'Caught their first fish'];
export const SKILL_NAMES = ['foraging', 'woodcutting', 'stoneworking', 'fishing'];
const TASK_T = [14, 14, 14, 14, 10, 12, 4];
export const COST = { food: 8, forest: 10, stone: 10, rain: 15, lightning: 12, bless: 5, whisper: 2, inspire: 12, feast: 15, praise: 0, scold: 0 };
const FAITH_MAX = 120;
export const GOALS = [
  { id: 'look', text: 'Tap a person to see their mind' },
  { id: 'praise', text: 'Praise someone while they work' },
  { id: 'pray', text: "Answer a tribe's prayer" },
  { id: 'whisper', text: 'Whisper an idea to someone' },
  { id: 'follow', text: 'Follow a life: tap someone, then Follow life' },
  { id: 'fire', text: 'A tribe has its first breakthrough: fire' },
  { id: 'love', text: 'Two people fall in love' },
  { id: 'inspire', text: 'Inspire someone with a new idea' },
  { id: 'born', text: 'A child is born' },
  { id: 'hut', text: 'A tribe builds a new hut' },
  { id: 'pray5', text: 'Answer five prayers' },
  { id: 'age', text: 'A tribe reaches the Age of Tools' },
  { id: 'feast', text: 'Hold a feast at a camp' },
  { id: 'skill', text: 'Someone masters a skill (60%)' },
  { id: 'story', text: 'A life story reaches 15 milestones' },
  { id: 'pop30', text: 'The island reaches 30 people' },
  { id: 'gen3', text: 'A child of the third generation' },
  { id: 'ideas3', text: 'Every tribe knows three ideas' },
  { id: 'all', text: 'One tribe knows every idea' },
];
const SYL = [['ka', 'lo', 'mi', 'ra', 'nu', 'te', 'sa', 'vo'], ['bri', 'ol', 'an', 'fe', 'dur', 'wyn', 'ev', 'ty'], ['zo', 'ark', 'ul', 'ix', 'ma', 'gor', 'eth', 'pa']];
const cap1 = (s) => s.charAt(0).toUpperCase() + s.slice(1);
const dist = (ax, az, bx, bz) => Math.hypot(ax - bx, az - bz);

export class Person {
  constructor() {
    Object.assign(this, {
      id: 0, name: '', tribe: 0, x: 0, z: 0, hd: 0, age: 0, life: 16, hunger: 0.2, energy: 1, starving: 0,
      carryT: -1, carryA: 0, brain: null, skills: [0.05, 0.05, 0.05, 0.05], intent: 6, target: -1, thinkT: 0,
      reward: 0, lastReward: 0, fear: 0, alive: true, mom: -1, dad: -1, gen: 0, kids: 0, gathered: 0,
      discoveries: [], insight: 0, sparked: new Set(), working: false, whispered: 0, praised: 0, scolded: 0,
      bold: 0.5, social: 0.5, patient: 0.5, lonely: 0, mood: 0, grief: 0, partner: -1, friends: new Map(),
      story: [], firsts: new Set(), stageSeen: -1, role: -1, copied: 0, told: new Set(), grandkids: 0,
      coolUntil: 0, epitaph: '', socialT: 0, why: '', sick: 0, sickFatal: false, inspired: 0,
    });
  }
}

export class Sim {
  constructor() {
    this.rng = new RNG(1);
    this.reset();
  }

  reset() {
    Object.assign(this, {
      heights: new Float32Array(W * W), moist: new Float32Array(W * W), biomes: new Uint8Array(W * W),
      nodes: [], buckets: new Map(), tribes: [], people: [], byId: new Map(), events: [], eventTotal: 0,
      time: 0, nextId: 1, births: 0, deaths: 0, rainUntil: 0, watchId: -1, watchX: [], watchH: [],
      _birthT: 0, _techT: 0, nodesDirty: true, faith: 30, prayers: [], answered: 0, goals: new Map(), sfx: [],
      lessons: 0, _prayerT: 0, _goalT: 0, hutsDirty: true, followed: -1, lifeFeed: [], loves: 0, seedValue: 0,
      chosen: -1, winner: -1, ended: false, sparksTotal: 0, sparks: [],
      breakthroughs: [], omen: null, stormUntil: 0, _strikeT: 0, _omenT: 0, _nextOmen: DAY * 1.5, _meetT: 0, _met: new Map(),
    });
  }

  // ------------------------------------------------------------ the island
  generate(sd) {
    this.reset();
    this.seedValue = sd;
    this.rng.seed(sd);
    const n = new Noise(sd), m = new Noise(sd + 7);
    for (let zz = 0; zz < W; zz++) for (let xx = 0; xx < W; xx++) {
      const dx = (xx - W / 2) / (W / 2), dz = (zz - W / 2) / (W / 2);
      const d = Math.sqrt(dx * dx + dz * dz);
      const hh = n.fbm(xx, zz, 0.035, 4) * 0.55 + 0.42 - d * d * 1.05;
      const i = zz * W + xx;
      this.heights[i] = hh;
      this.moist[i] = m.fbm(xx, zz, 0.05, 3) * 0.5 + 0.5;
      this.biomes[i] = this._biome(hh, this.moist[i]);
    }
    const r = this.rng;
    for (let zz = 0; zz < W; zz++) for (let xx = 0; xx < W; xx++) {
      const b = this.biomes[zz * W + xx];
      const px = xx + r.range(0.15, 0.85), pz = zz + r.range(0.15, 0.85);
      if (b === B_FOREST && r.next() < 0.32) this.addNode(WOOD, px, pz, 6, 0.01);
      else if (b === B_GRASS && r.next() < 0.05) this.addNode(FOOD, px, pz, 4, 0.03);
      else if (b === B_FOREST && r.next() < 0.05) this.addNode(FOOD, px, pz, 4, 0.03);
      else if (b === B_HILLS && r.next() < 0.12) this.addNode(STONE, px, pz, 8, 0);
      else if (b === B_MOUNTAIN && r.next() < 0.09) this.addNode(r.next() < 0.6 ? STONE : ORE, px, pz, 8, 0);
      else if (b === B_BEACH && this._nearWater(xx, zz) && r.next() < 0.22) this.addNode(FISH, px, pz, 5, 0.05);
    }
    this._makeTribes();
  }

  _biome(hh, mo) {
    if (hh < 0) return B_WATER;
    if (hh < 0.05) return B_BEACH;
    if (hh > 0.62) return B_SNOW;
    if (hh > 0.46) return B_MOUNTAIN;
    if (hh > 0.3) return B_HILLS;
    return mo > 0.52 ? B_FOREST : B_GRASS;
  }

  _nearWater(xx, zz) {
    for (let oz = -1; oz <= 1; oz++) for (let ox = -1; ox <= 1; ox++) {
      const x2 = xx + ox, z2 = zz + oz;
      if (x2 >= 0 && z2 >= 0 && x2 < W && z2 < W && this.biomes[z2 * W + x2] === B_WATER) return true;
    }
    return false;
  }

  cell(x, z) { return clamp(Math.floor(z), 0, W - 1) * W + clamp(Math.floor(x), 0, W - 1); }

  heightAt(x, z) {
    const fx = clamp(x - 0.5, 0, W - 1.001), fz = clamp(z - 0.5, 0, W - 1.001);
    const x0 = Math.floor(fx), z0 = Math.floor(fz), tx = fx - x0, tz = fz - z0, h = this.heights;
    const a = h[z0 * W + x0], b = h[z0 * W + x0 + 1], c = h[(z0 + 1) * W + x0], d = h[(z0 + 1) * W + x0 + 1];
    return lerp(lerp(a, b, tx), lerp(c, d, tx), tz) * HS;
  }

  biomeAt(x, z) { return this.biomes[this.cell(x, z)]; }
  land(x, z) { return x > 0.5 && z > 0.5 && x < W - 0.5 && z < W - 0.5 && this.heightAt(x, z) > 0.15; }

  addNode(t, x, z, amt, rg) {
    const idx = this.nodes.length;
    this.nodes.push({ t, x, z, amt, max: amt, rg });
    const key = t + ':' + Math.floor(x / 8) + ':' + Math.floor(z / 8);
    if (!this.buckets.has(key)) this.buckets.set(key, []);
    this.buckets.get(key).push(idx);
    this.nodesDirty = true;
  }

  nearest(types, x, z, maxr) {
    let best = -1, bd = maxr * maxr;
    const cx = Math.floor(x / 8), cz = Math.floor(z / 8), rings = Math.ceil(maxr / 8) + 1;
    for (let r = 0; r < rings; r++) {
      for (let oz = -r; oz <= r; oz++) for (let ox = -r; ox <= r; ox++) {
        if (Math.max(Math.abs(ox), Math.abs(oz)) !== r) continue;
        for (const t of types) {
          const list = this.buckets.get(t + ':' + (cx + ox) + ':' + (cz + oz));
          if (!list) continue;
          for (const idx of list) {
            const nd = this.nodes[idx];
            if (nd.amt < 0.5) continue;
            const dd = (nd.x - x) ** 2 + (nd.z - z) ** 2;
            if (dd < bd) { bd = dd; best = idx; }
          }
        }
      }
      if (best >= 0 && r * 8 > Math.sqrt(bd) + 8) break;
    }
    return best;
  }

  // ------------------------------------------------------------ tribes and people
  _makeTribes() {
    const wants = [B_BEACH, B_FOREST, B_HILLS];
    const names = ['People of the Shore', 'People of the Woods', 'People of the Stone'];
    const cols = ['#40bfff', '#73f266', '#ff994d'];
    const homes = [];
    const r = this.rng;
    for (let k = 0; k < 3; k++) {
      let best = [W / 2, W / 2], bs = -1e9;
      for (let tries = 0; tries < 600; tries++) {
        const xx = r.int(6, W - 7), zz = r.int(6, W - 7), b = this.biomes[zz * W + xx];
        if (b === B_WATER || b === B_SNOW) continue;
        let sc = 0;
        if (b === wants[k]) sc += 10; else if (k === 0 && this._nearWater(xx, zz)) sc += 8;
        for (const hm of homes) if (dist(xx, zz, hm[0], hm[1]) < 28) sc -= 40;
        sc += r.next();
        if (sc > bs) { bs = sc; best = [xx + 0.5, zz + 0.5]; }
      }
      homes.push(best);
      this.tribes.push({ id: k, name: names[k], color: cols[k], cx: best[0], cz: best[1], stock: [[9, 3, 1, 0], [5, 9, 0, 0], [5, 3, 6, 0]][k], tech: new Map(), insp: 0, droughtUntil: 0, tb: [0, 0, 0, 0], warned: '',
        huts: 1, born: 0, died: 0, gathered: [0, 0, 0, 0, 0], biome: BIOME_NAMES[this.biomes[this.cell(best[0], best[1])]] });
      for (let i = 0; i < 6; i++) {
        const pp = this._newPerson(k, null, null);
        pp.age = r.range(5.5, 7.5);
        pp.stageSeen = this.stage(pp);
        this.mile(pp, 'born', 'Woke on the island with the ' + this.shortName(k));
        this._add(pp);
      }
    }
    this.logEvent('Three tribes wake on the island: the Shore, the Woods and the Stone.', -1);
  }

  _add(pp) { this.people.push(pp); this.byId.set(pp.id, pp); }

  _newPerson(tk, a, b) {
    const r = this.rng, pp = new Person(), t = this.tribes[tk];
    pp.id = this.nextId++;
    pp.tribe = tk;
    pp.x = t.cx + r.range(-1.5, 1.5); pp.z = t.cz + r.range(-1.5, 1.5); pp.hd = r.next() * Math.PI * 2;
    pp.life = r.range(17, 23);
    if (t.tech.has('medicine')) pp.life += 2.5;
    pp.brain = new Brain();
    const syl = SYL[tk];
    pp.name = cap1(syl[r.randi() % syl.length] + syl[r.randi() % syl.length]);
    if (!a) {
      pp.brain.setupRandom(r);
      pp.bold = r.next(); pp.social = r.next(); pp.patient = r.next();
    } else {
      pp.brain.inherit(a.brain, b.brain, r, 0.08);
      pp.mom = a.id; pp.dad = b.id; pp.gen = Math.max(a.gen, b.gen) + 1;
      for (let s = 0; s < 4; s++) pp.skills[s] = (a.skills[s] + b.skills[s]) * 0.15;
      pp.hunger = 0.1;
      pp.bold = clamp((a.bold + b.bold) * 0.5 + r.normal(0, 0.15), 0, 1);
      pp.social = clamp((a.social + b.social) * 0.5 + r.normal(0, 0.15), 0, 1);
      pp.patient = clamp((a.patient + b.patient) * 0.5 + r.normal(0, 0.15), 0, 1);
      this.mile(pp, 'born', `Born to ${a.name} and ${b.name}`);
      pp.stageSeen = 0;
    }
    return pp;
  }

  person(id) { return this.byId.get(id) || null; }
  population() { let c = 0; for (const q of this.people) if (q.alive) c++; return c; }
  aliveIn(tk) { return this.people.filter((q) => q.alive && q.tribe === tk); }
  shortName(tk) { return ['Shore', 'Woods', 'Stone'][tk]; }
  day() { return Math.floor(this.time / DAY) + 1; }
  phase() { return (this.time / DAY) % 1; }
  night() { const ph = this.phase(); return ph > 0.78 || ph < 0.06 ? 1 : 0; }

  logEvent(text, tk) {
    this.events.push({ time: this.time, text, tribe: tk });
    this.eventTotal++;
    if (this.events.length > 60) this.events.shift();
  }
  cue(k, x = -1, z = -1) { this.sfx.push({ k, x, z }); if (this.sfx.length > 40) this.sfx.shift(); }

  // ------------------------------------------------------------ a human life
  stage(pp) { for (let s = 4; s >= 0; s--) if (pp.age >= STAGE_AGE[s]) return s; return 0; }
  stageName(pp) { return STAGES[this.stage(pp)]; }
  traitsText(pp) {
    return [pp.brain.cur > 0.6 ? 'curious' : pp.brain.cur < 0.35 ? 'steady' : 'open',
      pp.bold > 0.6 ? 'brave' : pp.bold < 0.35 ? 'cautious' : 'calm',
      pp.social > 0.6 ? 'warm' : pp.social < 0.35 ? 'solitary' : 'friendly',
      pp.patient > 0.6 ? 'patient' : pp.patient < 0.35 ? 'restless' : 'even'].join(', ');
  }

  mile(pp, key, text) {
    // a moment in a life, kept in their story; the followed life's moments are announced
    if (key && pp.firsts.has(key)) return;
    if (key) pp.firsts.add(key);
    pp.story.push({ age: pp.age, text });
    if (pp.story.length > 40) pp.story.splice(1, 1);
    if (pp.id === this.followed) { this.lifeFeed.push({ who: pp.id, text: `${pp.name}: ${text}` }); this.cue('milestone', pp.x, pp.z); }
    if (pp.story.length >= 15) this.completeGoal('story');
  }

  follow(pp) {
    this.followed = pp ? pp.id : -1;
    if (!pp) return 'You stop following.';
    this.completeGoal('follow');
    return `You follow ${pp.name}'s life. Their milestones will be announced.`;
  }

  _roleModel(pp) {
    for (const pid of [pp.mom, pp.dad]) {
      const q = this.person(pid);
      if (q && q.alive && this.stage(q) >= 3 && dist(q.x, q.z, pp.x, pp.z) < 25) return q;
    }
    let best = null, bs = -1;
    for (const q of this.people) {
      if (q.alive && q.tribe === pp.tribe && this.stage(q) >= 3 && Math.abs(q.x - pp.x) < 20 && Math.abs(q.z - pp.z) < 20) {
        const sk = q.skills[0] + q.skills[1] + q.skills[2] + q.skills[3];
        if (sk > bs) { bs = sk; best = q; }
      }
    }
    return best;
  }

  _social(pp, dt) {
    pp.lonely = Math.min(1, pp.lonely + 0.004 * dt * (0.4 + pp.social));
    pp.grief = Math.max(0, pp.grief - 0.006 * dt);
    pp.socialT += dt;
    if (pp.socialT < 1) return;
    pp.socialT = 0;
    let near = 0;
    for (const q of this.people) {
      if (q === pp || !q.alive || q.tribe !== pp.tribe) continue;
      if (Math.abs(q.x - pp.x) < 3 && Math.abs(q.z - pp.z) < 3) {
        near++;
        const f = (pp.friends.get(q.id) || 0) + 1;
        pp.friends.set(q.id, f);
        if (f > 40 && this.stage(pp) >= 1 && this.stage(q) >= 1 && !this._family(pp, q)) this.mile(pp, 'friend', `Became friends with ${q.name}`);
      }
    }
    if (near > 0) {
      if (pp.lonely > 0.3) pp.reward += 0.25 * pp.lonely * (0.5 + pp.social);
      pp.lonely = Math.max(0, pp.lonely - 0.15 * near);
    }
  }

  _family(a, b) { return b.id === a.mom || b.id === a.dad || b.mom === a.id || b.dad === a.id; }

  bestFriend(pp) {
    let best = null, bs = 40;
    for (const [id, f] of pp.friends) {
      const q = this.person(id);
      if (q && q.id !== pp.partner && f > bs && !this._family(pp, q)) { bs = f; best = q; }
    }
    return best;
  }

  _grieve(pp) {
    for (const q of this.people) {
      if (!q.alive) continue;
      let rel = '';
      if (q.id === pp.mom || q.id === pp.dad) rel = 'child';
      else if (q.mom === pp.id) rel = 'mother';
      else if (q.dad === pp.id) rel = 'father';
      else if (q.partner === pp.id) { rel = 'partner'; q.partner = -1; }
      else if (this.bestFriend(q) === pp) rel = 'best friend';
      if (rel) {
        q.grief = 1; q.mood = Math.max(-1, q.mood - 0.6); q.reward -= 0.5;
        this.mile(q, 'grief' + pp.id, `Lost their ${rel}, ${pp.name}`);
      }
    }
  }

  _epitaph(pp, why) {
    const parts = [`${pp.name} of the ${this.shortName(pp.tribe)} lived ${Math.floor(pp.age)} days` + (why === 'starved' ? ' and died of hunger' : '')];
    if (pp.kids > 0) parts.push(`raised ${pp.kids} ${pp.kids === 1 ? 'child' : 'children'}` + (pp.grandkids > 0 ? ` and saw ${pp.grandkids} grandchildren` : ''));
    let bs = 0;
    for (let s = 1; s < 4; s++) if (pp.skills[s] > pp.skills[bs]) bs = s;
    if (pp.skills[bs] >= 0.6) parts.push('mastered ' + SKILL_NAMES[bs]);
    if (pp.discoveries.length) parts.push('discovered ' + pp.discoveries.join(', ').toLowerCase());
    if (pp.told.size) parts.push(`told stories to ${pp.told.size} young ones`);
    const bf = this.bestFriend(pp);
    if (bf) parts.push('was best friends with ' + bf.name);
    return parts.join(', ') + '.';
  }

  // ------------------------------------------------------------ the world turns
  step(dt) {
    this.time += dt;
    const nt = this.night();
    for (const t of this.tribes) if (!t.tech.has('granary')) t.stock[FOOD] *= 1 - 0.0015 * dt;
    const boost = this.time < this.rainUntil ? 5 : 1;
    if (this.time < this.rainUntil) for (const t of this.tribes) t.droughtUntil = Math.min(t.droughtUntil, this.time);
    for (const nd of this.nodes) {
      if (nd.rg > 0 && nd.amt < nd.max) {
        let g = nd.rg * boost;
        if (nd.t === FOOD) for (const t of this.tribes) {
          const nearHome = Math.abs(nd.x - t.cx) < 14 && Math.abs(nd.z - t.cz) < 14;
          if (nearHome && this.time < t.droughtUntil) g = 0;
          else if (t.tech.has('farming') && nearHome && dist(nd.x, nd.z, t.cx, t.cz) < 14) g *= 3;
        }
        nd.amt = Math.min(nd.max, nd.amt + g * dt);
      }
    }
    for (const pp of this.people) if (pp.alive) this._live(pp, dt, nt);
    this._birthT += dt;
    if (this._birthT > 5) { this._birthT = 0; this._births(); }
    this.faith = Math.min(FAITH_MAX, this.faith + 0.006 * this.population() * dt);
    this._prayerT += dt;
    if (this._prayerT > 18) { this._prayerT = 0; this._newPrayer(); }
    for (let i = this.prayers.length - 1; i >= 0; i--) {
      const pr = this.prayers[i];
      if (this.time > pr.until) {
        this.prayers.splice(i, 1);
        this.logEvent(`The ${this.shortName(pr.tribe)}'s prayer for ${pr.kindName} went unanswered.`, pr.tribe);
        this.cue('forgotten');
      }
    }
    this._goalT += dt;
    if (this._goalT > 2) { this._goalT = 0; this._checkGoals(); }
    this._techT += dt;
    if (this._techT > 10) { this._techT = 0; this._discover(); this._build(); }
    this._meetT += dt;
    if (this._meetT > 5) { this._meetT = 0; this._meetings(); }
    this._omenT += dt;
    if (this._omenT > this._nextOmen) { this._omenT = 0; this._nextOmen = DAY * this.rng.range(1, 1.6); this._omen(); }
    if (this.time < this.stormUntil) {
      this._strikeT -= dt;
      if (this._strikeT <= 0) { this._strikeT = this.rng.range(4, 8); this._stormStrike(); }
    }
  }

  _techMult(t, kind) {
    let m = 1;
    if ((kind === WOOD || kind === STONE || kind === ORE) && t.tech.has('tools')) m *= 1.5;
    if (kind === FISH && t.tech.has('spears')) m *= 2;
    if (kind === FISH && t.tech.has('boats')) m *= 1.5;
    if (t.tech.has('metal')) m *= 1.4;
    const si = SPARK_KIND.indexOf(kind);
    if (si >= 0 && t.tb) m *= 1 + t.tb[si];
    return m;
  }
  _cap(t) { return t.tech.has('baskets') ? 8 : 4; }
  _need(t, kind) {
    const pop = Math.max(1, this.aliveIn(t.id).length);
    if (kind === FOOD) return clamp(1 - t.stock[FOOD] / (pop * 3), 0, 1);
    if (kind === WOOD) return clamp(1 - t.stock[WOOD] / 20, 0, 1);
    return clamp(1 - t.stock[STONE] / 15, 0, 1);
  }
  _prox(idx, x, z) { if (idx < 0) return 0; const nd = this.nodes[idx]; return clamp(1 - dist(nd.x, nd.z, x, z) / 30, 0, 1); }

  senses(pp) {
    const t = this.tribes[pp.tribe], inp = new Float32Array(16);
    inp[0] = pp.hunger; inp[1] = 1 - pp.energy; inp[2] = pp.carryA > 0 ? 1 : 0; inp[3] = this.night();
    inp[4] = this._prox(this.nearest([FOOD, FISH], pp.x, pp.z, 30), pp.x, pp.z);
    inp[5] = this._prox(this.nearest([WOOD], pp.x, pp.z, 30), pp.x, pp.z);
    inp[6] = this._prox(this.nearest([STONE, ORE], pp.x, pp.z, 30), pp.x, pp.z);
    inp[7] = clamp(1 - dist(t.cx, t.cz, pp.x, pp.z) / 30, 0, 1);
    inp[8] = this._need(t, FOOD); inp[9] = this._need(t, WOOD); inp[10] = this._need(t, STONE);
    inp[11] = clamp(pp.age / pp.life, 0, 1); inp[12] = pp.fear; inp[13] = pp.lonely;
    inp[14] = clamp(pp.lastReward, -1, 1);
    inp[15] = pp.carryA > 0 && (pp.carryT === FOOD || pp.carryT === FISH) ? 1 : 0;
    return inp;
  }

  _live(pp, dt, nt) {
    const t = this.tribes[pp.tribe];
    pp.working = false;
    pp.whispered = Math.max(0, pp.whispered - dt);
    pp.inspired = Math.max(0, pp.inspired - dt);
    pp.age += dt / DAY;
    const stg = this.stage(pp);
    pp.hunger = Math.min(1, pp.hunger + [0.005, 0.007, 0.0085, 0.0085, 0.0075][stg] * dt);
    pp.fear = Math.max(0, pp.fear - 0.1 * dt);
    if (pp.hunger >= 1) { pp.starving += dt; pp.reward -= 0.05 * dt; } else pp.starving = Math.max(0, pp.starving - dt);
    const hold = t.tech.has('medicine') ? 35 : 25;
    if (pp.starving > hold || pp.age > pp.life) { this._die(pp, pp.starving > hold ? 'starved' : 'old age'); return; }
    if (pp.sick > 0) {
      // a fever: weak and slow; it passes, or it kills unless the god heals them or the tribe knows medicine
      pp.sick -= dt * (t.tech.has('medicine') ? 3 : 1);
      pp.energy = Math.max(0.05, pp.energy - 0.012 * dt);
      pp.mood = Math.max(-1, pp.mood - 0.01 * dt);
      if (pp.sick <= 0) {
        pp.sick = 0;
        if (pp.sickFatal && !t.tech.has('medicine')) { this._die(pp, 'fever'); return; }
        this.mile(pp, 'recovered', 'Survived a fever');
      }
    }
    this._social(pp, dt);
    if (stg !== pp.stageSeen) {
      pp.stageSeen = stg;
      if (stg > 0) this.mile(pp, 'stage' + stg, `Became ${stg >= 3 ? 'an' : 'a'} ${STAGES[stg]}`);
    }
    if (stg === 0) { this._baby(pp, dt, t); return; }
    pp.thinkT -= dt;
    if (pp.thinkT <= 0) {
      const b = pp.brain;
      b.plast = PLASTICITY[stg];
      b.tempBonus = stg === 2 ? 0.35 : 0;
      b.learn(pp.reward);
      pp.lastReward = pp.reward;
      pp.mood = clamp(lerp(pp.mood, clamp(pp.reward, -1, 1), 0.15) - 0.05 * pp.grief, -1, 1);
      pp.reward = 0;
      const inp = this.senses(pp);
      b.think(inp);
      pp.intent = b.choose(this.rng);
      // the young often copy a role model instead: they learn by watching and doing the same
      if (this.rng.next() < IMITATE[stg]) {
        const rm = this._roleModel(pp);
        if (rm && rm.intent !== 5) {
          pp.role = rm.id;
          b.imitate(rm.intent, 1);
          b.suggest(rm.intent);
          pp.intent = rm.intent;
          pp.copied++;
          this.mile(pp, 'copy', `Learned by copying ${rm.name}: ${INTENTS[rm.intent].toLowerCase()}`);
        }
      }
      pp.target = -1;
      pp.thinkT = TASK_T[pp.intent] * (0.7 + 0.6 * pp.patient);
      if (pp.hunger > 0.7) pp.reward -= 0.3 * pp.hunger;
      if (pp.energy < 0.15 && pp.intent !== 5) pp.reward -= 0.2;
      if (pp.id === this.watchId) {
        this.watchX.push(Array.from(inp)); this.watchH.push(Array.from(b.h));
        if (this.watchX.length > 300) { this.watchX.shift(); this.watchH.shift(); }
      }
    }
    const atHome = dist(pp.x, pp.z, t.cx, t.cz) < 1.6;
    let moving = false;
    const I = pp.intent;
    if (I <= 2) {
      const types = I === 0 ? [FOOD, FISH] : I === 1 ? [WOOD] : [STONE, ORE];
      if (pp.target < 0 || this.nodes[pp.target].amt < 0.5) pp.target = this.nearest(types, pp.x, pp.z, 40);
      if (pp.target < 0) moving = this._wander(pp, dt);
      else {
        const nd = this.nodes[pp.target];
        if (dist(nd.x, nd.z, pp.x, pp.z) > 0.8) moving = this._walk(pp, nd.x, nd.z, dt);
        else if (pp.carryA < this._cap(t) && (pp.carryT < 0 || pp.carryT === nd.t || pp.carryA <= 0)) {
          const sk = nd.t === FOOD ? 0 : nd.t === WOOD ? 1 : nd.t === STONE || nd.t === ORE ? 2 : 3;
          const rate = (nd.t !== FISH || t.tech.has('spears') ? 0.8 : 0.35) * (0.5 + pp.skills[sk]) * this._techMult(t, nd.t) * (stg <= 1 ? 0.5 : stg === 4 ? 0.85 : 1);
          let got = Math.min(rate * dt, nd.amt);
          got = Math.min(got, this._cap(t) - pp.carryA);
          nd.amt -= got;
          if (nd.amt < 0.5) this.nodesDirty = true;
          pp.carryT = nd.t; pp.carryA += got; pp.working = true;
          if (got > 0) this.mile(pp, 'g' + nd.t, FIRST_GATHER[nd.t]);
          if (pp.skills[sk] >= 0.6) this.mile(pp, 'master' + sk, 'Mastered ' + SKILL_NAMES[sk]);
          pp.gathered += got; t.gathered[nd.t] += got;
          pp.skills[sk] = Math.min(1, pp.skills[sk] + 0.004 * dt * (1 - pp.skills[sk]));
          pp.energy = Math.max(0, pp.energy - 0.004 * dt);
          if (pp.carryA >= this._cap(t) - 0.01 || nd.amt < 0.5) pp.thinkT = 0;
        } else pp.thinkT = 0;
      }
    } else if (I === 3) {
      if (atHome) {
        if (pp.carryA > 0) {
          const kind = pp.carryT, slot = kind === FOOD || kind === FISH ? FOOD : kind === ORE ? ORE : kind;
          t.stock[slot] += pp.carryA;
          const need = this._need(t, slot === FOOD ? FOOD : slot === WOOD ? WOOD : STONE);
          pp.reward += 0.3 + 0.7 * need;
          this.mile(pp, 'home', `Brought ${RES_NAMES[kind].toLowerCase()} home for the tribe`);
          pp.carryA = 0; pp.carryT = -1;
        }
        pp.thinkT = 0;
      } else moving = this._walk(pp, t.cx, t.cz, dt);
    } else if (I === 4) {
      const value = t.tech.has('fire') ? 0.5 : 0.4;
      if (pp.carryA >= 1 && (pp.carryT === FOOD || pp.carryT === FISH)) {
        this._eat(pp, value); pp.carryA -= 1; if (pp.carryA <= 0) pp.carryT = -1;
        if (pp.hunger < 0.15) pp.thinkT = 0;
      } else if (atHome && t.stock[FOOD] >= 1) {
        this._eat(pp, value); t.stock[FOOD] -= 1;
        if (pp.hunger < 0.15) pp.thinkT = 0;
      } else if (!atHome) moving = this._walk(pp, t.cx, t.cz, dt);
      else pp.thinkT = 0;
    } else if (I === 5) {
      if (atHome || dist(pp.x, pp.z, t.cx, t.cz) < 4) {
        const before = pp.energy;
        pp.energy = Math.min(1, pp.energy + (0.06 + 0.06 * nt) * dt * (t.tech.has('fire') ? 1.2 : 1));
        pp.reward += (pp.energy - before) * (before < 0.4 ? 2 : 0.4);
        if (nt > 0.5) pp.brain.sleep(dt);
        this._teach(pp, dt);
        if (pp.energy > 0.97 && nt < 0.5) pp.thinkT = 0;
      } else moving = this._walk(pp, t.cx, t.cz, dt);
    } else moving = this._wander(pp, dt);
    if (moving) pp.energy = Math.max(0, pp.energy - 0.006 * dt);
    else pp.energy = Math.min(1, pp.energy + 0.002 * dt);
    if (!(pp.intent === 5 && nt > 0.5)) pp.brain.fade(dt);
  }

  _baby(pp, dt, t) {
    // babies stay close to their mother, are fed by the tribe, and learn by watching before they can act
    const mom = this.person(pp.mom);
    let tx = t.cx, tz = t.cz;
    if (mom && mom.alive) { tx = mom.x + 0.6; tz = mom.z + 0.4; }
    pp.intent = 5; pp.working = false;
    if (dist(tx, tz, pp.x, pp.z) > 0.8) this._walk(pp, tx, tz, dt * 0.8);
    if (pp.hunger > 0.45 && t.stock[FOOD] >= 0.5 && dist(t.cx, t.cz, pp.x, pp.z) < 6) {
      t.stock[FOOD] -= 0.5; pp.hunger = Math.max(0, pp.hunger - 0.5);
    } else if (pp.hunger > 0.6 && mom && mom.alive && mom.carryA >= 0.5 && (mom.carryT === FOOD || mom.carryT === FISH)) {
      mom.carryA -= 0.5; pp.hunger = Math.max(0, pp.hunger - 0.5); // a mother shares what she carries
    }
    pp.energy = Math.min(1, pp.energy + 0.01 * dt);
    if (pp.age > 0.25) this.mile(pp, 'walk', 'Took their first steps');
    if (pp.age > 0.6) this.mile(pp, 'word', `Said their first word: "${mom ? (mom.name.slice(0, 2) + mom.name.slice(0, 2)).toLowerCase() : 'mama'}"`);
    pp.thinkT -= dt;
    if (pp.thinkT <= 0) {
      pp.thinkT = 1;
      pp.brain.plast = PLASTICITY[0];
      pp.brain.think(this.senses(pp));
      if (mom && mom.alive && mom.intent !== 5) pp.brain.imitate(mom.intent, 0.4);
    }
    pp.brain.fade(dt);
  }

  _eat(pp, value) {
    const before = pp.hunger;
    pp.hunger = Math.max(0, pp.hunger - value);
    pp.reward += before * 1.5 - (before < 0.2 ? 0.2 : 0);
  }

  _teach(pp, dt) {
    // around the fire, the young learn skills from the adults present and hear the elders' stories (culture)
    if (this.stage(pp) >= 3) return;
    const t = this.tribes[pp.tribe];
    for (const q of this.people) {
      if (!(q.alive && q.tribe === pp.tribe && this.stage(q) >= 3 && dist(q.x, q.z, t.cx, t.cz) < 4)) continue;
      for (let s = 0; s < 4; s++) if (q.skills[s] > pp.skills[s]) pp.skills[s] += (q.skills[s] - pp.skills[s]) * 0.02 * dt;
      const elder = this.stage(q) === 4;
      if (elder || q.brain.learned > pp.brain.learned * 2) {
        pp.brain.hear(q.brain, (elder ? 0.012 : 0.004) * dt * (t.tech.has('writing') ? 2 : 1));
        if (!q.told.has(pp.id)) {
          q.told.add(pp.id);
          this.mile(q, 'tell', `Told stories to ${pp.name} by the fire`);
          this.mile(pp, 'heard', `Heard ${q.name}'s stories by the fire`);
        }
      }
    }
  }

  _walk(pp, tx, tz, dt) {
    const want = Math.atan2(tz - pp.z, tx - pp.x);
    let d = want - pp.hd;
    d = ((d + Math.PI) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI) - Math.PI;
    pp.hd += clamp(d, -3 * dt, 3 * dt);
    return this._move(pp, dt);
  }
  _wander(pp, dt) { pp.hd += this.rng.range(-1, 1) * dt * 2; return this._move(pp, dt); }
  _move(pp, dt) {
    const stg = this.stage(pp);
    const sp = 1.6 * (0.7 + 0.5 * pp.energy) * (stg === 0 ? 0.55 : stg === 1 ? 0.8 : stg === 4 ? 0.85 : 1);
    const nx = pp.x + Math.cos(pp.hd) * sp * dt, nz = pp.z + Math.sin(pp.hd) * sp * dt;
    if (this.land(nx, nz)) { pp.x = nx; pp.z = nz; return true; }
    pp.hd += 1.3 + this.rng.next() * 0.6;
    return false;
  }

  _die(pp, why) {
    pp.alive = false; pp.why = why;
    this.deaths++;
    this.tribes[pp.tribe].died++;
    pp.epitaph = this._epitaph(pp, why);
    this.mile(pp, '', `Died ${{ starved: 'of hunger', fever: 'of a fever' }[why] || 'of old age'} at ${Math.floor(pp.age)}`);
    if (why === 'starved') this.logEvent(`${pp.name} of the ${this.shortName(pp.tribe)} starved.`, pp.tribe);
    else if (why === 'fever') this.logEvent(`${pp.name} of the ${this.shortName(pp.tribe)} died of the fever.`, pp.tribe);
    else if (pp.kids >= 3 || pp.discoveries.length || pp.id === this.followed) this.logEvent(pp.epitaph, pp.tribe);
    if (pp.id === this.followed) this.lifeFeed.push({ who: pp.id, epitaph: pp.epitaph });
    this._grieve(pp);
    this.cue('death', pp.x, pp.z);
  }

  _births() {
    for (const t of this.tribes) {
      const pop = this.aliveIn(t.id);
      const cap = 6 + t.huts * 3;
      if (pop.length >= cap || t.stock[FOOD] < 4) continue;
      // couples have children; unpaired adults fall in love with whoever they spend the most time with
      const couples = [], single = [];
      for (const q of pop) {
        if (this.stage(q) !== 3) continue;
        const pq = this.person(q.partner);
        if (pq && pq.alive) {
          if (q.id < pq.id && q.hunger < 0.7 && pq.hunger < 0.7 && this.time > q.coolUntil) couples.push([q, pq]);
        } else single.push(q);
      }
      if (!couples.length) {
        // love takes time: nobody pairs up on their first day, and at first only good friends do
        if (single.length >= 2 && this.time > DAY * 1.2) {
          const a0 = single[this.rng.randi() % single.length];
          let best = null, bs = -1;
          for (const q of single) {
            if (q === a0 || this._family(a0, q) || (q.mom >= 0 && q.mom === a0.mom)) continue;
            const f = (a0.friends.get(q.id) || 0) + this.rng.next() * 5;
            if (f < 12 && this.time < DAY * 3) continue;
            if (f > bs) { bs = f; best = q; }
          }
          if (best) {
            a0.partner = best.id; best.partner = a0.id; this.loves++;
            this.completeGoal('love');
            this.mile(a0, a0.firsts.has('love') ? 'love' + best.id : 'love', `Fell in love with ${best.name}`);
            this.mile(best, best.firsts.has('love') ? 'love' + a0.id : 'love', `Fell in love with ${a0.name}`);
            this.cue('love', a0.x, a0.z);
            if (a0.id === this.followed || best.id === this.followed) this.logEvent(`${a0.name} and ${best.name} fell in love.`, t.id);
          }
        }
        continue;
      }
      const [a, b] = couples[this.rng.randi() % couples.length];
      a.coolUntil = b.coolUntil = this.time + DAY * 0.9;
      const c = this._newPerson(t.id, a, b);
      c.age = 0;
      this._add(c);
      a.kids++; b.kids++;
      for (const par of [a, b]) {
        const first = !par.firsts.has('parent');
        this.mile(par, first ? 'parent' : '', (first ? 'Became a parent: ' : 'Had another child: ') + c.name);
        for (const gid of [par.mom, par.dad]) {
          const g = this.person(gid);
          if (g && g.alive) { g.grandkids++; this.mile(g, 'grand', 'Became a grandparent: ' + c.name); }
        }
      }
      t.stock[FOOD] -= 3; t.born++; this.births++;
      this.cue('born', t.cx, t.cz);
    }
    // a tribe that has died out is not the end: two young adults from the largest tribe set out to rebuild its camp
    for (const t of this.tribes) {
      if (this.aliveIn(t.id).length) continue;
      let donor = -1, dn = 7;
      for (const o of this.tribes) { const n = this.aliveIn(o.id).length; if (o.id !== t.id && n > dn) { dn = n; donor = o.id; } }
      if (donor < 0) {
        // nobody can be spared: newcomers arrive by canoe from beyond the sea
        if (t.rescuedT === undefined || this.time - t.rescuedT > DAY * 2) {
          t.rescuedT = this.time;
          for (let i = 0; i < 3; i++) {
            const nw = this._newPerson(t.id, null, null);
            nw.age = this.rng.range(5.5, 7.5); nw.stageSeen = this.stage(nw);
            nw.x = t.cx + this.rng.range(-1, 1); nw.z = t.cz + this.rng.range(-1, 1);
            this.mile(nw, 'born', `Arrived by canoe to settle the ${this.shortName(t.id)}'s camp`);
            this._add(nw);
          }
          t.stock[FOOD] = Math.max(t.stock[FOOD], 10);
          this.logEvent(`Newcomers arrive by canoe and settle the ${this.shortName(t.id)}'s empty camp.`, t.id);
          this.cue('hut', t.cx, t.cz);
        }
        continue;
      }
      const moved = this.aliveIn(donor).filter((q) => this.stage(q) === 3 && q.sick <= 0).slice(0, 2);
      if (moved.length < 2) continue;
      for (const q of moved) {
        this.mile(q, 'settler', `Left the ${this.shortName(donor)} to rebuild the ${this.shortName(t.id)}'s camp`);
        q.tribe = t.id; q.x = t.cx + this.rng.range(-1, 1); q.z = t.cz + this.rng.range(-1, 1); q.carryA = 0; q.carryT = -1; q.target = -1;
      }
      t.stock[FOOD] = Math.max(t.stock[FOOD], 8);
      this.logEvent(`${moved[0].name} and ${moved[1].name} leave the ${this.shortName(donor)} to bring the ${this.shortName(t.id)}'s camp back to life.`, t.id);
      this.cue('hut', t.cx, t.cz);
    }
    // forget the long dead
    if (this.people.length > 220) {
      this.people = this.people.filter((q) => q.alive || q.id === this.followed);
      this.byId = new Map(this.people.map((q) => [q.id, q]));
    }
  }

  // ------------------------------------------------------------ breakthroughs: inspiration builds up; when full and an idea is in reach, they discover it
  ideaCost(t) { return 40 + 28 * t.tech.size; }
  ageIndex(t) { let a = 0; AGES.forEach((e, i) => { if (t.tech.size >= e[0]) a = i; }); return a; }
  ageName(t) { return AGES[this.ageIndex(t)][1]; }
  islandIdeas() { let n = 0; for (const t of this.tribes) n += t.tech.size; return n; }
  unlocked(kind) { return kind === 'inspire' ? this.islandIdeas() >= 1 : kind === 'feast' ? this.islandIdeas() >= 3 : true; }
  techName(id) { const e = TECHS.find((x) => x.id === id); return e ? e.name : id; }
  nextIdea(t) {
    const pop = this.aliveIn(t.id);
    if (!pop.length) return '';
    for (const tech of TECHS) if (!t.tech.has(tech.id) && this._can(t, tech.id, pop)) return tech.id;
    return '';
  }
  ideaHint(t) {
    const nx = this.nextIdea(t);
    if (nx) return 'Next: ' + this.techName(nx);
    const tech = TECHS.find((e) => !t.tech.has(e.id));
    return tech ? `${tech.name}: ${REQ[tech.id]}` : 'Every idea known';
  }
  ideaProgress(t) { return clamp(t.insp / this.ideaCost(t), 0, 1); }

  _discover() {
    for (const t of this.tribes) {
      const pop = this.aliveIn(t.id);
      if (!pop.length) continue;
      let curious = 0, elders = 0;
      for (const q of pop) { curious += q.brain.cur; if (this.stage(q) === 4) elders++; }
      curious /= pop.length;
      let rate = 0.12 * (0.6 + curious) * Math.sqrt(pop.length) + 0.04 * elders;
      if (t.tech.has('writing')) rate *= 1.3;
      if (this.chosen >= 0 && t.id !== this.chosen) rate *= 1.2; // rival tribes have no god, so they push harder
      t.insp = Math.min(t.insp + rate * 10, this.ideaCost(t) * 1.5);
      // every mind works on its own practice: insight grows, and sometimes a person finds a better way
      for (const q of pop) {
        if (this.stage(q) < 2) continue;
        const sk = (q.skills[0] + q.skills[1] + q.skills[2] + q.skills[3]) / 4;
        q.insight += 10 * (0.3 + q.brain.cur) * (0.5 + sk);
        for (let si = 0; si < 4; si++) {
          // a ladder: the first better way comes from a little practice, each next one needs more
          const need = 0.12 + 0.06 * Math.round(t.tb[si] * 10);
          if (q.sparked.has(si) || t.tb[si] >= 0.5 || q.skills[si] < need) continue;
          if (this.rng.next() < 0.03 * (0.5 + q.brain.cur) * (q.skills[si] / 0.2)) { this._spark(t, q, si); break; }
        }
      }
      const nx = this.nextIdea(t);
      if (nx && !this.ended && t.warned !== nx && this.chosen >= 0 && t.id !== this.chosen && this.ideaProgress(t) > 0.8) {
        t.warned = nx; this.logEvent(`The ${this.shortName(t.id)} are close to ${this.techName(nx)}.`, t.id);
      }
      if (nx && t.insp >= this.ideaCost(t)) { t.insp -= this.ideaCost(t); this._breakthrough(t, nx, pop); }
    }
  }

  _spark(t, q, si) {
    q.sparked.add(si);
    const names = SPARKS[si], nm = names[Math.min(Math.round(t.tb[si] * 10), names.length - 1)];
    t.tb[si] += 0.1; t.insp += 8; q.insight += 20; q.mood = 1; q.reward += 0.5;
    this.sparksTotal++;
    this.mile(q, 'spark' + si, 'Found a better way: ' + nm.toLowerCase());
    const what = ['gather food', 'chop wood', 'mine stone', 'fish'][si];
    this.logEvent(`Spark! ${q.name} of the ${this.shortName(t.id)} found "${nm}". The ${this.shortName(t.id)} now ${what} ${Math.round(t.tb[si] * 100)}% faster.`, t.id);
    this.sparks.push({ tribe: t.id, who: q.name, name: nm, x: q.x, z: q.z });
    if (this.chosen < 0 || t.id === this.chosen) this.faith = Math.min(FAITH_MAX, this.faith + 4);
    this.cue('spark', q.x, q.z);
  }

  choose(k) {
    this.chosen = k;
    this.prayers = this.prayers.filter((pr) => pr.tribe === k);
    this.logEvent(`You lead the ${this.shortName(k)}. Bring them to the Age of Legends before the other tribes.`, k);
    return `You lead the ${this.shortName(k)}. Help their minds: praise good work, inspire the curious, answer their prayers.`;
  }

  _breakthrough(t, id, pop) {
    const tech = TECHS.find((e) => e.id === id);
    const first = !this.tribes.some((o) => o.tech.has(id));
    const age0 = this.ageIndex(t), ideas0 = this.islandIdeas();
    t.tech.set(id, this.time);
    // the inventor: someone the god inspired, otherwise the most curious hard worker
    let best = pop[0], bs = -Infinity;
    for (const q of pop) {
      const sc = q.insight + (q.inspired > 0 ? 10000 : 0) + (this.stage(q) >= 2 ? 0 : -5000);
      if (sc > bs) { bs = sc; best = q; }
    }
    best.discoveries.push(tech.name); best.inspired = 0; best.insight = 0; best.mood = 1;
    const bonus = this.chosen >= 0 && t.id !== this.chosen ? 0 : first ? 20 : 12;
    this.faith = Math.min(FAITH_MAX, this.faith + bonus);
    this.logEvent(`Breakthrough! ${best.name} of the ${this.shortName(t.id)} discovered ${tech.name}.${first ? ' First on the island!' : ''} +${bonus} faith`, t.id);
    this.mile(best, 'disc_' + id, 'Discovered ' + tech.name.toLowerCase());
    for (const q of pop) { q.reward += 0.4; q.mood = Math.min(1, q.mood + 0.3); }
    const up = this.ageIndex(t) > age0;
    if (up) { this.logEvent(`The ${this.shortName(t.id)} enter the ${this.ageName(t)}.`, t.id); if (this.ageIndex(t) >= 2) this.completeGoal('age'); }
    if (this.ageIndex(t) === AGES.length - 1 && this.winner < 0) {
      this.winner = t.id; this.ended = true;
      this.logEvent(`The ${this.shortName(t.id)} reach the Age of Legends first!`, t.id);
    }
    this.breakthroughs.push({ tribe: t.id, id, name: tech.name, desc: tech.desc, who: best.name, whoId: best.id, x: best.x, z: best.z, first, ageUp: up, ageName: this.ageName(t) });
    if (ideas0 < 1 && this.islandIdeas() >= 1) this.logEvent("New power: Inspire. Tap someone to give them an idea and speed up their tribe's next breakthrough.", -1);
    if (ideas0 < 3 && this.islandIdeas() >= 3) this.logEvent('New power: Feast. Tap a camp to throw a feast: joy, love and new ideas.', -1);
    this.cue('discover', t.cx, t.cz);
    this.hutsDirty = true;
  }

  _meetings() {
    // people of different tribes who meet share what they know: ideas spread across the island
    for (const a of this.people) {
      if (!a.alive || this.stage(a) < 2) continue;
      for (const b of this.people) {
        if (!b.alive || b.tribe <= a.tribe || this.stage(b) < 2) continue;
        if (Math.abs(a.x - b.x) > 3 || Math.abs(a.z - b.z) > 3) continue;
        const key = a.tribe + ':' + b.tribe;
        if (this.time - (this._met.has(key) ? this._met.get(key) : -1e9) < DAY) continue;
        this._met.set(key, this.time);
        this.mile(a, 'met' + b.tribe, `Met ${b.name} of the ${this.shortName(b.tribe)}`);
        this.mile(b, 'met' + a.tribe, `Met ${a.name} of the ${this.shortName(a.tribe)}`);
        const ta = this.tribes[a.tribe], tb = this.tribes[b.tribe], heard = [];
        for (const [src, dst] of [[ta, tb], [tb, ta]]) {
          const tech = TECHS.find((e) => src.tech.has(e.id) && !dst.tech.has(e.id));
          if (tech) { dst.insp += 12; heard.push(`the ${this.shortName(dst.id)} heard about ${tech.name}`); }
        }
        if (!heard.length) this.logEvent(`${a.name} of the ${this.shortName(a.tribe)} and ${b.name} of the ${this.shortName(b.tribe)} met and shared a meal.`, -1);
        else this.logEvent(`${a.name} and ${b.name} met: ${heard.join(' and ')}.`, -1);
        this.cue('meet', a.x, a.z);
      }
    }
  }

  // ------------------------------------------------------------ omens: the island is not always kind
  _omen() {
    const opts = ['storm', 'drought', 'fever', 'comet'];
    const k = opts[this.rng.randi() % opts.length];
    let tk = this.rng.randi() % this.tribes.length;
    const t = this.tribes[tk], pop = this.aliveIn(tk);
    if (!pop.length) return;
    let text = '';
    if (k === 'storm') {
      this.stormUntil = this.time + 25; this.rainUntil = Math.max(this.rainUntil, this.time + 25); this._strikeT = 2;
      text = 'A storm rolls over the island. Lightning hunts the forests.'; tk = -1;
    } else if (k === 'drought') {
      t.droughtUntil = this.time + DAY;
      text = `Drought at the ${this.shortName(tk)}'s camp: the berries stop growing. Send rain.`;
      if (this.chosen < 0 || tk === this.chosen) this.prayers.push({ tribe: tk, kind: 'rain', kindName: 'rain to end the drought', until: this.time + DAY * 0.8 });
    } else if (k === 'fever') {
      const who = pop.find((q) => this.stage(q) >= 2 && q.sick <= 0);
      if (!who) return;
      who.sick = DAY * 0.6; who.sickFatal = this.rng.next() < 0.5;
      this.mile(who, 'fever', 'Fell ill with a fever');
      text = `${who.name} of the ${this.shortName(tk)} has a fever. Tap them and Bless to heal them.`;
      if (this.chosen < 0 || tk === this.chosen) this.prayers.push({ tribe: tk, kind: 'bless', kindName: 'healing for ' + who.name, until: this.time + DAY * 0.55 });
    } else {
      for (const o of this.tribes) o.insp += 15;
      text = 'A comet crosses the sky. Every tribe dreams of new ideas.'; tk = -1;
    }
    this.omen = { kind: k, text, tribe: tk, until: this.time + 20 };
    this.logEvent(text, tk);
    this.cue('omen_' + k, t.cx, t.cz);
  }

  _stormStrike() {
    for (let tries = 0; tries < 20; tries++) {
      const nd = this.nodes[this.rng.randi() % Math.max(1, this.nodes.length)];
      if (nd && nd.t === WOOD && nd.amt > 1) { this._power('lightning', nd.x, nd.z); this.cue('lightning', nd.x, nd.z); return; }
    }
  }

  _can(t, id, pop) {
    const s = t.stock, g = t.gathered;
    switch (id) {
      case 'fire': return g[WOOD] >= 15;
      case 'tools': return g[STONE] >= 12 && g[WOOD] >= 12;
      case 'baskets': return g[WOOD] >= 30;
      case 'spears': return g[FISH] >= 12;
      case 'granary': return g[STONE] >= 25 && t.tech.has('tools');
      case 'farming': { let sk = 0; for (const q of pop) sk += q.skills[0]; return g[FOOD] >= 40 && sk / pop.length > 0.3; }
      case 'metal': return s[ORE] >= 6 && t.tech.has('tools');
      case 'boats': return g[FISH] >= 25 && g[WOOD] >= 40 && t.tech.has('spears');
      case 'medicine': return pop.some((q) => this.stage(q) === 4) && g[FOOD] >= 60 && t.tech.has('fire');
      case 'writing': return t.tech.size >= 5;
    }
    return false;
  }

  _build() {
    for (const t of this.tribes) {
      const need = 10 + t.huts * 4;
      if (t.stock[WOOD] >= need && t.huts < 8) {
        t.stock[WOOD] -= need; t.huts++; this.hutsDirty = true;
        this.logEvent(`The ${this.shortName(t.id)} built hut number ${t.huts}.`, t.id);
        this.cue('hut', t.cx, t.cz);
      }
    }
  }

  // ------------------------------------------------------------ goals
  completeGoal(id) {
    if (this.goals.has(id)) return;
    const g = GOALS.find((e) => e.id === id);
    if (!g) return;
    this.goals.set(id, this.time);
    this.faith = Math.min(FAITH_MAX, this.faith + 10);
    this.logEvent(`Goal reached: ${g.text}. +10 faith`, -1);
    this.cue('goal');
  }
  nextGoal() { const g = GOALS.find((e) => !this.goals.has(e.id)); return g ? g.text : ''; }
  _checkGoals() {
    let maxgen = 0, bestSkill = 0;
    for (const q of this.people) if (q.alive) { maxgen = Math.max(maxgen, q.gen); for (let s = 0; s < 4; s++) bestSkill = Math.max(bestSkill, q.skills[s]); }
    let all3 = true;
    for (const t of this.tribes) {
      if (t.tech.has('fire')) this.completeGoal('fire');
      if (t.huts > 1) this.completeGoal('hut');
      if (t.tech.size < 3) all3 = false;
      if (t.tech.size >= TECHS.length) this.completeGoal('all');
    }
    if (all3) this.completeGoal('ideas3');
    if (this.births > 0) this.completeGoal('born');
    if (this.population() >= 30) this.completeGoal('pop30');
    if (maxgen >= 3) this.completeGoal('gen3');
    if (bestSkill >= 0.6) this.completeGoal('skill');
    if (this.answered >= 5) this.completeGoal('pray5');
  }

  // ------------------------------------------------------------ the god's hand
  power(kind, x, z) {
    const cost = COST[kind] || 0;
    if (!this.unlocked(kind)) { this.cue('deny'); return `${cap1(kind)} unlocks after ${kind === 'inspire' ? "the island's first breakthrough" : 'three breakthroughs'}.`; }
    if (this.faith < cost) { this.cue('deny'); return `Not enough faith: ${cap1(kind)} needs ${cost}. Answer prayers and reach goals to earn more.`; }
    if (kind === 'inspire') return this._inspire(x, z);
    if (kind === 'feast') return this._feast(x, z);
    this.faith -= cost;
    const msg = this._power(kind, x, z);
    this.cue(kind, x, z);
    this._answer(kind, x, z, -1);
    return msg;
  }

  nearestPerson(x, z, r) {
    let best = null, bd = r;
    for (const q of this.people) if (q.alive) { const d = dist(q.x, q.z, x, z); if (d < bd) { bd = d; best = q; } }
    return best;
  }

  _inspire(x, z) {
    const pp = this.nearestPerson(x, z, 3);
    if (!pp || this.stage(pp) < 2) { this.cue('deny'); return 'Tap a grown-up or a teenager to inspire them.'; }
    this.faith -= COST.inspire;
    const t = this.tribes[pp.tribe];
    pp.inspired = DAY; pp.mood = Math.min(1, pp.mood + 0.3);
    t.insp += this.ideaCost(t) * 0.35;
    this.mile(pp, 'inspired', 'Was struck by an idea from the god');
    this.completeGoal('inspire');
    this.cue('inspire', pp.x, pp.z);
    this._answer('inspire', pp.x, pp.z, pp.tribe);
    const nx = this.nextIdea(t);
    return `${pp.name} is inspired! ${nx ? `The ${this.shortName(pp.tribe)} are close to ${this.techName(nx)}.` : "They will lead their tribe's next breakthrough."}`;
  }

  _feast(x, z) {
    let tk = -1, bd = 16;
    for (const t of this.tribes) { const d = dist(t.cx, t.cz, x, z); if (d < bd) { bd = d; tk = t.id; } }
    if (tk < 0) { this.cue('deny'); return "Tap close to a tribe's camp to throw a feast."; }
    this.faith -= COST.feast;
    const t = this.tribes[tk], pop = this.aliveIn(tk);
    for (const q of pop) {
      q.mood = Math.min(1, q.mood + 0.5); q.lonely = 0; q.hunger = Math.max(0, q.hunger - 0.3); q.coolUntil = Math.min(q.coolUntil, this.time);
      for (const o of pop) if (o !== q) q.friends.set(o.id, (q.friends.get(o.id) || 0) + 8);
      this.mile(q, 'feast', 'Danced at a feast the god gave');
    }
    t.insp += 10;
    this.completeGoal('feast');
    this.logEvent(`The ${this.shortName(tk)} feast and dance around the fire.`, tk);
    this.cue('feast', t.cx, t.cz);
    return `The ${this.shortName(tk)} hold a feast: joy, new friendships and new ideas.`;
  }

  _power(kind, x, z) {
    const r = this.rng;
    if (kind === 'food') { for (let i = 0; i < 6; i++) { const px = x + r.range(-2.5, 2.5), pz = z + r.range(-2.5, 2.5); if (this.land(px, pz)) this.addNode(FOOD, px, pz, 4, 0.03); } return 'Berry bushes grow where you touched.'; }
    if (kind === 'forest') { for (let i = 0; i < 8; i++) { const px = x + r.range(-3, 3), pz = z + r.range(-3, 3); if (this.land(px, pz)) this.addNode(WOOD, px, pz, 6, 0.01); } return 'A grove springs up.'; }
    if (kind === 'stone') { for (let i = 0; i < 5; i++) { const px = x + r.range(-2, 2), pz = z + r.range(-2, 2); if (this.land(px, pz)) this.addNode(i === 0 ? ORE : STONE, px, pz, 8, 0); } return 'Stone and ore rise from the ground.'; }
    if (kind === 'rain') { this.rainUntil = this.time + 20; for (const t of this.tribes) t.droughtUntil = 0; return 'Rain: everything regrows five times faster for a while.'; }
    if (kind === 'lightning') {
      for (const q of this.people) if (q.alive && dist(q.x, q.z, x, z) < 7) q.fear = 1;
      for (const nd of this.nodes) if (nd.t === WOOD && dist(nd.x, nd.z, x, z) < 3) nd.amt = 0;
      this.nodesDirty = true;
      return 'Lightning! People nearby flee home in fear, and the trees burn.';
    }
    return '';
  }

  _newPrayer() {
    if (this.prayers.length >= 2) return;
    const opts = [];
    for (const t of this.tribes) {
      if (this.chosen >= 0 && t.id !== this.chosen) continue;
      const pop = this.aliveIn(t.id);
      if (!pop.length || this.prayers.some((p) => p.tribe === t.id)) continue;
      let foodNear = 0;
      for (const nd of this.nodes) if (nd.t === FOOD && Math.abs(nd.x - t.cx) < 14 && Math.abs(nd.z - t.cz) < 14) foodNear += nd.amt;
      if (this._need(t, FOOD) > 0.55 || foodNear < 10) opts.push([t.id, 'food', 'berries']);
      if (this._need(t, WOOD) > 0.8) opts.push([t.id, 'forest', 'a forest']);
      if (this._need(t, STONE) > 0.85 && t.gathered[WOOD] > 10) opts.push([t.id, 'stone', 'stone']);
      if (foodNear < 25 && this.time > this.rainUntil) opts.push([t.id, 'rain', 'rain']);
      if (pop.some((q) => q.hunger > 0.75)) opts.push([t.id, 'bless', 'a blessing']);
      if (this.unlocked('inspire') && this.nextIdea(t)) opts.push([t.id, 'inspire', 'a new idea']);
      opts.push([t.id, 'praise', 'your guidance']);
    }
    if (!opts.length) return;
    const o = opts[this.rng.randi() % opts.length];
    this.prayers.push({ tribe: o[0], kind: o[1], kindName: o[2], until: this.time + 50 });
    this.logEvent(`The ${this.shortName(o[0])} pray for ${o[2]}.`, o[0]);
    this.cue('prayer', this.tribes[o[0]].cx, this.tribes[o[0]].cz);
  }

  _answer(kind, x, z, tk) {
    for (let i = this.prayers.length - 1; i >= 0; i--) {
      const pr = this.prayers[i];
      if (pr.kind !== kind) continue;
      const t = this.tribes[pr.tribe];
      const ok = kind === 'rain' ? true : kind === 'bless' || kind === 'praise' || kind === 'inspire' ? tk === pr.tribe : dist(x, z, t.cx, t.cz) < 16;
      if (ok) {
        this.prayers.splice(i, 1);
        this.answered++;
        this.faith = Math.min(FAITH_MAX, this.faith + 15);
        this.logEvent(`The ${this.shortName(pr.tribe)} give thanks: you answered their prayer for ${pr.kindName}. +15 faith`, pr.tribe);
        this.cue('answered', t.cx, t.cz);
        this.completeGoal('pray');
        return;
      }
    }
  }

  praise(pp, r) {
    // praise (r > 0) or scold (r < 0) what the person is doing right now: it reshapes their learned weights
    const what = INTENTS[pp.intent];
    pp.brain.choice = pp.intent;
    const before = pp.brain.p[pp.intent];
    pp.brain.train(r);
    const after = pp.brain.p[pp.intent];
    const rel = Math.round(Math.abs(after / Math.max(before, 1e-6) - 1) * 100);
    this.lessons++;
    this.mile(pp, r > 0 ? 'praised' : 'scolded', r > 0 ? "Felt the god's approval" : "Felt the god's displeasure");
    if (r > 0) {
      pp.praised++; pp.reward += 0.3; pp.insight += 10; this.tribes[pp.tribe].insp += 3;
      this.completeGoal('praise');
      this._answer('praise', pp.x, pp.z, pp.tribe);
      this.cue('praise', pp.x, pp.z);
      return `${pp.name} feels your approval. "${what}" now comes to mind ${rel}% more often in moments like this.`;
    }
    pp.scolded++; pp.fear = Math.max(pp.fear, 0.3); pp.thinkT = 0;
    this.cue('scold', pp.x, pp.z);
    return `${pp.name} feels your displeasure. "${what}" now comes to mind ${Math.min(rel, 100)}% less often in moments like this.`;
  }

  whisper(pp, k) {
    if (this.faith < COST.whisper) { this.cue('deny'); return `Not enough faith to whisper (needs ${COST.whisper}).`; }
    this.faith -= COST.whisper;
    pp.brain.suggest(k);
    pp.intent = k; pp.target = -1; pp.thinkT = TASK_T[k]; pp.whispered = 6;
    this.mile(pp, 'whisper', 'Heard the god whisper: ' + INTENTS[k].toLowerCase());
    this.completeGoal('whisper');
    this.cue('whisper', pp.x, pp.z);
    return `You whisper "${INTENTS[k]}" to ${pp.name}. They will learn whether it was a good idea.`;
  }

  bless(pp) {
    if (this.faith < COST.bless) { this.cue('deny'); return `Not enough faith to bless (needs ${COST.bless}).`; }
    this.faith -= COST.bless;
    pp.hunger = 0; pp.energy = 1; pp.fear = 0;
    if (pp.sick > 0) { pp.sick = 0; pp.sickFatal = false; this.mile(pp, 'healed', 'Was healed of a fever by the god'); }
    this.mile(pp, 'blessed', 'Was blessed by the god');
    this.cue('bless', pp.x, pp.z);
    this._answer('bless', pp.x, pp.z, pp.tribe);
    return `${pp.name} feels blessed: fed, rested and unafraid.`;
  }
}
