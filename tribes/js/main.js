// Genesis Tribes: the game. Ties the simulation, the 3D world, the people, sound and the interface together.
import * as THREE from 'three';
import { Sim, DAY, INTENTS, COST, GOALS, RES_NAMES, SKILL_NAMES } from './sim.js';
import { World } from './world.js';
import { Assets, IslandView, PeopleView } from './models.js';
import { Effects } from './fx.js';
import { Audio } from './audio.js';
import { BrainView } from './brainview.js';

const $ = (id) => document.getElementById(id);
const showError = (msg) => { const e = $('error'); e.hidden = false; e.textContent = 'Something went wrong: ' + msg; };
window.addEventListener('error', (e) => showError(e.message + (e.filename ? ` (${e.filename.split('/').pop()}:${e.lineno})` : '')));
window.addEventListener('unhandledrejection', (e) => showError(String(e.reason && e.reason.message || e.reason)));

const params = new URLSearchParams(location.search);
const phone = Math.min(screen.width, screen.height) < 820 || /iPhone|Android/i.test(navigator.userAgent);
let qname = params.get('q') || localStorage.getItem('tribes.q2') || 'high';

const sim = new Sim();
const seed = parseInt(params.get('seed'), 10) || (Date.now() % 100000);
sim.generate(seed);
sim.time = DAY * 0.1; // begin in the early morning
console.log('island seed', seed);

const world = new World($('view'), sim, qname);
const assets = new Assets();
const audio = new Audio();
let island, people, fx;

// ---------------------------------------------------------------- camera
const cam = { target: new THREE.Vector3(sim.tribes[0].cx, 0, sim.tribes[0].cz), yaw: 0.6, pitch: 0.74, dist: 120, goal: 44, intro: true, follow: false };
function placeCamera(dt) {
  const sel = selected();
  if (cam.follow && sel) cam.target.lerp(new THREE.Vector3(sel.x, 0, sel.z), Math.min(1, dt * 4));
  if (cam.intro) { cam.yaw += dt * 0.04; cam.dist += (cam.goal - cam.dist) * Math.min(1, dt * 0.9); }
  cam.target.y = Math.max(0, sim.heightAt(cam.target.x, cam.target.z));
  const sheet = !$('person').hidden && innerWidth < 820;
  const off = new THREE.Vector3(Math.cos(cam.pitch) * Math.sin(cam.yaw), Math.sin(cam.pitch), Math.cos(cam.pitch) * Math.cos(cam.yaw)).multiplyScalar(cam.dist);
  world.camera.position.copy(cam.target).add(off);
  const floor = sim.heightAt(world.camera.position.x, world.camera.position.z) + 1.5;
  if (world.camera.position.y < floor) world.camera.position.y = floor;
  world.camera.lookAt(cam.target);
  // with the person sheet open on a phone, shift the view so the person sits in the upper half
  world.camera.setViewOffset(innerWidth, innerHeight, 0, sheet ? innerHeight * 0.22 : 0, innerWidth, innerHeight);
}

// ---------------------------------------------------------------- input: drag to pan, pinch to zoom, twist to turn
const pointers = new Map();
let gesture = null;
const canvas = $('view');
canvas.addEventListener('pointerdown', (e) => {
  canvas.setPointerCapture(e.pointerId);
  pointers.set(e.pointerId, { x: e.clientX, y: e.clientY, x0: e.clientX, y0: e.clientY, t0: performance.now(), button: e.button });
  cam.intro = false;
  audio.start();
  gesture = null;
});
canvas.addEventListener('pointermove', (e) => {
  const p = pointers.get(e.pointerId);
  if (!p) return;
  const dx = e.clientX - p.x, dy = e.clientY - p.y;
  if (pointers.size === 1) {
    if (p.button === 2 || e.shiftKey) { cam.yaw -= dx * 0.006; cam.pitch = Math.min(1.45, Math.max(0.25, cam.pitch + dy * 0.004)); }
    else {
      // the ground follows the finger
      const s = cam.dist * 0.0021;
      const fx = -Math.sin(cam.yaw), fz = -Math.cos(cam.yaw), rx = Math.cos(cam.yaw), rz = -Math.sin(cam.yaw);
      cam.target.x += -rx * dx * s + fx * dy * s;
      cam.target.z += -rz * dx * s + fz * dy * s;
      cam.follow = false;
    }
  } else if (pointers.size === 2) {
    const [a, b] = [...pointers.values()];
    const before = { d: Math.hypot(a.x - b.x, a.y - b.y), ang: Math.atan2(b.y - a.y, b.x - a.x) };
    p.x = e.clientX; p.y = e.clientY;
    const [a2, b2] = [...pointers.values()];
    const d = Math.hypot(a2.x - b2.x, a2.y - b2.y), ang = Math.atan2(b2.y - a2.y, b2.x - a2.x);
    if (before.d > 10) cam.dist = Math.min(150, Math.max(8, cam.dist * before.d / d));
    let da = ang - before.ang; da = Math.atan2(Math.sin(da), Math.cos(da));
    cam.yaw -= da;
    return;
  }
  p.x = e.clientX; p.y = e.clientY;
  cam.target.x = Math.min(110, Math.max(-14, cam.target.x)); cam.target.z = Math.min(110, Math.max(-14, cam.target.z));
});
const endPointer = (e) => {
  const p = pointers.get(e.pointerId);
  if (!p) return;
  pointers.delete(e.pointerId);
  const moved = Math.hypot(e.clientX - p.x0, e.clientY - p.y0);
  if (moved < 9 && performance.now() - p.t0 < 450 && pointers.size === 0 && p.button !== 2) tap(e.clientX, e.clientY);
};
canvas.addEventListener('pointerup', endPointer);
canvas.addEventListener('pointercancel', (e) => pointers.delete(e.pointerId));
canvas.addEventListener('contextmenu', (e) => e.preventDefault());
canvas.addEventListener('wheel', (e) => { e.preventDefault(); cam.dist = Math.min(140, Math.max(7, cam.dist * Math.exp(e.deltaY * 0.0012))); cam.intro = false; }, { passive: false });
window.addEventListener('keydown', (e) => {
  if (e.key === ' ') { setSpeed(speed > 0 ? 0 : lastSpeed); e.preventDefault(); }
  if (e.key === 'Escape') select(-1);
});

const ray = new THREE.Raycaster();
function groundAt(x, y) {
  const v = new THREE.Vector2((x / innerWidth) * 2 - 1, -(y / innerHeight) * 2 + 1);
  ray.setFromCamera(v, world.camera);
  const hit = ray.intersectObject(world.terrain, false)[0];
  return hit ? hit.point : null;
}

function tap(x, y) {
  if (tool === 'select') {
    // the person nearest to the tap on screen
    let best = null, bd = 34;
    const v = new THREE.Vector3();
    for (const pp of sim.people) {
      if (!pp.alive) continue;
      v.set(pp.x, sim.heightAt(pp.x, pp.z) + 0.8, pp.z).project(world.camera);
      if (v.z > 1) continue;
      const sx = (v.x + 1) / 2 * innerWidth, sy = (1 - v.y) / 2 * innerHeight;
      const d = Math.hypot(sx - x, sy - y);
      if (d < bd) { bd = d; best = pp; }
    }
    select(best ? best.id : -1);
    return;
  }
  const g = groundAt(x, y);
  if (!g) return;
  banner(sim.power(tool, g.x, g.z));
}

// ---------------------------------------------------------------- selection
let selId = -1;
const selected = () => { const p = sim.person(selId); return p && p.alive ? p : null; };
const ring = new THREE.Mesh(new THREE.RingGeometry(0.55, 0.7, 40).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0xffd58a, transparent: true, opacity: 0.9, depthWrite: false }));
ring.visible = false;
world.scene.add(ring);
let brainView;
function select(id) {
  selId = id;
  sim.watchId = id; sim.watchX = []; sim.watchH = [];
  $('person').hidden = id < 0;
  document.body.classList.toggle('inspecting', id >= 0);
  $('whispers').hidden = true;
  if (id >= 0) { sim.completeGoal('look'); cam.follow = true; audio.chime('click'); brainView.sel = -1; $('pReader').textContent = ''; }
  else cam.follow = false;
  updatePerson(true);
}

// ---------------------------------------------------------------- tools and speed
let tool = 'select', speed = 1, lastSpeed = 1;
document.querySelectorAll('.tool').forEach((b) => b.addEventListener('click', () => {
  audio.start(); audio.chime('click');
  const id = b.dataset.tool;
  if (id === 'rain') { banner(sim.power('rain', cam.target.x, cam.target.z)); return; }
  tool = id;
  document.querySelectorAll('.tool').forEach((x) => x.classList.toggle('on', x === b));
  if (id !== 'select') banner(`Tap the island to use ${b.textContent.replace(/[0-9]/g, '').trim()} (${COST[id]} faith)`);
}));
function setSpeed(v) {
  speed = v; if (v > 0) lastSpeed = v;
  $('btnPause').classList.toggle('on', v === 0);
  $('btnPause').textContent = v === 0 ? '▶' : '❚❚';
  $('btnSpeed').textContent = lastSpeed + '×';
}
$('btnPause').onclick = () => { audio.start(); setSpeed(speed > 0 ? 0 : lastSpeed); };
$('btnSpeed').onclick = () => { audio.start(); setSpeed(lastSpeed === 1 ? 3 : lastSpeed === 3 ? 10 : 1); };

// ---------------------------------------------------------------- the person panel
$('pClose').onclick = () => select(-1);
$('bPraise').onclick = () => { const p = selected(); if (p) { banner(sim.praise(p, 1)); updatePerson(true); } };
$('bScold').onclick = () => { const p = selected(); if (p) { banner(sim.praise(p, -1)); updatePerson(true); } };
$('bWhisper').onclick = () => { $('whispers').hidden = !$('whispers').hidden; };
$('whispers').innerHTML = INTENTS.map((n, k) => `<button data-k="${k}">${n}</button>`).join('');
$('whispers').addEventListener('click', (e) => {
  const k = e.target.dataset && e.target.dataset.k; const p = selected();
  if (k === undefined || !p) return;
  banner(sim.whisper(p, +k)); $('whispers').hidden = true; updatePerson(true);
});
$('bBless').onclick = () => { const p = selected(); if (p) { banner(sim.bless(p)); updatePerson(true); } };
$('bFollow').onclick = () => {
  const p = selected(); if (!p) return;
  if (sim.followed === p.id) { sim.follow(null); banner(`You stop following ${p.name}.`); }
  else { banner(sim.follow(p)); cam.follow = true; }
  updatePerson(true);
};
$('bCamera').onclick = () => { cam.follow = !cam.follow; };
['person', 'top', 'tools', 'prayers', 'modal'].forEach((id) => $(id).addEventListener('pointerdown', (e) => { e.stopPropagation(); audio.start(); }));

let storyLen = -1;
function updatePerson(force) {
  const pp = selected();
  if (!pp) { if (selId >= 0 && !force) select(-1); return; }
  const t = sim.tribes[pp.tribe];
  $('pName').textContent = pp.name;
  $('pName').style.color = t.color;
  $('pSub').textContent = `${t.name} · ${sim.stageName(pp)} · day ${pp.age.toFixed(1)} of about ${Math.round(pp.life)} · generation ${pp.gen}`;
  $('pHunger').style.width = pp.hunger * 100 + '%';
  $('pEnergy').style.width = pp.energy * 100 + '%';
  $('pMood').style.width = (pp.mood + 1) * 50 + '%';
  const fam = [];
  const pa = sim.person(pp.partner);
  if (pa) fam.push('partner ' + pa.name);
  if (pp.kids) fam.push(pp.kids + (pp.kids === 1 ? ' child' : ' children'));
  if (pp.grandkids) fam.push(pp.grandkids + ' grandchildren');
  const bf = sim.bestFriend(pp);
  if (bf) fam.push('best friend ' + bf.name);
  let mood = pp.mood > 0.25 ? 'happy' : pp.mood < -0.2 ? 'sad' : 'content';
  if (pp.grief > 0.3) mood = 'grieving'; else if (pp.lonely > 0.6) mood = 'lonely';
  const role = sim.person(pp.role);
  $('pLife').innerHTML = `<div>${cap(sim.traitsText(pp))} · feels <b>${mood}</b></div><div class="tags">${fam.length ? cap(fam.join(', ')) : 'No family of their own yet'}${role && sim.stage(pp) <= 2 ? ' · learns by copying ' + role.name : ''}</div>`;
  $('bFollow').textContent = sim.followed === pp.id ? 'Following ✓' : 'Follow life';
  $('bFollow').classList.toggle('on', sim.followed === pp.id);
  $('bCamera').classList.toggle('on', cam.follow);
  const b = pp.brain;
  $('pLearn').innerHTML = [['by doing', b.learned], ['by copying', b.copied], ['from stories', b.told], ['from you', b.taught], ['kept by sleep', b.slept], ['to sleep on', b.shortTerm()]]
    .map(([n, v]) => `<div><b>${v.toFixed(1)}</b>${n}</div>`).join('');
  if (force || pp.story.length !== storyLen) {
    storyLen = pp.story.length;
    $('pStory').innerHTML = pp.story.slice().reverse().map((m) => `<li><span>day ${m.age.toFixed(1)}</span>${m.text}</li>`).join('');
  }
  $('pDoing').textContent = `Doing: ${INTENTS[pp.intent]}${pp.carryA > 0 ? ` (carrying ${pp.carryA.toFixed(1)} ${RES_NAMES[pp.carryT].toLowerCase()})` : ''} · skills ${SKILL_NAMES.map((n, i) => n + ' ' + Math.round(pp.skills[i] * 100) + '%').join(', ')}`;
  brainView.person = pp; brainView.sim = sim;
}
const cap = (s) => s.charAt(0).toUpperCase() + s.slice(1);

// ---------------------------------------------------------------- top bar, feed, prayers, goals
let bannerT = 0;
function banner(text) { if (!text) return; const b = $('banner'); b.textContent = text; b.classList.add('show'); bannerT = 4; }
let feedSeen = 0;
function updateHud() {
  const ph = sim.phase(), hr = Math.floor(ph < 0.8 ? 6 + ph / 0.8 * 13.5 : (19.5 + (ph - 0.8) / 0.2 * 10.5) % 24);
  $('clock').textContent = `Day ${sim.day()} · ${String(hr).padStart(2, '0')}:00`;
  $('faith').innerHTML = `<b>✦</b> ${Math.floor(sim.faith)}`;
  $('tribes').innerHTML = sim.tribes.map((t) => {
    const n = sim.aliveIn(t.id).length;
    return `<span class="tr glass"><i style="background:${t.color}"></i><b>${sim.shortName(t.id)}</b> ${n}<span>🍓${Math.floor(t.stock[0])} 🪵${Math.floor(t.stock[1])}</span></span>`;
  }).join('');
  const ng = sim.nextGoal();
  $('goal').innerHTML = ng ? `<em>${sim.goals.size}/${GOALS.length}</em>${ng}` : `<em>✓</em>All goals reached`;
  document.querySelectorAll('.tool').forEach((b) => b.classList.toggle('poor', sim.faith < (COST[b.dataset.tool] || 0)));
  // the latest events
  if (sim.eventTotal !== feedSeen) {
    feedSeen = sim.eventTotal;
    const n = innerWidth < 820 ? 2 : 4;
    $('feed').innerHTML = sim.events.slice(-n).map((e) => `<div style="color:${e.tribe >= 0 ? sim.tribes[e.tribe].color : '#e8f0f6'}">${e.text}</div>`).join('');
  }
  $('feed').hidden = !$('person').hidden && innerWidth < 820;
  // prayers you can answer
  $('prayers').hidden = !$('person').hidden && innerWidth < 820;
  $('prayers').innerHTML = sim.prayers.map((pr, i) => `<button class="glass" data-i="${i}"><span style="color:${sim.tribes[pr.tribe].color}">The ${sim.shortName(pr.tribe)}</span> pray for ${pr.kindName}<span class="t">${Math.max(0, Math.round(pr.until - sim.time))}s</span></button>`).join('');
}
$('prayers').addEventListener('click', (e) => {
  const btn = e.target.closest('button'); if (!btn) return;
  const pr = sim.prayers[+btn.dataset.i]; if (!pr) return;
  const t = sim.tribes[pr.tribe];
  cam.target.set(t.cx, 0, t.cz); cam.dist = Math.min(cam.dist, 34); cam.follow = false; cam.intro = false;
  if (['food', 'forest', 'stone'].includes(pr.kind)) { document.querySelector(`.tool[data-tool="${pr.kind}"]`).click(); banner(`Tap near the ${sim.shortName(pr.tribe)}'s camp to answer.`); }
  else if (pr.kind === 'rain') banner('Press Rain to answer.');
  else { document.querySelector('.tool[data-tool="select"]').click(); banner(pr.kind === 'bless' ? `Tap one of the ${sim.shortName(pr.tribe)}, then Bless.` : `Tap one of the ${sim.shortName(pr.tribe)} while they work, then Praise.`); }
});

function modal(title, html, buttons) {
  $('mTitle').textContent = title; $('mBody').innerHTML = html;
  $('mButtons').innerHTML = '';
  for (const [label, fn] of buttons) { const b = document.createElement('button'); b.className = 'act'; b.textContent = label; b.onclick = () => { fn && fn(); if (!fn || fn.close !== false) $('modal').hidden = true; }; $('mButtons').appendChild(b); }
  $('modal').hidden = false;
}
$('goal').onclick = () => modal('Goals', '<ul class="goals">' + GOALS.map((g) => `<li class="${sim.goals.has(g.id) ? 'done' : ''}">${g.text}</li>`).join('') + '</ul><p class="muted small">Each goal gives 10 faith. Answered prayers give 15. A growing people slowly gives more.</p>', [['Close']]);
$('btnSettings').onclick = () => {
  const seg = Object.keys({ high: 1, medium: 1, low: 1 }).map((q) => `<button data-q="${q}" class="${q === world.qname ? 'on' : ''}">${q[0].toUpperCase() + q.slice(1)}</button>`).join('');
  modal('Settings', `<div class="muted small">Graphics</div><div class="seg" id="segQ">${seg}</div>
    <div class="muted small">Sound</div><div class="seg" id="segS"><button data-s="on" class="${audio.muted ? '' : 'on'}">On</button><button data-s="off" class="${audio.muted ? 'on' : ''}">Off</button></div>
    <div class="muted small">Music</div><div class="seg" id="segM"><button data-m="on" class="${audio.musicOn ? 'on' : ''}">On</button><button data-m="off" class="${audio.musicOn ? '' : 'on'}">Off</button></div>
    <p class="muted small">Island ${seed}. Add ?seed=${seed} to the address to play this island again.</p>`, [['Done']]);
  $('segQ').onclick = (e) => { const q = e.target.dataset.q; if (!q) return; world.setQuality(q); localStorage.setItem('tribes.q2', q); $('segQ').querySelectorAll('button').forEach((b) => b.classList.toggle('on', b.dataset.q === q)); };
  $('segS').onclick = (e) => { const s = e.target.dataset.s; if (!s) return; audio.setMuted(s === 'off'); $('segS').querySelectorAll('button').forEach((b) => b.classList.toggle('on', b === e.target)); };
  $('segM').onclick = (e) => { const m = e.target.dataset.m; if (!m) return; audio.setMusic(m === 'on'); $('segM').querySelectorAll('button').forEach((b) => b.classList.toggle('on', b === e.target)); };
};

// ---------------------------------------------------------------- what the simulation says
function drainCues() {
  const now = world.time;
  for (const c of sim.sfx) {
    const hasPos = c.x >= 0;
    const pos = hasPos ? new THREE.Vector3(c.x, sim.heightAt(c.x, c.z), c.z) : cam.target;
    const d = hasPos ? Math.hypot(c.x - cam.target.x, c.z - cam.target.z) : 0;
    switch (c.k) {
      case 'food': audio.playAt('bloom', d, 0.8); fx.sparkle(pos.x, pos.y, pos.z, [1, 0.4, 0.55]); break;
      case 'forest': audio.playAt('bloom', d, 0.8, 0.8); fx.sparkle(pos.x, pos.y, pos.z, [0.5, 1, 0.5]); break;
      case 'stone': audio.playAt('rumble', d, 1); break;
      case 'rain': audio.play('rumble', 0.4, 0.6); break;
      case 'lightning': audio.play('thunder', 1, 0.9 + Math.random() * 0.2); fx.lightning(pos.x, pos.y, pos.z); world.flash = 1; break;
      case 'born': audio.chime('born'); break;
      case 'death': if (d < 30) audio.chime('death'); break;
      case 'discover': audio.chime('discover'); break;
      case 'hut': audio.playAt('hut', d, 1); break;
      case 'prayer': audio.play('choir', 0.35); break;
      case 'answered': audio.chime('answered'); audio.play('cheer', 0.35); fx.sparkle(pos.x, pos.y, pos.z, [1, 0.85, 0.4], 60); people.cheerNear(pos.x, pos.z, 2.5, now); break;
      case 'forgotten': audio.chime('death'); break;
      case 'goal': audio.chime('goal'); audio.play('cheer', 0.2); break;
      case 'praise': audio.chime('praise'); fx.sparkle(pos.x, pos.y, pos.z, [1, 0.9, 0.5]); if (selId >= 0) people.cheer.set(selId, now + 1.8); break;
      case 'scold': audio.chime('scold'); fx.sparkle(pos.x, pos.y, pos.z, [0.5, 0.35, 0.8], 18); break;
      case 'whisper': audio.chime('whisper'); break;
      case 'bless': audio.chime('bless'); fx.sparkle(pos.x, pos.y, pos.z, [0.6, 1, 0.8]); break;
      case 'deny': audio.chime('deny'); break;
      case 'milestone': audio.chime('milestone'); fx.sparkle(pos.x, pos.y, pos.z, [0.6, 0.85, 1], 24); break;
      case 'love': if (d < 40) { audio.chime('love'); fx.sparkle(pos.x, pos.y, pos.z, [1, 0.5, 0.7], 30); } break;
    }
  }
  sim.sfx.length = 0;
  while (sim.lifeFeed.length) {
    const m = sim.lifeFeed.shift();
    if (m.epitaph) {
      const dead = sim.person(m.who);
      const kids = sim.people.filter((q) => q.alive && dead && (q.mom === dead.id || q.dad === dead.id));
      audio.play('choir', 0.4);
      modal('A life has ended', `<p>${m.epitaph}</p>` + (dead ? '<ol class="story">' + dead.story.slice(-8).reverse().map((s) => `<li><span>day ${s.age.toFixed(1)}</span>${s.text}</li>`).join('') + '</ol>' : ''),
        kids.length ? [[`Follow ${kids[0].name}`, () => { sim.follow(kids[0]); select(kids[0].id); banner(`You follow ${kids[0].name}, child of ${dead.name}.`); }], ['Close']] : [['Close']]);
    } else banner(m.text);
  }
}

// the sound of work near what you are looking at
let workT = 0;
function workSounds(dt) {
  workT -= dt;
  if (workT > 0 || speed === 0) return;
  workT = (0.25 + Math.random() * 0.3) / Math.min(speed, 3);
  const near = sim.people.filter((p) => p.alive && p.working && p.target >= 0 && Math.abs(p.x - cam.target.x) < 30 && Math.abs(p.z - cam.target.z) < 30);
  if (!near.length) return;
  const w = near[Math.floor(Math.random() * near.length)], t = sim.nodes[w.target].t;
  const name = t === 1 ? 'chop' : t === 2 || t === 3 ? 'mine' : t === 4 ? 'splash' : 'rustle';
  audio.playAt(name, Math.hypot(w.x - cam.target.x, w.z - cam.target.z) * (cam.dist / 25), 0.7, 0.9 + Math.random() * 0.22);
}

// ---------------------------------------------------------------- the loop
let acc = 0, hudT = 0, resT = 0, last = performance.now(), fpsT = 0, frames = 0, downgraded = false;
function frame(now) {
  requestAnimationFrame(frame);
  const dt = Math.min(0.1, (now - last) / 1000);
  last = now;
  acc += dt * speed;
  let steps = 0;
  while (acc >= 0.1 && steps < 30) { sim.step(0.1); acc -= 0.1; steps++; }
  if (steps >= 30) acc = 0;
  const raining = sim.time < sim.rainUntil;
  placeCamera(dt);
  world.updateDay(sim.phase(), raining, cam.target, dt, cam.dist);
  world.setLens(cam.dist, !$('person').hidden && innerWidth < 820);
  island.update(dt, speed, world.dayk, raining, world.time, cam.target);
  people.update(dt, speed, world.time);
  fx.update(dt, sim, cam.target, world.time, speed);
  resT += dt;
  if (resT > 0.5 || sim.nodesDirty) { resT = 0; if (sim.nodesDirty) island.syncResources(); }
  if (sim.hutsDirty) island.syncHuts();
  const sel = selected();
  ring.visible = !!sel;
  if (sel) { ring.position.set(sel.x, sim.heightAt(sel.x, sel.z) + 0.06, sel.z); ring.material.opacity = 0.65 + 0.3 * Math.sin(world.time * 4); }
  drainCues();
  workSounds(dt);
  let fireNear = 0;
  for (const t of sim.tribes) if (t.tech.has('fire')) fireNear = Math.max(fireNear, Math.max(0, 1 - Math.hypot(t.cx - cam.target.x, t.cz - cam.target.z) / 18) * Math.max(0, 1 - (cam.dist - 10) / 60));
  audio.update(dt, world.dayk, raining, cam.dist, fireNear);
  hudT += dt;
  if (hudT > 0.25) { hudT = 0; updateHud(); updatePerson(false); }
  if (sel && !$('person').hidden) brainView.draw();
  if (bannerT > 0) { bannerT -= dt; if (bannerT <= 0) $('banner').classList.remove('show'); }
  world.render(dt);
  // keep it smooth: step the graphics down once if this device struggles
  fpsT += dt; frames++;
  if (fpsT > 5) {
    const fps = frames / fpsT; fpsT = 0; frames = 0;
    if (!downgraded && fps < 26 && world.qname !== 'low' && !params.get('q')) {
      downgraded = true;
      const q = world.qname === 'high' ? 'medium' : 'low';
      world.setQuality(q);
      console.log('graphics lowered to', q, 'at', fps.toFixed(1), 'fps');
    }
    window.__fps = fps;
  }
}

window.addEventListener('resize', () => { world.resize(); if (fx) fx.setScale(world.renderer.domElement.height); });

async function boot() {
  await assets.load((f) => { $('loadbar').style.width = Math.round(f * 70) + '%'; $('loadtext').textContent = 'Bringing the people to life…'; });
  $('loadtext').textContent = 'Growing the island…'; $('loadbar').style.width = '85%';
  await new Promise((r) => setTimeout(r, 30));
  island = new IslandView(world.scene, sim, world);
  people = new PeopleView(world.scene, sim, assets);
  fx = new Effects(world.scene, world.renderer);
  fx.setScale(world.renderer.domElement.height);
  brainView = new BrainView($('brain'), (t) => { $('pReader').textContent = t; });
  setSpeed(1);
  $('hud').hidden = false;
  updateHud();
  $('loading').style.opacity = 0;
  setTimeout(() => $('loading').remove(), 900);
  setTimeout(() => banner('Tap a person to see their mind'), 2500);
  last = performance.now();
  requestAnimationFrame(frame);
  window.__game = { sim, world, cam, select, tap, island };
}
boot();
