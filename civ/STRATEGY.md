# Genesis — Strategy and Landmarks

The existing world, neural agents, family trees, divine powers, prayer system, relics, voyages and civilization ages remain available. Command is the new RTS control layer.

## Play
1. Choose a tribe. The command strip shows its food, wood, stone and ore.
2. Command → Workers: select individuals with checkboxes, All, or Pick on map (tap individuals, press Done). Selected people have green rings. Assign food, wood, stone, or builder roles; Auto returns independent choice. A worker may eat, rest and deliver cargo before returning to their job. Move group uses the existing individual orders and trust rules.
3. Command → Build: choose an affordable structure, tap dry ground to preview a foundation (green/red), then tap near the same spot to confirm. Construction spends the tribe's resources, not faith. Sites must be near the home camp, reachable, on the same island, clear of huts and other foundations. Assign builders; they must physically reach the site and do work. Multiple builders speed completion. Construction is measured in simulated time and pauses with the world.
4. Command → Landmarks: inspect progress, fly the camera to a structure, upgrade up to level 3, or activate its power. A completed structure keeps its previous benefit while being upgraded. Construction is visible in 3D and completion produces a pillar, toast, sound and haptic cue.
5. Plan → Archive saves building and worker state with the island. Historical strategy sessions are read-only from the command interface. Existing divine progress is separate.

## Structures
Lodge expands population capacity; Farm adds renewable berries and gathering bonus; Lumber camp boosts wood gathering; Quarry boosts ore/stone gathering; Workshop increases carrying capacity; Guard hall improves combat strength.

Temple of Wisdom: earned exceptional-mind relic; stronger plasticity, active consolidation.
Hall of Ancestors: earned family relic; stronger parental experience inheritance, active elder stories.
Tower of Discovery: earned discovery relic; faster research, active inspiration.
Fountain of Life: earned rescue relic; faster rest recovery, active healing of injury/fear.
Celestial Observatory: astronomy; scheduled omen countdown and season information (not a prediction of exact event).
Gateway of Worlds: earned voyage relic; passive faith and access to the existing realm menu, which retains its XP unlock rules.

Active landmark abilities cost 5 faith and have a one-simulated-day cooldown. Bonuses cap at six total levels per building kind.

## Integration and boundaries
strategy_rules.gd owns deterministic economy and construction; strategy_view.gd owns UI, selection rings and procedural models; main.gd contains small view hooks; sim.gd integrates gathering, research, recovery, housing, inheritance and combat. No replacement of Claude's orders, map, character art, neural architecture or divine systems. Placement has no full collision mesh or navigation mesh. Structures are inspectable from the camera, not walkable interior levels. Buildings and upgrades are not yet destructible; no dedicated recruited military classes, formation combat, fog of war, independent resource markets, or new campaign missions in this change. Existing raiding remains available. Art is original procedural geometry, not Age of Empires assets.

## Verification
Headless tests cover placement, resource deductions, locked relics, role assignments, self-care, worker completion, upgraded economic effects and save/restore. CI must pass and physical phone/desktop interaction should be tested: portrait command layout, two-tap placement, multiple worker selection, complete a farm and upgrade it, activate a landmark, save/reload, and ensure map/people/Ascend remain accessible. Do not consider this release verified until these checks are complete.
