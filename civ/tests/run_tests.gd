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


func _tree(n: Node, d: int, out: Array) -> void:
    if out.size() > 40:
        return
    var extra := ""
    if n is Skeleton3D:
        extra = " bones=%d first=%s" % [(n as Skeleton3D).get_bone_count(), (n as Skeleton3D).get_bone_name(0)]
    if n is MeshInstance3D:
        extra = " skin=%s skel=%s" % [str((n as MeshInstance3D).skin != null), str((n as MeshInstance3D).skeleton)]
    if n is AnimationPlayer:
        var ap := n as AnimationPlayer
        var names := ap.get_animation_list()
        extra = " anims=%d %s" % [names.size(), str(Array(names).slice(0, 60))]
        if names.size() > 0:
            var an := ap.get_animation(names[0])
            extra += " track0=%s len=%.2f" % [str(an.track_get_path(0)) if an.get_track_count() > 0 else "-", an.length]
    out.append("  ".repeat(d) + "%s (%s)%s" % [n.name, n.get_class(), extra])
    for c in n.get_children():
        _tree(c, d + 1, out)


func _inspect_people() -> void:
    for path in ["res://assets/people/Superhero_Male_FullBody.gltf", "res://assets/people/hair/Hair_Long.gltf", "res://assets/people/animations.glb"]:
        var ps = load(path)
        if ps == null:
            print("PEOPLE cannot load ", path)
            continue
        var inst: Node = ps.instantiate()
        var out: Array = []
        _tree(inst, 0, out)
        print("PEOPLE ", path)
        for l in out:
            print("PEOPLE |", l)
        inst.free()


func _check_people() -> void:
    # a dressed person with a face and hair, walking with the shared animations
    if not ResourceLoader.exists("res://assets/people/outfits/Male_Peasant.gltf"):
        print("PEOPLE no outfits in this build")
        return
    var body: Node = (load("res://assets/people/outfits/Male_Peasant.gltf") as PackedScene).instantiate()
    var out: Array = []
    _tree(body, 0, out)
    for l in out:
        print("PEOPLE outfit |", l)
    var sks := body.find_children("*", "Skeleton3D", true, false)
    check(sks.size() == 1 and (sks[0] as Skeleton3D).find_bone("LeftUpperLeg") >= 0, "outfits use the shared humanoid skeleton")
    if sks.is_empty():
        return
    var sk: Skeleton3D = sks[0]
    var head: Node = (load("res://assets/people/Head_Male.gltf") as PackedScene).instantiate()
    var hm := head.find_children("*", "MeshInstance3D", true, false)
    print("PEOPLE head meshes: ", hm.map(func(m): return "%s %d surfaces, material %s" % [m.name, m.mesh.get_surface_count(), m.get_active_material(0).resource_name if m.get_active_material(0) else "-"]))
    head.free()
    var src: Node = (load("res://assets/people/animations.glb") as PackedScene).instantiate()
    var sap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
    var lib := AnimationLibrary.new()
    lib.add_animation("Walk", sap.get_animation("Walk"))
    var ap := AnimationPlayer.new()
    body.add_child(ap)
    ap.root_node = NodePath("..")
    ap.add_animation_library("", lib)
    var root := Node3D.new()
    get_root().add_child(root)
    root.add_child(body)
    var leg := sk.find_bone("LeftUpperLeg")
    var q0 := sk.get_bone_pose_rotation(leg)
    ap.play("Walk")
    ap.advance(0.3)
    var q1 := sk.get_bone_pose_rotation(leg)
    ap.advance(0.3)
    var q2 := sk.get_bone_pose_rotation(leg)
    print("PEOPLE walk: thigh rotation %s -> %s -> %s" % [q0, q1, q2])
    check(q1.angle_to(q2) > 0.02 or q0.angle_to(q1) > 0.02, "the shared animations move the new people's legs")
    root.queue_free()
    src.free()


func _initialize() -> void:
    _check_people()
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
    check(land > 3000 and land < 18000, "the islands have land and sea between them")
    check(counts[1] > 50 and counts[0] > 10 and counts[2] > 5, "resources are spread by geography")
    check(sim.tribes.size() == 8 and sim.population() == 3 * 6 + 5 * 5, "eight peoples: six each on the Great Island, five on the others")
    var on_isle := true
    for t in sim.tribes:
        if sim.island_at(float(t.cx), float(t.cz)) != int(t.isle_id):
            on_isle = false
    check(on_isle, "every people lives on its own island")
    var reach_ok := true
    for t in sim.tribes:
        for kind in [Sim.FOOD, Sim.WOOD, Sim.STONE]:
            var ni: int = sim.nearest([kind], float(t.cx), float(t.cz), 60.0)
            if ni >= 0 and sim.island_at(float(sim.nodes[ni].x), float(sim.nodes[ni].z)) != int(t.isle_id):
                reach_ok = false
    check(reach_ok, "nobody walks to a bush across the sea")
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
    var low_pop: Array = []
    for t in sim.tribes:
        low_pop.append(999)
    while sim.time < 60.0 * 30.0:   # 30 days
        sim.step(0.1)
        steps += 1
        if steps % 600 == 0 and sim.time > 60.0 * 5.0:
            for k in sim.tribes.size():
                low_pop[k] = mini(low_pop[k], sim.alive_in(k).size())
    var pop: int = sim.population()
    print("STAT after 30 days: population %d, births %d, deaths %d, %d ms for %d steps" % [pop, sim.births, sim.deaths, Time.get_ticks_msec() - t0, steps])
    var techs := 0
    for t in sim.tribes:
        techs += t.tech.size()
        print("STAT %s: %d alive, huts %d, stock food %.0f wood %.0f stone %.0f ore %.0f, tech %s" % [t.name, sim.alive_in(t.id).size(), t.huts, t.stock[0], t.stock[1], t.stock[2], t.stock[3], ", ".join(PackedStringArray(t.tech.keys()))])
    check(sim.births > 0, "people are born")
    check(pop > 0, "the island is still alive after 30 days")
    print("STAT lowest population per tribe after day 5: %s" % str(low_pop))
    var low_sum := 0
    for v in low_pop:
        low_sum += int(v)
    check(low_sum >= 20, "winters and disasters are hard but do not wipe the tribes out")
    var voyages := 0
    for t in sim.tribes:
        voyages += t.get("seen_isles", {}).size()
    print("STAT voyages: %d islands reached by canoe" % voyages)
    check(voyages >= 1, "canoes cross the sea to other islands")
    print("STAT wars in 30 days: %s" % str(sim.war_seen))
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

    # the player's part: faith, prayers, goals, teaching and whispering
    var g = Sim.new()
    g.generate(2024)
    var saw_prayer := false
    while g.time < 60.0 * 3.0:
        g.step(0.1)
        if g.prayers.size() > 0:
            saw_prayer = true
    print("STAT after 3 days: faith %.1f, prayers now %d, goals %s" % [g.faith, g.prayers.size(), str(g.goals.keys())])
    check(saw_prayer, "tribes pray")
    # answer a prayer with the matching miracle at that tribe's home
    var answered_ok := false
    for tries in 30:
        if g.prayers.is_empty():
            g.step(0.1)
            g._new_prayer()
            continue
        var pr: Dictionary = g.prayers[0]
        var tk: int = pr.tribe
        g.faith = 100.0
        var f0: float = g.faith
        var a0: int = g.answered
        if pr.kind == "inspire":
            for q in g.alive_in(tk):
                if g.stage(q) >= 2:
                    g.power("inspire", q.x, q.z)
                    break
        elif pr.kind == "bless" or pr.kind == "praise":
            var who = g.alive_in(tk)[0]
            if pr.kind == "bless":
                g.bless(who)
            else:
                g.praise(who, 1.0)
        else:
            g.power(pr.kind, g.tribes[tk].cx, g.tribes[tk].cz)
        print("STAT answered a prayer for %s: faith %.0f -> %.0f" % [pr.kind, f0, g.faith])
        answered_ok = g.answered == a0 + 1
        break
    check(answered_ok, "answering a prayer earns thanks and faith")
    g.faith = 0.0
    var n0: int = g.nodes.size()
    var deny: String = g.power("forest", g.tribes[0].cx, g.tribes[0].cz)
    check(g.nodes.size() == n0 and deny.begins_with("Not enough"), "miracles cost faith")
    # praise makes the praised action more likely in the same situation; scolding makes it less likely
    var who2 = g.alive_in(0)[0]
    who2.brain.think(g.senses(who2))
    who2.intent = 1
    var p0: float = who2.brain.p[1]
    var msg1: String = g.praise(who2, 1.0)
    var p1: float = who2.brain.p[1]
    g.praise(who2, -1.0)
    g.praise(who2, -1.0)
    var p2: float = who2.brain.p[1]
    print("STAT praise: chop wood %.3f -> %.3f, after scolding %.3f | %s" % [p0, p1, p2, msg1])
    check(p1 > p0 and p2 < p1 and who2.brain.taught_total > 0.0, "praise and scolding change the brain")
    g.faith = 50.0
    g.whisper(who2, 2)
    check(who2.intent == 2 and g.goals.has("whisper") and g.goals.has("praise"), "a whisper changes what someone does")
    check(sim.goals.has("born") and sim.goals.has("fire") and sim.goals.has("hut"), "goals are reached by a growing people (%s)" % str(sim.goals.keys()))

    # breakthroughs, ages, omens and the new powers
    var bt_names: Array = []
    for bt in sim.breakthroughs:
        bt_names.append("%s (%s)" % [bt.name, sim.short_name(bt.tribe)])
    print("STAT breakthroughs in 30 days: %d · %s" % [sim.breakthroughs.size(), " | ".join(PackedStringArray(bt_names))])
    for t in sim.tribes:
        print("STAT %s: %s, inspiration %.0f of %.0f, %s" % [t.name, sim.age_name(t), t.insp, sim.idea_cost(t), sim.idea_hint(t)])
    check(sim.breakthroughs.size() >= 2, "breakthroughs happen and are queued for the celebration")
    print("STAT sparks in 30 days: %d" % sim.sparks_total)
    check(sim.sparks_total >= 3, "minds make sparks: small inventions from their own practice")
    # the new kinds of breakthrough over 30 days
    var minds_n := 0
    var culture_max := 0
    for t in sim.tribes:
        minds_n += t.minds.size()
        culture_max = maxi(culture_max, int(t.clevel))
        print("STAT %s: minds %s, culture %d (%.0f), cave %s, far island %s, own name '%s'" % [t.name, str(t.minds.keys()), t.clevel, t.culture, t.cave, t.isle, t.own])
    print("STAT relations %s, expeditions under way %d" % [str(sim.relation), sim.expeditions.size()])
    check(minds_n >= 2, "minds grow into new ways of thinking (mind breakthroughs)")
    # the minds themselves: growing brains, world models, planning, inventions of their own
    var nh_sum := 0.0
    var born_sum := 0.0
    var acc_sum := 0.0
    var planners := 0
    var two_step := 0
    var adults := 0
    for q in sim.people:
        if not q.alive or sim.stage(q) < 2:
            continue
        adults += 1
        nh_sum += q.brain.nh
        born_sum += q.brain.nh_born
        acc_sum += q.brain.accuracy()
        if q.brain.depth() >= 1:
            planners += 1
        if q.brain.depth() >= 2:
            two_step += 1
    var inv_n := 0
    for t in sim.tribes:
        inv_n += t.get("inv", {}).size()
    print("STAT minds after 30 days: %d adults, neurons %.1f (born %.1f), world model %.0f%%, %d think ahead, %d plan two steps, %d inventions" % [adults, nh_sum / maxf(1, adults), born_sum / maxf(1, adults), 100.0 * acc_sum / maxf(1, adults), planners, two_step, inv_n])
    check(adults > 0 and nh_sum > born_sum, "brains grow new neurons as people learn")
    check(planners >= 1, "some minds learn enough about their world to think ahead")
    check(inv_n >= 1, "minds work out inventions of their own")
    print("STAT mind events shown: %s" % str(sim.mind_seen))
    check(int(sim.mind_seen.get("neuron", 0)) > 0 and int(sim.mind_seen.get("plan1", 0)) > 0 and int(sim.mind_seen.get("invent", 0)) > 0, "growth, planning and inventions each show up in the world")
    check(int(sim.mind_seen.get("learn", 0)) > 0, "people nearby watch an inventor and pick it up")
    # the life of a people: seasons, disasters, language, towns, families, history
    var kinds := {}
    for e in sim.chronicle:
        kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
    print("STAT chronicle %d entries: %s" % [sim.chronicle.size(), str(kinds)])
    check(sim.mind_seen.has("season_Winter"), "the seasons turn and winter comes")
    check(kinds.has("disaster"), "disasters strike the island")
    check(kinds.has("idea") and sim.snapshots.size() >= 50, "the island keeps a history to replay")
    var words_known := 0
    for k in sim.understand.keys():
        words_known += sim.understand[k].size()
    print("STAT language: %d words learned across tribes, %d people heeded a call, Shore says food='%s' danger='%s'" % [words_known, int(sim.mind_seen.get("heeded", 0)), sim.tribes[0].lex["food"], sim.tribes[0].lex["danger"]])
    check(int(sim.mind_seen.get("heeded", 0)) > 0, "calls in their own words change what others do")
    check(words_known > 0, "tribes that meet learn each other's words")
    var streets_n := 0
    var huts_ok := true
    var beliefs: Array = []
    for t in sim.tribes:
        streets_n += sim.streets(t).size()
        if t.hut_pos.size() != int(t.huts):
            huts_ok = false
        beliefs.append("%s %.2f%s" % [sim.short_name(t.id), t.belief, " (idol)" if t.idol else ""])
    print("STAT towns: %d street tiles; ranks %s; beliefs %s" % [streets_n, str(sim.tribes.map(func(t): return sim.town_name(t))), ", ".join(PackedStringArray(beliefs))])
    check(streets_n > 0 and huts_ok, "paths they walk become streets and every home has a place")
    var doubted := false
    for t in sim.tribes:
        if float(t.belief) < 0.15:
            doubted = true
    check(doubted, "unanswered prayers breed doubt")
    print("STAT families: %d lives recorded, houses %s" % [sim.lineage.size(), str(sim.houses.keys())])
    check(sim.lineage.size() >= sim.births + 18 and sim.houses.size() >= 1, "every life is recorded and great minds found houses")
    check(culture_max >= 2, "tribes climb the culture ladder")
    # a god who answers: a faith, a shrine and a statue
    var sgod = Sim.new()
    sgod.generate(77)
    sgod.choose(0)
    var tb0: Dictionary = sgod.tribes[0]
    for i in 6000:
        sgod.step(0.1)
        tb0.stock[1] = maxf(float(tb0.stock[1]), 40.0)
        tb0.stock[2] = maxf(float(tb0.stock[2]), 40.0)
        for pr in sgod.prayers.duplicate():
            if int(pr.tribe) == 0:
                sgod.witness(String(pr.kind), float(tb0.cx), float(tb0.cz))
                sgod._answer(String(pr.kind), float(tb0.cx), float(tb0.cz), 0)
    print("STAT answered god: belief %.2f, faith '%s', shrines %d, statues %s" % [tb0.belief, tb0.faith_name, tb0.shrines, str(tb0.statues)])
    check(tb0.faith_name != "" and int(tb0.shrines) >= 1, "a god who answers becomes a faith with shrines")
    # an heir, and a tribe that must move
    var heir_c = null
    for q in sgod.alive_in(0):
        if sgod.stage(q) >= 3:
            heir_c = q
    if heir_c != null:
        sgod.faith = 50.0
        var nh0: int = heir_c.brain.nh
        sgod.bless_heir(heir_c)
        check(heir_c.heir and heir_c.brain.nh >= mini(nh0 + 2, 16) and int(tb0.heir) == heir_c.id, "the god can name an heir whose mind grows")
    var cx0: float = tb0.cx
    sgod._migrate(tb0, "the test")
    check(sgod.ruins.size() >= 1 and absf(float(tb0.cx) - cx0) > 0.1 and int(tb0.moved) >= 1, "a tribe can lose its home and move")
    # war: a raid between neighbours ends in plunder or a retreat, with real blows struck
    var sw = Sim.new()
    sw.generate(4242)
    sw.choose(0)
    for i in 600:
        sw.step(0.1)
    for q in sw.alive_in(1):
        q.age = maxf(q.age, 6.0)
    var msg0: String = sw.start_raid(sw.tribes[1], sw.tribes[0], false)
    print("STAT war start: ", msg0)
    var ended_raid := false
    for i in 6000:
        sw.step(0.1)
        if sw.raids.is_empty():
            ended_raid = true
            break
    print("STAT war: %s" % str(sw.war_seen))
    check(int(sw.war_seen.get("hits", 0)) > 0, "warriors and defenders really fight")
    check(ended_raid and (int(sw.war_seen.get("plunder", 0)) + int(sw.war_seen.get("repelled", 0))) > 0, "a raid ends in plunder or a retreat")
    var far: int = -1
    for t in sw.tribes:
        if int(t.isle_id) != 0 and not sw.tribes[0].tech.has("boats"):
            far = t.id
            break
    if far >= 0:
        check(sw.order_raid(far).contains("Boats"), "raiding across the sea needs boats")
    # the god's hand: orders, a gathering, and a voyage you send
    var so = Sim.new()
    so.generate(515)
    so.choose(0)
    for i in 300:
        so.step(0.1)
    var ad = null
    for q in so.alive_in(0):
        if so.stage(q) >= 2:
            ad = q
            break
    so.tribes[0].belief = 0.5
    so.order(ad, "wood")
    for i in 40:
        so.step(0.1)
    check(ad.intent == 1, "a person you ask to gather wood does it")
    var tree_i: int = so.nearest([Sim.WOOD], float(so.tribes[0].cx), float(so.tribes[0].cz), 30.0)
    if tree_i >= 0:
        so.order(ad, "wood")
        ad.order["node"] = tree_i
        var went := false
        for i in 400:
            so.step(0.1)
            if ad.target == tree_i:
                went = true
                break
        check(went, "a person sent to one particular tree goes to that tree")
    var gx: float = float(so.tribes[0].cx) + 5.0
    var gz: float = float(so.tribes[0].cz)
    if so.land(gx, gz):
        so.order(ad, "goto", gx, gz)
        for i in 200:
            so.step(0.1)
        check(Vector2(ad.x - gx, ad.z - gz).length() < 2.0, "a person you call comes to where you tapped")
    so.faith = 100.0
    var vmsg: String = so.order_voyage(1)
    print("STAT voyage: ", vmsg)
    for i in 12000:
        so.step(0.1)
        if int(so.orders_seen.get("home_again", 0)) > 0:
            break
    print("STAT voyage result: %s" % str(so.orders_seen))
    check(int(so.orders_seen.get("explored", 0)) > 0, "a crew you send lands and explores the island on foot")
    check(int(so.orders_seen.get("home_again", 0)) > 0, "the crew comes home")
    # secrets: only the player can cause them
    var sg = Sim.new()
    sg.generate(31)
    sg.choose(0)
    for i in 200:
        sg.step(0.1)
    sg.faith = 100.0
    var g0 = sg.alive_in(0)[0]
    sg.time = Sim.DAY * 2.0 + Sim.DAY * 0.05   # dawn
    for i in 3:
        g0.intent = 0
        sg.praise(g0, 1.0)
    check(sg.tribes[0].secrets.has("dawn"), "praising a gatherer three times at dawn reveals a secret")
    for i in 3:
        var sp = sg.alive_in(0)[i]
        sp.sick = 20.0
        sg.faith = 100.0
        sg.bless(sp)
    check(sg.tribes[0].secrets.has("herbs"), "healing three fevers reveals herbal lore")
    # a raid on a well-stocked camp, then walls stop the next
    var rg = Sim.new()
    rg.generate(32)
    for i in 100:
        rg.step(0.1)
    rg.tribes[0].stock[0] = 0.0
    rg.tribes[1].stock[0] = 60.0
    rg.time = Sim.DAY * 3.0 + Sim.DAY * 0.9
    for i in 400:
        rg._rivalry()
        if int(rg.war_seen.get("raids", 0)) > 0:
            break
    check(int(rg.war_seen.get("raids", 0)) > 0, "restless, hungry tribes set out to raid their neighbours")
    var race = Sim.new()
    race.generate(777)
    race.choose(1)
    var only_mine := true
    var days_to_end := -1.0
    for i in 60 * 60 * 15:
        race.step(0.1)
        for pr in race.prayers:
            if pr.tribe != 1:
                only_mine = false
        if race.ended:
            days_to_end = race.time / Sim.DAY
            break
    print("STAT race: winner %s after %.1f days, %d sparks" % [race.short_name(race.winner) if race.winner >= 0 else "none", days_to_end, race.sparks_total])
    for t in race.tribes:
        print("STAT race %s: %d ideas %s, pop %d, %s" % [t.name, t.tech.size(), str(t.tech.keys()), race.alive_in(t.id).size(), race.idea_hint(t)])
    check(only_mine, "once you lead a tribe, only your people pray to you")
    check(race.ended and race.winner >= 0, "the race to the Age of Legends ends within 90 days")
    check(not sim.omen.is_empty(), "omens strike the island (last: %s)" % str(sim.omen.get("kind", "none")))
    var h = Sim.new()
    h.generate(4242)
    for i in 600:
        h.step(0.1)
    h.faith = 100.0
    for tt in h.tribes:
        tt.tech.clear()   # breakthroughs now come within the first minute; start this check from none
    var deny_insp: String = h.power("inspire", h.tribes[0].cx, h.tribes[0].cz)
    check(deny_insp.contains("unlocks"), "Inspire is locked until the first breakthrough")
    h.tribes[1].tech["fire"] = h.time
    var adult = null
    for q in h.alive_in(0):
        if h.stage(q) >= 2:
            adult = q
    var insp0: float = h.tribes[0].insp
    var im: String = h.power("inspire", adult.x, adult.z)
    print("STAT inspire: %s" % im)
    check(adult.inspired > 0.0 and float(h.tribes[0].insp) > insp0 and h.goals.has("inspire"), "Inspire gives a tribe a head start on its next idea")
    h.tribes[1].tech["tools"] = h.time
    h.tribes[2].tech["fire"] = h.time
    var fm: String = h.power("feast", h.tribes[2].cx, h.tribes[2].cz)
    print("STAT feast: %s" % fm)
    check(h.goals.has("feast"), "a feast can be held once three ideas are known")
    # a person of another tribe hears about fire
    var a1 = h.alive_in(0)[0]
    var b1 = h.alive_in(1)[0]
    b1.x = a1.x + 1.0
    b1.z = a1.z
    var i0: float = h.tribes[0].insp
    h._meetings()
    check(float(h.tribes[0].insp) > i0, "ideas spread when people of two tribes meet")
    # the fever: healing it with a blessing
    var sick = h.alive_in(0)[0]
    sick.sick = 30.0
    sick.sick_fatal = true
    h.bless(sick)
    check(sick.sick == 0.0 and not sick.sick_fatal, "a blessing heals a fever")

    # a human life: stages, ways of learning, bonds and milestones (from the 30-day world above)
    var stats := {"stories": 0, "copied": 0, "told": 0.0, "slept": 0.0, "kids_grown": 0, "epitaphs": 0, "grief": 0, "friends": 0}
    var longest = null
    for q in sim.people:
        stats.stories += q.story.size()
        stats.copied += q.copied
        stats.told += q.brain.told_total
        stats.slept += q.brain.slept_total
        if q.gen > 0 and q.age > 1.0:
            stats.kids_grown += 1
        if q.epitaph != "":
            stats.epitaphs += 1
        for m in q.story:
            if String(m.text).begins_with("Lost their"):
                stats.grief += 1
            if String(m.text).begins_with("Became friends"):
                stats.friends += 1
        if longest == null or q.story.size() > longest.story.size():
            longest = q
    print("STAT life: %s, loves %d" % [str(stats), sim.loves])
    if longest != null:
        var lines: Array = []
        for m in longest.story:
            lines.append("%.1f %s" % [m.age, m.text])
        print("STAT the fullest life so far, %s (%s, %s): %s" % [longest.name, sim.stage_name(longest), sim.traits_text(longest), " | ".join(lines)])
        if longest.epitaph != "":
            print("STAT epitaph: " + longest.epitaph)
    check(sim.loves > 0, "people fall in love and pair up")
    check(stats.kids_grown > 0, "babies grow into children")
    check(stats.copied > 0, "the young learn by copying a role model")
    check(stats.slept > 0.0, "sleep moves lessons into long-term memory")
    check(stats.stories > 50, "lives are recorded as milestones")
    # sleep and fading, in one brain
    var bb = load("res://scripts/brain.gd").new()
    bb.st[3] = 1.0
    bb.fade(60.0)
    var faded: float = bb.st[3]
    bb.sleep(2.0)
    print("STAT memory: a lesson of 1.0 fades to %.2f in a day awake; after a short sleep long-term %.2f, short-term %.2f" % [faded, bb.pl[3], bb.st[3]])
    check(faded < 0.8 and bb.pl[3] > 0.1 and bb.st[3] < faded, "lessons fade unless sleep keeps them")

    # every sound can be synthesised, has a sensible length and is not silent or clipped flat
    var au = load("res://scripts/audio.gd").new()
    au.jobs = []
    au.use_files = false
    var names: Array = ["ocean", "pad_day", "click", "chop", "mine", "rustle", "splash", "bird0", "bird1", "bird2",
        "p0", "p9", "wind", "pad_night", "fire", "crickets", "rain", "prayer", "answered", "praise", "scold", "whisper",
        "born", "death", "discover", "goal", "hut", "bloom", "grove", "rumble", "thunder", "deny", "bless"]
    var ta := Time.get_ticks_msec()
    var bad: Array = []
    for nm in names:
        var w: AudioStreamWAV = au._make(nm)
        var n: int = w.data.size() / 2
        var peak := 0
        for i in range(0, w.data.size(), 32):
            peak = maxi(peak, absi(w.data.decode_s16(i)))
        if n < 400 or peak < 800:
            bad.append("%s(%d samples, peak %d)" % [nm, n, peak])
    print("STAT sounds: %d built in %d ms; problems: %s" % [names.size(), Time.get_ticks_msec() - ta, str(bad)])
    check(bad.is_empty(), "all sounds synthesise and are audible")
    au.free()

    # Divine progression is local and idempotent. No player profile is written by these tests.
    var divine = preload("res://scripts/divine.gd")
    var profile := {"xp":0, "claimed":{}, "skills":{"lesson":true}}
    check(divine.rank(0)==1 and divine.available(profile)==0, "divine begins at level one with no extra points")
    check(not divine.unlock(profile,"grove"), "divine cannot unlock without points")
    check(divine.reward(profile,"mentor",100), "divine quest grants XP")
    check(not divine.reward(profile,"mentor",100) and profile.xp==100, "divine quest reward cannot be repeated")
    check(divine.rank(profile.xp)==2 and divine.available(profile)==1, "divine level unlocks a point")
    check(not divine.unlock(profile,"invalid"), "divine rejects unknown powers")
    check(divine.unlock(profile,"grove") and divine.available(profile)==0, "divine power spends exactly one point")
    check(not divine.unlock(profile,"grove") and not divine.unlock(profile,"rain"), "divine cannot double unlock or overspend")
    check(divine.reward(profile,"prayer",150) and divine.rank(profile.xp)==3, "divine XP crosses further level")
    check(divine.unlock(profile,"rain") and divine.available(profile)==0, "divine second power unlock works")
    var divine_world = preload("res://scripts/divine_world.gd")
    var sculpt_sim = Sim.new()
    sculpt_sim.generate(4217)
    var tc: Dictionary = sculpt_sim.tribes[0]
    var center := Vector3(float(tc.cx),0,float(tc.cz))
    # Find dry interior, not shoreline.
    for zz in Sim.W:
        for xx in Sim.W:
            if sculpt_sim.heights[zz*Sim.W+xx]>0.2 and sculpt_sim.heights[zz*Sim.W+xx]<0.5:
                center=Vector3(xx+0.5,0,zz+0.5)
                break
        if sculpt_sim.heights[sculpt_sim.cell(center.x,center.z)]>0.2:
            break
    var original: PackedFloat32Array=sculpt_sim.heights.duplicate()
    check(divine_world.sculpt(sculpt_sim,[center],0.12)>0,"divine sculpt actually raises terrain")
    var no_flood := true
    for i in original.size():
        if original[i]<0.08 and original[i]!=sculpt_sim.heights[i]:
            no_flood=false
    check(no_flood,"divine sculpt leaves shoreline and sea untouched")
    check(divine_world.sculpt(sculpt_sim,[center],-0.12)>0,"divine sculpt lowers terrain")
    check(divine_world.sculpt(sculpt_sim,[Vector3(-10,0,-10)],0.12)==0,"divine sculpt rejects outside world")
    check(divine_world.irrigate(sculpt_sim,[Vector3(-10,0,-10),center])==0,"divine irrigation rejects ocean and invalid strokes")
    var end_point := center+Vector3(1,0,0)
    var channel_ok := sculpt_sim.land(end_point.x,end_point.z)
    if channel_ok:
        check(divine_world.irrigate(sculpt_sim,[center,end_point])>0,"divine irrigation records valid surface channel")
        check(sculpt_sim.get_meta("divine_channels",[]).size()==1,"divine channel persists as simulation metadata")
    var supply_before: float=sculpt_sim.tribes[0].stock[0]
    divine_world.configure_world(sculpt_sim,"Solara",0.45)
    check(divine_world.world_name(sculpt_sim)=="Solara" and is_equal_approx(float(sculpt_sim.tribes[0].stock[0]),supply_before*0.45),"realm rules change actual supplies")
    check(divine_world.beat_score(0.0)==2 and divine_world.beat_score(0.18)==1 and divine_world.beat_score(0.4)==0,"rhythm scoring uses timing windows")
    _strategy_tests()
    print("RESULT ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)

func _strategy_tests() -> void:
    var rules = preload("res://scripts/strategy_rules.gd")
    var world = Sim.new()
    world.generate(4217)
    world.choose(0)
    var tribe: Dictionary=world.tribes[0]
    tribe.stock=[100.0,100.0,100.0,100.0]
    var pos:=Vector2(-1,-1)
    for r in range(6,22):
        for i in 48:
            var angle:=float(i)*TAU/48.0
            var candidate:=Vector2(tribe.cx,tribe.cz)+Vector2(cos(angle),sin(angle))*float(r)
            if rules.placement(world,tribe,candidate.x,candidate.y)=="":
                pos=candidate
                break
        if pos.x>=0:
            break
    check(pos.x>=0,"RTS finds reachable construction ground")
    if pos.x<0:
        return
    check(rules.requirement(tribe,"wisdom",{})!="","landmark requires earned relic")
    check(rules.place(world,"farm",-20,-20,{})!="","invalid foundation rejected")
    check(rules.place(world,"farm",pos.x,pos.y,{})=="","farm foundation placed")
    check(is_equal_approx(float(tribe.stock[1]),90.0) and is_equal_approx(float(tribe.stock[2]),97.0),"building charges wood and stone once")
    check(rules.place(world,"house",pos.x,pos.y,{})!="","overlap rejected")
    var site: Dictionary=rules.sites(tribe)[0]
    check(int(site.level)==0 and rules.gather_bonus(tribe,0)==1.0,"unfinished construction provides no bonus")
    var worker=world.alive_in(0)[0]
    var enemy=world.alive_in(1)[0]
    check(not rules.assign(world,enemy,"builder"),"rival workers cannot be assigned")
    check(rules.assign(world,worker,"wood"),"persistent gather role assigned")
    worker.hunger=0.8
    check(rules.role_intent(worker,1)==4,"worker prioritizes hunger")
    worker.hunger=0.2
    worker.energy=1.0
    worker.carry_a=1.0
    check(rules.role_intent(worker,1)==3,"worker returns carried resources")
    worker.carry_a=0.0
    check(rules.role_intent(worker,6)==1,"worker prefers assigned material")
    check(rules.assign(world,worker,"builder"),"builder assignment accepted")
    worker.x=pos.x
    worker.z=pos.y
    var num_nodes: int=world.nodes.size()
    for i in 400:
        rules.build_work(world,worker,0.1,tribe)
        if int(site.level)>0:
            break
    check(int(site.level)==1 and world.nodes.size()>num_nodes,"worker completes real farm and creates renewable resources")
    check(is_equal_approx(rules.gather_bonus(tribe,0),1.1),"completed farm improves gathering")
    check(rules.upgrade(world,tribe,0)=="","upgrade commissioned")
    check(rules.upgrade(world,tribe,0)!="","no duplicate upgrade while building")
    check(int(site.target)==2 and int(site.level)==1,"old building retains benefit during upgrade")
    worker.energy=1.0
    for i in 600:
        rules.build_work(world,worker,0.1,tribe)
        if int(site.level)==2:
            break
    check(int(site.level)==2 and is_equal_approx(rules.gather_bonus(tribe,0),1.2),"upgrade increases real economy bonus")
    var archive=preload("res://scripts/archive.gd")
    var restored=archive.restore(archive.capture(world))
    check(restored!=null and int(rules.sites(restored.tribes[0])[0].level)==2 and restored.person_by_id(worker.id).get_meta("rts_role","")=="builder","RTS buildings and worker assignments persist through archive")
