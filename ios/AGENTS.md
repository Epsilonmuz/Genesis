# Genesis for iPhone: handoff for AI helpers (ChatGPT / Codex, GitHub Copilot, Claude)

Branch `ios-app`. Native Swift + Metal app in `ios/`. Owner: Edison (Epsilon Sounds). Target device: **iPhone 17 Pro Max** (A19 Pro, 6-core GPU with Neural Accelerators, 12 GB, vapor chamber, 120 Hz ProMotion). Deployment target iOS 16; built with Xcode 26.

## Ground rules
- Work on a branch off `ios-app`, open a pull request into `ios-app`. Don't push to `main`.
- Record what you claim and your results in the **Shared work board** below before editing.
- Every push touching `ios/` runs `.github/workflows/ios-build.yml` on a GitHub Mac:
  - **build**: unsigned iPhone build; errors appear as annotations on the run.
  - **simulator**: launches the app with `-GenesisSmokeTest <population>` at 1,024 / 16,384 / 262,144 swimmers, screenshots it, and force-pushes the screenshots and `smoke-*.json` speed reports to the `ios-ci-results` branch.
- Keep the engine equations identical to the web engine (repo `CLAUDE.md`, "State and equations"). Rendering and UI must never consume engine randomness.
- Never commit user world saves.

## Map
| File | Role |
|---|---|
| `Engine/Core.swift` | SplitMix64 PRNG (state saved as text), `Buf<T>` raw buffers, config, instance structs shared with Metal |
| `Engine/Engine.swift` | `SimEngine` protocol; `Engines.make/load` picks CPU (< 65,536) or GPU (≥ 65,536) |
| `Engine/World.swift` | CPU engine: spatial grid + all cores via `concurrentPerform`, collection settled in swimmer order |
| `Engine/GPUWorld.swift` + `Render/Sim.metal` | GPU engine: per tick gridClear → gridCount → gridScan → gridScatter → think → resolve → respawn; evolve/clearHaul/scatterLights at generation end; packFish for the renderer. Counter-based RNG (seed, g, t, index) |
| `Engine/Simulation.swift` | Sim thread (8 ms timer), speed/credit, MAX, thermal back-off, UI publishing, saves, smoke mode |
| `Engine/SaveFile.swift` | `.genesis` binary saves; also reads older JSON and web-page downloads (`WebImport.swift`) |
| `Render/Renderer.swift` + `Render/Shaders.metal` | MTKView renderer: background, trails, lights, swimmers, rings; draws GPU worlds straight from sim buffers |
| `UI/RootView.swift` | Chooses Aquarium (default) or Swarm; smoke tests always open Swarm |
| `UI/AquariumView.swift` | WKWebView running the bundled repo `index.html`; bridge messages `say`, `hush`, `buzz`, `save`, `image` (share cards), `swarm` from `window.webkit.messageHandlers.genesis` |
| `UI/*` | SwiftUI: top bar, controls, inspector + brain view, Lab, Insights |

Struct layouts shared between Swift and Metal (`FishInstance` 40 B, `LightInstance` 16 B, `RingInstance` 32 B, `Uniforms` 48 B, `SimParams` 80 B) must change together on both sides.

## Next steps (open)
1. **Bigger brains on the Neural Accelerators.** Batch all swimmers' brains as one matrix multiply with Metal 4 tensors (`MTLTensor`, Metal Performance Primitives), so brains can grow to 32–64 hidden units with memory and neighbor sensing. Keep the 4-unit classic brain as the default and as the fallback for pre-A19 GPUs.
2. **Measure on the real phone**: ticks/s at 1x / 80x / MAX for 65k, 262k, 1M; frame time; memory; thermal state after 10 minutes of MAX.
3. **Family tree / lineage view** using the parent IDs both engines already record.
4. **TestFlight**: needs Edison's paid Apple Developer account; then add App Store Connect API key secrets and an archive + upload job.

## Shared work board
| Date | Who | Branch | Claim | Result |
|---|---|---|---|---|
| 2026-12-05 | Claude | `ios-app` | Native app, CPU engine, Metal renderer, GPU engine (65k–1M), CI build + simulator smoke test | Builds clean with Xcode 26.3 (0 errors). Not yet run on a physical iPhone. |
| 2026-12-06 | Claude | `genesis-all` | Genesis 4 aquarium in the app (bundled `index.html` + native voice, haptics, Files saving), Swarm/Aquarium switch, CI aquarium screenshot and trace | See the CI run on `genesis-all`. Not yet run on a physical iPhone. |
