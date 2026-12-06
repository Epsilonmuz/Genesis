# Genesis Cortex: Embodied Lab

Open `cortex-body.html`, press Show blue or Show coral, then compare trials. The page is standalone and runs without a network, account, camera, sensors, or microphone. Everything here is software simulation. When bundled into Genesis Web Lab, Cortex Body is linked from the lab and its circuit-only counterpart.

## The loop

At each tick the simulated chassis senses:
- A signed optical cue only in the first part of the arena.
- Two distance-to-boundary rays offset from its heading.
- Its heading and a floor marker, plus a constant bias.

A six-unit recurrent tanh circuit computes two motor signals using two synchronous passes per tick. The cue label does not enter the dynamics or controller anywhere else; it is used for scoring. Throttle controls forward velocity; the difference between motors controls yaw. Both velocities have inertia; wall contact restricts motion and slows the body. The model intentionally omits richer tire dynamics and a physical penalty for tipping. Its animation draws the simulated trajectory, rays, controller values, and motor commands rather than driving them.

Gate crossing is evaluated from pose; a middle arrival, one too close to a wall, or timeout scores no gate. Population size is 28, with 6 elites over 72 generations, preserving both continuous and checkpoint conditions in training. Fitness includes progress, lateral distance to the target, physical contact count, and correct gate arrival. Training does not script any steering. A seed-17 specimen is precomputed and shipped for immediate interaction; use Evolve to start a different brain from scratch.

## Controls and evidence

Continuous mode does not move or reset the body artificially. In the two matched-pose modes, the cue turns off and a later checkpoint sets both runs to the same position, heading and velocity, so differences in pose alone cannot encode the answer. The reset condition additionally clears all hidden and motor-output state before every subsequent neural tick. Compare 48 trials evaluates both memory conditions across paired left/right cues with identical body variation per pair. Reset failures include no-gate arrivals rather than guessing those as correct.

Held-out body-perturbation draws across independent evolutionary seeds 1, 3, 17, 47, and 101 (24 trials per condition per seed):
- Continuous motion: 107 / 120 correct.
- Matched pose, brain intact: 101 / 120 correct.
- Matched pose, brain reset: 6 / 120 correct, 6 wrong, 108 no gate.

The severe reset condition can disrupt locomotion as well as recall. The strongest comparison is that reset makes paired left and right trajectories identical after matching the body, so they carry no information about the initial cue, whereas the intact condition discriminates reliably. No claim is made that the reset only affects memory. The worst intact seed scored 12 / 24. The randomized starts, light strengths and wheel perturbations are held out but come from the same parameter ranges; this is not transfer to a novel arena or hardware.

Run `node --test cortex-body.test.cjs`. This is a recurrent rate controller, not a spiking circuit. A meaningful next milestone is the same body and sensorimotor task with a spiking motor controller and fault injections (one motor loses power; one range sensor goes dark) that test recovery rather than adding decoration.
