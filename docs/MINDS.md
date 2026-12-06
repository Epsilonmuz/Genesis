# Genesis Minds

[Open the experiment](https://epsilonmuz.github.io/Genesis/minds.html). The English web prototype runs locally. Aquarium remains available separately. No microphone, cloud model or native Swarm dependency.

## First five minutes

Watch the colored regions. Each team contains a sender and receiver. Pause, reveal the code and send a symbol. Try all four symbols with the same shift. Select another cell and see whether the same symbol still works. Turn on sound to hear a distinct pitch for each symbol. Use Teach to favor one symbol for zero, resume and track adoption. Change puzzle to test adaptation. Auto mode advances after 12 teams solve a puzzle. Inspect archived discoveries to recover older conventions. Export before restarting. Export is JSON for analysis only. Browser progress is device-local.

## Eight research directions

| Question | Implemented measurement | Next decisive experiment |
|---|---|---|
| Emergent problem solving | Exact accuracy over 16 combinations | Withhold combinations during evolution and score transfer |
| Self-organization | Local code agreement versus random pairs from the same population | Compare local reproduction with well-mixed reproduction across matched seeds |
| Language | Four arbitrary symbols acquire mappings through selection | Two-symbol sequences, unseen combinations and cross-community interpretation |
| Creativity | Archive distinct perfect codes per puzzle | Score behavioral novelty separately from quality and collapse equivalent symbol permutations |
| Collective intelligence | Split knowledge and an independent-message control | Add a third agent and remove links one at a time |
| Self-modification | Inherited logic circuits mutate in depth and entries | Compare fixed versus variable depth and evolve mutation rates under equal compute budgets |
| Open-ended evolution | Optional mastery-triggered cycling through 24 tasks | Generate new tasks, retain learnable challenges and test transfer against frozen archives |
| Human interaction | Send symbols, hear pitches and bias selection | Blind human decoding trials, then optional local speech input with separate recognition metrics |

## What the evidence means

Run node minds.test.cjs. At generation 300, the best team in each of seeds 1 through 12 solved all 16 cases of puzzle one. Independent messages average exactly 25% by construction because the target is uniform for each shift. All cases are used during selection. This measures coordination on the training puzzle. It cannot establish general reasoning. A separate illustrative seed 731 run favored symbol 3 after 250 generations and reached 143 of 144 adopters after 200 additional generations. That intervention directly rewards compliance.

The code is specific to a team. Partner compatibility is untested. Matching colors approximate matching codes. Neighbor agreement uses exact codes and counts each horizontal and vertical toroidal edge once. Copying can create clusters without social learning. Circuit edits occur during reproduction, under fixed mutation rules. A deeper circuit may be redundant. For each shift a single table can already solve the task. The archive counts distinct encodings, many equivalent under relabeling. There is no evidence here of consciousness, natural language, autonomous source rewriting or unlimited invention.

## Research basis

- [Foerster et al.](https://proceedings.neurips.cc/paper/2016/file/c7635bfd99248a2cdef8249ef7bfbef4-Paper.pdf) study learned communication under partial information. Genesis uses evolutionary selection.
- [Lowe et al.](https://ifaamas.org/Proceedings/aamas2019/pdfs/p693.pdf) motivate separating informative messages from causal listener effects.
- [Growing neural cellular automata](https://research.google/pubs/growing-neural-cellular-automata/) suggest future local damage and recovery tests. The current lattice uses local competition.
- [NEAT](https://pubmed.ncbi.nlm.nih.gov/12180173/) motivates evolving structure. Minds uses discrete gates.
- [MAP-Elites](https://arxiv.org/abs/1504.04909) motivates preserving multiple successful strategies.
- [Enhanced POET](https://proceedings.mlr.press/v119/wang20l) motivates jointly evolving challenges and solutions.
- [Hughes et al.](https://proceedings.mlr.press/v235/hughes24a.html) motivate measuring novelty and learnability together.
- [Iterated learning](https://pubmed.ncbi.nlm.nih.gov/25062470/) motivates passing conventions through successive participants.

## Highest-value next experiment

Train isolated populations. Freeze their controllers and exchange receivers. Measure within-population, cross-population and independently shuffled accuracy. Then permit a limited number of interactions and measure recovery on held-out tasks. Predefine independent seeds, sample counts and stopping conditions. Preserve failures. If conventions are incompatible yet transferable, build the next interface around a human translating between communities.
