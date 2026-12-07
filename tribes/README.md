# Genesis Tribes on the web (Three.js)

Play: https://epsilonmuz.github.io/Genesis/tribes/ (iPhone: Safari, then Share → Add to Home Screen)

The same game as the Godot version in [../civ](../civ/README.md), rebuilt for the browser with better graphics:

- **Light:** a physical sky that moves from dawn to sunset to a starry night, sun and moonlight with soft shadows, light from the sky on every model, filmic colour (ACES), ambient occlusion and glow on High.
- **Water:** coloured by the real depth of the sea floor, clear over sand and deep blue offshore, with waves, sun glints, a reflection of the sky and surf along the shore.
- **World:** a hand-made low-poly island in one style: rounded trees, pines and palms that bend in the wind, tens of thousands of grass tufts and wildflowers, chunky rocks, berry bushes and glowing crystals, thatched huts and buildings that appear as each tribe learns, puffy clouds that cast shadows, circling gulls, fish under the surface and fireflies at night.
- **Light and lens:** a painted sky that runs from dawn through golden hour and sunset to a moonlit night, soft shadows that follow the camera, stylized water with clear shallows, light dancing on the sand and rolling surf, and a tilt-shift lens that makes the island read like a model.
- **People:** animated KayKit characters that walk, run, chop, gather, eat, sit, sleep and cheer.
- **Interface:** a phone-first layout, a person sheet with their life story and live brain, prayers, goals, and a settings panel (graphics High / Medium / Low, sound, music). The game lowers its own graphics once if a device struggles.

## Files

| Path | What |
|---|---|
| `js/sim.js`, `js/brain.js` | The simulation and the brains, plain JavaScript with no graphics (deterministic: the same seed gives the same island and lives) |
| `js/world.js` | Renderer, terrain, water, sky, light, post-processing |
| `js/art.js` | The procedural low-poly art: trees, rocks, grass, huts, buildings, clouds |
| `js/models.js` | Places the art on the island (instanced), camps, birds, fish, fireflies, animated KayKit people |
| `js/fx.js` | Fire, smoke, sparkles, rain, lightning |
| `js/audio.js` | ElevenLabs recordings and synthesised chimes |
| `js/main.js` | The game loop, camera, touch controls and interface |
| `test/sim.test.mjs` | Tests: `node tribes/test/sim.test.mjs` |
| `vendor/three` | Three.js r187 (MIT) |

The art and sound live in `civ/assets` and are copied in when the site is published.

## Run locally

From the repository root, serve `tribes/` with `civ/assets` available at `tribes/assets` (for example `ln -s ../civ/assets tribes/assets` once), then `python3 -m http.server 8080` and open http://localhost:8080/tribes/. Add `?seed=1234` to pick an island and `?q=low|medium|high` to force a graphics level.
