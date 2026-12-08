# Raise a learner and revisit their island

## Try a sentence the person has never heard

1. Select a person and open **Mind**. Scroll below the neuron diagram.
2. Teach **casa** as **Go home** and **duerme** as **Rest**.
3. Enter **casa duerme** and press **Test**. You should see both intentions in order. Try the reverse order. Testing is free.
4. Press **Say** to spend two faith per intention. The first uses the ordinary whisper. Subsequent intentions start at decision boundaries. Hunger, terrain and interruptions can affect the outcome. Another whisper cancels the queue.
5. Try the phrase with a stranger. Watch nearby children and neighbors pick up words. The vocabulary panel names the latest teacher.
6. Tap a parent portrait to follow a living parent or see a deceased parent's deeds. Portraits reflect inherited appearance, mood, age and heir status.

People can coin names after rewarding actions. The interpreter combines remembered chunks and prefers longer learned expressions when they reduce the number of chunks. Unknown phrases fail without a charge. Seven action meanings are available. This is a small compositional vocabulary without general conversation or object grounding.

Memory scores decay with an inherited half-life of 45–240 simulation seconds. Recall needs a unique winner scoring at least 0.35. These are game parameters. Diplomatic vocabulary is separate. Trade and treaty checks use the two participants' current translations. The tribe overview aggregates encountered vocabulary.

## Inspect a decision

Press **Mark brain** and compare the next action probabilities in percentage points. Tap a neuron for its activation times each outgoing weight, split into base and plastic contributions before planning. Other experiences can change the probabilities. The prediction score measures model error.

## Keep your island

Choose **Plan → Archive → Save island**. This replaces one local slot. Load from the opening tribe chooser or Archive. Loaded worlds start paused. Press play to continue. Save before closing. Browser storage belongs to that browser and site and may be cleared. There is no cloud sync.

## Walk through history

After choosing a tribe, open **Plan → Archive**, choose a timestamp and press **Visit in 3D**. The game rebuilds a playable island from that checkpoint. Explore or run an alternate future. Choose **Plan → Archive → Return to present** to discard the visit and resume the original island paused. Return before closing. The protected present and checkpoint list live in memory.

The game samples every 30 simulated seconds, keeping up to 12 compressed worlds within a soft 16 MiB budget. Snapshots over 32 MiB uncompressed are skipped. The separate Mind map samples people and housing every five seconds. Camera position, transient animations and audio are recreated. The event tour remains available under History.

## Integration and verification

Keep the archive startup and Plan hooks in main.gd, personal translation and intent fields in sim.gd, and the Mind registration when combining branches. Archive format 1 stores simulation script fields, metadata, RNG state, people, brains and word memory. Review the schema when adding object-valued fields.

Run from civ after importing assets with Godot 4.4.1.

    godot --headless -s tests/learning.gd
    godot --headless -s tests/archive.gd
    godot --headless -s tests/lesson_ui.gd
    godot --headless -s tests/visit.gd
    godot --headless -s tests/run_tests.gd

The visit test writes user://test-only.bin. Verify the virtual keyboard, touch scrolling, local storage and checkpoint performance on physical iPhone hardware before release.
