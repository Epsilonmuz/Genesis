# Teaching a person in Genesis Tribes

Select someone, open Mind and scroll below the neuron diagram.

1. Enter **casa**, select **Go home**, then press **Teach**. This records an association for that individual.
2. Press **Test**. Recall is free and leaves memory unchanged. Try the same word with a stranger.
3. Press **Mark brain**, then **Say**. A recognized command uses the normal whisper, costs two faith and sets an intent. Terrain and needs can affect what happens next.
4. Tap a neuron. The panel shows activation times each outgoing weight, split into base and plastic components. These are contributions before planning. The percentage point changes compare current action probabilities with the marked moment. Other experiences can also change them.
5. Follow a family. Every five simulation seconds a living parent within four tiles can pass one association to a child. Check the source beside the word. Repetition strengthens recall. Tied meanings produce uncertainty.
6. Toggle orbit while following. Scrub the map or play the last 180 samples. Colors distinguish tribes and white squares mark homes. The live island keeps running unless paused separately.

## Model boundaries

Words use decaying association scores. Recall requires a unique winner scoring at least 0.35. Memory half-life varies around the parental average with Gaussian variation and bounds of 45–240 simulation seconds. Vocabulary must be learned. These are game parameters. The seven action meanings are fixed. This system runs alongside tribal diplomacy vocabulary. It has no grammar, object recognition or free-form conversation.

The map stores positions and homes for roughly 15 simulated minutes in memory. It cannot restore terrain, weather, brains or an earlier playable save. Regeneration clears the archive. Custom lessons are session-only.

## Integration for concurrent development

Keep the Mind panel registration in main.gd and the Person fields, generation reset, birth trait, sample hook and heir guard in sim.gd when reconciling branches. The separate lesson scripts own the new logic. No changes to deployment, assets or Claude's branch are required by this patch.

Run from civ with Godot 4 after importing the project.

    godot --headless -s tests/learning.gd
    godot --headless -s tests/lesson_ui.gd
    godot --headless -s tests/run_tests.gd

Check mobile keyboard, scrolling, camera motion and web export on device before release. Future work includes contextual generalization tests, individual diplomatic comprehension, persistent world snapshots and historical 3D rendering.
