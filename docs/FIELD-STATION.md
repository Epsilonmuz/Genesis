# Genesis Field Station

## Try this first

Open Aquarium in English or Spanish. Select a fish, zoom in and look for the pale dots along its back. Count them, then inspect its vision. Find a faster swimmer and compare the fins. These are visual encodings of inherited numbers. They do not change the physics. At high populations extra detail is reserved for the selected swimmer.

Scroll to Field Station. Complete two generations to compare population averages. The bars span the normalized trait range. The oldest retained generation can change as history rolls over. A change in the average alone cannot establish adaptation.

Press Hear generations. Each generation contributes its highest-catch swimmer, with ties going to the first slot. Family selects a minor pentatonic pitch, positive output lifts it one octave, absolute signal controls velocity and horizontal position controls preview pan. The current generation is provisional. The last 64 eighth notes span eight bars in 4/4 at 100 BPM. The triangle preview uses A4 = 432 Hz and enables aquarium audio. Use Sound to mute. Browser MIDI exports pitch, velocity, duration and tempo. In FL Studio import the .mid and tune the receiving instrument down 31.77 cents from 440 for the same reference. The native iPhone bridge currently saves text worlds only, so MIDI export is hidden there. Transfer a world to the browser for MIDI.

Select an available discovery to inspect its generation. This pauses the world. Return to live to resume. A snapshot represents a generation boundary. Exact event footage is a future feature. Export important worlds before closing. Automatic saves retain fewer snapshots than a manual export.

## What a cue test measures

In Live, choose +1, −1 or silence. Keep other controls untouched for 120 simulation ticks. The experiment counts swimmers inside a radius of 110 around the center before and after. Δ is the average change per condition and n counts completed trials. Results are session-local. A new world clears them. An intervening hand signal invalidates the trial. Silence adds no hand. Existing food, currents, calls, selection and ordinary lifetime learning remain active. A closer neighbor can mask the cue. No microphone is used.

Feeding near the center in a separate interval pairs a positive signal with food. Alternate tests and include silence. Positive and negative are engine inputs, not words. Compare baseline and post-training differences across independent worlds. Never infer understanding from one approach.

## Engineering decisions and research

### 1. Graphics on iPhone and web

Aquarium uses the shared Canvas page inside WKWebView. Native Swarm uses a separate Metal engine and different rules. Keep that distinction visible. The new fin curves, vision dots and signal bars use existing traits, with no simulation randomness. The selected fish stays detailed. Other detailed bodies require zoom ≥ 1.6 and population ≤ 400.

Next, cache static silhouettes by quantized traits, animate tails separately and draw ambient light at half resolution. Compare against direct drawing before shipping a cache. In Metal, reuse instance buffers, shade fins in the existing fish pass and batch glow into a reduced-resolution target. Avoid CPU readback. Measure GPU time, overdraw and memory before adding refraction. Follow the selected fish with a damped camera using wrapped shortest displacement. Respect reduced motion, provide a fixed camera and encode signals with shape as well as color.

Test 160, 400 and 1,000 Aquarium swimmers at 1× and 3× zoom. Measure Swarm separately at 1K, 16K and 262K. Record device, OS, temperature state, p50/p95 frame time, memory and simulation ticks per second over ten minutes. Targets are 16.7 ms at 60 Hz and 33.3 ms in low power mode. Only offer 120 Hz when the measured budget permits. Reduce decorative passes before lowering simulation fidelity.

References: [Canvas optimization](https://developer.mozilla.org/en-US/docs/Web/API/Canvas_API/Tutorial/Optimizing_canvas), [Metal frame pacing](https://developer.apple.com/documentation/metal/achieving-smooth-frame-rates-with-a-metal-display-link), [GPU counters](https://developer.apple.com/documentation/xcode/analyzing-apple-gpu-performance-using-counter-statistics).

### 2. Identity, memory and emergent social behavior

Genesis already uses evolving topology, species, reward-modulated traces, fluid advection and a behavioral archive. Preserve the seeded baseline. Add immutable world, generation and birth-slot IDs with both parents for crossover. Names and family colors cannot serve as unique IDs. Keep a compact pedigree outside snapshot copies. Mark missing ancestors unknown. Track direct offspring separately from descendants reachable by multiple paths.

For place memory, compare a decaying grid of experienced reward against a memory-disabled sibling on held-out food layouts. Estimate individual exploration from repeated novel-zone entries with opportunity counts. Show uncertainty. Avoid permanent personality labels from one run. For schooling, report alignment, nearest distance and cohesion separately. Scripted steering belongs in a labeled comparison mode. Measure spontaneous coordination without that steering.

References: [NEAT](https://nn.cs.utexas.edu/downloads/papers/stanley.ec02.pdf), [MAP-Elites](https://arxiv.org/abs/1504.04909), [Reynolds flocking](https://www.red3d.com/cwr/papers/1987/boids.html).

### 3. Spoken cues and social transmission

Start with two user-defined labels and a manual fallback. Offer push-to-talk with explicit consent, local processing when supported, and an obvious recording indicator. Default to discarding raw audio. Track recognizer errors separately. If transcription maps “food” to +1, the fish receives +1. A stronger experiment feeds normalized log-mel features into a small temporal encoder and evaluates unfamiliar speakers, recordings, noise and similar-sounding distractors.

Compare current plasticity against a simple prediction-error baseline V ← V + α(r − V), a frozen learner and shuffled labels. Counterbalance which cue earns food. Randomize location and delay. Freeze updates in reward-free probes. Record actual exposure, latency, signed approach, false alarms and omissions. Split by world and speaker before fitting. Use paired world-level confidence intervals. Test reversal, extinction and delayed recovery. Predefine outcomes before opening the held-out data.

To test transmission, train demonstrators on opposite routes, introduce naive observers, remove demonstrators and test observers alone. Include solitary, untrained-demonstrator and shuffled-call controls. Repeat with unrelated replacements. Compare route retention after founders disappear. For dialects, estimate held-out decoding within and across groups while controlling for food geometry and relatedness. Mutual information alone cannot establish meaning.

References: [fish auditory discrimination](https://pubmed.ncbi.nlm.nih.gov/11051508/), [guppy social learning](https://pubmed.ncbi.nlm.nih.gov/9236013/), [prediction error review](https://pmc.ncbi.nlm.nih.gov/articles/PMC4862921/), [Apple on-device recognition](https://developer.apple.com/documentation/speech/sfspeechrecognitionrequest/requiresondevicerecognition).

### 4. Museum, replay and return visits

The implemented discovery links reuse bounded history. Next store event tick, engine version, parent IDs, compact checkpoint, RNG state and ordered interventions. Verify replay hashes against the original run. If a checkpoint is missing, offer the surviving summary. Keep favorite exhibits outside rolling history with explicit storage limits and export.

For time away, offer optional bounded catch-up on resume, with progress, cancellation and a pre-run checkpoint. Use an identical fixed tick loop and report only completed ticks. Separate elapsed wall time from simulated time. Test clock rollback, interrupted writes, battery limits and long gaps. iOS background scheduling cannot guarantee continuous execution. [Apple Background Tasks](https://developer.apple.com/documentation/backgroundtasks).

A useful return card names one changed lineage, shows its earlier and current traits, and offers one experiment. Evaluate voluntary return visits, discovery revisits and completed experiments with opt-in aggregate counts. Avoid fabricated events, streak penalties and forced notifications.

### 5. Sound and scientific instruments

Keep scheduling on the Web Audio clock. For longer live scores use a short look-ahead queue, bounded voices, gain envelopes and a master limiter. Test headphones, mono, Bluetooth route changes, interruption recovery and mute. Native binary MIDI sharing needs a size-limited bridge with a fixed extension and safe filename. Add separate instrument tracks for families, an optional mirrored second eight bars and a tuning note in the export.

For a spectrogram use a Hann-window STFT with 2,048 samples and 512-sample hops. At 48 kHz this gives 23.44 Hz bin spacing and 10.67 ms between columns. Label synthesized audio separately from raw neural output. Add a call raster aligned to food exposure, an activation trace, a migration density map and a parent comparison. Preserve units, time ranges and sample counts. A glowing node indicates activation only.

References: [Web Audio](https://www.w3.org/TR/webaudio/), [AudioParam](https://developer.mozilla.org/en-US/docs/Web/API/AudioParam), [FFT sizing](https://developer.mozilla.org/en-US/docs/Web/API/AnalyserNode/fftSize), [Apple interruptions](https://developer.apple.com/documentation/avfaudio/avaudiosessioninterruptionnotification).

## Delivery sequence

1. This branch adds trait graphics, population comparison, generation music, browser MIDI, cue observations and discovery navigation.
2. Next validate on a physical iPhone and desktop browsers, then ship durable IDs and replay checkpoints together.
3. Add controlled learning, voice and transmission experiments after reproducible replay.
4. Add optional catch-up, new habitats, native Swarm visual parity and signed platform releases after device profiling.

Run node test.cjs for regression checks and node test.cjs --cue-baseline for the paired pilot. Run python3 package_genesis.py with Pillow after staging new files. Browser and Xcode builds still need separate verification.

## Paired pilot results

[Raw CSV](cue-baseline.csv). Twelve independent seeds, 40 fresh Generation 1 swimmers each, three matched starts per seed, one 120-tick observation per condition. No deliberate training. Mean changes in center occupancy were −0.25 fish for positive, −0.58 for negative and −0.17 for silence. These small exploratory differences provide a baseline only. The population can move even in silence. Replicate with larger populations and randomized locations before drawing conclusions about cue preference.
