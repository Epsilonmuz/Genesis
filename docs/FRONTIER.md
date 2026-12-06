# Genesis frontier: imagination, a translator for their language, nature that adapts, legendary breakthroughs

These features apply to new worlds; classic worlds are unchanged. The original-engine comparison still passes: 550 ticks, identical.

![Speech bubbles](shots/v5_bubbles.jpg)

## Imagination and curiosity (a world model in every swimmer)
- **The world model.** Each swimmer has a small predictor: 42 weights, learned during its life by LMS, a simple online learning rule. From what it senses and does now, it predicts its next food senses (side, ahead, near).
- **Surprise.** Surprise is the prediction error, measured only while the swimmer chases the same light. Each swimmer shows it as SURPRISE.
- **Inherited genes.** Two new genes: **curiosity**, how much surprise itself rewards learning (intrinsic motivation), and the **imagination learning rate**.
- **The ghost.** The selected swimmer's prediction is drawn as a dashed lavender ghost labelled "imagines": where it expects its food to be.
- **What happened in a 50-generation run.** Average surprise fell from about 0.25 to 0.11 as models improved. The inherited imagination rate rose to 0.66.

## The Rosetta Stone (a live translator)
- **What it counts.** For every species (or founding family in classic worlds), the game counts what is true around a swimmer when it glows low, quiet or high. It tracks 10 contexts: food close, food ahead, food on the left, food on the right, crowded, your hand is the nearest voice, hungry, rushing, strong current, and no food in sight.
- **How a word is decoded.** A glow's *word* is the context most over-represented when that glow is used (its **lift**). The translator shows a word only with enough evidence:
  - at least 300 counts, and 150 for that glow
  - the context happens 2–85% of the time
  - lift of at least 1.4
- **How the counts age.** Counts halve each generation, so the dictionary follows the language as it drifts.
- **What you see.** Speech bubbles appear over the swimmer you follow and a few callers on screen. The Language panel shows each species' cyan and magenta words with their lift.
- **Real decoded words.** From a 30-generation browser run: "food on my right" (cyan), "food on my left" (cyan, and in another run magenta), and "hungry" (magenta). In one run a single species used cyan for food on its right and magenta for food on its left.

## Nature adapts (an automatic curriculum)
- **How it works.** An optional World control. When average lights per swimmer go above 12, food gets scarcer. Below 5, it gets more plentiful.
- **Weather and maps.** Every 10 generations the water currents strengthen or weaken. Every 15, the map changes.
- Every change is written to the field notes and marked on the chart.

## Legendary breakthroughs and the Chronicle
- **Tiers.** 29 breakthroughs across three tiers: common, *rare* and **legendary**. Legendary ones get their own announcement: an aurora, pink-gold title and a longer sound sting.
- **The new legendaries:**
  - Rosetta Stone and Vocabulary: evolved words, held by a species at least 10 generations old, with lift of at least 2 (Vocabulary: at least 1.8)
  - A Word for You
  - Foresight: average surprise at or below 0.09 after generation 20
  - Cambrian Explosion: 22 species at once
  - Deep Time: generation 100
  - Living Fossil
  - Babel
  - Balance of Nature
  - Genesis Complete: 25 breakthroughs found
- **The Chronicle** lists everything your world achieved, in order.

## Tests
- **`node test.cjs`: PASS.** Covers:
  - surprise falls as the model learns
  - the translator finds the planted context and refuses thin evidence
  - contexts are counted from the senses
  - nature adjusts food and keeps a run counter
  - tiers, and the dictionary-based legendaries (including the 10-generation age rule)
  - the legendary announcement
  - a save round trip, and corrupt translator or imagination data rejected
- **Headless Chrome: 35 / 35.** Includes a real 30-generation evolution with the translator's decoded words printed, the legendary announcement, and Nature adapts.

## Not verified
- Real phones. Imagination and the translator add roughly 0.7 ms per tick at 160 swimmers in the Node test harness.
- How often "A Word for You" (a signal that means the keeper's hand) evolves. It needs you to feed and call a lot.
- **Correlation is not meaning.** The translator reports what a glow goes with, not what a swimmer "intends".
