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

## ✨ Graphics: fish shaped by their genes

![Before: every fish the same shape](manual/g-before-zoom.png)

![After: fish shaped by their genes, glow, kelp in the current](manual/g-after-zoom.png)

**Every species has its own body plan**: a forked, fan, lyre or spade tail; bars, spots, a glowing lateral line, a two-tone back or diagonal bands; and its own fin style and second colour. Within a species, **each fish's genes shape its body**:

| Gene | What you see |
| --- | --- |
| Speed | a longer, slimmer body and a bigger tail |
| Vision | bigger eyes |
| Learning | a taller dorsal fin |
| Curiosity | an angler's lure on its head |
| Imagination | a bolder pattern |
| Grown neurons (3 or more) | whiskers |

A row of **light organs** along the belly glows cyan or magenta when a fish talks, and so does its lure. When a new species appears, you can see it.

**The world has depth:** distant rock spires and kelp forests drift behind, sand ripples, rocks and glowing coral fans on the seabed, and **kelp that sways with the simulated currents**, so whirlpools bend it. Soft out-of-focus particles float in front.

![The seabed, kelp and glow](manual/g-after-seabed.png)

**Cinematic graphics** (World controls › Graphics) add a GPU pass: glow on everything that shines, light shafts through the water, a gentle refraction wobble, colour fringing at the edges and film grain. If your device ever slows down it switches itself to **Standard** and tells you.

![The whole tank, cinematic](manual/g-after-wide.png)

---

## 🎮 Play: lead a species, raise a fish

Genesis is now a game you play, not only an aquarium you watch. Tap **🎮 Play** (the gold button in the dock on a phone, or beside EN/ES on a computer) to open the hub.

![The hub: your aquarium, Lead a species, Raise a fish, the daily world, missions and the lab](manual/p-hub.png)

### 👑 Lead a species

Command one species against its rivals across **six biomes**: The Shallows, Twin Reefs, The Drift, The Deep, Storm Season and The Abyss. Win one to unlock the next. Each has its own map, food, mutation and storyteller, and the same starting tank for everyone.

![The biome map with stars and locks](manual/p-map.png)

1. **Choose your species** from a few underdogs. Their fish get a small gold crown.
2. **Evolve it.** You pick an evolution card at the start and then **every 2 generations**. The card changes the real genes of every fish in your dynasty, and their children inherit it: keener eyes, sprint fins, a faster learner, a new memory neuron, a chorus call, kin sense to school together, a hunter's dash, armoured scales against the Shadow, a richer harvest. Cards are common, rare or epic.
3. **Use your powers.** Every catch by your fish charges ⚡ energy:
   - **🍤 Feast** (25 ⚡): tap the water to drop **golden food that only your dynasty can eat**. Rivals waste time chasing it.
   - **📣 Rally** (20 ⚡): tap the water and your fish swim toward it.
   - **🛡 Shield** (40 ⚡): the Shadow can't bite your fish for a while.
4. **Win** by holding the goal share of the tank for **3 generations in a row**, before time runs out. Faster wins earn more stars.

![Choosing an evolution card](manual/p-firstcard.png)

![The campaign panel: your share against the goal, rivals, energy and powers](manual/p-campaign.png)

Your dynasty is real ancestry: a fish is yours because its parent was, whatever species label the algorithm gives it. If your dynasty drops below 6% of the tank you get a **Last stand**, a full energy refill once per biome, so a comeback is always possible. If it dies out, or time runs out, tap **Retry** and try another strategy. Your own aquarium waits safely at home the whole time.

### 🐟 Raise a fish

Pick any fish in your own aquarium (tap it), then **🐟 Raise a fish**. Your pet:

- **stays with you across generations.** Every other fish is replaced each generation; your pet carries over with **everything its brain has learned**.
- **never dies while you're away**, and can't starve.
- grows from fry to juvenile, adult and elder as generations pass, wears a cyan halo with its name, and shows its mood.

![Your pet: its age, mood and three tricks](manual/p-pet.png)

**Train it.** Three tricks, and the learning is real: each success rewards the connections that were just active in its brain, so it actually gets better.

| Trick | How |
| --- | --- |
| **Come when called** | Tap **📣 Call** (or tap the water in Call mode). Your pet hears your voice and gets partial credit for swimming closer. As it improves, you call from farther away. |
| **Answer your call** | When it glows cyan in reply to your call, that counts. |
| **Find hidden food** | Tap **🎯 Hide food**. Food appears out of sight, marked by a pulsing ring. Will it find it? |

Tap your pet in the tank, or **🍤 Treat**, to make it happy.

### 📱 Made for the phone

On a phone (and always in the iPhone app):

- the tank stays at the top while you scroll;
- under it, a **stage panel** shows what you can do right now: your campaign, your pet, or quick buttons to start one;
- a **dock** for your thumb: play or pause, speed, **🎮 Play**, your pet, and **☰ Lab**;
- everything else (brains, language, tree of life, Hall of Fame, Keeper, settings) is in the **Lab sheet**, which slides up. Swipe down or tap the handle to close it.

![The Lab sheet sliding up over the tank](manual/p-sheet.png)

---

## ★ Keeper: your rank, collections, surprises and your fish

Everything you do in Genesis now counts. You grow as a keeper while your fish evolve.

![The Keeper card: your level, today's daily world and the surprises you've weathered](manual/k-keeper.png)

### Keeper rank

**XP rewards understanding, never time:** watching longer or feeding more earns nothing by itself. Discoveries earn **XP**, and the gold ring fills toward your next level. Your level also shows in the tank, beside Generation.

| You earn | XP |
| --- | --- |
| Adopting a fish | 20 |
| A milestone for your fish | 30 |
| Your fish's line continues | 10 |
| A new species in the Bestiary | 15 |
| A new word in the Word Book | 40 |
| Weathering a surprise | 80 the first time for each kind, then 20 |
| A neuron role you decode (Neuron Atlas) | 25 |
| A neuron experiment (your first 5) | 20 |
| A prediction you get right | 60 |
| A breakthrough (common · rare · legendary) | 60 · 150 · 400, plus 100 the first time ever |
| A mission star | 50 each |
| The daily world | 200, plus 20 per day of streak |

The titles climb from **Novice Keeper** to Tide Watcher, Reef Tender, Current Reader, Shoal Shepherd, Lineage Keeper, Language Scholar, Ocean Architect, Evolution Sage and finally **Creator** at level 40. Every level up gets its own announcement, with a Share button. Levels unlock **tools, not decorations**: level 3 lets you silence neurons, level 4 unlocks the Chaos storyteller.

### Word Book: collect all 20 words

![The Word Book: words your species have evolved, and the ones still to find](manual/k-wordbook.png)

There are 10 meanings (food close, food ahead, food on my left, food on my right, crowded, keeper, hungry, rush, strong current, nothing here), and each can be said glowing **cyan** or **magenta**: 20 words to collect. The book keeps every word any species has ever evolved, in any of your worlds, and who said it first. A new word earns 40 XP, and the director flies the camera to the fish that said it while the voice speaks it.

### Bestiary: every species you've discovered

![The Bestiary: species cards with their peak population, how long they lasted and their word](manual/k-bestiary.png)

Any species that reaches 5 swimmers gets a card: its colour, its biggest population, how many generations it lasted, and its word if it had one. Living species come first, extinct ones fade.

### Surprises: a world that keeps changing

Every few generations something happens in the tank. A **storyteller** decides, and you choose which one with the ✨ button on the Keeper card:

- **Calm:** rare, gentle surprises (blooms and whirlpools).
- **Classic:** about one generation in three. It reads the tank: when your fish are thriving it sends the Shadow or a drought; when they're struggling it sends a bloom. The Keeper card says which surprise came and why.
- **Chaos** (level 4): frequent, longer surprises.
- **Off:** a calm tank.

| Surprise | What happens |
| --- | --- |
| 🌸 **Plankton bloom** | A cloud of 60 lights bursts into one spot. A race. |
| 🏜 **Drought** | Two thirds of the food disappears for a while. Efficient swimmers survive. |
| 🌀 **Whirlpool** | A giant vortex spins up in the water. Strong swimmers ride it, weak ones get flung. |
| 🦈 **The Shadow** | A predator hunts the biggest school. Every bite steals a light, so scattering and dashing pay off. |

![The Shadow hunting the biggest school](manual/k-shadow.png)

![A whirlpool spinning up in the water](manual/k-whirlpool.png)

Surprises change evolution for real: species that cope do better. They never happen during missions or the daily world.

### The director

When something big happens (a new word, a new species, a surprise, your fish founding a family), the camera **swoops in**: time slows to 1×, letterbox bars slide in and a caption tells you what you're watching. Then everything goes back to how it was. Touch the tank to skip. Turn it off with **🎬 Director**.

![The director showing a new species being born, with a star over your adopted fish](manual/k-yourfish-tank.png)

### Your fish

Tap any fish, then **★ Adopt** in its card, or tap **★ Adopt the leader**. If it has no name it gets one (Luna, Nova, Coral…), and a gold ★ ring follows it in the tank.

![Your Fish: this life, the next milestone, the line and its badges](manual/k-yourfish.png)

- **Life milestones:** First light (1 catch), Forager (5), Gold collector (15). The bar shows how close the next one is.
- **Family milestones:** First descendant (1 child), Family founder (5 children).
- **The line:** every fish lives one generation. When it ends, Genesis finds its children and keeps following the line (Luna II, Luna III…). **◎ Follow** keeps the camera on whoever carries the line.
- **When a line ends**, you get its story: how many generations it lasted and how big it grew. Share it, then adopt another.

### While you were away

Leave for more than 3 minutes (close the page, lock the phone, switch apps) and the world **keeps evolving when you come back**: it catches up to 12 generations, then shows what happened (new species, extinctions, new words, breakthroughs, your fish's line and the XP you earned).

![Catching up after time away](manual/k-catchup.png)

![The recap: what happened while you were away](manual/k-recap.png)

### Daily world

Each day the Keeper card offers **today's world**. Everyone gets the same starting tank, the same goal and 25 generations. Like a mission, your own world waits safely at home (tap **Return home** afterwards). Finish it to earn XP and grow your **🔥 streak**. Streaks are forgiving: every 7 days in a row earns a ❄ freeze that bridges one missed day, the count of days you've played never goes down, and Genesis never nags you about a broken streak.

### Share cards

**⤴ Share** turns the moment into a 1080 × 1350 picture: your tank, the title, your generation, species and words, and your keeper rank. It's on every breakthrough, level up, mission, recap and line story, plus the Keeper card and Your Fish. On the iPhone it opens the share sheet (Messages, Instagram, Save Image).

![A share card](manual/k-sharecard.png)

## 🧠 The lab: neurons, world codes and predictions

![The neuron reader: tap a neuron to see what it responds to](manual/n-reader.png)

### Memory neurons

Grown neurons can now evolve **memory**. Each one has a time constant τ (tau, 1 to 12). With τ 1 it reacts instantly; with a higher τ its activity fades slowly, so the fish keeps a trace of what it just sensed, like where the food was before it lost sight of it. Memory neurons have a **dashed lavender ring** in the brain view. Evolution decides which fish need them.

### Read a neuron

Tap any grown neuron (or STEER, DASH, VOICE) in the brain view. The reader listens to what the fish senses while it swims and shows:

- its **activity** as a live line;
- its **memory** (τ), if it has one;
- what it **responds to**, in plain words: "it just turned left", "food on the right", "hunger", "hearing a cyan call". The number r is how strongly (from −1 to +1). Keep the fish selected for a few seconds so the reader has enough to go on.

Every new kind of response you decode goes into your **Neuron Atlas** (22 to find) and earns 25 XP.

### Silence a neuron (level 3)

Tap **✂ Silence it** to switch that neuron off in this fish, like a neuroscientist's lesion experiment. The neuron gets a red ✕, and the reader compares how many lights the fish catches per 100 ticks before and after. Does it still find food? Does it stop turning? **↺ Restore it** switches it back on. Silencing only affects that one fish for its current life.

![A silenced neuron and the before/after catch rate](manual/n-lesion.png)

### World codes

Every Genesis 4 world has a **code** on the Keeper card, such as `G4-ABC123-160-0-90-12-2`: its seed, swimmers, map, lights, mutation and storyteller. The same code gives **the same world and the same evolution**, generation for generation, until someone intervenes (feeding, calling, changing settings or silencing a neuron). **Copy** it and send it to a friend; **Open a code** to play theirs. Your own world waits at home, as with missions. On a website, the copied link opens the world directly.

### Predictions

Once there are at least three big species, the Keeper card asks: **which species will grow the most in 3 generations?** Pick one. When the time comes you see how each one changed. A correct call earns 60 XP; a wrong one costs nothing. Your record (right / total) stays on the card.

![The Keeper card with a prediction, the storyteller and the world code](manual/n-keeper.png)

---

## 1. Quick start (2 minutes)

1. Open the page. The world is already **EVOLVING** at 5×. Tap **🎮 Play** to lead a species or raise a fish.
2. Tap **♪** for sound and **🗣** for voice.
3. Tap a fish. The **Selected swimmer** card shows its live brain.
4. Tap **◎ Follow** and pinch to zoom in. Watch for speech bubbles and the lavender "imagines" ghost.
5. Tap open water to feed them. Each feed is noted on the chart.
6. Tap **★ Adopt** to make that fish yours, and play **today's world** on the Keeper card.

Your first breakthrough (*First Light*) usually arrives within a generation or two, and every one of them grows your keeper rank.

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

**Lab tricks**

- Neurons with memory often respond to *last turn* or *food behind*: they remember. Silence one and watch the fish lose its way.
- Read the VOICE output: when it responds to *food close*, that fish is announcing food.
- Send a friend your world code before a big surprise, then compare whose fish did better after intervening differently.
- Predictions are easiest right after a surprise: which species copes best with the Shadow?

**Collector tricks**

- Words need evidence, and big tanks gather it faster: try 400 or 1,000 swimmers.
- Magenta words are rarer: worlds where food is scarce (Drought, low lights) push species to warn each other.
- Long lines come from strong species: adopt a fish from the biggest species in the Tree of Life.
- Close Genesis for 10 minutes, then come back: the recap shows what evolved without you.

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
- **Share cards** open the iPhone share sheet: Save Image, Messages, Instagram.
- **While you were away** works when you come back to the app after 3 minutes or more.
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
| The camera moved by itself | That's the director showing a big moment. Touch the tank to skip, or turn off 🎬 Director |
| Food vanished or a dark shape appeared | A surprise: Drought or the Shadow. It passes. Set the ✨ storyteller to Off for a calm tank |
| My keeper level is gone | Rank, Word Book and Bestiary are stored in this browser. Safari can clear site data; the iPhone app keeps its own |
