# Can a discovery outlive the fish that made it?

Research proposal for Genesis Aquarium, based on main 0d18f55. No changes to live simulation rules.

## Why start here

In index.html, sense supplies relative bearing, distance and one signed neighbor signal. think4 uses those inputs. reward updates lifetime offsets. next4 replaces the cohort together and baby initializes offsets to zero. Genes can preserve useful predispositions. Direct teaching across the replacement boundary has no overlap. Adding an elder interval is a small, testable change with a large visible consequence.

## Playable experiment

Select a named fish and train it to reach a feeding chamber through one of two symmetric gates. Introduce a novice. Show two colored paths, the moment a signal reaches the novice, and a replay with that signal muted. Remove the teacher. Let the novice choose alone. Then introduce a fresh novice and repeat. The user's question becomes whether a route they taught is still being taught five handoffs later.

Keep this as an optional side aquarium. Use a familiar adult and a genetically unrelated learner drawn from a common frozen pool. Assign permanent IDs and log teacher links separately from biological ancestry. Keep the adult's learned state intact. Never copy learned weights to the novice. Run fixed observation, joint practice and solo probe intervals. A novice that fails still counts. Stop a failed chain or record the failure before further training.

## Build order

1. Two gates. Hide food cues until commitment. Counterbalance demonstrated side, initial heading and start position. Block wraparound shortcuts. Log first gate, timeouts, path length and actual signal exposure. Require a solitary baseline near chance on balanced trials.
2. Teacher overlap. Preserve existing engine behavior outside the experiment. Add isolated, untrained-teacher, position-only, signal-only and shuffled-signal controls. Remove residual food and wakes before solo tests. Freeze plasticity during probes. Test after a delay. Compare independent chains, with paired world-level uncertainty intervals.
3. Replay. Record seed, engine revision, interventions, controller activations, eligibility traces, prediction state, fluid buffers and random stream position. Existing generation snapshots omit internal state. Start with replay from trial start and verify hashes. Run paired trials in a worker and render only selected paths on mobile.
4. Tradition. Use five successive replacements with no founder genes or direct founder contact after the first transfer. Compare adoption of opposite arbitrary routes across chains. Keep training exposure equal. Retention after teacher removal supports learning. Persistence across replacements supports transmission.
5. Improvement. In a second task allow progressively shorter routes. Compare against equally practiced individuals, fixed pairs and random replacement groups. Count cumulative improvement only when transmitted gains survive turnover and exceed controls.
6. Human interaction. Let the player name an observed call, listen to its rhythm and play it back in unfamiliar contexts. Test collisions with unrelated calls. A label supplied by the player is a hypothesis. To test recognition of speech, separately measure the acoustic classifier and the animal controller. Export successful call sequences as MIDI.
7. Dialects. Train isolated reefs, swap senders and receivers, control for ancestry and habitat, and compare within-group versus cross-group decoding. Test whether newcomers adapt. Add a museum exhibit with the actual evidence, including failures.

## Algorithms

Begin with the existing plasticity. If memory fails, compare a small gated recurrent controller against a matched feedforward baseline. For place memory try a decaying spatial reward grid with a memory-disabled control. If signaling never becomes useful, give only the scout visibility of a randomized target and reward the pair for the learner's correct choice. Keep a no-channel control. Avoid rewarding raw signal volume. A useful channel should improve held-out decisions.

For music, map measured call timing to onset and signal magnitude to velocity. Keep an unquantized trace alongside the musical rendering. For graphics, use a dashed line for possible reception and a solid branch only when a controlled replay changes an action. Show sample counts and uncertainty alongside any proposed translation.

## Research foundations

- [Laland and Williams, guppy route learning](https://pubmed.ncbi.nlm.nih.gov/9236013/) motivates novice tests after removing demonstrators.
- [Sasaki and Biro, replacement chains](https://www.nature.com/articles/ncomms15049) motivates fixed-pair controls and measurement of cumulative gains.
- [DeepMind, transmission in simulated agents](https://deepmind.google/blog/learning-robust-real-time-cultural-transmission-without-human-data/) motivates testing recall after a demonstrator disappears.
- [Bumblebee two-step learning](https://www.nature.com/articles/s41586-024-07126-4) suggests a later test involving a temporarily unrewarded intermediate action.
- [Lowe et al., measurement pitfalls](https://ifaamas.org/Proceedings/aamas2019/pdfs/p693.pdf) distinguishes informative signals from listener use.
- [Jaques et al., social influence](https://proceedings.mlr.press/v97/jaques19a.html) motivates counterfactual action comparisons.
- [Kirby et al., iterated learning](https://pubmed.ncbi.nlm.nih.gov/25062470/) motivates tracking how conventions change through repeated transmission.
- [Dalmaijer, social and memory-guided navigation](https://arxiv.org/abs/2206.06281) motivates testing simple spatial memory before adding a larger controller.

These studies motivate experiments. None establishes what Genesis swimmers can learn.

## Reproducible baseline

Run node signal-pilot.cjs from the repository root. The script uses the existing seeded test harness and instruments an in-memory copy. See [raw results](signal-pilot.csv). Each seed starts two fresh 40-fish worlds for 120 ticks. Both retain neighbor location sensing. One zeros the received signal. For every normal neighbor exposure we also evaluate the immediate turn with that one input zeroed. The CSV reports the mean absolute change in normalized turn output per world. Exposure events within a world are correlated. Independent units are seeds. Once trajectories diverge, later positions, food and random draws can differ. Zero can itself resemble a valid signal. Add distribution-matched shuffled controls before interpreting meaning.

Across 12 paired seeds, normal worlds collected 146 lights and muted worlds collected 136. Seven pairs favored normal, three favored muted and two tied. Mean paired difference was +0.83 catches per world, approximate 95% paired t interval −0.96 to +2.63. The equally weighted mean absolute turn change was 0.113 across worlds. This demonstrates sensitivity to the channel in fresh controllers. A reliable feeding benefit, learned meaning and teaching remain unproven.
