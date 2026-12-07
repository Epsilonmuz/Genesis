// A person's brain.
// Three layers of knowing, each inherited or learned differently:
//   instincts  wi   : senses -> intents, genetic (evolves across generations)
//   network    w1,w2 with memory neurons (time constant tau), genetic
//   experience      : learned during life. New lessons land in short-term memory (st) and fade
//                     unless sleep moves them into long-term memory (pl). Five ways to learn:
//                     rewards (policy gradient on eligibility traces), copying a role model,
//                     stories from elders, the god's praise and scolding, and sleep.
//                     Children inherit part of their parents' long-term experience (culture).
// How much is learned depends on age: plasticity is high in childhood and falls in old age.
import { clamp } from './rng.js';

export const NI = 16, NH = 8, NO = 7;
export const IN_NAMES = ['Hunger', 'Tired', 'Carrying', 'Night', 'Food near', 'Wood near', 'Stone near', 'Home near',
  'Tribe needs food', 'Tribe needs wood', 'Tribe needs stone', 'Age', 'Fear', 'Lonely', 'Last reward', 'Holds food'];
export const OUT_NAMES = ['Forage', 'Chop wood', 'Mine', 'Go home', 'Eat', 'Rest', 'Explore'];

const INSTINCT = {
  '0,4': 2.2, '0,0': 0.8, '1,5': 2.0, '2,3': 1.8, '2,0': -0.9, '2,1': -0.9, '2,2': -0.9,
  '3,5': 1.2, '3,3': 0.4, '4,0': 0.6, '5,1': 0.5, '6,2': 0.4, '7,5': 0.2,
  '8,0': 1.2, '9,1': 1.0, '10,2': 0.8, '12,3': 1.5, '12,6': -0.8, '15,4': 0.6,
};
export const instinct = (i, k) => INSTINCT[i + ',' + k] || 0;

const F = (n) => new Float32Array(n);

export class Brain {
  constructor() {
    this.wi = F(NI * NO); this.w1 = F((NI + 1) * NH); this.w2 = F((NH + 1) * NO); this.tau = F(NH).fill(1);
    this.pl = F((NH + 1) * NO); this.st = F((NH + 1) * NO); this.tr = F((NH + 1) * NO);
    this.lr = 0.06; this.cur = 0.5; this.culture = 0.5; this.plast = 1; this.tempBonus = 0;
    this.x = F(NI); this.h = F(NH); this.o = F(NO); this.p = F(NO);
    this.base = 0; this.choice = -1;
    this.learned = 0; this.taught = 0; this.copied = 0; this.told = 0; this.slept = 0;
  }

  setupRandom(r) {
    for (let i = 0; i < NI; i++) for (let k = 0; k < NO; k++)
      this.wi[i * NO + k] = instinct(i, k) * r.range(0.6, 1.4) + r.normal(0, 0.25);
    for (let n = 0; n < this.w1.length; n++) this.w1[n] = r.normal(0, 0.5);
    for (let n = 0; n < this.w2.length; n++) this.w2[n] = r.normal(0, 0.3);
    for (let j = 0; j < NH; j++) this.tau[j] = r.next() < 0.5 ? 1 : r.range(2, 6);
    this.lr = r.range(0.02, 0.12); this.cur = r.next(); this.culture = r.range(0.2, 0.8);
  }

  inherit(a, b, r, mut) {
    const gene = (va, vb, size) => { let v = r.next() < 0.5 ? va : vb; if (r.next() < mut) v += r.normal(0, size); return clamp(v, -5, 5); };
    for (let n = 0; n < this.wi.length; n++) this.wi[n] = gene(a.wi[n], b.wi[n], 0.3);
    for (let n = 0; n < this.w1.length; n++) this.w1[n] = gene(a.w1[n], b.w1[n], 0.4);
    for (let n = 0; n < this.w2.length; n++) this.w2[n] = gene(a.w2[n], b.w2[n], 0.3);
    for (let j = 0; j < NH; j++) {
      let t0 = r.next() < 0.5 ? a.tau[j] : b.tau[j];
      if (r.next() < mut) t0 = clamp(t0 * (r.next() < 0.5 ? 0.7 : 1.4), 1, 10);
      this.tau[j] = t0;
    }
    this.lr = clamp(gene(a.lr, b.lr, 0.02), 0, 0.3);
    this.cur = clamp(gene(a.cur, b.cur, 0.1), 0, 1);
    this.culture = clamp(gene(a.culture, b.culture, 0.1), 0, 1);
    for (let n = 0; n < this.pl.length; n++) this.pl[n] = (a.pl[n] + b.pl[n]) * 0.5 * this.culture;
  }

  think(inp) {
    for (let i = 0; i < NI; i++) this.x[i] = inp[i];
    for (let j = 0; j < NH; j++) {
      let z = this.w1[NI * NH + j];
      for (let i = 0; i < NI; i++) z += this.w1[i * NH + j] * this.x[i];
      this.h[j] += (Math.tanh(z) - this.h[j]) / Math.max(1, this.tau[j]);
    }
    this.policy();
  }

  policy() {
    const temp = 0.45 + 0.8 * this.cur + this.tempBonus;
    let mx = -1e9;
    for (let k = 0; k < NO; k++) {
      let v = this.w2[NH * NO + k] + this.pl[NH * NO + k] + this.st[NH * NO + k];
      for (let i = 0; i < NI; i++) v += this.wi[i * NO + k] * this.x[i];
      for (let j = 0; j < NH; j++) v += (this.w2[j * NO + k] + this.pl[j * NO + k] + this.st[j * NO + k]) * this.h[j];
      this.o[k] = v; mx = Math.max(mx, v / temp);
    }
    let sum = 0;
    for (let k = 0; k < NO; k++) { this.p[k] = Math.exp(this.o[k] / temp - mx); sum += this.p[k]; }
    for (let k = 0; k < NO; k++) this.p[k] /= sum;
  }

  choose(r) {
    const u = r.next(); let acc = 0; this.choice = NO - 1;
    for (let k = 0; k < NO; k++) { acc += this.p[k]; if (u <= acc) { this.choice = k; break; } }
    this.trace();
    return this.choice;
  }

  trace() {
    for (let j = 0; j <= NH; j++) {
      const hj = j < NH ? this.h[j] : 1;
      for (let k = 0; k < NO; k++) {
        const g = (k === this.choice ? 1 : 0) - this.p[k];
        this.tr[j * NO + k] = 0.6 * this.tr[j * NO + k] + hj * g;
      }
    }
  }

  // a whispered idea: done now, judged later by how it turned out, like any choice of their own
  suggest(k) { this.choice = clamp(k, 0, NO - 1); this.trace(); }

  _toward(k, step, counter) {
    for (let j = 0; j <= NH; j++) {
      const hj = j < NH ? this.h[j] : 1;
      for (let kk = 0; kk < NO; kk++) {
        const g = (kk === k ? 1 : 0) - this.p[kk];
        const d = step * hj * g;
        this.st[j * NO + kk] = clamp(this.st[j * NO + kk] + d, -3, 3);
        this[counter] += Math.abs(d);
      }
    }
  }

  // praise (r > 0) or scolding (r < 0) of the last choice, in the current situation
  train(r) {
    if (this.choice < 0) return 0;
    const before = this.p[this.choice];
    this._toward(this.choice, 0.12 * r * Math.max(this.plast, 0.5), 'taught');
    this.policy();
    return this.p[this.choice] - before;
  }

  // watching someone do k here makes k more likely here (observational learning)
  imitate(k, strength) { this._toward(k, 0.05 * strength * this.plast, 'copied'); }

  learn(rw) {
    this.base += 0.05 * (rw - this.base);
    const adv = rw - this.base;
    if (Math.abs(adv) < 1e-4 || this.lr <= 0) return;
    for (let n = 0; n < this.pl.length; n++) {
      const d = this.lr * this.plast * adv * this.tr[n];
      this.st[n] = clamp(this.st[n] + d, -3, 3);
      this.learned += Math.abs(d);
    }
  }

  // stories by the fire: an elder's long-term experience seeps into a young mind
  hear(elder, rate) {
    for (let n = 0; n < this.pl.length; n++) {
      const d = (elder.pl[n] - this.pl[n]) * rate * this.plast;
      this.pl[n] = clamp(this.pl[n] + d, -3, 3);
      this.told += Math.abs(d);
    }
  }

  // in sleep, the day's lessons move from short-term into long-term memory
  sleep(dt) {
    const k = Math.min(1, 0.25 * dt);
    for (let n = 0; n < this.pl.length; n++) {
      const m = this.st[n] * k;
      this.pl[n] = clamp(this.pl[n] + m, -3, 3);
      this.st[n] -= m;
      this.slept += Math.abs(m);
    }
  }

  // awake, unconsolidated lessons slowly fade (about a third in a day without sleep)
  fade(dt) { const f = 1 - 0.006 * dt; for (let n = 0; n < this.st.length; n++) this.st[n] *= f; }

  shortTerm() { let s = 0; for (let n = 0; n < this.st.length; n++) s += Math.abs(this.st[n]); return s; }
  memoryCount() { let c = 0; for (let j = 0; j < NH; j++) if (this.tau[j] > 1.5) c++; return c; }
}
