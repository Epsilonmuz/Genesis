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
