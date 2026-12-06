# Genesis Wilds: Storm Relay

Lead Nomi out of camp and back before nightfall. Harvest two fiber, craft a signal kit, light the beacon, and return. Default **Blackout** also requires recovering a power cell at the waystation. **Relay** is a longer-clock practice contract with no power cell. Three regions each have their own names and terrain treatment, starting conditions and weather distributions; **New storm** switches the forecast and trail closures for that region. Energy, water, a one-use ration, and single-use field supplies make the return trip a real constraint. Inspect a move’s cost before choosing it. **Scout one move** shows one recommendation without taking it for you.

On a completed run, the game stores the player’s state–action examples. **Let Nomi lead** starts the selected contract again and lets you watch the decisions. **Take over** permits correction mid-run. Fully solo success earns one of six seals. Lessons and records stay in the browser. An unfinished run is not saved as a successful example.

The policy is interpretable imitation, not the optional scout solver. It retrieves an exact example if the whole contract/state matches; otherwise it compares same-location demonstrations against the current energy, water, mission progress, forecast, kit, power, and recent repetition. It considers only legal actions. When examples are too dissimilar, Nomi asks for help. There is no guarantee of generalization. The optional Scout button uses an independent bounded search: it does not train or steer the creature unless the player chooses to follow that recommendation.

In the fixed test across three regions, training on three completed Blackout routes per region led to 12 solo wins in 36 held-out storms. Exact replay reproduces different valid taught strategies in the same conditions. A separate solvability test found a winning route within the turn limit on all 72 tested region/forecast/difficulty combinations.

Run `node --test expedition.test.cjs`. The full web package caches this standalone game and leaves the original forage-and-teach game intact.
