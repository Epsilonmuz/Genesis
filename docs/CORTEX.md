# Genesis Cortex: a neuron-first research lab

No aquarium, avatars, or claims of consciousness. The unit of progress is an experiment someone else can replay. Open `cortex.html`, train 400 trials, replay either pulse order, inspect or stimulate a neuron, change a synapse, and remove the original engine’s feedback loop. Export evidence as JSON.

## Current experiments

**1. Spiking signal order.** 64 neurons (48 excitatory, 16 inhibitory), sparse signed outgoing connections with 2–11 ms delays, 1 ms simulation ticks, leaky voltage, adaptive thresholds and a 3-step refractory interval. The circuit and noise are seeded. With threshold and reset, the voltage step is `v ← max(−1.5, exp(−Δt/τ)v + Σ delayed impulses + noise)`. The readout uses a spike trace `f ← exp(−Δt/58 ms) f + spike`. Its stochastic policy is `p(B first) = sigmoid(w·f)`; after action `a`, it updates each weight by `η (reward − baseline)(a − p) fᵢ`, with small decay and clipping. This is a reward-trained readout, not e-prop, and not training the recurrent circuit. The fixed initial output and count-only control are exactly 50% on balanced data. Random reward is independent of the outcome and matched on initialization, timing, noise and budget.

Across seeds 1–12 after 400 trials each, trained accuracy was **1,152 / 1,152 (100%)**, versus **577 / 1,152 (50.1%)** with random reward. The no-recurrence model also got **1,152 / 1,152 (100%)** with training. The test gaps (40, 56, 72, 88 ms) are not in training, but lie between training gaps: this is interpolation within a small synthetic task. The trace can preserve relative recency; this benchmark cannot credit recurrence. Report the three counts together; individual random-reward seeds can be below or above chance.

**2. Pair-timing and delayed credit.** An isolated, externally paired two-unit protocol uses `e = sgn(Δt) exp(−|Δt|/20 ms) exp(−lag/300 ms)`, with `Δt = t_post − t_pre`. Positive reward changes the bounded conductance proxy by `0.14 e`; no reward leaves the weight unchanged. A toy model inspired by three-factor plasticity, not a recreation of a biological preparation or the main circuit’s learning rule.

**3. Feedback lesion in Genesis 4.** Use the original two synchronous tanh passes per tick, on a hand-wired input → hidden → output circuit with an optional hidden self-loop. Both conditions receive one signed cue and 32 blank ticks. Disabling the loop keeps the initial response and makes all blank-tick outputs zero. This constructed witness demonstrates persistence in the original update rule; it does not tell us how often naturally evolved Genesis networks discover it. Ticks are discrete, not milliseconds in this bench.

**4. Evolved delayed recall.** A population of 24 small recurrent networks uses the original two-pass tanh rule. Six elites survive each generation; mutations perturb, add or zero weights. The objective scores a signed answer at a go cue, with a penalty on pre-go output. Test clips are balanced and noisy, with matched noise for both signs, and the go inputs themselves carry no label. At 60 generations on seeds 1–12, intact recall reached **1,079 / 1,152 (93.7%)** at held-out delays (7, 16, 24 and 40 ticks); resetting the same winning networks every tick produced **576 / 1,152 (50%)**. Weakest seed: 70/96. This is causal evidence that these evolved controllers rely on persistent state for this task. It is not yet a demonstration of long-term spiking memory, general-purpose learning, or robust memory under distribution shifts other than these delays and noise seeds.

## Next gates: progress measured, not inferred

1. **Transfer the validated recall protocol to the spiking circuit.** Deliver a balanced 1-bit cue, insert a blank/noisy interval, and reveal the output gate at an unseen delay. Clear or sharply limit readout traces before the go cue. Compare recurrent training, matched no-recurrence training, test-time state reset, a temporal shuffle, and simple delay-line or GRU baselines. Report accuracy versus delay, per-seed paired differences, and drop after targeted versus random lesions. Predeclare held-out delays and report weak seeds; do not call it recurrent memory if the controls tie.
2. **Move learning into the circuit.** Establish a reference implementation in Brian2; compare current LIF against a conductance-based/adaptive exponential module with identical tasks and timestep convergence checks. Then compare fixed reservoir, local reward-gated eligibility, and e-prop against a surrogate-gradient/BPTT ceiling. Add reversal learning and retention trials before adding inhibitory homeostasis, rewiring or evolution. Measure error, spikes per trial, synapses, generalization and forgetting. Evolve topology only after these controls, giving evolution and fixed-size models a matched compute budget.
3. **Scale what already works.** Benchmark 64 → 512 → 4,096 nodes by measured live frames, simulation throughput and memory on desktop and iPhone. Keep the deterministic scalar engine as the reference; move sparse synapse delivery to Worker/WASM before evaluating WebGPU. Compare CPU/GPU outputs within documented tolerances; render sampled activity separately so graphics cannot change the simulation. Add interactive causal maps: impulse response, state trajectories, lesion pairs and replayable experiment snapshots. Label device measurements separately from emulation.

## Sources

- [Gerstner et al., integrate-and-fire models](https://neuronaldynamics.epfl.ch/online/Ch1.S3.html)
- [Maass, Natschläger & Markram, real-time computing with liquid-state dynamics](https://pubmed.ncbi.nlm.nih.gov/12433288/)
- [Izhikevich, spike timing and delayed reward](https://pubmed.ncbi.nlm.nih.gov/17220510/)
- [Brette & Gerstner, adaptive exponential integrate-and-fire](https://pubmed.ncbi.nlm.nih.gov/16014787/)
- [Bellec et al., eligibility propagation in recurrent spiking networks](https://www.nature.com/articles/s41467-020-17236-y)
- [Vogels et al., inhibitory plasticity and excitation–inhibition balance](https://pubmed.ncbi.nlm.nih.gov/22075724/)
- [Original Genesis 4 brain update](https://github.com/Epsilonmuz/Genesis/blob/9a89702f886354b4acec722d4c28847a7e95d5bf/index.html#L405-L434)

Run the supplied tests with `node --test cortex.test.cjs`.
