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

## Breakthroughs, ages and omens (v3)

- **Breakthroughs.** Each tribe builds up inspiration (more with curious people, elders, writing, stories and your help). When it is full and an idea is within reach, they make a breakthrough: the world slows, the camera flies to the inventor, a pillar of light rises and a card names the idea. The first tribe to find an idea earns 20 faith, later ones 12. Ten ideas: fire, stone tools, baskets, fishing spears, granary, farming, metalwork, boats, medicine and writing.
- **Ages.** Wanderers, Fire, Tools, Harvest, Metal, Legends. Each tribe card shows its age, a gold bar to the next idea and what that idea needs. Tap a card to fly there.
- **Ideas travel.** When people of two tribes meet, the one that knows less hears about an idea the other knows and gets closer to it.
- **Omens.** Storms (lightning hunts the forests), droughts (berries stop growing near a camp until you send rain), fevers (heal the sick one with Bless, or they may die; medicine cures fevers) and comets (every tribe dreams of new ideas).
- **New powers.** Inspire (12) unlocks after the island's first breakthrough: tap a person to give their tribe a head start and make them the next inventor. Feast (15) unlocks after three: tap a camp for joy, friendships, love and inspiration.
- **No dead ends.** If a tribe dies out, two adults from the largest tribe leave to rebuild its camp.
- **On iPhone** the game runs on the Forward+ renderer over Metal: ambient occlusion, bounced light, volumetric mist, 4x MSAA, high-resolution soft shadows, ProMotion (120 frames a second) and haptics for breakthroughs, lightning and new powers. The web build keeps the lighter Compatibility renderer.
- Add `?days=6` to the web address to skip ahead and preview a later island.

## A human life

Every person lives a whole life, in game days: **baby** (to 1), **child** (to 3.5), **teenager** (to 5.5), **adult** (to 14), **elder**, then death of old age at about 17 to 23.

- **Five ways to learn.** Trial and reward; copying a role model (babies watch their mother, children often copy a parent); stories from elders by the fire; your praise and scolding; and sleep. How strongly they learn depends on age: most in childhood, least in old age. Teenagers try more things.
- **Memory and sleep.** New lessons go into short-term memory and fade while awake. Sleeping at night moves them into long-term memory, which children partly inherit.
- **Personality and needs.** Traits come from the parents: curious or steady, brave or cautious, warm or solitary, patient or restless. Besides hunger and rest they feel loneliness (one of the brain's senses), mood and grief.
- **Bonds.** Friends from time spent together, falling in love, couples raising children, mothers feeding babies, grief for a parent, child, partner or best friend.
- **Life story.** The person panel lists their milestones: first steps, first word, first berries, first catch, growing up, friends, love, children, grandchildren, mastery, discoveries, stories told, losses, death. Press **Follow life** to have each milestone announced; when they die you see their epitaph and can follow one of their children.

## How you play

You are the tribes' god. You have **faith**, shown at the top. Miracles cost faith; you earn it by answering prayers (+15), reaching goals (+10) and, slowly, from a growing people.

- **Prayers.** Tribes pray for what they lack: berries, a forest, stone, rain, a blessing or your guidance. A golden beam rises over their camp and the prayer appears at the bottom of the screen; tap it to fly there and get the right tool. Unanswered prayers expire.
- **Teach a mind.** Tap a person. **Praise** or **Scold** what they are doing right now: it changes their learned weights (the gold lines in their brain), so they do it more, or less, in moments like this. **Whisper** suggests a task; they do it, and then learn from how it turned out.
- **Goals.** The goal line at the top shows the next one; tap it for the full list.
- **Sound.** Sea, wind, birds, rain, fires, the work of axes and picks, chimes for births, discoveries and answered prayers, and a soft generated score that changes from day to night. The Sound button mutes it. On iPhone, tap the screen once to start the audio.

## Controls

- Drag to turn the camera, pinch or scroll to zoom, two-finger drag to pan.
- **Select** then tap a person: their life, skills and live brain, with Praise, Scold and Whisper. Tap a neuron in the brain to read what it responds to. **Follow** keeps the camera on them; **Bless** (5 faith) fills their hunger and energy and takes away their fear.
- **Berries 8 / Forest 10 / Stone 10**: tap the land to add food, trees or rock there.
- **Rain 15** makes everything on the island regrow five times faster for a while; **Lightning 12** burns the trees where it strikes and sends people nearby running home in fear.
- **II** pauses; the speed button cycles 1x, 3x and 10x.
