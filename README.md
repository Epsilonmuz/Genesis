# Genesis

Artificial life you can play with: creatures and people whose brains learn, evolve and pass knowledge on.

## ▶ [Play Genesis Tribes](https://epsilonmuz.github.io/Genesis/tribes/)

<p>
<img src="docs/tribes/camp.jpg" width="250" alt="The Shore tribe's camp in the morning">
<img src="docs/tribes/praise.jpg" width="250" alt="Praising a person at night">
<img src="docs/tribes/life.jpg" width="250" alt="A person's life panel">
</p>

A god game on a low-poly island. Three tribes live where the land gives them different resources: the Shore by the sea, the Woods in the forest, the Stone in the hills. Every person has a learning brain and lives a whole human life: they grow up, copy their parents, hear the elders' stories, learn from what works, keep their lessons by sleeping, fall in love, raise children, grieve and die.

You are their god. Answer their prayers, praise or scold what they do (it changes their brain), whisper ideas, and follow one life from birth to epitaph.

- **Play:** https://epsilonmuz.github.io/Genesis/tribes/ (on iPhone: Safari, then Share → Add to Home Screen)
- **Download:** [latest release](https://github.com/Epsilonmuz/Genesis/releases/tag/tribes-latest): web build, iPhone Xcode project, and the aquarium lab packages
- **How it works and how to play:** [civ/README.md](civ/README.md)
- **Source:** [tribes/](tribes/) is the web game (Three.js: real-time shadows, ambient occlusion, glow, depth-shaded water, a sky that changes through the day). [civ/](civ/) is the Godot version used for the iPhone app. Both share the same simulation, brains and art.

## More in this repository

| Experiment | What it is |
|---|---|
| [**Genesis Web Lab**](https://epsilonmuz.github.io/Genesis/) | The original aquarium: swimmers grow brains, learn, split into species and invent a language you can hear. [Manual](docs/MANUAL.md) · [Field Station](docs/FIELD-STATION.md) · [iPhone app](ios/README.md) |
| [**Storm Relay**](https://epsilonmuz.github.io/Genesis/expedition.html) | Teach Nomi a whole expedition: weather, supplies, gear, the relay, the way home. [Guide](docs/STORM-RELAY.md) |
| [**Genesis Wilds**](https://epsilonmuz.github.io/Genesis/wilds.html) | Teach Nomi by example, send it out alone, earn seals across three worlds. [Guide](docs/WILDS.md) |
| [**Cortex Body**](https://epsilonmuz.github.io/Genesis/cortex-body.html) | A neural controller steering real motor dynamics. [Methods](docs/EMBODIED.md) |
| [**Genesis Cortex**](https://epsilonmuz.github.io/Genesis/cortex.html) | Spiking neurons, delayed reward and memory. [Experiments](docs/CORTEX.md) |
| [**Genesis Minds**](https://epsilonmuz.github.io/Genesis/minds.html) | Abstract agents evolve a shared code. [Guide](docs/MINDS.md) |

More notes: [Talking brains and sound](docs/TALKING-BRAINS.md) · [Genesis 4 algorithms](docs/GENESIS4.md) · [Frontier](docs/FRONTIER.md) · [Graphics upgrade](docs/ELEVATE.md) · [Classic guide](Guide.md) · [Engineering brief](CLAUDE.md)

## Run the aquarium lab locally

    python3 -m http.server 8080 --bind 127.0.0.1

Open http://127.0.0.1:8080 in a browser. Run the logic checks with Node 18+ using `node test.cjs`, and the real-browser checks with `node .github/scripts/browser-check.mjs http://127.0.0.1:8080/ shots` (needs Google Chrome). Pushing to `main` publishes the site.

## Credits

Genesis Tribes art: [KayKit](https://kaylousberg.com) by Kay Lousberg (CC0). Genesis Tribes sound effects and daytime music made with ElevenLabs.
