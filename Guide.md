# Genesis field guide

[Open the private simulation](https://epsilon-genesis-aquarium.purecrumb6.chatgpt.site)

## Find your way around

![Illustration of Find your way around](plate1.svg)

**Start here**

Open the live site in Safari or Chrome and sign in if prompted. The world starts at 5x. EVOLVING and a changing Cycle confirm that time is passing.

**1   Transport**

Pause freezes motion. Resume continues. Next generation finishes the current round and pauses. New world replaces the run after confirmation.

**2   Counters**

Generation counts rounds. Cycle tracks 600 ticks. Families counts surviving founding lines. Mean haul averages lights collected so far and resets each round.

**3   Aquarium**

Tap a swimmer to inspect it. On a phone, scroll below the water for World controls and the inspector.

## Read a swimmer

![Illustration of Read a swimmer](plate2.svg)

**The body and tail**

Body color follows a founding family. The eye shows heading. The animated tail helps you see motion. Similar colors can be hard to distinguish, so check the family number.

**The two circles**

The white ring marks the inspected swimmer. The larger faint circle shows its vision radius. The inspector follows the current leader until you select an individual.

**Try it**

Pause, tap a swimmer, then tap empty water nearby. This moves 15 existing lights into a cluster. Resume at 1x and watch the turn. A swimmer can sense a light without steering toward it.

**At the edge**

Opposite edges connect. A target across the boundary may be closer than it appears.

## Change the world

![Illustration of Change the world](plate3.svg)

**Three maps**

Scattered spreads lights across the tank. Two islands concentrates them near two fixed centers. Moving oasis shifts where replacements appear. Existing lights stay put until collected or redistributed.

**Available lights   /   15 to 160**

Changing density or distribution immediately redistributes the lights. The population stays at 160 swimmers.

**Mutation chance   /   0 to 50 percent**

This applies separately to each inherited number at the next generation. Zero still allows existing families to gain or lose representation.

**First experiment**

Use 90 lights and 12 percent mutation. Watch five rounds, then change only the map. Compare five more rounds. Changing difficulty can shift scores immediately. Repeat before drawing conclusions.

## Read history and save

![Illustration of Read history and save](plate4.svg)

**The gold line**

Each point is the completed mean haul. The chart is empty until round one ends. Height rescales to the peak. The example above uses invented values to show how to read a dip.

**Time machine**

Drag the slider to pause on a snapshot. Replay snapshots advances through still frames. Return to live resumes the current world. Past frames cannot restart a branch.

**Keep a world**

Download world saves the live state and up to 120 snapshots as JSON. Resume from file replaces the live world and pauses. Press Resume. Future random choices can differ.

**Automatic saves**

The app attempts a local checkpoint every 30 seconds and on page exit, retaining 12 snapshots. Check the message. Export before resetting or changing browsers. Sleeping devices can suspend the simulation.

## Inside the engine

![Illustration of Inside the engine](plate5.svg)

**Sense and steer**

The nearest visible light supplies relative direction and proximity. Four small mathematical units combine these with the last turn. Their output rotates the swimmer. Within eight units of a light it earns one point.

**Score and inherit**

After 600 ticks the app saves a snapshot. For each new swimmer it draws four candidates and copies the highest scorer. Score equals haul minus a speed penalty. A family can vanish by chance.

**What changes**

Each swimmer has 27 inherited numbers. Two control speed and vision. The other 25 control steering. New swimmers start in random positions with zero haul.

**What to measure**

Look for repeatable changes in behavior across several runs. One dominant color identifies shared ancestry. It does not establish intelligence or a superior strategy.

## When nothing moves

![Illustration of When nothing moves](plate6.svg)

**No controls or sign-in loop**

Open the hosted link in a full browser with the account that owns the private site. An attachment preview may display static controls. Record whether you reached the aquarium.

**Controls visible but frozen**

Check the status. For ARCHIVE choose Return to live. For PAUSED choose Resume. Press Next generation once. The generation should increment and pause. Resume again.

**Blank tank or startup message**

Capture the exact message, device, browser and a screenshot. Try another browser. Avoid clearing storage or starting a new world before exporting any progress.

**For Claude**

Reproduce the issue before redesigning. Read CLAUDE.md for the state model, equations and release checks. Run node test.cjs. The automated checks use simulated controls. Real phone rendering remains unverified.

