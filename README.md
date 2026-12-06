# Genesis

**Current project** · [Fish milestones, integration steps and shared work board](docs/FISH.md). Start with identity, achievements and descendants. Run `node fish-milestones.test.mjs` alongside the existing checks. The observer awaits UI integration.

An interactive aquarium with 160 simulated swimmers. Open [the illustrated field guide](Guide.md) or [the engineering blueprint](CLAUDE.md).

Run locally with Python 3 from this folder.

    python3 -m http.server 8080 --bind 127.0.0.1

Open http://127.0.0.1:8080 in a browser. Run the logic checks with Node 18+ using `node test.cjs`, and the real-browser checks with `node .github/scripts/browser-check.mjs http://127.0.0.1:8080/ shots` (needs Google Chrome). What changed in the graphics/interaction upgrade, what was tested and what still needs a real phone: [docs/ELEVATE.md](docs/ELEVATE.md). No build or dependencies. The private hosted copy and this repository are separate. Committing here does not update the live site.

The baseline is the published HTML from revision c1c939dd5e0247464ab8eb4b8cef8741cf75a146. Browser startup on the owner's device remains unverified. The diagrams illustrate the controls.
