# Genesis v2: talking brains, sound and Spanish

This branch builds on `elevate-ui`. It adds bigger brains that can signal to each other, a family "dictionary", sound, a Spanish / English switch and a cleaner deep-sea look.

![Desktop](shots/v2_desktop.jpg)

## What changed

### Brains (engine v2)
- **Genome: 83 numbers** (was 27). Indices 0–26 are the original brain and work exactly as before.
- **Nine senses** (was 4):
  - the nearest light: side, ahead, nearness
  - the previous turn
  - the nearest companion: side, ahead, nearness
  - what that companion is signalling
  - hunger (ticks since the last catch)
- **Six tanh neurons** (was 4).
- **Three outputs:**
  - **steer**: same formula as before
  - **dash**: up to +60% speed, which costs 0.002 points per unit of effort
  - **voice**: a signal from −1 (magenta) to +1 (cyan)
- **Hearing is order-independent:** every swimmer hears positions and signals from the start of the tick. Lights are still scanned and replaced in array order, as in the original.
- **Shared meaning:** how differently the whole population signals with food in sight versus without, from 0 to 100%. It is stored for each generation and plotted on the chart. A field note marks the generation it first passes 25%.

### Saves
- **New format:** files and checkpoints now carry `v:2`. Checkpoints use the new key `epsilonGenesis02`.
- **Original saves are upgraded with the new wiring set to zero.** Tested: an upgraded original save runs **550 ticks bit-for-bit identical** to the original engine on `main`.
- **The original checkpoint (`epsilonGenesis01`) is read but never overwritten,** so the old site still finds its own save.
- **Imports are validated in full before anything changes.** A file is rejected if it:
  - is over 60 MB
  - is missing its notes, or has notes that aren't text
  - has an unknown map
  - has the wrong number of genes
  - has a non-number field
  - has a tick out of range
- **Archived snapshots store genes rounded to 4 decimals,** which keeps files and checkpoints about the same size as before. The live world keeps full precision.
- **Field notes from files are shown as text, never markup.**

### Graphics
- **Background:** soft drifting sunlight dapples, distant jellyfish, rising bubbles and a light flash at each new generation.
- **Fish:** a second fin, a scale line, an anglerfish-style lure that glows the swimmer's signal colour, and speed streaks while dashing.
- **Trails:** short comet tails of fixed length that stay clean even at 20×.
- **Selected swimmer:** a hearing link to the companion it listens to, with sound waves when that companion calls, and calling rings.
- **Brain view:** all 9 senses → 6 neurons → steer, dash and voice, with live values.

### Sound (off until you tap ♪ or press M)
- **Ambient pad:** its filter opens as shared meaning rises.
- **Plinks:** pentatonic notes on each catch, panned left to right.
- **Calls:** the selected swimmer's chirps (pitch follows its signal), plus occasional distant callers.
- **Chime** at each new generation.
- **Each family's word:** two-syllable playback of its quiet call, then its food call.
- **Pauses** while the tab is in the background.

### Language switch
- **EN / ES** in the header covers all text: buttons, panels, the chart, toasts, field notes, the brain labels and the guide.
- **Default:** your browser's language. The choice is remembered.
- **Notes:** new field notes are stored language-neutral; notes from older saves show as written.

## Tests that ran

| Check | Result |
|---|---|
| `node test.cjs` | PASS. Includes the 550-tick comparison with the original engine; zero mutation; round trip; 11 corrupt or oversized files rejected atomically; full storage; the 120-snapshot cap; collection; wrapped sensing; a swimmer hearing a call; dash cost; probes leaving the world untouched; Spanish and English; escaped notes; and the UI paths. |
| `node .github/scripts/browser-check.mjs` (headless Chrome) | **23 / 23 passed**. Includes the voice output and brain view, sound starting on tap, the Spanish switch, an original save upgraded at startup with its original copy untouched, and no horizontal overflow at 390 and 320 px. |

## Not verified

- Real iPhone Safari, Android Chrome and in-app browsers. This includes sound after a real tap, and silencing with the ringer switch.
- Frame time and memory at 80× on a phone. Each tick now also searches 160 × 160 companions.
- Whether a shared food call reliably evolves. It can rise, drift or vanish, and one run proves nothing.
- The separately hosted site. Pushing this branch does not deploy it.
- Still not done from the brief: seeded PRNG and saved random state, branching experiments, the family tree.

## Reproduce

1. `python3 -m http.server 8080`, then open `http://127.0.0.1:8080`.
2. Tap ♪, watch at 5× for 20 generations, and open a family's word in Language.
3. Load an original save (`epsilonGenesis01` in local storage, or a downloaded `.json`). A toast says the world was upgraded, and it behaves as before.
4. Switch EN / ES in the header.

## Screenshots

| | |
|---|---|
| ![Follow](shots/v2_desktop_follow.jpg) | ![Spanish](shots/v2_desktop_es.jpg) |
| ![Phone 390](shots/v2_390.jpg) | ![Phone 320](shots/v2_320.jpg) |

---

# Genesis v3: breakthroughs, they notice you, missions

![Breakthrough](shots/v3_breakthrough.jpg)

## What changed
- **Breakthroughs:** 15 evolutionary milestones. They are checked at the end of each generation, except *They Answered*, which is checked live.
  - When one unlocks, a full-screen announcement plays with a sound sting. A NEW tag shows the first time you find it in any world.
  - The Breakthroughs card is a collection: found in this world, found in another world, or locked.
  - The breakthroughs: First Light, Hunters, Apex Swimmers, First Word, Common Tongue, School's In, Dynasty, One Bloodline, Many Voices, Island Hoppers, Oasis Chasers, Lean Times, Legacy, They Answered and Benefactor.
- **They notice you:**
  - **Feed / Call** switch in the tank (key C). Every tap on water leaves your *hand* there for 120 ticks.
  - Swimmers sense your hand as a companion signalling +1 (cyan), through the same hearing sense as their own language. No new genes; worlds without a hand run exactly as before.
  - **Feed** drops 15 lights at the hand, marked as yours. Each swimmer counts how often you fed it (*Fed by you*), and the world keeps a running total.
  - **Call** gives no food. After 100 ticks the game counts how many swimmers came within 110 units. At least 8 more, and at least double, unlocks *They Answered*.
  - **Name** the selected swimmer. Its children inherit the name with a numeral (Nova II, Nova III…). Names show as a gold dot, and as a label when zoomed in or selected.
- **Missions:** 8 timed goals, each in a fresh tank with preset settings.
  - **Stars:** 3 if finished within half the time, 2 within three-quarters, else 1. *Keep Them All* scores by families left instead.
  - **Your world is kept safe:** a mission saves your world to `epsilonGenesisHome` and in memory. **Return home** restores it exactly.
  - Best stars and found breakthroughs are kept in this browser.
- All new text is in English and Spanish.

## Tests that ran
- **`node test.cjs`: PASS.** Adds checks for:
  - hearing the hand, and the hand expiring
  - the fed-by-you counter
  - inherited names and roman numerals
  - breakthroughs unlocking and queueing
  - a save round trip that keeps breakthroughs and names
  - They Answered
  - mission stars, mission failure and an exact home restore
  - rejecting bad names or missions in imported files
- **The 550-tick comparison with the original engine still passes.**
- **Headless Chrome: 29 / 29.** Adds naming, the announcement opening and closing, call mode, two-tap mission start and Return home.

## Not verified
- **Whether They Answered can evolve in practice.** Swimmers must evolve to approach a cyan voice because you fed while calling. That takes patience and is not guaranteed.
- **Real phones** and the separately hosted site.

| | |
|---|---|
| ![Named](shots/v3_named.jpg) | ![Missions](shots/v3_missions.jpg) |
