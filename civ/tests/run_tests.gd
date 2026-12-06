extends SceneTree
## Headless checks for Genesis Tribes: run with  godot --headless --path civ -s res://tests/run_tests.gd
## Prints STAT and PASS/FAIL lines and quits with 1 if anything failed.

const Sim := preload("res://scripts/sim.gd")

var failures := 0


func check(ok: bool, what: String) -> void:
    if ok:
        print("PASS ", what)
    else:
        print("FAIL ", what)
        failures += 1


func _initialize() -> void:
    var t0 := Time.get_ticks_msec()
    var sim = Sim.new()
    sim.generate(12345)
    var land := 0
    var counts := [0, 0, 0, 0, 0]
    for b in sim.biomes:
        if b != 0:
            land += 1
    for nd in sim.nodes:
        counts[nd.t] += 1
    print("STAT land cells %d of %d, resources berries %d wood %d stone %d ore %d fish %d" % [land, Sim.W * Sim.W, counts[0], counts[1], counts[2], counts[3], counts[4]])
    check(land > 1500 and land < 7000, "the island has land and sea")
    check(counts[1] > 50 and counts[0] > 10 and counts[2] > 5, "resources are spread by geography")
    check(sim.tribes.size() == 3 and sim.population() == 18, "three tribes of six people")
    var homes: Array = []
    for t in sim.tribes:
        homes.append("%s on %s" % [t.name, t.biome])
    print("STAT homes: ", ", ".join(PackedStringArray(homes)))

    # remember one founder's brain to show that learning changes it
    var watch = sim.people[0]
    var pl0: float = 0.0
    for v in watch.brain.pl:
        pl0 += absf(v)
    sim.watch_id = watch.id

    var steps := 0
    while sim.time < 60.0 * 30.0:   # 30 days
        sim.step(0.1)
        steps += 1
    var pop: int = sim.population()
    print("STAT after 30 days: population %d, births %d, deaths %d, %d ms for %d steps" % [pop, sim.births, sim.deaths, Time.get_ticks_msec() - t0, steps])
    var techs := 0
    for t in sim.tribes:
        techs += t.tech.size()
        print("STAT %s: %d alive, huts %d, stock food %.0f wood %.0f stone %.0f ore %.0f, tech %s" % [t.name, sim.alive_in(t.id).size(), t.huts, t.stock[0], t.stock[1], t.stock[2], t.stock[3], ", ".join(PackedStringArray(t.tech.keys()))])
    check(sim.births > 0, "people are born")
    check(pop > 0, "the island is still alive after 30 days")
    check(techs > 0, "at least one discovery")
    var learned := 0.0
    var mem := 0
    var skill := 0.0
    var maxgen := 0
    for q in sim.people:
        if q.alive:
            learned += q.brain.learned_total
            mem += q.brain.memory_count()
            skill += q.skills[0] + q.skills[1] + q.skills[2] + q.skills[3]
            maxgen = maxi(maxgen, q.gen)
    print("STAT learning: total weight change %.2f, memory neurons %d, mean skill %.2f, deepest generation %d" % [learned, mem, skill / maxf(1.0, pop * 4.0), maxgen])
    check(learned > 0.1, "brains learn from experience")
    check(maxgen >= 1, "children inherit brains (generation 1 or more)")
    check(sim.watch_x.size() > 10, "the neuron reader records the watched person")
    var ev: Array = []
    for e in sim.events.slice(maxi(0, sim.events.size() - 6)):
        ev.append(e.text)
    print("STAT recent events: ", " | ".join(PackedStringArray(ev)))

    # survival across several seeds (balance)
    var alive_seeds := 0
    for sd in [1, 2, 3, 4]:
        var w = Sim.new()
        w.generate(sd)
        var acts := [0, 0, 0, 0, 0, 0, 0]
        while w.time < 60.0 * 20.0:
            w.step(0.1)
            if int(w.time * 10) % 50 == 0:
                for q in w.people:
                    if q.alive:
                        acts[q.intent] += 1
        print("STAT seed %d after 20 days: population %d, births %d, deaths %d, intents %s" % [sd, w.population(), w.births, w.deaths, str(acts)])
        if w.population() >= 10:
            alive_seeds += 1
    check(alive_seeds >= 3, "tribes survive and grow on most islands (%d of 4)" % alive_seeds)

    # determinism: same seed, same world
    var a = Sim.new()
    var b = Sim.new()
    a.generate(777)
    b.generate(777)
    for i in 3000:
        a.step(0.1)
        b.step(0.1)
    var sa := ""
    var sb := ""
    for q in a.people:
        sa += "%.4f,%.4f;" % [q.x, q.z]
    for q in b.people:
        sb += "%.4f,%.4f;" % [q.x, q.z]
    check(sa == sb, "same seed gives the same history")

    # god powers
    var before: int = sim.nodes.size()
    var msg: String = sim.power("food", sim.tribes[0].cx, sim.tribes[0].cz)
    check(sim.nodes.size() > before and msg != "", "the god's hand adds food")

    print("RESULT ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)
