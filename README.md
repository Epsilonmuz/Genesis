# Genesis

## [Play Storm Relay](https://epsilonmuz.github.io/Genesis/expedition.html)

Teach Nomi a whole expedition: plan around weather, ration supplies, craft gear, light the relay, and make it home. [How to play and how the strategy model works](docs/STORM-RELAY.md).

## [Play Genesis Wilds](https://epsilonmuz.github.io/Genesis/wilds.html)

Teach Nomi by example, send it out alone, and earn seals across three worlds. [How to play and what the creature learns](docs/WILDS.md).

## [Launch Cortex Body](https://epsilonmuz.github.io/Genesis/cortex-body.html)

Give a simulated creature a cue and watch its neural controller steer real motor dynamics. [Controls, evidence, and methods](docs/EMBODIED.md).

## [Launch Genesis Cortex](https://epsilonmuz.github.io/Genesis/cortex.html)

Inspect spiking neurons, test delayed reward and remove a feedback connection to see what memory it supports. [Experiments, controls, and research roadmap](docs/CORTEX.md).

## [Launch Genesis Minds](https://epsilonmuz.github.io/Genesis/minds.html)

Watch abstract agents evolve a shared code, test their coordination and teach a symbol. [Experiment guide and research](docs/MINDS.md)

## [▶ Open Genesis Web Lab](https://epsilonmuz.github.io/Genesis/)

[Jump to Field Station](https://epsilonmuz.github.io/Genesis/#fieldCard) · [Download the standalone aquarium](https://raw.githubusercontent.com/Epsilonmuz/Genesis/main/index.html) · [Deployment status](https://github.com/Epsilonmuz/Genesis/actions/workflows/web-lab.yml)

On iPhone, open the lab in Safari and choose Share → Add to Home Screen. Worlds stay in your browser. Export important worlds before switching devices or clearing site data.

The Web Lab is built from this repository on every push to main. Close all lab tabs and reopen to pick up an offline cache update. If hosting is disabled, select GitHub Actions in [Pages settings](https://github.com/Epsilonmuz/Genesis/settings/pages) and run Publish Genesis Web Lab from the deployment status link.

[Field Station guide and research](docs/FIELD-STATION.md) · Zoom into inherited traits, compare generations, test two signals against silence and turn aquarium history into a MIDI melody.

An interactive aquarium where swimmers grow brains, learn, split into species and invent a language you can hear.

**[Read the illustrated player manual: docs/MANUAL.md](docs/MANUAL.md)**: every screen, control, breakthrough and mission, with screenshots, creative tips and experiments. The older classic-version guide is [Guide.md](Guide.md); the engineering blueprint is [CLAUDE.md](CLAUDE.md).

**iPhone app:** [ios/](ios/README.md) ships this same page as its Aquarium mode (with iPhone voices, haptics and saving to Files), plus a native Metal Swarm mode for up to 1,048,576 swimmers.

Run locally with Python 3 from this folder.

    python3 -m http.server 8080 --bind 127.0.0.1

Open http://127.0.0.1:8080 in a browser. Run the logic checks with Node 18+ using `node test.cjs`, and the real-browser checks with `node .github/scripts/browser-check.mjs http://127.0.0.1:8080/ shots` (needs Google Chrome). What changed in the graphics/interaction upgrade, what was tested and what still needs a real phone: [docs/ELEVATE.md](docs/ELEVATE.md). Talking brains, sound and Spanish: [docs/TALKING-BRAINS.md](docs/TALKING-BRAINS.md). Genesis 4 algorithms: [docs/GENESIS4.md](docs/GENESIS4.md). Frontier features: [docs/FRONTIER.md](docs/FRONTIER.md). Voice: the 🗣 button (key V) speaks the followed swimmer's decoded words aloud, high for cyan and low for magenta, and a narrator reads breakthroughs, mission results and answered calls, in English or Spanish (browser speech synthesis; off until tapped). Player manual: [Genesis: The Field Guide](https://claude.ai/artifact/GLGvJHeeMLsc51qfnFy2Rb) (private until shared). No build or dependencies. The private hosted copy and this repository are separate. Committing here does not update the live site.

The baseline is the published HTML from revision c1c939dd5e0247464ab8eb4b8cef8741cf75a146. Browser startup on the owner's device remains unverified. The diagrams illustrate the controls.
