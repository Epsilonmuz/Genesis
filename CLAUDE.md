# Genesis engineering brief

**Current project** · [Fish milestones, integration steps and shared work board](docs/FISH.md). Start with identity, achievements and descendants. Run `node fish-milestones.test.mjs` alongside the existing checks. The observer awaits UI integration.
First reproduce the reported blank or inactive experience. Preserve the baseline and existing JSON saves. Work in a branch. Deliver a tested patch, before/after phone screenshots, exact reproduction steps, test results and unresolved issues. Keep the site private. Never include user saves in commits.

## Runtime map
index.html contains markup, styles and two inline scripts. The first listens for errors. The second binds controls, restores a checkpoint or calls fresh(), draws once, then schedules frame(). There is no backend. Use the function names below as navigation anchors.

| Path | Contract |
|---|---|
| frame → tick → next | Accumulate 30 ticks/s times requested speed, cap elapsed at 100 ms, work for about 14 ms, bound backlog at 100. Actual speed depends on hardware. |
| draw → graph | Paint the world every frame. Plot completed means when dirty. current() selects H[view] or live s. |
| scatter → light | 900 by 600 wrapping space. Uniform, two fixed clusters or orbiting spawn center. Changing mode or density scatters immediately. |
| pack → checkpoint / restore | JSON {s,H}. Local key epsilonGenesis01 every 30 seconds and pagehide, last 12 snapshots. Download includes up to 120. Import pauses. No random state saved. |

## State and equations
s stores generation g, tick t, mutation percentage m, light count n, distribution w, swimmers p, lights l and notes. Each swimmer stores a[27], founding family f, x/y, heading d, prior turn u and haul k. H contains full generation-end copies before replacement. run, view and pick are transient.

Each tick scans lights in array order for each swimmer. Wrap the shortest displacement. Inputs are sine and cosine of relative bearing, proximity 1-distance/radius and previous turn. With no target the first three are zero. Four tanh units each take six genes starting at index 2 (four weights, bias, output gain). Apply tanh to their weighted sum plus a[26]. Heading advances by 0.23 times this output. Speed = 0.65 + 2.1 a[0]. Radius = 35 + 200 a[1]. Collection uses pre-move distance below 8. Replacement is immediate, so ordering matters.

Every 600 ticks each child samples four parents with replacement. Highest k minus 1.6 a[0]^2 wins, first wins ties. Copy its family. Independently perturb each gene with probability m/100 by (U+V-1) times 0.23 for traits or 0.7 for neural parameters. Clamp traits to [0,1] and others to [-4,4]. Reset position, heading and haul. No crossover, variable population or guaranteed improvement.

## Priorities and acceptance
1. Diagnose access separately from rendering. Record redirect/sign-in, startup exception, canvas dimensions, tick and last successful frame. Test real iPhone Safari, in-app browser and desktop Chrome. Add a persistent error panel and retry without erasing saves. The current frame hides the error banner and startup has no watchdog. Verify a changing cycle within two seconds after access, pause stability, step exactly one generation and resume.
2. Separate pure engine, rendering, UI and persistence. Keep the engine deterministic with an explicit seed and saved PRNG state. Version saves and migrate legacy files. Reject corrupt input atomically. Current restore checks only part of the schema. Test missing notes, invalid lengths, oversized files, full storage and a round trip across generation boundaries.
3. Profile before optimizing. Up to 25,600 distance checks per tick. Cache DOM values, throttle labels and skip unchanged paused frames. Measure frame time, actual ticks/s and memory at 1x and 80x on phone. If using a worker, preserve ordering. Prevent repeated replay timers and accidental light drops.
4. Add a clear Live / Paused / History switch, large touch targets, family IDs alongside color, labeled graph axes, intervention markers and explicit save status. Test 390 and 320 px widths, rotation, background/resume and keyboard operation.
5. Then add branching experiments, seeded comparisons and a family tree. Track parent IDs separately from founding color. Compare paired runs across multiple seeds with one setting changed. Report spread and failures. Keep these proposals separate from shipped features.

Release gate: run node test.cjs plus real browser tests. Verify tap selection, wrapped sensing, collection, zero mutation, archive limits, corrupted imports and restoring old saves. Report which checks actually ran. Do not assume a GitHub push deploys the separate hosted site.
