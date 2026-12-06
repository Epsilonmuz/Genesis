# Genesis: graphics and interaction upgrade (branch `elevate-ui`)

## What stayed exactly the same
- **The engine.** `child`, `light`, `scatter`, `fresh`, `next`, `tick`, `score`: same equations, same use of `Math.random`, same 160 swimmers, same 600-tick generations. The only addition is an optional `onCollect` hook. It runs after a light is collected, is used only for visual effects, and does not change any state.
- **Saves.** Same JSON `{s,H}`, same local key `epsilonGenesis01`, same 30-second checkpoint and `pagehide` save, same 12/120 snapshot limits, same `restore` validation. Worlds saved by the old page load unchanged, and the old page can load worlds saved by this one.

## What is new
**Graphics**
- Deep-sea tank: depth gradient, drifting light shafts, parallax plankton and a vignette.
- Bioluminescent swimmers: family-coloured glow, gradient body, dorsal fin, eye, and a tail that wags with speed and turning. Short motion trails.
- Lights glow and pulse. Each catch makes a small spark burst, and dropping lights sends out a gold ripple.
- Focused swimmer: rotating reticle, shaded vision field, and a gold line to the light it is tracking.
- Snapshots get a lavender tint and a "SNAPSHOT · GENERATION n" label.
- Sharp on Retina screens: canvases render at device pixel ratio, up to 2×.

**Interactions**
- Zoom with pinch, the scroll wheel or the +/− buttons. Drag to pan. **Follow** keeps the camera on the selected swimmer.
- Tap a swimmer to select it. Tap open water to drop 15 lights, as before. Both are logged.
- **Brain view.** The selected swimmer's controller is drawn live: four inputs (side, ahead, near, turn), its 4 tanh neurons and the steering output. Edges are coloured by weight sign and sized by strength, and nodes glow with their activation.
- **Families panel.** A share strip plus the top 6 lineages. Tap one to spotlight that family in the tank (Esc clears it).
- **History chart.** Labelled axes, mean lights (gold), surviving families (mint), and lavender dashed markers where you changed the world. Hover for values; click a point to open that snapshot.
- **Live / Paused / History** switch, a status pill, 1×/5×/20×/80× speed buttons, map cards with mini illustrations, toasts for generation results and world changes, and a save status line.
- **Keyboard.** Space pauses, N steps one generation, 1–4 set the speed, F follows, H opens history, L returns to live, ← → move between snapshots, +/− zoom, Esc deselects.

**Startup reliability** (brief, priority 1)
- The error panel stays on screen (it is no longer hidden by the next frame). It shows the message and the browser, plus a **Retry** button that never clears saves.
- A **watchdog**: if fewer than 3 frames are drawn within 3 s, the panel opens with the frame count, canvas size and current tick.

## Tests that actually ran
- `node test.cjs`: **PASS**. It now uses a full stub DOM and keeps every original assertion. Added checks:
  - light collection
  - wrapped sensing at both edges
  - corrupted imports rejected atomically (four bad files, world unchanged)
  - archive capped at 120
  - an old-format save round-trips
  - Live/Paused/History modes, tap-to-select, tap-to-drop and the brain/chart drawing all run.
- `node .github/scripts/browser-check.mjs http://127.0.0.1:8080/ shots`: **19/19 passed** in headless Chrome 13x (Linux):
  - frames drawn; the cycle changes within 2 s; no error panel on a healthy start
  - pause holds; Next generation steps exactly one and pauses; resume continues
  - tapping a swimmer selects it (real pointer events); tapping water drops lights
  - wheel zoom works; clicking the chart opens that snapshot; Space pauses and resumes
  - no horizontal overflow at **390 px** and **320 px**; it animates at both widths and in landscape (844×390)
  - New world needs a second tap, then starts fresh (pop-up dialogs replaced with in-page ones)
  - no page errors

## Not verified (needs a real device)
- **Phones.** Real iPhone Safari, the in-app browser and Android Chrome: touch pinch on hardware, background/resume and memory at 80×. The headless phone runs emulate the viewport only.
- **The hosted copy.** The original "blank / inactive" report did not reproduce in desktop Chrome: the baseline starts and animates. The likely cause is access to the private hosted copy (sign-in) or a specific mobile browser. The new watchdog and error panel will now show the reason on screen.
- **Deployment.** Pushing this branch does not update the separately hosted site.
- **Later brief items not done here.** Seeded PRNG with saved state, versioned saves, branching experiments and the family tree. They change the engine or the save format, so they are left for a separate change.

## Reproduce locally
1. `python3 -m http.server 8080 --bind 127.0.0.1` from the repo folder, then open http://127.0.0.1:8080
2. Expect the status **EVOLVING** and a Cycle ring that fills within 2 s.
3. Press **Pause** (it holds), **Next generation** (it goes up by exactly 1 and pauses), then **Resume**.
4. Tap a fish: the brain view updates. Press **Follow** and pinch or scroll to zoom.
5. Let 3+ generations finish, then click a point on the chart to open that snapshot. **Return to live** goes back.

## Screenshots
| Before (390 px) | After (390 px) | After (320 px) |
|---|---|---|
| ![](shots/before_390.jpg) | ![](shots/after_390.jpg) | ![](shots/after_320.jpg) |

![Desktop](shots/after_desktop.jpg)
![Follow camera, zoomed](shots/after_follow.jpg)
![History snapshot](shots/after_history.jpg)
