# Genesis Tribes

A guiding-god game on a low-poly island. Three tribes (the Shore, the Woods, the Stone) start in different landscapes with different resources. Every person has a brain made of three layers:

- **Instincts**: inherited and evolving. Hunger leads to eating, carrying leads home, tiredness leads to rest.
- **A network with memory neurons**: inherited, with evolving time constants.
- **Experience**: learned during life from rewards (eating when hungry, bringing home what the tribe needs, resting when tired). Children inherit a share of their parents' experience; how much is a gene called culture.

People gather berries, wood, stone, ore and fish, build huts, have children, teach skills around the fire, and discover technologies: fire, stone tools, baskets, fishing spears, the granary, farming and metalwork.

You shape the island: plant berries, grow forests, raise stone, send rain or lightning, and bless people. Tap anyone to see their life and their live brain; tap a neuron to read what it responds to.

## Build

Godot 4.4 (Compatibility renderer). GitHub Actions (`.github/workflows/civ.yml`) imports the project, runs the headless simulation tests (`tests/run_tests.gd`), exports the web build to the `civ-web` branch and exports an unsigned iPhone Xcode project.

To open it yourself: install Godot 4.4, open `civ/project.godot`.

## Play

- **On a Mac:** install Godot 4.4.1, open `civ/project.godot`, press Play (F5).
- **In a browser or on iPhone Safari:** https://epsilonmuz.github.io/Genesis/tribes/ (add it to the Home Screen for full screen). The site is rebuilt whenever the game changes on main. The `civ-web` branch holds the exported page. It must be served over HTTPS (or `localhost`); opening `index.html` from disk does not work. Add `?seed=1234` to the address to pick an island.
- **On iPhone:** download the `GenesisTribes-ios-xcode-project` artifact from the latest Actions run, open `GenesisTribes.xcodeproj` in Xcode, choose your Apple ID team under Signing, plug in the phone and press Run.

## Controls

- Drag to turn the camera, pinch or scroll to zoom, two-finger drag to pan.
- **Select** then tap a person: their life, skills and live brain. Tap a neuron in the brain to read what it responds to. **Follow** keeps the camera on them; **Bless** fills their hunger and energy and takes away their fear.
- **Berries / Forest / Stone**: tap the land to add food, trees or rock there.
- **Rain** makes everything on the island regrow five times faster for a while; **Lightning** burns the trees where it strikes and sends people nearby running home in fear.
- **II / 1x / 3x / 10x** sets the speed.
