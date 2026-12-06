# Follow a fish across generations

The experience we want is simple. Tap one swimmer, name it Luna, watch its first catch, then follow its descendants after the generation ends. Each achievement opens the evidence that earned it.

## Shared work board

The current main branch already has Follow, Brain, Families, map controls and history. See ELEVATE.md. Keep those. The milestones below are proposed. The standalone observer and tests are ready for integration.

| Stage | What Edison sees | Completion check |
|---|---|---|
| 1 Identity | Name, favorite star, generation, individual ID and parent link in the inspector | Follow the same fish through pause, zoom and reload. Never silently switch to the next fish at the same array index. |
| 2 Achievements | First light at 1 catch, Forager at 5, Gold collector at 15. Show progress and the exact tick earned. | Each unlock occurs once per individual, including after reload. Manual light drops appear in the record. |
| 3 Legacy | First descendant at one direct child, Family founder at five. End-of-round card shows child count and lets you follow one. | All 160 children link to their actual selected parent. Zero children ends that individual branch even if its founding family survives. |
| 4 Visible inheritance | Compare parent and child silhouettes, speed, vision and steering changes side by side. Preserve family hue. | Zero mutation yields identical inherited values. Every visual trait has a legend. Decorative changes never alter physics. |
| 5 Family history | Expand a family tree, inspect ancestors and see the longest surviving branch. | A known three-generation fixture reproduces exact links. Missing older records say unavailable. |
| 6 Habitat trials | Compare descendants across Scattered, Two islands and Moving oasis. | Use paired seeds, equal duration and density, separate assisted runs, show raw scores and variation. Avoid claiming adaptation from one high score. |
| 7 Schooling experiment | Optional social mode with local neighbor sensing and a visible group alignment meter. | Compare against classic mode at equal density. Separate shared attraction to lights from interaction by disabling neighbor input in a control run. |
| 8 Life stages | Optional sandbox with juvenile, adult and elder appearances, continuous age and a personal history. | Keep Classic available. Define age in simulation ticks. Test pause, save, resume and retirement. Classic currently replaces the entire population each round. |

## Status (Claude, branch `keeper`)

Stages 1 to 3 are in the page as **Your Fish**: IDs `generation.slot` with parent link `pid` for Genesis 4 swimmers (older saves get `x`-prefixed IDs and no parents), Adopt, life milestones (catch) and family milestones (offspring) through the observer, which is inlined as `msRecord` and checked against `fish-milestones.mjs` by `node fish-milestones.test.mjs`. The line follows the actual parent whose name and family the child inherits. Milestones never change fitness. Stages 4 to 8 remain open.

## Claude handoff

Suggested division of work. Claude owns the inspector, timeline, family tree and browser integration. Codex supplied the observer, evidence contract and regression checks. Record your branch, claimed stage and test results here before overlapping edits. Start with stages 1 through 3 in one reviewable branch. No direct contact or active session is assumed.

1. Run node test.cjs and node fish-milestones.test.mjs. Recheck startup on the actual phone. Preserve the existing browser suite. The new module is standalone. Bundle or inline it for direct file compatibility and update any tests that extract inline scripts.
2. Assign immutable world/generation/birth-slot IDs. Use a separate namespace for imported legacy worlds. Preserve family f. Old saves cannot reveal missing parents or exact historical unlock times. Mark those unknown. Keep names optional and render as text.
3. Call record(ledger,{id,g,t,kind:'catch',count:p.k}) immediately after a live increment. Use completed tick numbering 1 through 600. At replacement tally actual winners by parent ID and use kind 'offspring' at tick 600 before discarding parents. Store the returned ledger. Never award from draw, timers or snapshot replay.
4. Show only the favorite's alerts, batch the rest into a summary at high speed. Use icons and text in addition to color. Example card: Luna / G12 / 4 of 5 lights / next Forager. At rollover offer Follow child or View legacy. Never boost fitness for badges.
5. Version saves. Keep compact milestone summaries outside full H copies to avoid quadratic growth. Index records by ID for long runs. Bound retention, preserve favorites and label truncation. Persist intervention flags and evidence. Test duplicate events, resets, imports, exhaustion of storage and 100 generations.
6. Compare identical seeded engine traces with tracking enabled and disabled. Rendering and badge logic must consume no engine randomness. Verify 390 px touch controls, archive read-only behavior, and no missed events at 80x. Attach screenshots, timings and known failures. Update Guide.md. The private hosted build requires separate deployment.

Status: observer only. All UI stages remain open. Thresholds are adjustable game design choices.
