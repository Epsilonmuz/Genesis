# Genesis — Divine Experience

## Play
Choose your tribe. Tap **Ascend** (next to the breakthrough bar) to open the Divine Sanctum. Complete milestones and the timed prayer trial to earn permanent XP, skill points, relics and a hall of exceptional minds. Close the Sanctum to return to the world.

* **Mind**: select a living child or adult in the world, open Ascend → Mind, choose an intention, draw a trail and release. It whispers the real action (2 faith); the individual attempts it and learns under existing simulation rules. The trail, particles and haptics are feedback, not proof of mastery.
* **Powers**: spend earned points to unlock Life Brush (berry groves), Earth Artist (stone), Stormcaller (rain), or Guardian Circle (bless). Draw a trail over the world; up to three valid, spaced targets per cast. Normal faith costs apply. Open Ascend or press Escape to cancel. Two-finger touches cancel the stroke.
* **Quests**: milestones reward distinct learners, answered prayers, own-tribe discoveries, descendants, exceptional minds, rescue and voyages. The optional trial asks for three prayers within two simulated days.
* **Relics**: permanent earned trophies; exceptional minds must meet the actual skill and active-neuron criteria. The profile, unlocked powers and trophies save to a separate local ConfigFile. They are not cloud synced. Timed trials are session-only.
* **Worlds**: four seeded archipelagos, progressively scarcer food and supplies. Save your current island through Plan → Archive before leaving; travel replaces the active session. Historical visits cannot award progression or activate Sanctum powers. Worlds are resource variants, not new biome art.

## Integration
The new layer is in scripts/divine.gd. The main scene adds one UI entry and hooks existing teaching, whisper, bless, breakthrough and input callbacks. No modifications to brain, simulation, terrain assets, audio assets, archive format or deployment. Continue Claude's current work independently; preserve the new hooks when resolving main.gd conflicts.

## Verification
The standard headless simulation suite now checks XP boundaries, one-time rewards, unknown powers and skill point overspending. Test the complete scene on desktop and phone: choose a tribe, guide three different individuals, unlock a brush, draw across land, verify faith and visible resources, test insufficient faith, open/close Ascend during a stroke, try historical replay, restart and verify the profile, and verify native vibration. Check landscape/portrait and browser persistence. Those end-to-end checks are not yet confirmed.

## Deliberate limitations
This implementation reuses the existing world model and audiovisual assets. It does not add freeform height deformation, river hydraulics, true physical demonstration learning, new biome graphics, dream/genes manipulation, 3D trophy models, an independent avatar realm, voice narration, or real music/rhythm gameplay. The permanent player layer is the first integrated foundation for those later mechanics, not a claim that all are complete.
