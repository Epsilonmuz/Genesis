// Sound: ElevenLabs recordings for the world and its work, synthesised chimes for events, music by day and night.
const S = 'assets/sound/';
const FILES = ['ocean', 'wind', 'rain', 'night', 'fire', 'birds', 'chop', 'mine', 'rustle', 'splash', 'thunder', 'bloom', 'rumble', 'hut', 'cheer', 'choir', 'music_day'];
const LOOPS = { ocean: 0, wind: 0, rain: 0, night: 0, fire: 0, birds: 0, music_day: 0 };
const PENTA = [261.63, 293.66, 329.63, 392.0, 440.0, 523.25, 587.33, 659.25, 783.99, 880.0];

export class Audio {
  constructor() {
    this.ctx = null; this.buf = {}; this.loops = {}; this.muted = false; this.musicOn = true;
    this.ready = false; this._beat = 0; this._note = 4; this.plucks = [];
  }

  // browsers only allow sound after the first touch
  async start() {
    if (this.ctx) { if (this.ctx.state !== 'running') await this.ctx.resume(); return; }
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    this.ctx = new AC();
    this.master = this.ctx.createGain(); this.master.gain.value = this.muted ? 0 : 0.9; this.master.connect(this.ctx.destination);
    this.musicBus = this.ctx.createGain(); this.musicBus.gain.value = 1; this.musicBus.connect(this.master);
    this.plucks = PENTA.map((f) => this._pluck(f, 1.6));
    await Promise.all(FILES.map(async (n) => {
      try {
        const r = await fetch(S + n + '.mp3');
        const ab = await r.arrayBuffer();
        this.buf[n] = await new Promise((ok, no) => this.ctx.decodeAudioData(ab, ok, no));
      } catch (e) { /* a missing sound is not fatal */ }
    }));
    for (const n in LOOPS) {
      if (!this.buf[n]) continue;
      const src = this.ctx.createBufferSource(); src.buffer = this.buf[n]; src.loop = true;
      const g = this.ctx.createGain(); g.gain.value = 0;
      src.connect(g); g.connect(n === 'music_day' ? this.musicBus : this.master);
      src.start(0, Math.random() * Math.max(0.1, this.buf[n].duration - 1));
      this.loops[n] = g;
    }
    this.ready = true;
  }

  setMuted(m) { this.muted = m; if (this.master) this.master.gain.setTargetAtTime(m ? 0 : 0.9, this.ctx.currentTime, 0.05); }
  setMusic(on) { this.musicOn = on; if (this.musicBus) this.musicBus.gain.setTargetAtTime(on ? 1 : 0, this.ctx.currentTime, 0.2); }

  _set(n, v) { const g = this.loops[n]; if (g) g.gain.setTargetAtTime(v, this.ctx.currentTime, 0.4); }

  // the soundscape follows the time of day, the weather and how close the camera is
  update(dt, dayk, raining, camDist, fireNear) {
    if (!this.ready) return;
    const near = Math.min(1, Math.max(0, 1 - (camDist - 15) / 110));
    this._set('ocean', 0.12 + 0.2 * near);
    this._set('wind', (0.05 + 0.18 * (1 - near)) * (raining ? 2 : 1));
    this._set('rain', raining ? 0.45 : 0);
    this._set('night', 0.32 * Math.max(0, 1 - dayk * 2));
    this._set('birds', raining ? 0 : 0.18 * Math.max(0, dayk * 1.5 - 0.5) * (0.4 + 0.6 * near));
    this._set('fire', 0.5 * fireNear);
    this._set('music_day', 0.22 * Math.max(0, Math.min(1, dayk * 1.6 - 0.3)));
    // at night a kalimba wanders a pentatonic scale
    if (this.musicOn && dayk < 0.45) {
      this._beat -= dt;
      if (this._beat <= 0) {
        this._beat = 0.75;
        if (Math.random() > 0.55) {
          this._note = Math.max(0, Math.min(9, this._note + [-2, -1, -1, 0, 1, 1, 2][Math.floor(Math.random() * 7)]));
          this._buffer(this.plucks[Math.max(0, this._note - 3)], 0.14, Math.random() < 0.5 ? 0.5 : 1, this.musicBus);
        }
      }
    }
  }

  // a recording, quieter with distance
  play(name, vol = 1, rate = 1) { if (this.ready && this.buf[name]) this._buffer(this.buf[name], vol, rate, this.master); }
  playAt(name, dist, vol = 1, rate = 1) { this.play(name, vol / (1 + Math.max(0, dist) / 14), rate); }

  _buffer(b, vol, rate, bus) {
    const src = this.ctx.createBufferSource(); src.buffer = b; src.playbackRate.value = rate;
    const g = this.ctx.createGain(); g.gain.value = vol;
    src.connect(g); g.connect(bus); src.start();
  }

  _pluck(f, sec) {
    // Karplus-Strong: noise in a short delay line that loses its brightness as it rings
    const sr = this.ctx.sampleRate, n = Math.floor(sec * sr), b = this.ctx.createBuffer(1, n, sr), d = b.getChannelData(0);
    const L = Math.max(2, Math.floor(sr / f)), line = new Float32Array(L);
    for (let i = 0; i < L; i++) line[i] = Math.random() * 1.2 - 0.6;
    let idx = 0;
    for (let i = 0; i < n; i++) { const nx = (idx + 1) % L; const v = 0.5 * (line[idx] + line[nx]) * 0.996; d[i] = line[idx] * 0.7 + 0.3 * Math.sin(2 * Math.PI * f * i / sr) * Math.exp(-3 * i / sr); line[idx] = v; idx = nx; }
    return b;
  }

  // synthesised chimes for events
  chime(kind) {
    if (!this.ready) return;
    const t = this.ctx.currentTime;
    const bell = (f, at, vol, dec) => {
      for (const [m, a] of [[1, 1], [2.76, 0.35], [5.4, 0.12]]) {
        const o = this.ctx.createOscillator(), g = this.ctx.createGain();
        o.frequency.value = f * m; o.type = 'sine';
        g.gain.setValueAtTime(0, t + at); g.gain.linearRampToValueAtTime(vol * a, t + at + 0.01); g.gain.exponentialRampToValueAtTime(0.0001, t + at + dec / m);
        o.connect(g); g.connect(this.master); o.start(t + at); o.stop(t + at + dec + 0.1);
      }
    };
    const seq = {
      click: [[1800, 0, 0.05, 0.08]], born: [[659.25, 0, 0.12, 1.2], [880, 0.16, 0.12, 1.2]], milestone: [[880, 0, 0.08, 1], [1108.7, 0.1, 0.07, 1]],
      discover: [[523.25, 0, 0.12, 1.4], [659.25, 0.13, 0.12, 1.4], [783.99, 0.26, 0.12, 1.4], [1046.5, 0.39, 0.13, 1.8]],
      goal: [[523.25, 0, 0.1, 2], [659.25, 0, 0.1, 2], [783.99, 0, 0.1, 2], [1046.5, 0.4, 0.1, 2], [1318.5, 0.48, 0.09, 2]],
      praise: [[880, 0, 0.11, 0.9], [1108.7, 0.07, 0.11, 0.9], [1318.5, 0.14, 0.11, 0.9]],
      bless: [[659.25, 0, 0.1, 1.4], [987.77, 0.1, 0.09, 1.4], [1318.5, 0.2, 0.08, 1.4]],
      answered: [[523.25, 0, 0.1, 1.6], [659.25, 0.06, 0.1, 1.6], [783.99, 0.12, 0.1, 1.6], [1046.5, 0.18, 0.1, 1.8]],
      whisper: [[1567.98, 0.1, 0.05, 1.2]], love: [[587.33, 0, 0.1, 1.5], [739.99, 0.15, 0.1, 1.5], [880, 0.3, 0.1, 1.8]],
    };
    if (seq[kind]) { for (const [f, at, v, d] of seq[kind]) bell(f, at, v, d); return; }
    if (kind === 'scold' || kind === 'deny' || kind === 'death') {
      const o = this.ctx.createOscillator(), g = this.ctx.createGain();
      o.type = kind === 'scold' ? 'triangle' : 'sine';
      const f0 = kind === 'death' ? 196 : kind === 'deny' ? 180 : 220;
      o.frequency.setValueAtTime(f0, t); o.frequency.linearRampToValueAtTime(f0 * 0.55, t + (kind === 'death' ? 1.4 : 0.4));
      g.gain.setValueAtTime(0.0001, t); g.gain.linearRampToValueAtTime(kind === 'death' ? 0.08 : 0.12, t + 0.03); g.gain.exponentialRampToValueAtTime(0.0001, t + (kind === 'death' ? 1.6 : 0.5));
      o.connect(g); g.connect(this.master); o.start(t); o.stop(t + 1.8);
    }
  }
}
