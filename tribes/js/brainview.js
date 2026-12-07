// Draws a person's brain live: 16 senses -> 8 neurons (dashed ring = memory) -> 7 intents.
// Mint lines are positive, coral negative; gold lines are what this person learned in life.
// Tap a neuron to read what it responds to (correlation with each sense over the last few minutes).
import { NI, NH, NO, IN_NAMES, OUT_NAMES } from './brain.js';

export class BrainView {
  constructor(canvas, onRead) {
    this.c = canvas; this.g = canvas.getContext('2d'); this.person = null; this.sim = null; this.sel = -1; this.onRead = onRead;
    canvas.addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      const r = canvas.getBoundingClientRect();
      const x = (e.clientX - r.left) * (canvas.width / r.width), y = (e.clientY - r.top) * (canvas.height / r.height);
      let best = -1, bd = 34;
      for (let j = 0; j < NH; j++) { const p = this.ph(j), d = Math.hypot(p[0] - x, p[1] - y); if (d < bd) { bd = d; best = j; } }
      this.sel = best;
      this.read();
    });
  }
  pi(i) { return [150, 24 + i * (this.c.height - 48) / (NI - 1)]; }
  ph(j) { return [this.c.width * 0.53, 44 + j * (this.c.height - 88) / (NH - 1)]; }
  po(k) { return [this.c.width - 170, 40 + k * (this.c.height - 80) / (NO - 1)]; }

  read() {
    const pp = this.person, sim = this.sim, j = this.sel;
    if (j < 0 || !pp) { this.onRead(''); return; }
    const X = sim.watchX, H = sim.watchH, n = X.length, tau = pp.brain.tau[j];
    const head = `Neuron ${j + 1}` + (tau > 1.5 ? ` · memory τ ${tau.toFixed(1)}` : '');
    if (n < 20) { this.onRead(head + ': listening… keep this person selected.'); return; }
    let my = 0, yy = 0;
    for (let r = 0; r < n; r++) { my += H[r][j]; yy += H[r][j] ** 2; }
    my /= n;
    const sy = Math.sqrt(Math.max(1e-9, yy / n - my * my));
    if (sy < 0.02) { this.onRead(head + ': almost silent in this life.'); return; }
    const found = [];
    for (let i = 0; i < NI; i++) {
      let mx = 0, xx = 0, xy = 0;
      for (let r = 0; r < n; r++) { const x = X[r][i], y = H[r][j]; mx += x; xx += x * x; xy += x * y; }
      mx /= n;
      const sx = Math.sqrt(Math.max(1e-9, xx / n - mx * mx));
      if (sx < 0.03) continue;
      const c = (xy / n - mx * my) / (sx * sy);
      if (Math.abs(c) >= 0.3) found.push([Math.abs(c), i, c]);
    }
    found.sort((a, b) => b[0] - a[0]);
    this.onRead(found.length ? head + ' fires with ' + found.slice(0, 3).map((f) => `${f[2] > 0 ? 'high' : 'low'} ${IN_NAMES[f[1]].toLowerCase()} (r ${f[2] >= 0 ? '+' : ''}${f[2].toFixed(2)})`).join(', ')
      : head + ': no single cause, it mixes many senses.');
  }

  draw() {
    const g = this.g, pp = this.person, W = this.c.width, H = this.c.height;
    g.clearRect(0, 0, W, H);
    if (!pp) return;
    const b = pp.brain;
    const line = (a, c, col, w) => { g.strokeStyle = col; g.lineWidth = w; g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(c[0], c[1]); g.stroke(); };
    for (let j = 0; j < NH; j++) for (let i = 0; i < NI; i++) {
      const w = b.w1[i * NH + j];
      if (Math.abs(w) < 0.6) continue;
      const a = 0.08 + 0.5 * Math.abs(b.x[i]);
      line(this.pi(i), this.ph(j), w > 0 ? `rgba(126,233,209,${a})` : `rgba(255,138,138,${a})`, Math.min(4, Math.abs(w) * 1.4));
    }
    for (let k = 0; k < NO; k++) for (let j = 0; j < NH; j++) {
      const w = b.w2[j * NO + k], l = b.pl[j * NO + k] + b.st[j * NO + k];
      if (Math.abs(w) > 0.4) { const a = 0.1 + 0.5 * Math.abs(b.h[j]); line(this.ph(j), this.po(k), w > 0 ? `rgba(126,233,209,${a})` : `rgba(255,138,138,${a})`, Math.min(4, Math.abs(w) * 1.5)); }
      if (Math.abs(l) > 0.15) { const p1 = this.ph(j), p2 = this.po(k); line([p1[0], p1[1] + 3], [p2[0], p2[1] + 3], `rgba(255,213,138,${Math.min(0.95, 0.25 + Math.abs(l) * 0.4)})`, 2.2); }
    }
    g.font = '17px -apple-system, Segoe UI, sans-serif';
    g.textBaseline = 'middle';
    for (let i = 0; i < NI; i++) {
      const v = b.x[i], p = this.pi(i);
      g.fillStyle = `rgb(${Math.round(60 + 150 * v)},${Math.round(150 + 80 * v)},180)`;
      g.beginPath(); g.arc(p[0], p[1], 7, 0, 6.283); g.fill();
      g.fillStyle = '#b8c8d4'; g.textAlign = 'right'; g.fillText(IN_NAMES[i], p[0] - 14, p[1]);
    }
    for (let j = 0; j < NH; j++) {
      const v = b.h[j], p = this.ph(j), col = v >= 0 ? [126, 233, 209] : [255, 138, 138];
      g.fillStyle = `rgba(${col},${0.15 + 0.6 * Math.abs(v)})`;
      g.beginPath(); g.arc(p[0], p[1], 16, 0, 6.283); g.fill();
      g.strokeStyle = `rgb(${col})`; g.lineWidth = 2.4; g.beginPath(); g.arc(p[0], p[1], 13, 0, 6.283); g.stroke();
      if (b.tau[j] > 1.5) { g.setLineDash([5, 5]); g.strokeStyle = '#bba4ff'; g.beginPath(); g.arc(p[0], p[1], 21, 0, 6.283); g.stroke(); g.setLineDash([]); }
      if (j === this.sel) { g.strokeStyle = '#fff'; g.lineWidth = 3; g.beginPath(); g.arc(p[0], p[1], 27, 0, 6.283); g.stroke(); }
    }
    for (let k = 0; k < NO; k++) {
      const pv = b.p[k], p = this.po(k), on = k === pp.intent;
      g.fillStyle = on ? `rgba(255,213,138,${0.3 + 0.7 * pv})` : `rgba(160,195,215,${0.2 + 0.6 * pv})`;
      g.beginPath(); g.arc(p[0], p[1], 9 + 12 * pv, 0, 6.283); g.fill();
      g.fillStyle = on ? '#ffe7b8' : '#c7d6e0'; g.textAlign = 'left';
      g.fillText(`${OUT_NAMES[k]} ${Math.round(pv * 100)}%`, p[0] + 24, p[1]);
    }
  }
}
