# Genesis Field Guide

**An evolving aquarium where the fish grow their own brains, learn during their lives, split into species and invent a language you can hear.**

![Following a swimmer: speech bubbles show its decoded words, the dashed ghost shows where it imagines its food will be](manual/tank-follow.png)

Genesis comes in two versions:

| Version | Where | What it has |
| --- | --- | --- |
| **Web page** (this repo's `index.html`) | Safari or Chrome. Your private published copy: [Genesis](https://claude.ai/artifact/Sn8RLJTMp8B9vV19H4NCWV) | Everything in this guide: growing brains, species, language, sound, voice, breakthroughs, missions, English and Spanish |
| **iPhone app** (folder `ios/`) | Installed from Xcode on your Mac | Two modes. **Aquarium**: this same page built into the app, with everything in this guide plus iPhone voices, haptics and saving to Files. **⚡ Swarm**: the classic engine in Swift and Metal for giant swarms, up to 1,048,576 swimmers on the GPU |

On an iPhone, open the web page in Safari, tap **Share**, then **Add to Home Screen**. It opens full screen like an app.

---

## 1. Quick start (2 minutes)

1. Open the page. The world is already **EVOLVING** at 5×.
2. Tap **♪** for sound and **🗣** for voice.
3. Tap a fish. The **Selected swimmer** card shows its live brain.
4. Tap **◎ Follow** and pinch to zoom in. Watch for speech bubbles and the lavender "imagines" ghost.
5. Tap open water to feed them. Each feed is noted on the chart.

Your first breakthrough (*First Light*) usually arrives within a generation or two.

---

## 2. The screen

![The tank, wide](manual/tank-wide.png)

| Part | What it shows |
| --- | --- |
| **EVOLVING / PAUSED / ARCHIVE** | Whether time is running, or you are looking at a past snapshot |
| **Live · Paused · History** | Switch between the running world, a frozen world and the time machine |
| **EN · ES** | English or Spanish for everything, including the fish's words |
| **Generation** | How many 600-tick rounds have passed |
| **Cycle** | How far through the current generation |
| **Mean haul** | Average lights caught per swimmer this generation |
| **Families / Meaning / Real speed** | On wider screens: surviving founding lines, how much their glow means, and the true speed |
| **Feed · Call** | What a tap on water does (see section 3) |
| **♪ · 🗣 · ◎** | Sound, voice, follow. On a computer there are also **+ −** zoom buttons |

**In the water:** colored fish are swimmers (colored by species, or by founding family). Gold dots are lights (food). Cyan and magenta glows are fish *talking*. Lavender jellyfish, light rays, bubbles and drifting current lines are the living backdrop. The water really flows: currents push fish and food.

**Gestures:** tap a fish to select it · tap water to feed or call · drag to pan · pinch or scroll to zoom.

**Speed:** 1× is 30 ticks a second. 5×, 20× and 80× fast-forward. **Next generation** finishes the round instantly and pauses. **New world** needs two taps, so you can't replace your world by accident.

---

## 3. Your hand: feed, call and name

The fish can *hear* you. Every tap on water leaves your hand there for 120 ticks, and nearby swimmers sense it like a companion glowing cyan.

- **Feed** drops 15 lights where you tap. Each fish counts how often you fed it (**Fed by you**). Feed 100 fish to earn *Benefactor*.
- **Call** (key C) gives no food. After 100 ticks Genesis counts how many swimmers came. At least 8 more, and at least double, unlocks the legendary **They Answered**. The trick: *feed while you call* for a while, so they learn that your voice means food.
- **Name** the selected swimmer. Its children inherit the name with a numeral: *Nova II, Nova III…* Named fish carry a gold dot. A named lineage that reaches 40 swimmers earns *Legacy*.

---

## 4. Read a swimmer

![The selected swimmer's card: its grown brain and traits](manual/inspector.png)

**The brain view** shows the actual network:

- **Senses (left, 11):** where the nearest food is (side, ahead, near), the last turn, where the nearest companion is (side, ahead, near), what it **hears**, **hunger**, and the water **current** (side, ahead).
- **Grown neurons (middle):** Genesis 4 brains start with none and *grow* them over generations.
- **Actions (right):** **steer**, **dash** (a burst of speed that costs points) and **voice** (a glow from magenta −1 to cyan +1).
- Mint lines are positive, coral negative, thicker is stronger. **Dashed gold lines were learned during this fish's own life.**

**Traits:** lights caught, speed, vision, score, voice, hunger, fed by you, family size, and in Genesis 4 worlds **surprise**, **curiosity**, **learning** rate and number of grown **neurons**.

**Buttons:** *Spotlight family* (dims everyone else), *Back to leader*, *Name*. With nothing selected, the card follows the current leader.

---

## 5. How evolution works here

Every new world runs the **Genesis 4** engine. Worlds saved before it keep their classic rules.

| Idea | What you see in the tank |
| --- | --- |
| **Growing brains (NEAT)** | New neurons and connections appear over generations. Watch the *neurons* count climb |
| **Two parents (crossover)** | 75% of babies mix two parents from the same species |
| **Species** | Lineages that drift apart get their own name (like *Aerapha* or *Mizimo*) and color. About 6–14 live at once |
| **Learning during life** | Connections active just before a meal get stronger. A fish can learn your call within one life |
| **Imagination** | Each fish predicts where its food will be next. **Surprise** is how wrong it was; good models drive it down |
| **Curiosity** | An inherited gene that makes surprise itself rewarding |
| **Real water** | A flowing grid of currents, whirlpools and wakes. Your taps stir it too |
| **Hall of Fame** | Keeps the best fish of 36 styles (speed × loudness) so you can bring them back |

**Score** = lights caught − a speed tax − the cost of dashing. Every 600 ticks the next generation is bred from the fitter fish of each species.

---

## 6. Their language

![The Language card: shared meaning, information and each species' decoded words](manual/language.png)

No words are built in. Each fish can glow and can hear its nearest companion. A glow that means something only spreads if it helps a species eat.

- **Shared meaning** (0–100%): how differently the whole tank glows with food in sight versus without.
- **Information** (bits, 0–1): how much a glow actually tells a listener about nearby food.
- **The translator (Rosetta Stone)** watches what is true around a fish when it glows cyan or magenta: food close, food ahead, food on my left, food on my right, crowded, the keeper (you), hungry, rush, strong current, nothing here. When one situation shows up far more than chance, that becomes the **word**, shown with its strength (×1.8 means 1.8 times more than chance).
- **Speech bubbles** float over the fish you follow and a few callers: "FOOD ON MY RIGHT", "NOTHING HERE".
- Tap **♪** on a species to **hear its word**: its quiet call, then its food call.

Correlation is not meaning: the translator reports what a glow goes *with*, not what a fish intends. Languages drift: counts fade every generation, so words can change.

---

## 7. Sound and voice

- **♪ Sound** (key M): an ambient pad whose filter opens as shared meaning rises, pentatonic plinks for every catch (panned left to right), the chirps of the fish you follow, distant callers, a chime each generation and a sting for every breakthrough.
- **🗣 Voice** (key V): the fish you follow **says its decoded words out loud**, in a **high voice for cyan** words and a **low voice for magenta** words. A narrator reads every breakthrough and mission result, and cheers when they answer your call. It speaks Spanish when the page is in ES.

Sound and voice pause when you leave the page. On an iPhone, turn off silent mode to hear them.

---

## 8. Breakthroughs and the Chronicle

![A legendary breakthrough announcement](manual/breakthrough.png)

29 milestones in three tiers. Each one plays a full-screen announcement (legendary ones get an aurora and a longer sting). **NEW** marks the first time you find one in any world. The **Chronicle** lists everything your world achieved, in order.

![The Breakthroughs collection](manual/breakthroughs.png)

| Tier | Breakthroughs |
| --- | --- |
| Common | First Light · Hunters · First Word · School's In · Dynasty · Island Hoppers · Oasis Chasers · Lean Times · Benefactor · Origin of Species |
| Rare | Apex Swimmers · Common Tongue · One Bloodline · Many Voices · Legacy · Bigger Brains · Quick Learner · Dialects |
| **Legendary** | They Answered · Rosetta Stone · Vocabulary · A Word for You · Foresight · Cambrian Explosion · Deep Time · Living Fossil · Babel · Balance of Nature · Genesis Complete |

On a computer, hover over a badge to read what unlocks it.

---

## 9. Missions

![The eight missions](manual/missions.png)

Eight timed challenges, each in a fresh tank with its own settings. **Your world is kept safe at home**: tap **Return home** to get it back exactly. Finish within half the time for ★★★, three quarters for ★★, otherwise ★. Starting a mission needs two taps.

---

## 10. Tree of Life and Hall of Fame

![Tree of Life](manual/tree.png)

The **Tree of Life** draws each species as a bar from the generation it branched off until now. Thicker bars hold more fish. Tap a species to spotlight it.

![Hall of Fame](manual/halloffame.png)

The **Hall of Fame** keeps the best fish of every style: faster bodies to the right, louder voices up. Tap a cell, then **Revive in tank** to bring a champion, even from an extinct species, back to life.

---

## 11. Time machine and world controls

![Time machine](manual/timemachine.png)

The chart plots mean lights (gold), founding families (mint), shared meaning (pink) and your changes (lavender dashes). Tap any point, drag the slider or press ← → to step through past generations, **▶ Replay** to watch them, **Return to live** to come back.

![World controls](manual/world.png)

- **Map:** Scattered, Two islands, Moving oasis.
- **Available lights** and **Mutation chance**.
- **Swimmers in your next new world:** 160, 400 or 1,000.
- **Nature adapts:** when the fish thrive, food gets scarcer, the currents change every 10 generations and the map every 15. When they struggle, it eases off.
- **Colour swimmers by:** species or founding family.
- **Keep this world:** Download world and Resume from file. The page also saves itself in your browser every 30 seconds.

---

## 12. Creative tips and experiments

**Experiments**

1. **Teach them your call.** Switch to Call, then feed while you call in one spot for 10 generations. Then call with no food. Did they answer? Look in Language for a species whose word is "KEEPER" (*A Word for You*).
2. **Hear a language being born.** Sound and voice on, 5×, follow the leader. Note when the first bubble appears and what it says. Run it again: does the same word evolve?
3. **Dialects.** Look for two species that glow opposite colors for the same thing. That's *Dialects*, and with three different words, *Babel*.
4. **Cambrian Explosion.** Mutation 25–30% and Nature adapts on. How many species can you get alive at once?
5. **Climate shock.** Let a world settle, then switch to Two islands. Watch the tree of life: who survives the change?
6. **Bring back a legend.** Revive an extinct champion from the Hall of Fame into a modern tank. Can it still compete?
7. **A dynasty you named.** Name a promising fish, keep it followed and fed, and push its line to 40 for *Legacy*.
8. **Freeze the vocabulary.** Set mutation to 0% once words appear. Do they hold, or drift as learning continues?

**Creative uses**

- **Living music visual.** Close everything but the tank, sound on, 1×, follow a fish zoomed in, and screen-record. The plinks are pentatonic, so they sit over most beats.
- **Bilingual fish.** Switch to ES: their words, bubbles and the narrator all speak Spanish.
- **Story mode.** Name founders after people you know and let the Chronicle write their history.
- **Challenge a friend.** Race through the missions for three stars each.

**Quick tricks**

- Space pauses, N next generation, 1–4 speed, F follow, M sound, V voice, C feed/call, H history, L live, ← → snapshots, + − zoom, Esc clears the selection.
- Pause before tapping in a crowd.
- Download your world before trying big experiments.

---

## 13. The iPhone app

The app opens in the **Aquarium**: the full Genesis from this guide, the repo's own page built into the app, so every change to the page reaches the app on its next build. Inside the app:

- **Voice** uses the iPhone's own speech voices, and **sound and voice play even with the silent switch on**, mixed with your music.
- **Breakthroughs buzz**: a light tap for missions, a firm one for breakthroughs, a double for legendary ones.
- **Download world** saves to the Files app (On My iPhone › Genesis) and opens the share sheet. **Resume from file** opens the Files picker.
- **⚡ Swarm** (top right of the tank) switches to the native Swift and Metal engine: every CPU core and the GPU, 160 up to 1,048,576 classic swimmers, 120 Hz trails, an inspector with a live brain, lineage following, a Lab and Insights. The lavender **fish** button beside the speeds brings you back. Only one runs at a time.

Install: open `ios/Genesis.xcodeproj` in Xcode, choose your Apple ID under Signing & Capabilities, plug in the phone and press Run.

---

## 14. When something's wrong

| Problem | Fix |
| --- | --- |
| No sound | Tap ♪ once; on iPhone turn off silent mode. Sound starts only after a tap |
| No voice | Tap 🗣. Some browsers have no speech; the button then says so |
| No speech bubbles | Words need evidence: run 20–40 generations first. Bubbles show over the fish you follow |
| A red "Genesis stopped" panel | Tap Retry. Your saved world is safe |
| The world reset | Browser saves can be cleared by Safari. Use Download world to keep important worlds |
| Missions look stuck | Check the generations left; Return home brings your world back |

### The living reef

Each distinct breakthrough in this world adds a branching coral along the bottom of the aquarium. Rare discoveries grow violet coral and legendary discoveries grow gold. Check Chronicle for the local count and generation. Returning to a saved world restores its reef. Coral is decorative and does not affect food, movement or learning.
