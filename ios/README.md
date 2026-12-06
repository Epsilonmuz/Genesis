# Genesis for iPhone

A native iPhone version of Genesis (Epsilonmuz/Genesis), with two modes:

- **Aquarium** (opens first): the repo's own `index.html` (Genesis 4: growing brains, species, language, sound, voice, breakthroughs, missions) bundled into the app and run in WebKit. The project references `../index.html` directly, so every change to the web page ships in the next app build. A small bridge (`UI/AquariumView.swift`) adds iPhone speech voices, sound with the silent switch on, haptics for breakthroughs, and saving worlds to Files. The page only uses the bridge when `window.webkit.messageHandlers.genesis` exists; in browsers nothing changes.
- **⚡ Swarm**: the native Swift + Metal engine below, for giant classic swarms. Switch with the ⚡ Swarm button in the tank and the lavender fish button beside the speeds. The swarm pauses while the aquarium plays.

Player manual with screenshots: [docs/MANUAL.md](../docs/MANUAL.md).

## Open it
1. Unzip, then double-click **Genesis.xcodeproj**. Xcode opens with all the code in place.
2. Click the **Genesis** project in the left sidebar, then the **Signing & Capabilities** tab. Under **Team**, pick your Apple ID (a free one works: Xcode ▸ Settings ▸ Accounts ▸ +).
   If Xcode says the bundle ID is taken, change `com.epsilonsounds.genesis` to something unique, such as `com.edison.genesis`.
3. Plug in your iPhone, pick it at the top of the Xcode window, and press **Run** (▶).
   First time only: on the iPhone, turn on **Settings ▸ Privacy & Security ▸ Developer Mode**, then trust your developer profile under **Settings ▸ General ▸ VPN & Device Management**.
4. No iPhone handy? Pick an iPhone simulator and press Run. It works, but the speed numbers mean nothing there.

Needs iOS 16 or later. Use the newest Xcode your Mac can run; Xcode must be new enough for the iOS version on your phone. Apps installed with a free Apple ID stop opening after 7 days; press Run again to reinstall.

## What's new compared with the web page
**Engine (Engine/World.swift)**
- **Spatial grid.** Lights are sorted into 240-unit cells, so each swimmer checks only the 9 cells around it instead of every light. Same nearest light as the web scan (checked against brute force at all four population sizes).
- **All CPU cores.** Sensing, the brain and swimming run in parallel slices across every core. Catches are then settled one by one in swimmer order, so results don't depend on thread timing.
- **Seeded and reproducible.** One saved random stream: same seed + same settings = same evolution, and a reloaded world carries on exactly.
- **Swarm sizes.** 160 (classic) up to 16,384 swimmers. The tank grows with the population so density stays fair.
- **Crossover selection** (optional). Two tournament winners mix their genes before mutation.
- **MAX speed.** Runs evolution as fast as the phone allows. Insights shows ticks/s, ms per tick, distance checks/s and brains run/s.

**Graphics (Render/, Metal)**
- Every swimmer, light and trail is drawn on the GPU in one pass, up to 120 fps on ProMotion screens.
- Swimmers glide smoothly between sim ticks, with glowing bodies, wagging tails, light trails, light shafts and plankton.
- Catch sparks, drop ripples, the selected swimmer's vision field and a reticle.

**App**
- Pinch to zoom, drag to pan (the tank wraps forever), tap a swimmer to inspect it, tap water to drop lights.
- Inspector with a live brain view, **Follow** camera, **Lineage** (keep following a child when the generation ends) and family spotlight.
- Lab: habitat, light density, mutation, selection, population, seed, new world, export, import.
- Insights: charts for lights per swimmer, surviving families, speed and vision, leading families and the notebook.
- Saves itself every 30 seconds and when you leave the app. Opens worlds downloaded from the Genesis web page.

## Unchanged from the web engine
Same equations: 27 genes, 4 tanh units reading side/ahead/near/turn, speed 0.65 + 2.1·a0, vision 35 + 200·a1, collection under 8 units using the pre-move distance, 600-tick generations, best-of-4 tournament with score = lights − 1.6·a0², same mutation sizes and clamps.

Two small differences: lights caught in a tick are replaced at the end of that tick, not instantly mid-scan; and the random numbers come from a seeded generator instead of Math.random.

## Not yet verified
This project was written without a Mac, so it has **not been compiled or run yet**. Expect Xcode might flag a few small errors on the first build; paste them back and they'll be fixed. Real-phone speed figures are still to be measured.
