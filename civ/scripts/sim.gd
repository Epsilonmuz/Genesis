extends RefCounted
## The world of Genesis Tribes: an island, its resources, tribes and the people who learn on it.
## Pure data and deterministic for a given seed (all randomness goes through rng). No nodes, so it runs headless for tests.

const Brain := preload("res://scripts/brain.gd")

const W := 96              # island grid size (cells, 1 unit each)
const HS := 14.0           # height scale in world units
const DAY := 60.0          # seconds per day
const FOOD := 0
const WOOD := 1
const STONE := 2
const ORE := 3
const FISH := 4
const RES_NAMES := ["Berries", "Wood", "Stone", "Ore", "Fish"]
const B_WATER := 0
const B_BEACH := 1
const B_GRASS := 2
const B_FOREST := 3
const B_HILLS := 4
const B_MOUNTAIN := 5
const B_SNOW := 6
const BIOME_NAMES := ["Sea", "Beach", "Grassland", "Forest", "Hills", "Mountains", "Snow"]
const INTENTS := ["Forage", "Chop wood", "Mine", "Go home", "Eat", "Rest", "Explore"]

const TECHS := [
    {"id": "fire", "name": "Fire", "desc": "Cooked food feeds more and nights are warmer."},
    {"id": "tools", "name": "Stone tools", "desc": "Chopping and mining are 50% faster."},
    {"id": "baskets", "name": "Baskets", "desc": "Each person carries twice as much."},
    {"id": "spears", "name": "Fishing spears", "desc": "Fishing is twice as productive."},
    {"id": "granary", "name": "Granary", "desc": "Stored food no longer spoils."},
    {"id": "farming", "name": "Farming", "desc": "Berries near home regrow three times faster."},
    {"id": "metal", "name": "Metalwork", "desc": "Ore tools make every gathering 40% faster."},
]

const TASK_T := [14.0, 14.0, 14.0, 14.0, 10.0, 12.0, 4.0]   # how long a person sticks with each intent at most
const COST := {"food": 8.0, "forest": 10.0, "stone": 10.0, "rain": 15.0, "lightning": 12.0, "bless": 5.0, "whisper": 2.0, "praise": 0.0, "scold": 0.0}
const FAITH_MAX := 120.0
const GOALS := [
    {"id": "look", "text": "Tap a person to see their mind"},
    {"id": "praise", "text": "Praise someone while they work"},
    {"id": "pray", "text": "Answer a tribe's prayer"},
    {"id": "whisper", "text": "Whisper an idea to someone"},
    {"id": "fire", "text": "A tribe discovers fire"},
    {"id": "born", "text": "A child is born"},
    {"id": "hut", "text": "A tribe builds a new hut"},
    {"id": "pray5", "text": "Answer five prayers"},
    {"id": "skill", "text": "Someone masters a skill (60%)"},
    {"id": "pop30", "text": "The island reaches 30 people"},
    {"id": "gen3", "text": "A child of the third generation"},
    {"id": "ideas3", "text": "Every tribe knows three ideas"},
    {"id": "all", "text": "One tribe knows all seven ideas"},
]

class Person:
    var id := 0
    var name := ""
    var tribe := 0
    var x := 0.0
    var z := 0.0
    var hd := 0.0
    var age := 0.0
    var life := 16.0
    var hunger := 0.2
    var energy := 1.0
    var starving := 0.0
    var carry_t := -1
    var carry_a := 0.0
    var brain = null
    var skills := PackedFloat32Array([0.05, 0.05, 0.05, 0.05])   # forage, wood, stone, fish
    var intent := 6
    var target := -1
    var think_t := 0.0
    var reward := 0.0
    var last_reward := 0.0
    var fear := 0.0
    var alive := true
    var mom := -1
    var dad := -1
    var gen := 0
    var kids := 0
    var gathered := 0.0
    var discoveries := PackedStringArray()
    var working := false       # gathering right now (for sound and animation)
    var whispered := 0.0       # seconds left showing a whispered idea
    var praised := 0
    var scolded := 0

var rng := RandomNumberGenerator.new()
var seed_value := 0
var heights := PackedFloat32Array()
var moist := PackedFloat32Array()
var biomes := PackedByteArray()
var nodes: Array = []          # {t, x, z, amt, max, rg}
var buckets := {}              # "t:cx:cz" -> Array of node indices
var tribes: Array = []
var people: Array = []
var events: Array = []         # {time, text, tribe}
var event_total := 0
var time := 0.0
var next_id := 1
var births := 0
var deaths := 0
var rain_until := 0.0
var watch_id := -1             # the person whose senses the neuron reader records
var watch_x: Array = []
var watch_h: Array = []
var _birth_t := 0.0
var _tech_t := 0.0
var nodes_dirty := true
var faith := 30.0              # the god's power: earned from prayers, goals and a growing people; spent on miracles
var prayers: Array = []        # {tribe, kind, text, until}
var answered := 0
var goals := {}                # goal id -> time reached
var sfx: Array = []            # sound cues for the view: {k, x, z}
var lessons := 0
var _prayer_t := 0.0
var _goal_t := 0.0
var huts_dirty := true

const SYL := [["ka", "lo", "mi", "ra", "nu", "te", "sa", "vo"], ["bri", "ol", "an", "fe", "dur", "wyn", "ev", "ty"], ["zo", "ark", "ul", "ix", "ma", "gor", "eth", "pa"]]


func generate(sd: int) -> void:
    seed_value = sd
    rng.seed = sd
    var n := FastNoiseLite.new()
    n.seed = sd
    n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    n.frequency = 0.035
    n.fractal_octaves = 4
    var m := FastNoiseLite.new()
    m.seed = sd + 7
    m.frequency = 0.05
    heights.resize(W * W)
    moist.resize(W * W)
    biomes.resize(W * W)
    for zz in W:
        for xx in W:
            var dx := (xx - W / 2.0) / (W / 2.0)
            var dz := (zz - W / 2.0) / (W / 2.0)
            var d := sqrt(dx * dx + dz * dz)
            var hh := n.get_noise_2d(xx, zz) * 0.55 + 0.42 - d * d * 1.05
            var i := zz * W + xx
            heights[i] = hh
            moist[i] = m.get_noise_2d(xx, zz) * 0.5 + 0.5
            biomes[i] = _biome(hh, moist[i])
    nodes.clear()
    for zz in W:
        for xx in W:
            var b := biomes[zz * W + xx]
            var px := xx + rng.randf_range(0.15, 0.85)
            var pz := zz + rng.randf_range(0.15, 0.85)
            if b == B_FOREST and rng.randf() < 0.32:
                add_node(WOOD, px, pz, 6.0, 0.01)
            elif b == B_GRASS and rng.randf() < 0.05:
                add_node(FOOD, px, pz, 4.0, 0.03)
            elif b == B_FOREST and rng.randf() < 0.05:
                add_node(FOOD, px, pz, 4.0, 0.03)
            elif b == B_HILLS and rng.randf() < 0.12:
                add_node(STONE, px, pz, 8.0, 0.0)
            elif b == B_MOUNTAIN and rng.randf() < 0.09:
                add_node(STONE if rng.randf() < 0.6 else ORE, px, pz, 8.0, 0.0)
            elif b == B_BEACH and _near_water(xx, zz) and rng.randf() < 0.22:
                add_node(FISH, px, pz, 5.0, 0.05)
    _make_tribes()


func _biome(hh: float, mo: float) -> int:
    if hh < 0.0:
        return B_WATER
    if hh < 0.05:
        return B_BEACH
    if hh > 0.62:
        return B_SNOW
    if hh > 0.46:
        return B_MOUNTAIN
    if hh > 0.3:
        return B_HILLS
    return B_FOREST if mo > 0.52 else B_GRASS


func _near_water(xx: int, zz: int) -> bool:
    for oz in range(-1, 2):
        for ox in range(-1, 2):
            var x2 := xx + ox
            var z2 := zz + oz
            if x2 >= 0 and z2 >= 0 and x2 < W and z2 < W and biomes[z2 * W + x2] == B_WATER:
                return true
    return false


func cell(x: float, z: float) -> int:
    var cx := clampi(int(x), 0, W - 1)
    var cz := clampi(int(z), 0, W - 1)
    return cz * W + cx


func height_at(x: float, z: float) -> float:
    # bilinear, in world units (sea level = 0)
    var fx := clampf(x - 0.5, 0.0, W - 1.001)
    var fz := clampf(z - 0.5, 0.0, W - 1.001)
    var x0 := int(fx)
    var z0 := int(fz)
    var tx := fx - x0
    var tz := fz - z0
    var a := heights[z0 * W + x0]
    var b := heights[z0 * W + x0 + 1]
    var c := heights[(z0 + 1) * W + x0]
    var d := heights[(z0 + 1) * W + x0 + 1]
    return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz) * HS


func biome_at(x: float, z: float) -> int:
    return biomes[cell(x, z)]


func land(x: float, z: float) -> bool:
    return x > 0.5 and z > 0.5 and x < W - 0.5 and z < W - 0.5 and height_at(x, z) > 0.15


func add_node(t: int, x: float, z: float, amt: float, rg: float) -> void:
    var idx := nodes.size()
    nodes.append({"t": t, "x": x, "z": z, "amt": amt, "max": amt, "rg": rg})
    var key := "%d:%d:%d" % [t, int(x) / 8, int(z) / 8]
    if not buckets.has(key):
        buckets[key] = []
    buckets[key].append(idx)
    nodes_dirty = true


func nearest(types: Array, x: float, z: float, maxr: float) -> int:
    # search the 8-unit buckets ring by ring
    var best := -1
    var bd := maxr * maxr
    var cx := int(x) / 8
    var cz := int(z) / 8
    var rings := int(ceil(maxr / 8.0)) + 1
    for r in rings:
        for oz in range(-r, r + 1):
            for ox in range(-r, r + 1):
                if maxi(absi(ox), absi(oz)) != r:
                    continue
                for t in types:
                    var key := "%d:%d:%d" % [t, cx + ox, cz + oz]
                    if not buckets.has(key):
                        continue
                    for idx in buckets[key]:
                        var nd: Dictionary = nodes[idx]
                        if nd.amt < 0.5:
                            continue
                        var dx: float = nd.x - x
                        var dz: float = nd.z - z
                        var dd := dx * dx + dz * dz
                        if dd < bd:
                            bd = dd
                            best = idx
        if best >= 0 and r * 8 > sqrt(bd) + 8:
            break
    return best


func _make_tribes() -> void:
    tribes.clear()
    people.clear()
    # three homes in different landscapes: a coast, a forest, the hills
    var wants := [B_BEACH, B_FOREST, B_HILLS]
    var names := ["People of the Shore", "People of the Woods", "People of the Stone"]
    var cols := [Color(0.25, 0.75, 1.0), Color(0.45, 0.95, 0.4), Color(1.0, 0.6, 0.3)]
    var homes: Array = []
    for k in 3:
        var best := Vector2(W / 2.0, W / 2.0)
        var bs := -1e9
        for tries in 600:
            var xx := rng.randi_range(6, W - 7)
            var zz := rng.randi_range(6, W - 7)
            var b := biomes[zz * W + xx]
            if b == B_WATER or b == B_SNOW:
                continue
            var sc := 0.0
            if b == wants[k]:
                sc += 10.0
            elif k == 0 and _near_water(xx, zz):
                sc += 8.0
            for hm in homes:
                var dd: float = Vector2(xx, zz).distance_to(hm)
                if dd < 28.0:
                    sc -= 40.0
            sc += rng.randf()
            if sc > bs:
                bs = sc
                best = Vector2(xx + 0.5, zz + 0.5)
        homes.append(best)
        var tribe := {"id": k, "name": names[k], "color": cols[k], "cx": best.x, "cz": best.y,
            "stock": [6.0, 4.0, 0.0, 0.0], "tech": {}, "huts": 1, "born": 0, "died": 0, "gathered": [0.0, 0.0, 0.0, 0.0, 0.0], "biome": BIOME_NAMES[biomes[cell(best.x, best.y)]]}
        tribes.append(tribe)
        for i in 6:
            var pp := _new_person(k, null, null)
            pp.age = rng.randf_range(3.0, 7.0)
            people.append(pp)
    log_event("Three tribes wake on the island: the Shore, the Woods and the Stone.", -1)


func _new_person(tk: int, a, b) -> Person:
    var pp := Person.new()
    pp.id = next_id
    next_id += 1
    pp.tribe = tk
    var t: Dictionary = tribes[tk]
    pp.x = t.cx + rng.randf_range(-1.5, 1.5)
    pp.z = t.cz + rng.randf_range(-1.5, 1.5)
    pp.hd = rng.randf() * TAU
    pp.life = rng.randf_range(14.0, 20.0)
    pp.brain = Brain.new()
    var syl: Array = SYL[tk]
    pp.name = (syl[rng.randi() % syl.size()] + syl[rng.randi() % syl.size()]).capitalize()
    if a == null:
        pp.brain.setup_random(rng)
    else:
        pp.brain.inherit(a.brain, b.brain, rng, 0.08)
        pp.mom = a.id
        pp.dad = b.id
        pp.gen = maxi(a.gen, b.gen) + 1
        for s in 4:
            pp.skills[s] = (a.skills[s] + b.skills[s]) * 0.15
        pp.hunger = 0.1
    return pp


func log_event(text: String, tk: int) -> void:
    events.append({"time": time, "text": text, "tribe": tk})
    event_total += 1
    if events.size() > 60:
        events.pop_front()


func cue(k: String, x := -1.0, z := -1.0) -> void:
    sfx.append({"k": k, "x": x, "z": z})
    if sfx.size() > 40:
        sfx.pop_front()


func complete_goal(id: String) -> void:
    if goals.has(id):
        return
    goals[id] = time
    for g in GOALS:
        if g.id == id:
            faith = minf(FAITH_MAX, faith + 10.0)
            log_event("Goal reached: %s. +10 faith" % g.text, -1)
            cue("goal")


func next_goal() -> String:
    for g in GOALS:
        if not goals.has(g.id):
            return g.text
    return ""


func _check_goals() -> void:
    var pop := population()
    var maxgen := 0
    var best_skill := 0.0
    for q in people:
        if q.alive:
            maxgen = maxi(maxgen, q.gen)
            for s in 4:
                best_skill = maxf(best_skill, q.skills[s])
    var all3 := true
    for t in tribes:
        if t.tech.has("fire"):
            complete_goal("fire")
        if t.huts > 1:
            complete_goal("hut")
        if t.tech.size() < 3:
            all3 = false
        if t.tech.size() >= TECHS.size():
            complete_goal("all")
    if all3:
        complete_goal("ideas3")
    if births > 0:
        complete_goal("born")
    if pop >= 30:
        complete_goal("pop30")
    if maxgen >= 3:
        complete_goal("gen3")
    if best_skill >= 0.6:
        complete_goal("skill")
    if answered >= 5:
        complete_goal("pray5")


func day() -> int:
    return int(time / DAY) + 1


func night() -> float:
    var ph := fmod(time / DAY, 1.0)
    return 1.0 if ph > 0.78 or ph < 0.06 else 0.0


func alive_in(tk: int) -> Array:
    var out: Array = []
    for pp in people:
        if pp.alive and pp.tribe == tk:
            out.append(pp)
    return out


func step(dt: float) -> void:
    time += dt
    var nt := night()
    for t in tribes:
        if not t.tech.has("granary"):
            t.stock[FOOD] *= (1.0 - 0.0015 * dt)
    # regrowth
    var boost := 5.0 if time < rain_until else 1.0
    for nd in nodes:
        if nd.rg > 0.0 and nd.amt < nd.max:
            var g: float = nd.rg * boost
            if nd.t == FOOD:
                for t in tribes:
                    if t.tech.has("farming") and Vector2(nd.x - t.cx, nd.z - t.cz).length() < 14.0:
                        g *= 3.0
            nd.amt = minf(nd.max, nd.amt + g * dt)
    for pp in people:
        if pp.alive:
            _live(pp, dt, nt)
    _birth_t += dt
    if _birth_t > 5.0:
        _birth_t = 0.0
        _births()
    faith = minf(FAITH_MAX, faith + 0.006 * float(population()) * dt)
    _prayer_t += dt
    if _prayer_t > 18.0:
        _prayer_t = 0.0
        _new_prayer()
    for i in range(prayers.size() - 1, -1, -1):
        var pr: Dictionary = prayers[i]
        if time > pr.until:
            prayers.remove_at(i)
            log_event("The %s's prayer for %s went unanswered." % [short_name(pr.tribe), pr.kind_name], pr.tribe)
            cue("forgotten")
    _goal_t += dt
    if _goal_t > 2.0:
        _goal_t = 0.0
        _check_goals()
    _tech_t += dt
    if _tech_t > 10.0:
        _tech_t = 0.0
        _discover()
        _build()


func _tech_mult(t: Dictionary, kind: int) -> float:
    var m := 1.0
    if (kind == WOOD or kind == STONE or kind == ORE) and t.tech.has("tools"):
        m *= 1.5
    if kind == FISH and t.tech.has("spears"):
        m *= 2.0
    if t.tech.has("metal"):
        m *= 1.4
    return m


func _cap(t: Dictionary) -> float:
    return 8.0 if t.tech.has("baskets") else 4.0


func _need(t: Dictionary, kind: int) -> float:
    var pop := maxf(1.0, alive_in(t.id).size())
    if kind == FOOD:
        return clampf(1.0 - t.stock[FOOD] / (pop * 3.0), 0.0, 1.0)
    if kind == WOOD:
        return clampf(1.0 - t.stock[WOOD] / 20.0, 0.0, 1.0)
    return clampf(1.0 - t.stock[STONE] / 15.0, 0.0, 1.0)


func _prox(idx: int, x: float, z: float) -> float:
    if idx < 0:
        return 0.0
    var nd: Dictionary = nodes[idx]
    return clampf(1.0 - Vector2(nd.x - x, nd.z - z).length() / 30.0, 0.0, 1.0)


func senses(pp: Person) -> PackedFloat32Array:
    var t: Dictionary = tribes[pp.tribe]
    var inp := PackedFloat32Array()
    inp.resize(16)
    var crowd := 0
    for q in people:
        if q.alive and q != pp and absf(q.x - pp.x) < 3.0 and absf(q.z - pp.z) < 3.0:
            crowd += 1
    inp[0] = pp.hunger
    inp[1] = 1.0 - pp.energy
    inp[2] = 1.0 if pp.carry_a > 0.0 else 0.0
    inp[3] = night()
    inp[4] = _prox(nearest([FOOD, FISH], pp.x, pp.z, 30.0), pp.x, pp.z)
    inp[5] = _prox(nearest([WOOD], pp.x, pp.z, 30.0), pp.x, pp.z)
    inp[6] = _prox(nearest([STONE, ORE], pp.x, pp.z, 30.0), pp.x, pp.z)
    inp[7] = clampf(1.0 - Vector2(t.cx - pp.x, t.cz - pp.z).length() / 30.0, 0.0, 1.0)
    inp[8] = _need(t, FOOD)
    inp[9] = _need(t, WOOD)
    inp[10] = _need(t, STONE)
    inp[11] = clampf(pp.age / pp.life, 0.0, 1.0)
    inp[12] = pp.fear
    inp[13] = clampf(crowd / 5.0, 0.0, 1.0)
    inp[14] = clampf(pp.last_reward, -1.0, 1.0)
    inp[15] = 1.0 if pp.carry_a > 0.0 and (pp.carry_t == FOOD or pp.carry_t == FISH) else 0.0
    return inp


func _live(pp: Person, dt: float, nt: float) -> void:
    var t: Dictionary = tribes[pp.tribe]
    pp.working = false
    pp.whispered = maxf(0.0, pp.whispered - dt)
    pp.age += dt / DAY
    pp.hunger = minf(1.0, pp.hunger + 0.0085 * dt)
    pp.fear = maxf(0.0, pp.fear - 0.1 * dt)
    if pp.hunger >= 1.0:
        pp.starving += dt
        pp.reward -= 0.05 * dt
    else:
        pp.starving = maxf(0.0, pp.starving - dt)
    if pp.starving > 25.0 or pp.age > pp.life:
        _die(pp, "starved" if pp.starving > 25.0 else "old age")
        return
    pp.think_t -= dt
    if pp.think_t <= 0.0:
        # a task ends when it is done or takes too long; then the person learns from how it went and decides again
        pp.think_t = 1.0
        # learn from what happened since the last decision, then decide again
        pp.brain.learn(pp.reward)
        pp.last_reward = pp.reward
        pp.reward = 0.0
        var inp := senses(pp)
        pp.brain.think(inp)
        pp.intent = pp.brain.choose(rng)
        pp.target = -1
        pp.think_t = TASK_T[pp.intent]
        if pp.hunger > 0.7:
            pp.reward -= 0.3 * pp.hunger
        if pp.energy < 0.15 and pp.intent != 5:
            pp.reward -= 0.2
        if pp.id == watch_id:
            watch_x.append(inp)
            watch_h.append(pp.brain.h.duplicate())
            if watch_x.size() > 300:
                watch_x.pop_front()
                watch_h.pop_front()
    var home := Vector2(t.cx, t.cz)
    var at_home := Vector2(pp.x, pp.z).distance_to(home) < 1.6
    var moving := false
    match pp.intent:
        0, 1, 2:
            var types: Array = [FOOD, FISH] if pp.intent == 0 else ([WOOD] if pp.intent == 1 else [STONE, ORE])
            if pp.target < 0 or nodes[pp.target].amt < 0.5:
                pp.target = nearest(types, pp.x, pp.z, 40.0)
            if pp.target < 0:
                moving = _wander(pp, dt)
            else:
                var nd: Dictionary = nodes[pp.target]
                if Vector2(nd.x - pp.x, nd.z - pp.z).length() > 0.8:
                    moving = _walk(pp, nd.x, nd.z, dt)
                elif pp.carry_a < _cap(t) and (pp.carry_t < 0 or pp.carry_t == nd.t or pp.carry_a <= 0.0):
                    var sk := 0 if nd.t == FOOD else (1 if nd.t == WOOD else (2 if nd.t == STONE or nd.t == ORE else 3))
                    var rate: float = (0.8 if nd.t != FISH or t.tech.has("spears") else 0.35) * (0.5 + pp.skills[sk]) * _tech_mult(t, nd.t) * (0.5 if pp.age < 3.0 else 1.0)
                    var got := minf(rate * dt, nd.amt)
                    got = minf(got, _cap(t) - pp.carry_a)
                    nd.amt -= got
                    if nd.amt < 0.5:
                        nodes_dirty = true
                    pp.carry_t = nd.t
                    pp.carry_a += got
                    pp.working = true
                    pp.gathered += got
                    t.gathered[nd.t] += got
                    pp.skills[sk] = minf(1.0, pp.skills[sk] + 0.004 * dt * (1.0 - pp.skills[sk]))
                    pp.energy = maxf(0.0, pp.energy - 0.004 * dt)
                    if pp.carry_a >= _cap(t) - 0.01 or nd.amt < 0.5:
                        pp.think_t = 0.0
                else:
                    pp.think_t = 0.0
        3:
            if at_home:
                if pp.carry_a > 0.0:
                    var kind := pp.carry_t
                    var slot := FOOD if kind == FOOD or kind == FISH else (ORE if kind == ORE else kind)
                    t.stock[slot] += pp.carry_a
                    var need := _need(t, FOOD if slot == FOOD else (WOOD if slot == WOOD else STONE))
                    pp.reward += 0.3 + 0.7 * need
                    pp.carry_a = 0.0
                    pp.carry_t = -1
                pp.think_t = 0.0
            else:
                moving = _walk(pp, home.x, home.y, dt)
        4:
            var value := 0.45 if t.tech.has("fire") else 0.35
            if pp.carry_a >= 1.0 and (pp.carry_t == FOOD or pp.carry_t == FISH):
                _eat(pp, value)
                pp.carry_a -= 1.0
                if pp.carry_a <= 0.0:
                    pp.carry_t = -1
                if pp.hunger < 0.15:
                    pp.think_t = 0.0
            elif at_home and t.stock[FOOD] >= 1.0:
                _eat(pp, value)
                t.stock[FOOD] -= 1.0
                if pp.hunger < 0.15:
                    pp.think_t = 0.0
            elif not at_home:
                moving = _walk(pp, home.x, home.y, dt)
            else:
                pp.think_t = 0.0
        5:
            if at_home or Vector2(pp.x, pp.z).distance_to(home) < 4.0:
                var before := pp.energy
                pp.energy = minf(1.0, pp.energy + (0.06 + 0.06 * nt) * dt * (1.2 if t.tech.has("fire") else 1.0))
                pp.reward += (pp.energy - before) * (2.0 if before < 0.4 else 0.4)
                _teach(pp, dt)
                if pp.energy > 0.97 and nt < 0.5:
                    pp.think_t = 0.0
            else:
                moving = _walk(pp, home.x, home.y, dt)
        6:
            moving = _wander(pp, dt)
    if moving:
        pp.energy = maxf(0.0, pp.energy - 0.006 * dt)
    else:
        pp.energy = minf(1.0, pp.energy + 0.002 * dt)


func _eat(pp: Person, value: float) -> void:
    var before := pp.hunger
    pp.hunger = maxf(0.0, pp.hunger - value)
    pp.reward += before * 1.5 - (0.2 if before < 0.2 else 0.0)


func _teach(pp: Person, dt: float) -> void:
    # around the fire, the young learn the skills of the best elder present (culture)
    if pp.age > 6.0:
        return
    var t: Dictionary = tribes[pp.tribe]
    for q in people:
        if q.alive and q.tribe == pp.tribe and q.age > 6.0 and Vector2(q.x - t.cx, q.z - t.cz).length() < 4.0:
            for s in 4:
                if q.skills[s] > pp.skills[s]:
                    pp.skills[s] += (q.skills[s] - pp.skills[s]) * 0.02 * dt


func _walk(pp: Person, tx: float, tz: float, dt: float) -> bool:
    var want := atan2(tz - pp.z, tx - pp.x)
    var d := wrapf(want - pp.hd, -PI, PI)
    pp.hd += clampf(d, -3.0 * dt, 3.0 * dt)
    return _move(pp, dt)


func _wander(pp: Person, dt: float) -> bool:
    pp.hd += rng.randf_range(-1.0, 1.0) * dt * 2.0
    return _move(pp, dt)


func _move(pp: Person, dt: float) -> bool:
    var sp := 1.6 * (0.7 + 0.5 * pp.energy) * (0.8 if pp.age < 3.0 else 1.0)
    var nx := pp.x + cos(pp.hd) * sp * dt
    var nz := pp.z + sin(pp.hd) * sp * dt
    if land(nx, nz):
        pp.x = nx
        pp.z = nz
        return true
    pp.hd += 1.3 + rng.randf() * 0.6
    return false


func _die(pp: Person, why: String) -> void:
    pp.alive = false
    deaths += 1
    tribes[pp.tribe].died += 1
    if why == "starved":
        log_event("%s of the %s starved." % [pp.name, short_name(pp.tribe)], pp.tribe)
    cue("death", pp.x, pp.z)


func short_name(tk: int) -> String:
    return ["Shore", "Woods", "Stone"][tk]


func _births() -> void:
    for t in tribes:
        var pop := alive_in(t.id)
        var cap: int = 6 + int(t.huts) * 3
        if pop.size() >= cap or t.stock[FOOD] < 6.0:
            continue
        var adults: Array = []
        for q in pop:
            if q.age >= 3.0 and q.hunger < 0.7:
                adults.append(q)
        if adults.size() < 2:
            continue
        var a = adults[rng.randi() % adults.size()]
        var b = adults[rng.randi() % adults.size()]
        if a == b:
            continue
        var c := _new_person(t.id, a, b)
        c.age = 0.0
        people.append(c)
        a.kids += 1
        b.kids += 1
        t.stock[FOOD] -= 4.0
        t.born += 1
        births += 1
        cue("born", t.cx, t.cz)
    # forget the long dead
    if people.size() > 220:
        var keep: Array = []
        for q in people:
            if q.alive:
                keep.append(q)
        people = keep


func _discover() -> void:
    for t in tribes:
        var pop := alive_in(t.id)
        if pop.is_empty():
            continue
        var curious := 0.0
        for q in pop:
            curious += q.brain.cur
        curious /= pop.size()
        for tech in TECHS:
            var id: String = tech.id
            if t.tech.has(id) or not _can(t, id, pop):
                continue
            if rng.randf() < 0.12 + 0.3 * curious:
                t.tech[id] = time
                var best = pop[0]
                for q in pop:
                    if q.gathered > best.gathered:
                        best = q
                best.discoveries.append(tech.name)
                log_event("%s of the %s discovered %s! %s" % [best.name, short_name(t.id), tech.name, tech.desc], t.id)
                cue("discover", t.cx, t.cz)
                huts_dirty = true
                break


func _can(t: Dictionary, id: String, pop: Array) -> bool:
    var s: Array = t.stock
    var g: Array = t.gathered
    match id:
        "fire":
            return g[WOOD] >= 15.0
        "tools":
            return g[STONE] >= 12.0 and g[WOOD] >= 12.0
        "baskets":
            return g[WOOD] >= 30.0
        "spears":
            return g[FISH] >= 12.0
        "granary":
            return g[STONE] >= 25.0 and t.tech.has("tools")
        "farming":
            var sk := 0.0
            for q in pop:
                sk += q.skills[0]
            return g[FOOD] >= 40.0 and sk / pop.size() > 0.3
        "metal":
            return s[ORE] >= 6.0 and t.tech.has("tools")
    return false


func _build() -> void:
    for t in tribes:
        var need: float = 10.0 + float(t.huts) * 4.0
        if t.stock[WOOD] >= need and t.huts < 8:
            t.stock[WOOD] -= need
            t.huts += 1
            huts_dirty = true
            log_event("The %s built hut number %d." % [short_name(t.id), t.huts], t.id)
            cue("hut", t.cx, t.cz)


# ---- the god's hand
func can_afford(kind: String) -> bool:
    return faith >= float(COST.get(kind, 0.0))


func power(kind: String, x: float, z: float) -> String:
    var cost: float = COST.get(kind, 0.0)
    if faith < cost:
        cue("deny")
        return "Not enough faith: %s needs %d. Answer prayers and reach goals to earn more." % [kind.capitalize(), int(cost)]
    faith -= cost
    var msg := _power(kind, x, z)
    cue(kind, x, z)
    _answer(kind, x, z, -1)
    return msg


func _power(kind: String, x: float, z: float) -> String:
    match kind:
        "food":
            for i in 6:
                var px := x + rng.randf_range(-2.5, 2.5)
                var pz := z + rng.randf_range(-2.5, 2.5)
                if land(px, pz):
                    add_node(FOOD, px, pz, 4.0, 0.03)
            return "Berry bushes grow where you touched."
        "forest":
            for i in 8:
                var px := x + rng.randf_range(-3.0, 3.0)
                var pz := z + rng.randf_range(-3.0, 3.0)
                if land(px, pz):
                    add_node(WOOD, px, pz, 6.0, 0.01)
            return "A grove springs up."
        "stone":
            for i in 5:
                var px := x + rng.randf_range(-2.0, 2.0)
                var pz := z + rng.randf_range(-2.0, 2.0)
                if land(px, pz):
                    add_node(ORE if i == 0 else STONE, px, pz, 8.0, 0.0)
            return "Stone and ore rise from the ground."
        "rain":
            rain_until = time + 20.0
            return "Rain: everything regrows five times faster for a while."
        "lightning":
            for q in people:
                if q.alive and Vector2(q.x - x, q.z - z).length() < 7.0:
                    q.fear = 1.0
            for nd in nodes:
                if nd.t == WOOD and Vector2(nd.x - x, nd.z - z).length() < 3.0:
                    nd.amt = 0.0
            nodes_dirty = true
            return "Lightning! People nearby flee home in fear, and the trees burn."
    return ""


# ---- prayers: each tribe asks for what it lacks; answering them earns faith
func _new_prayer() -> void:
    if prayers.size() >= 2:
        return
    var opts: Array = []
    for t in tribes:
        var pop := alive_in(t.id)
        if pop.is_empty():
            continue
        var busy := false
        for pr in prayers:
            if pr.tribe == t.id:
                busy = true
        if busy:
            continue
        var food_near := 0.0
        for nd in nodes:
            if nd.t == FOOD and absf(nd.x - t.cx) < 14.0 and absf(nd.z - t.cz) < 14.0:
                food_near += nd.amt
        if _need(t, FOOD) > 0.55 or food_near < 10.0:
            opts.append([t.id, "food", "berries near their home"])
        if _need(t, WOOD) > 0.8:
            opts.append([t.id, "forest", "a forest near their home"])
        if _need(t, STONE) > 0.85 and t.gathered[WOOD] > 10.0:
            opts.append([t.id, "stone", "stone near their home"])
        if food_near < 25.0 and time > rain_until:
            opts.append([t.id, "rain", "rain"])
        var hungry := 0
        for q in pop:
            if q.hunger > 0.75:
                hungry += 1
        if hungry > 0:
            opts.append([t.id, "bless", "a blessing for the hungry"])
        opts.append([t.id, "praise", "guidance: praise one of them at work"])
    if opts.is_empty():
        return
    var o: Array = opts[rng.randi() % opts.size()]
    var tk: int = o[0]
    prayers.append({"tribe": tk, "kind": o[1], "kind_name": o[2], "until": time + 50.0})
    log_event("The %s pray for %s." % [short_name(tk), o[2]], tk)
    cue("prayer", tribes[tk].cx, tribes[tk].cz)


func _answer(kind: String, x: float, z: float, tk: int) -> void:
    for i in range(prayers.size() - 1, -1, -1):
        var pr: Dictionary = prayers[i]
        if pr.kind != kind:
            continue
        var t: Dictionary = tribes[pr.tribe]
        var ok := false
        if kind == "rain":
            ok = true
        elif kind == "bless" or kind == "praise":
            ok = tk == pr.tribe
        else:
            ok = Vector2(x - t.cx, z - t.cz).length() < 16.0
        if ok:
            prayers.remove_at(i)
            answered += 1
            faith = minf(FAITH_MAX, faith + 15.0)
            log_event("The %s give thanks: you answered their prayer for %s. +15 faith" % [short_name(pr.tribe), pr.kind_name], pr.tribe)
            cue("answered", t.cx, t.cz)
            complete_goal("pray")
            return


# ---- the god and one person
func praise(pp: Person, r: float) -> String:
    # praise (r > 0) or scold (r < 0) what the person is doing right now: it reshapes their learned weights
    var what: String = INTENTS[pp.intent]
    pp.brain.choice = pp.intent
    var dp: float = pp.brain.train(r)
    lessons += 1
    if r > 0.0:
        pp.praised += 1
        pp.reward += 0.3
        complete_goal("praise")
        _answer("praise", pp.x, pp.z, pp.tribe)
        cue("praise", pp.x, pp.z)
        return "%s feels your approval. \"%s\" now comes to mind %+d%% more often in moments like this." % [pp.name, what, int(round(dp * 100.0))]
    pp.scolded += 1
    pp.fear = maxf(pp.fear, 0.3)
    pp.think_t = 0.0
    cue("scold", pp.x, pp.z)
    return "%s feels your displeasure. \"%s\" now comes to mind %d%% less often in moments like this." % [pp.name, what, int(round(-dp * 100.0))]


func whisper(pp: Person, k: int) -> String:
    if faith < COST.whisper:
        cue("deny")
        return "Not enough faith to whisper (needs %d)." % int(COST.whisper)
    faith -= COST.whisper
    pp.brain.suggest(k)
    pp.intent = k
    pp.target = -1
    pp.think_t = TASK_T[k]
    pp.whispered = 6.0
    complete_goal("whisper")
    cue("whisper", pp.x, pp.z)
    return "You whisper \"%s\" to %s. They will learn whether it was a good idea." % [INTENTS[k], pp.name]


func bless(pp: Person) -> String:
    if faith < COST.bless:
        cue("deny")
        return "Not enough faith to bless (needs %d)." % int(COST.bless)
    faith -= COST.bless
    pp.hunger = 0.0
    pp.energy = 1.0
    pp.fear = 0.0
    cue("bless", pp.x, pp.z)
    _answer("bless", pp.x, pp.z, pp.tribe)
    return "%s feels blessed: fed, rested and unafraid." % pp.name


func person_by_id(id: int) -> Person:
    for q in people:
        if q.id == id:
            return q
    return null


func population() -> int:
    var c := 0
    for q in people:
        if q.alive:
            c += 1
    return c
