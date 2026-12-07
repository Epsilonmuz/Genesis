// Checks for the Genesis Tribes simulation. Run: node tribes/test/sim.test.mjs
import { DAY, Sim, W, FOOD, WOOD, STONE, ORE, FISH, B_WATER, INTENTS } from '../js/sim.js';
import { Brain } from '../js/brain.js';

let fails = 0;
const check = (ok, what) => { console.log((ok ? 'PASS ' : 'FAIL ') + what); if (!ok) fails++; };
const stat = (s) => console.log('STAT ' + s);

const t0 = Date.now();
const sim = new Sim();
sim.generate(4242);
let landCells = 0;
for (let i = 0; i < W * W; i++) if (sim.biomes[i] !== B_WATER) landCells++;
const count = (t) => sim.nodes.filter((n) => n.t === t).length;
stat(`land cells ${landCells} of ${W * W}, resources berries ${count(FOOD)} wood ${count(WOOD)} stone ${count(STONE)} ore ${count(ORE)} fish ${count(FISH)}`);
check(landCells > 1500 && landCells < 7000, 'the island has land and sea');
check(count(WOOD) > 30 && count(FISH) > 10 && count(STONE) + count(ORE) > 10, 'resources are spread by geography');
check(sim.tribes.length === 3 && sim.people.length === 18, 'three tribes of six');

for (let i = 0; i < 60 * 30 * 10; i++) sim.step(0.1);
let maxgen = 0, learned = 0;
for (const q of sim.people) if (q.alive) { maxgen = Math.max(maxgen, q.gen); learned += q.brain.learned; }
stat(`after 30 days: population ${sim.population()}, births ${sim.births}, deaths ${sim.deaths}, ${Date.now() - t0} ms`);
for (const t of sim.tribes) stat(`${t.name}: ${sim.aliveIn(t.id).length} alive, huts ${t.huts}, stock ${t.stock.map((v) => v.toFixed(0)).join('/')}, tech ${[...t.tech.keys()].join(', ')}`);
check(sim.births > 0, 'people are born');
check(sim.population() > 0, 'the island is still alive after 30 days');
check(sim.tribes.some((t) => t.tech.size > 0), 'someone discovered something');
check(learned > 0.1, 'brains learn');
check(maxgen >= 1, 'generations follow each other');

// survival across several seeds
let aliveSeeds = 0;
for (const sd of [1, 2, 3, 4]) {
  const w = new Sim();
  w.generate(sd);
  for (let i = 0; i < 60 * 20 * 10; i++) w.step(0.1);
  stat(`seed ${sd} after 20 days: population ${w.population()}, births ${w.births}, deaths ${w.deaths}`);
  if (w.population() >= 10) aliveSeeds++;
}
check(aliveSeeds >= 3, `tribes survive and grow on most islands (${aliveSeeds} of 4)`);

// determinism
const a = new Sim(), b = new Sim();
a.generate(777); b.generate(777);
for (let i = 0; i < 3000; i++) { a.step(0.1); b.step(0.1); }
const sig = (s) => s.people.map((q) => q.x.toFixed(3) + q.intent).join('|');
check(sig(a) === sig(b), 'the same seed gives the same world');

// the player's part
const g = new Sim();
g.generate(2024);
let sawPrayer = false;
for (let i = 0; i < 60 * 3 * 10; i++) { g.step(0.1); if (g.prayers.length) sawPrayer = true; }
check(sawPrayer, 'tribes pray');
let answeredOk = false;
for (let tries = 0; tries < 30 && !answeredOk; tries++) {
  if (!g.prayers.length) { g.step(0.1); g._newPrayer(); continue; }
  const pr = g.prayers[0], tk = pr.tribe;
  g.faith = 100;
  const a0 = g.answered;
  if (pr.kind === 'bless') g.bless(g.aliveIn(tk)[0]);
  else if (pr.kind === 'praise') g.praise(g.aliveIn(tk)[0], 1);
  else if (pr.kind === 'inspire') { const w = g.aliveIn(tk).find((q) => g.stage(q) >= 2); g.power('inspire', w.x, w.z); }
  else g.power(pr.kind, g.tribes[tk].cx, g.tribes[tk].cz);
  answeredOk = g.answered === a0 + 1;
}
check(answeredOk, 'answering a prayer earns thanks and faith');

// breakthroughs, ages, omens and the new powers
const h = new Sim();
h.generate(4242);
for (let i = 0; i < 600; i++) h.step(0.1);
h.faith = 100;
check(h.power('inspire', h.tribes[0].cx, h.tribes[0].cz).includes('unlocks'), 'Inspire is locked until the first breakthrough');
h.tribes[1].tech.set('fire', h.time);
const adult = h.aliveIn(0).find((q) => h.stage(q) >= 2), insp0 = h.tribes[0].insp;
console.log('STAT inspire: ' + h.power('inspire', adult.x, adult.z));
check(adult.inspired > 0 && h.tribes[0].insp > insp0 && h.goals.has('inspire'), 'Inspire gives a tribe a head start on its next idea');
h.tribes[1].tech.set('tools', h.time); h.tribes[2].tech.set('fire', h.time);
h.power('feast', h.tribes[2].cx, h.tribes[2].cz);
check(h.goals.has('feast'), 'a feast can be held once three ideas are known');
const a1 = h.aliveIn(0)[0], b1 = h.aliveIn(1)[0];
b1.x = a1.x + 1; b1.z = a1.z;
const i0 = h.tribes[0].insp;
h._meetings();
check(h.tribes[0].insp > i0, 'ideas spread when people of two tribes meet');
const sick = h.aliveIn(0)[0]; sick.sick = 30; sick.sickFatal = true; h.bless(sick);
check(sick.sick === 0 && !sick.sickFatal, 'a blessing heals a fever');
const w30 = new Sim(); w30.generate(12345);
while (w30.time < 60 * 30) w30.step(0.1);
console.log('STAT breakthroughs in 30 days: ' + w30.breakthroughs.map((b) => `${b.name} (${w30.shortName(b.tribe)})`).join(' | '));
check(w30.breakthroughs.length >= 2, 'breakthroughs happen and are queued for the celebration');
check(!!w30.omen, 'omens strike the island');
console.log('STAT sparks in 30 days: ' + w30.sparksTotal);
check(w30.sparksTotal >= 3, 'minds make sparks: small inventions from their own practice');
const race = new Sim(); race.generate(777); race.choose(1);
let onlyMine = true;
for (let i = 0; i < 60 * 60 * 10 && !race.ended; i++) { race.step(0.1); if (race.prayers.some((p) => p.tribe !== 1)) onlyMine = false; }
console.log(`STAT race: winner ${race.winner >= 0 ? race.shortName(race.winner) : 'none'} after ${(race.time / DAY).toFixed(1)} days, ${race.sparksTotal} sparks`);
check(onlyMine, 'once you lead a tribe, only your people pray to you');
check(race.ended && race.winner >= 0, 'the race to the Age of Legends ends within 60 days');
check(w30.tribes.every((t) => w30.aliveIn(t.id).length > 0), 'no tribe stays extinct: settlers rebuild an empty camp');
g.faith = 0;
const n0 = g.nodes.length;
const deny = g.power('forest', g.tribes[0].cx, g.tribes[0].cz);
check(g.nodes.length === n0 && deny.startsWith('Not enough'), 'miracles cost faith');
const who = g.aliveIn(0).find((q) => g.stage(q) >= 1);
who.brain.think(g.senses(who));
who.intent = 1;
const p0 = who.brain.p[1];
const msg = g.praise(who, 1);
const p1 = who.brain.p[1];
g.praise(who, -1); g.praise(who, -1);
const p2 = who.brain.p[1];
stat(`praise: chop wood ${p0.toFixed(3)} -> ${p1.toFixed(3)}, after scolding ${p2.toFixed(3)} | ${msg}`);
check(p1 > p0 && p2 < p1, 'praise and scolding change the brain');
g.faith = 50;
g.whisper(who, 2);
check(who.intent === 2 && g.goals.has('whisper') && g.goals.has('praise'), 'a whisper changes what someone does');
check(sim.goals.has('born') && sim.goals.has('hut'), 'goals are reached by a growing people');

// a human life
let stories = 0, copied = 0, slept = 0, grown = 0, epitaphs = 0, longest = null;
for (const q of sim.people) {
  stories += q.story.length; copied += q.copied; slept += q.brain.slept;
  if (q.gen > 0 && q.age > 1) grown++;
  if (q.epitaph) epitaphs++;
  if (!longest || q.story.length > longest.story.length) longest = q;
}
stat(`life: stories ${stories}, copied ${copied}, slept ${slept.toFixed(1)}, grown ${grown}, epitaphs ${epitaphs}, loves ${sim.loves}`);
stat(`fullest life: ${longest.name} (${sim.stageName(longest)}, ${sim.traitsText(longest)}): ` + longest.story.map((m) => m.age.toFixed(1) + ' ' + m.text).join(' | '));
check(sim.loves > 0, 'people fall in love and pair up');
check(grown > 0, 'babies grow into children');
check(copied > 0, 'the young learn by copying a role model');
check(slept > 0, 'sleep moves lessons into long-term memory');
check(stories > 50, 'lives are recorded as milestones');
const bb = new Brain();
bb.st[3] = 1; bb.fade(60);
const faded = bb.st[3];
bb.sleep(2);
stat(`memory: 1.0 fades to ${faded.toFixed(2)} in a day awake; after a short sleep long-term ${bb.pl[3].toFixed(2)}, short-term ${bb.st[3].toFixed(2)}`);
check(faded < 0.8 && bb.pl[3] > 0.1 && bb.st[3] < faded, 'lessons fade unless sleep keeps them');

console.log(fails ? `RESULT ${fails} FAILED` : 'RESULT ALL PASSED');
process.exit(fails ? 1 : 0);
