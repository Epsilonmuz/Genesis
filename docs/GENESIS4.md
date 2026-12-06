# Genesis 4: growing brains, species, lifetime learning, real water

Every **new world** now runs the Genesis 4 engine. Worlds saved before it, and the original-format saves, keep their own classic rules. The classic engine is tested tick for tick against the original game on `main` (550 ticks, identical).

![Genesis 4](shots/v4_zoom.jpg)

| Algorithm | What it does in the tank |
|---|---|
| **NEAT** (NeuroEvolution of Augmenting Topologies) | Brains start with no hidden neurons and grow them, adding new neurons and connections over the generations. Connections carry innovation numbers, so different brains can be lined up gene by gene. |
| **Crossover** | 75% of babies mix two parents from the same species. Matching genes come from either parent, and extra genes come from the fitter one. |
| **Speciation** | A compatibility distance (unmatched genes plus the average weight difference) groups swimmers into named species. Fitness sharing, stagnation culling and a champion kept per species protect new ideas. The threshold adapts to keep roughly 6–14 species, and each new world starts with about 8. |
| **Reward-modulated Hebbian learning** | Every connection keeps an eligibility trace (a running record of how active it was together with the neuron it feeds). Each meal strengthens the recently active connections, scaled by an inherited learning-rate gene, and learning slowly fades. A swimmer can learn your call within one life. The brain view draws learned connections in dashed gold. |
| **Stable fluids** (Jos Stam) | A 48 × 32 water grid that wraps at the edges, advected and made incompressible every 2 ticks. Swimmers' wakes, three drifting whirlpools and your taps all stir the water. Water pushes swimmers and food around, and swimmers have two new senses for the current. |
| **Mutual information** | The **information** a glow carries about food, in bits (0 to 1), counted per generation for the whole tank and for each species. A *dialect* is a species whose signal carries information. |
| **MAP-Elites** | The Hall of Fame keeps the best swimmer of each of 36 styles (body speed × how loud its voice is). Tap a style, then **Revive** to bring it back into the tank. |
| **Spatial hash** | 15 × 10 buckets. Searches walk rings of buckets outward and stop when nothing nearer can exist. Ties go to the lowest index, so the results match a full scan (tested on 200 swimmers at population 1,000). It is used above 200 swimmers. |

**Population:** choose 160, 400 or 1,000 for your next new world. A "Real speed" chip shows the true speed.

- **Measured in headless Chrome on this machine:** 400 swimmers ran at about 150 ticks per second, about 5× real time.
- **Measured in the Node test harness, not on a phone:** 1,000 swimmers took about 8 ms per tick.

**Four new breakthroughs:** Origin of Species, Bigger Brains, Quick Learner and Dialects.

## What a 40-generation run did (160 swimmers, 15% mutation)
- **Lights per swimmer:** 5.7 → 16.6.
- **Species:** 56 named. 5–18 were alive at any time.
- **Grown neurons:** up to 7.
- **Learning rate:** the average inherited rate rose from about 0.5 to 0.7–0.8, because evolution favoured learners.

## Saves
- **Format:** Genesis 4 files are `v:4`, with full validation. The whole file is checked before anything changes.
- **History snapshots** store each swimmer's body and traits but not its brain, to keep files small. The brain view says so when you open a snapshot.
- **Rounding:** live weights and learned changes are stored to 4 decimals, so a reload is exact. The water state is rounded to 4 decimals when saved.
- **Browser checkpoints** keep 12 history snapshots at 160 swimmers, and 4 at larger populations.

## Tests
- **`node test.cjs`: PASS.** Covers:
  - the 550-tick comparison with the original
  - grid results matching a full scan
  - growth, crossover, speciation and zero-mutation
  - learning, and probes that leave the swimmer unchanged
  - information in bits
  - Genesis 4 round trip and seven corrupt files rejected
  - Revive, and the new breakthroughs
- **Headless Chrome: 32 / 32.**

## Not verified
- Real phones. The speed at 1,000 swimmers on a phone is unmeasured.
- Whether a "They Answered" call evolves faster with lifetime learning. That is plausible, but I haven't measured it.
- The hosted site.

| | |
|---|---|
| ![Tree of Life](shots/v4_tree.jpg) | ![400 swimmers](shots/v4_400.jpg) |
