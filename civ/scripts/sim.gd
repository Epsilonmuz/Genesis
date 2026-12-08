extends RefCounted
## The world of Genesis Tribes: an island, its resources, tribes and the people who learn on it.
## Pure data and deterministic for a given seed (all randomness goes through rng). No nodes, so it runs headless for tests.

const Brain := preload("res://scripts/brain.gd")
const Strategy := preload("res://scripts/strategy_rules.gd")

const W := 160             # world grid size (cells, 1 unit each): an archipelago of five islands
# the islands: centre x, centre z, radius, name
const ISLANDS := [[80.0, 80.0, 46.0, "the Great Island"], [138.0, 26.0, 20.0, "the Northern Isle"], [24.0, 26.0, 19.0, "Wolf Island"],
    [25.0, 136.0, 21.0, "the Sun Isle"], [136.0, 135.0, 22.0, "the Twin Isle"]]
# every people: name, short name, colour, island, home landscape, temperament (aggression, trade, devotion), starting stores, known ideas, look
const TRIBE_DEFS := [
    {"name": "People of the Shore", "short": "Shore", "col": Color(0.25, 0.75, 1.0), "isle": 0, "want": 1, "aggr": 0.25, "trade": 0.6, "devout": 0.5, "stock": [9.0, 3.0, 1.0, 0.0], "tech": [], "outfit": "Peasant"},
    {"name": "People of the Woods", "short": "Woods", "col": Color(0.45, 0.95, 0.4), "isle": 0, "want": 3, "aggr": 0.35, "trade": 0.5, "devout": 0.5, "stock": [5.0, 9.0, 0.0, 0.0], "tech": [], "outfit": "Ranger"},
    {"name": "People of the Stone", "short": "Stone", "col": Color(1.0, 0.6, 0.3), "isle": 0, "want": 4, "aggr": 0.45, "trade": 0.4, "devout": 0.4, "stock": [5.0, 3.0, 6.0, 0.0], "tech": [], "outfit": "Peasant"},
    {"name": "People of the Sea", "short": "Sea", "col": Color(0.2, 0.9, 0.85), "isle": 1, "want": 1, "aggr": 0.2, "trade": 0.9, "devout": 0.4, "stock": [10.0, 6.0, 1.0, 0.0], "tech": ["boats"], "outfit": "Peasant"},
    {"name": "The Wolf Clan", "short": "Wolf", "col": Color(0.95, 0.25, 0.25), "isle": 2, "want": 3, "aggr": 0.9, "trade": 0.15, "devout": 0.3, "stock": [6.0, 8.0, 3.0, 0.0], "tech": ["spears"], "outfit": "Ranger"},
    {"name": "The Sun Folk", "short": "Sun", "col": Color(1.0, 0.85, 0.25), "isle": 3, "want": 2, "aggr": 0.1, "trade": 0.6, "devout": 0.95, "stock": [12.0, 4.0, 2.0, 0.0], "tech": ["fire"], "outfit": "Peasant"},
    {"name": "The Raven Clan", "short": "Raven", "col": Color(0.65, 0.4, 0.95), "isle": 4, "want": 3, "aggr": 0.7, "trade": 0.3, "devout": 0.3, "stock": [6.0, 7.0, 2.0, 0.0], "tech": [], "outfit": "Ranger"},
    {"name": "People of the Reeds", "short": "Reed", "col": Color(1.0, 0.6, 0.8), "isle": 4, "want": 1, "aggr": 0.15, "trade": 0.7, "devout": 0.6, "stock": [9.0, 4.0, 1.0, 0.0], "tech": [], "outfit": "Peasant"},
]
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
    {"id": "boats", "name": "Boats", "desc": "Fishers paddle out to richer water: fishing 50% better."},
    {"id": "medicine", "name": "Medicine", "desc": "Herbs cure fevers, the starving hold on longer and children live longer."},
    {"id": "writing", "name": "Writing", "desc": "Stories outlive their tellers: children learn twice as fast by the fire and ideas come quicker."},
    {"id": "walls", "name": "Walls", "desc": "A palisade around the camp: no more raids at night."},
    {"id": "wheel", "name": "The wheel", "desc": "Carts: everyone carries half as much again and gathers a little faster."},
    {"id": "sailing", "name": "Sailing", "desc": "Sails catch the wind: expeditions return twice as fast and fishing improves."},
    {"id": "temple", "name": "A temple", "desc": "A temple to you: your people's faith flows to you every day."},
    {"id": "library", "name": "A library", "desc": "Every mind's lessons are kept: insight grows half as fast again and children are born knowing more."},
    {"id": "astronomy", "name": "Astronomy", "desc": "They read the stars: storms no longer frighten them and fevers are caught early."},
]
# the ideas that end the race: the first tribe to reach the Age of Legends wins
const LEGENDS := 6
# mind breakthroughs: new ways of thinking a brain grows into
const MINDS := [
    ["caring", "Caring for others", "feeds the hungry and nurses the sick"],
    ["teaching", "Teaching", "children near them learn half as fast again"],
    ["courage", "Courage", "storms and lightning frighten them far less"],
    ["wonder", "Wonder", "asks why: their curiosity keeps growing"],
]
# culture: a ladder every tribe climbs by living, talking and celebrating together
const CULTURE := [
    [15.0, "First words", "They name things together: stories spread faster."],
    [45.0, "Songs", "Songs by the fire: everyone is a little happier."],
    [90.0, "Stories", "The elders' stories: children learn twice as fast."],
    [150.0, "A name of their own", "The tribe chooses its own name."],
    [220.0, "A festival", "Their own festival: a feast every three days."],
]
const NAME_A := ["Ka", "Mo", "Te", "Ru", "Sa", "Lu", "Ni", "Ve", "Ta", "Ho"]
const NAME_B := ["lu", "ra", "ni", "ko", "mi", "ta", "su", "ve", "lo", "ka"]
# secrets: breakthroughs only you can cause, with cryptic hints
const SECRETS := [
    ["dawn", "Dawn gathering", "Praise a gatherer three times as the sun rises or sets.", "Gathering and fishing are a quarter faster."],
    ["herbs", "Herbal lore", "Heal the burning fever three times.", "Fevers can no longer kill them."],
    ["firedance", "Fire dancing", "Hold two feasts under the stars.", "Their culture leaps ahead and they are happier."],
    ["stonesong", "Stone reading", "Whisper to three different people about the rock.", "Mining is a quarter faster."],
    ["stardream", "Star dream", "Inspire a dreamer in the night.", "A vision of the future: half an idea at once."],
]
# sparks: small inventions a mind makes from its own practice, one ladder per skill (forage, wood, stone, fishing)
const SPARKS := [
    ["Picking with both hands", "Shaking the branches", "Knowing which berries ripen first", "Carrying fruit in leaves", "Drying berries in the sun"],
    ["Cutting with the grain", "A two-handed swing", "Splitting logs with wedges", "Felling trees downhill", "Stacking wood to dry"],
    ["Striking along the cracks", "Levering rocks loose", "Hammering with a heavier stone", "Reading the rock face", "Rolling stones on logs"],
    ["Fishing at dawn", "Following the birds to the fish", "Fish traps of stones", "Wading in silently", "Reading the tide"],
]
const SPARK_KIND := [0, 1, 2, 4]   # FOOD, WOOD, STONE, FISH
# a tribe's age follows how many ideas it knows
const AGES := [[0, "Age of Wanderers"], [1, "Age of Fire"], [3, "Age of Tools"], [5, "Age of Harvest"], [7, "Age of Metal"], [9, "Age of Sails"], [10, "Age of Legends"], [13, "Age of Enlightenment"]]
const REQ := {"fire": "gather 15 wood", "tools": "gather 12 stone and 12 wood", "baskets": "gather 30 wood", "spears": "catch 12 fish",
    "granary": "know Stone tools and gather 25 stone", "farming": "gather 40 food and grow skilled foragers", "metal": "know Stone tools and store 6 ore",
    "boats": "know Fishing spears, catch 25 fish and gather 40 wood", "medicine": "know Fire, gather 60 food and have an elder", "writing": "know five ideas",
    "walls": "know Stone tools and gather 60 wood (40 after a raid)", "wheel": "know Stone tools, gather 40 stone and 50 wood", "sailing": "know Boats and gather 80 wood",
    "temple": "know six ideas and store 30 stone", "library": "know Writing", "astronomy": "know Writing and have two elders"}

# a human life, in days: baby, child, teenager, adult, elder
const STAGES := ["baby", "child", "teenager", "adult", "elder"]
const STAGE_AGE := [0.0, 1.0, 3.5, 5.5, 14.0]
const PLASTICITY := [1.8, 1.6, 1.3, 1.0, 0.45]    # how strongly each stage of life learns
const IMITATE := [0.0, 0.55, 0.2, 0.05, 0.05]      # how often each stage copies a role model instead of choosing
const FIRST_GATHER := ["Picked their first berries", "Cut their first tree", "Broke their first stone", "Found their first ore", "Caught their first fish"]
const SKILL_NAMES := ["foraging", "woodcutting", "stoneworking", "fishing"]
const TASK_T := [14.0, 14.0, 14.0, 14.0, 10.0, 12.0, 4.0]   # how long a person sticks with each intent at most
const COST := {"food": 8.0, "forest": 10.0, "stone": 10.0, "rain": 15.0, "lightning": 12.0, "bless": 5.0, "whisper": 2.0, "inspire": 12.0, "feast": 15.0, "praise": 0.0, "scold": 0.0}
const FAITH_MAX := 120.0
const GOALS := [
    {"id": "look", "text": "Tap a person to see their mind"},
    {"id": "praise", "text": "Praise someone while they work"},
    {"id": "pray", "text": "Answer a tribe's prayer"},
    {"id": "whisper", "text": "Whisper an idea to someone"},
    {"id": "follow", "text": "Follow a life: tap someone, then Follow life"},
    {"id": "fire", "text": "A tribe has its first breakthrough: fire"},
    {"id": "love", "text": "Two people fall in love"},
    {"id": "inspire", "text": "Inspire someone with a new idea"},
    {"id": "born", "text": "A child is born"},
    {"id": "hut", "text": "A tribe builds a new hut"},
    {"id": "pray5", "text": "Answer five prayers"},
    {"id": "age", "text": "A tribe reaches the Age of Tools"},
    {"id": "feast", "text": "Hold a feast at a camp"},
    {"id": "skill", "text": "Someone masters a skill (60%)"},
    {"id": "story", "text": "A life story reaches 15 milestones"},
    {"id": "pop30", "text": "The island reaches 30 people"},
    {"id": "gen3", "text": "A child of the third generation"},
    {"id": "ideas3", "text": "Every tribe knows three ideas"},
    {"id": "all", "text": "One tribe knows every idea"},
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
    var sequence := []
    var translations := {}
    var appearance := Vector3.ZERO
    var words := {}
    var retention := 120.0
    var crowned_once := false
    var alive := true
    var mom := -1
    var dad := -1
    var gen := 0
    var kids := 0
    var gathered := 0.0
    var discoveries := PackedStringArray()
    var insight := 0.0        # what their mind has been working out: the one with most becomes the next inventor
    var sparked := {}         # techniques this person has found, by skill
    var minds := {}           # mind breakthroughs this person has grown into
    var away := 0.0           # on an expedition across the sea (seconds left)
    var working := false       # gathering right now (for sound and animation)
    var whispered := 0.0       # seconds left showing a whispered idea
    var praised := 0
    var scolded := 0
    # a human life
    var bold := 0.5            # personality, inherited: brave or cautious
    var social := 0.5          # how much they need company
    var patient := 0.5         # how long they stick with a task
    var lonely := 0.0
    var mood := 0.0            # -1 sad .. 1 happy
    var grief := 0.0
    var partner := -1
    var friends := {}          # person id -> time spent together
    var story: Array = []      # milestones: {age, text}
    var firsts := {}
    var stage_seen := -1
    var role := -1             # the role model they copy
    var copied := 0
    var told := {}             # young ones this person has told stories to
    var grandkids := 0
    var cool_until := 0.0      # a couple waits a while between children
    var epitaph := ""
    var social_t := 0.0
    var sick := 0.0            # days of fever left (in seconds)
    var sick_fatal := false
    var inspired := 0.0        # the god gave them an idea: they lead the next breakthrough
    var belief := 0.2          # what they think of the god: -1 nobody is there .. 1 devout
    var house := ""            # the great family they belong to
    var heir := false          # the god's chosen heir
    var hp := 1.0              # health in battle
    var war := -1              # the raid they are fighting in
    var trip := -1             # the voyage they are on
    var order := {}            # what the god asked of them: {kind, x, z, until}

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
var mind_fx: Array = []        # what minds do that the view shows: {k, id, txt, from}
var mind_seen := {}            # how many of each, for the tests


func mind_cue(k: String, id: int, txt: String, from := -1) -> void:
    mind_seen[k] = int(mind_seen.get(k, 0)) + 1
    mind_fx.append({"k": k, "id": id, "txt": txt, "from": from})
    if mind_fx.size() > 120:
        mind_fx.pop_front()
var lessons := 0
var _prayer_t := 0.0
var _goal_t := 0.0
var huts_dirty := true
var followed := -1             # the life the player follows: their milestones are announced
var life_feed: Array = []      # milestone texts for the view to show
var loves := 0
var chosen := -1               # the tribe the player leads (-1: none yet, all tribes pray)
var winner := -1               # first tribe to reach the Age of Legends
var ended := false
var sparks_total := 0
var sparks: Array = []         # new sparks for the view: {tribe, who, name, x, z}
var relation := {}             # "a:b" -> how the two tribes feel about each other
var expeditions: Array = []    # canoes at sea: {tribe, ids, sx, sz, t0, dur}
var breakthroughs: Array = []  # discoveries for the view to celebrate: {tribe, id, name, desc, who, who_id, x, z, first, age_up, age_name}
var omen := {}                 # the latest omen: {kind, text, tribe, until}
var storm_until := 0.0
var _strike_t := 0.0
var _omen_t := 0.0
var _next_omen := DAY * 1.5
var _meet_t := 0.0
var _met := {}

const SYL := [["ka", "lo", "mi", "ra", "nu", "te", "sa", "vo"], ["bri", "ol", "an", "fe", "dur", "wyn", "ev", "ty"], ["zo", "ark", "ul", "ix", "ma", "gor", "eth", "pa"],
    ["ma", "lei", "oa", "nui", "ha", "ko", "pe", "wai"], ["gr", "ul", "vok", "dra", "ska", "rak", "thur", "ga"], ["si", "ra", "eli", "an", "so", "lua", "en", "ta"],
    ["kra", "vex", "ny", "cor", "zal", "mor", "esh", "ri"], ["ri", "nu", "pa", "lo", "we", "si", "mo", "la"]]
var isl := PackedInt32Array()   # which island each cell belongs to (-1: sea)


var word_lab = preload("res://scripts/lessons.gd").new()

func generate(sd: int) -> void:
    word_lab = preload("res://scripts/lessons.gd").new()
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
            var near := 0.0
            for il in ISLANDS:
                var dx := (xx - float(il[0])) / float(il[2])
                var dz := (zz - float(il[1])) / float(il[2])
                near = maxf(near, 1.0 - (dx * dx + dz * dz))
            var hh := n.get_noise_2d(xx, zz) * 0.55 + 0.42 - (1.0 - near) * 1.05
            var i := zz * W + xx
            heights[i] = hh
            moist[i] = m.get_noise_2d(xx, zz) * 0.5 + 0.5
            biomes[i] = _biome(hh, moist[i])
    _label_islands()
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


func _label_islands() -> void:
    # each piece of land gets the number of the island it belongs to (nearest island centre for the main pieces)
    isl.resize(W * W)
    for i in W * W:
        isl[i] = -1
    for zz in W:
        for xx in W:
            if heights[zz * W + xx] <= 0.0:
                continue
            var best := 0
            var bd := 1e9
            for k in ISLANDS.size():
                var il: Array = ISLANDS[k]
                var d := Vector2(xx - float(il[0]), zz - float(il[1])).length() / float(il[2])
                if d < bd:
                    bd = d
                    best = k
            isl[zz * W + xx] = best


func coast_point(k: int, toward: Vector2) -> Vector2:
    # a beach on island k, on the side facing a point
    var il: Array = ISLANDS[k]
    var c := Vector2(float(il[0]), float(il[1]))
    var dir := (toward - c).normalized()
    if dir.length() < 0.1:
        dir = Vector2(1, 0)
    var p := c
    for i in 120:
        var q := c + dir * float(i) * 0.6
        if not land(q.x, q.y):
            break
        p = q
    return p + dir * 1.5


func island_at(x: float, z: float) -> int:
    return isl[cell(x, z)] if isl.size() == W * W else 0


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
    var here := island_at(x, z)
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
                        if nd.t != FISH and island_at(nd.x, nd.z) != here:
                            continue   # across the sea: out of reach on foot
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
    # eight peoples on five islands, each at home in its own landscape
    var homes: Array = []
    for k in TRIBE_DEFS.size():
        var df: Dictionary = TRIBE_DEFS[k]
        var il: Array = ISLANDS[int(df.isle)]
        var best := Vector2(float(il[0]), float(il[1]))
        var bs := -1e9
        for tries in 700:
            var xx := clampi(int(float(il[0]) + rng.randf_range(-1.0, 1.0) * float(il[2])), 6, W - 7)
            var zz := clampi(int(float(il[1]) + rng.randf_range(-1.0, 1.0) * float(il[2])), 6, W - 7)
            var b := biomes[zz * W + xx]
            if b == B_WATER or b == B_SNOW or isl[zz * W + xx] != int(df.isle):
                continue
            var sc := 0.0
            if b == int(df.want):
                sc += 10.0
            elif int(df.want) == B_BEACH and _near_water(xx, zz):
                sc += 8.0
            for hm in homes:
                var dd: float = Vector2(xx, zz).distance_to(hm)
                if dd < (28.0 if int(df.isle) == 0 else 14.0):
                    sc -= 40.0
            sc += rng.randf()
            if sc > bs:
                bs = sc
                best = Vector2(xx + 0.5, zz + 0.5)
        homes.append(best)
        var tribe := {"id": k, "name": df.name, "short": df.short, "color": df.col, "cx": best.x, "cz": best.y, "isle_id": int(df.isle),
            "aggr": float(df.aggr), "trade_k": float(df.trade), "devout": float(df.devout), "outfit": df.outfit,
            "stock": (df.stock as Array).duplicate(), "tech": {}, "insp": 0.0, "drought_until": 0.0, "tb": [0.0, 0.0, 0.0, 0.0], "warned": "", "goal": "", "focus": -1, "rate": 0.0, "minds": {}, "culture": 0.0, "clevel": 0, "own": "", "secrets": {}, "sc": {}, "cave": false, "isle": false, "exped_t": 0.0, "fest_t": 0.0, "huts": 1, "born": 0, "died": 0, "gathered": [0.0, 0.0, 0.0, 0.0, 0.0], "biome": BIOME_NAMES[biomes[cell(best.x, best.y)]]}
        for tk in df.tech:
            tribe.tech[tk] = 0.0
        tribes.append(tribe)
        _society_init(tribe)
        tribe.belief = 0.15 + 0.4 * (float(df.devout) - 0.5)
        for i in (6 if int(df.isle) == 0 else 5):
            var pp := _new_person(k, null, null)
            pp.age = rng.randf_range(5.5, 8.5)
            pp.stage_seen = stage(pp)
            mile(pp, "born", "Woke on %s with the %s" % [ISLANDS[int(df.isle)][3], short_name(k)])
            people.append(pp)
    log_event("Eight peoples wake on five islands. Three share the Great Island; the others live across the sea.", -1)


func _new_person(tk: int, a, b) -> Person:
    var pp := Person.new()
    pp.id = next_id
    next_id += 1
    pp.tribe = tk
    var t: Dictionary = tribes[tk]
    pp.x = t.cx + rng.randf_range(-1.5, 1.5)
    pp.z = t.cz + rng.randf_range(-1.5, 1.5)
    pp.hd = rng.randf() * TAU
    pp.life = rng.randf_range(17.0, 23.0)
    if tribes[tk].tech.has("medicine"):
        pp.life += 2.5
    # Independent mutation stream keeps the island RNG sequence intact.
    var genes := RandomNumberGenerator.new()
    genes.seed = hash([rng.seed,pp.id,"retention"])
    var base := 120.0 if a == null else float(a.retention+b.retention)*0.5
    pp.retention = clampf(base+genes.randfn(0,15),45,240)
    var traits=Vector3(genes.randf(),genes.randf(),genes.randf())
    pp.appearance=traits if a==null else ((a.appearance+b.appearance)*0.5+(traits-Vector3.ONE*0.5)*0.2).clamp(Vector3.ZERO,Vector3.ONE)
    pp.brain = Brain.new()
    var syl: Array = SYL[tk]
    pp.name = (syl[rng.randi() % syl.size()] + syl[rng.randi() % syl.size()]).capitalize()
    if a == null:
        pp.brain.setup_random(rng)
        pp.bold = rng.randf()
        pp.social = rng.randf()
        pp.patient = rng.randf()
    else:
        pp.brain.inherit(a.brain, b.brain, rng, 0.08)
        var inheritance: float = 0.05 * Strategy.levels(t,"ancestors")
        if inheritance > 0.0:
            for j in pp.brain.pl.size():
                pp.brain.pl[j] = clampf(pp.brain.pl[j] + (a.brain.pl[j]+b.brain.pl[j])*0.5*inheritance,-3.0,3.0)
        pp.mom = a.id
        pp.dad = b.id
        pp.gen = maxi(a.gen, b.gen) + 1
        for s in 4:
            pp.skills[s] = (a.skills[s] + b.skills[s]) * 0.15
        pp.hunger = 0.1
        pp.bold = clampf((a.bold + b.bold) * 0.5 + rng.randfn(0.0, 0.15), 0.0, 1.0)
        pp.social = clampf((a.social + b.social) * 0.5 + rng.randfn(0.0, 0.15), 0.0, 1.0)
        pp.patient = clampf((a.patient + b.patient) * 0.5 + rng.randfn(0.0, 0.15), 0.0, 1.0)
        mile(pp, "born", "Born to %s and %s" % [a.name, b.name])
        pp.stage_seen = 0
    _inherit_house(pp, a, b)
    _record(pp)
    return pp


# ---------------------------------------------------------------- a human life
func stage(pp: Person) -> int:
    for s in range(4, -1, -1):
        if pp.age >= STAGE_AGE[s]:
            return s
    return 0


func stage_name(pp: Person) -> String:
    return STAGES[stage(pp)]


func traits_text(pp: Person) -> String:
    var out: Array = []
    out.append("curious" if pp.brain.cur > 0.6 else ("steady" if pp.brain.cur < 0.35 else "open"))
    out.append("brave" if pp.bold > 0.6 else ("cautious" if pp.bold < 0.35 else "calm"))
    out.append("warm" if pp.social > 0.6 else ("solitary" if pp.social < 0.35 else "friendly"))
    out.append("patient" if pp.patient > 0.6 else ("restless" if pp.patient < 0.35 else "even"))
    return ", ".join(out)


func mile(pp: Person, key: String, text: String) -> void:
    # a moment in a life, kept in their story; the followed life's moments are announced
    if key != "" and pp.firsts.has(key):
        return
    if key != "":
        pp.firsts[key] = true
    pp.story.append({"age": pp.age, "text": text})
    if pp.story.size() > 40:
        pp.story.remove_at(1)
    if pp.id == followed:
        life_feed.append("%s: %s" % [pp.name, text])
        cue("milestone", pp.x, pp.z)
    if pp.story.size() >= 15:
        complete_goal("story")


func follow(pp: Person) -> String:
    followed = pp.id if pp != null else -1
    if pp == null:
        return "You stop following."
    complete_goal("follow")
    return "You follow %s's life. Their milestones will be announced." % pp.name


func _role_model(pp: Person) -> Person:
    for pid in [pp.mom, pp.dad]:
        var q := person_by_id(pid)
        if q != null and q.alive and stage(q) >= 3 and Vector2(q.x - pp.x, q.z - pp.z).length() < 25.0:
            return q
    var best: Person = null
    var bs := -1.0
    for q in people:
        if q.alive and q.tribe == pp.tribe and stage(q) >= 3 and absf(q.x - pp.x) < 20.0 and absf(q.z - pp.z) < 20.0:
            var sk: float = q.skills[0] + q.skills[1] + q.skills[2] + q.skills[3]
            if sk > bs:
                bs = sk
                best = q
    return best


func _social(pp: Person, dt: float) -> void:
    # company: friends, family; loneliness hurts the warm-hearted more
    pp.lonely = minf(1.0, pp.lonely + 0.004 * dt * (0.4 + pp.social))
    pp.grief = maxf(0.0, pp.grief - 0.006 * dt)
    pp.social_t += dt
    if pp.social_t < 1.0:
        return
    pp.social_t = 0.0
    var near := 0
    for q in people:
        if q == pp or not q.alive or q.tribe != pp.tribe:
            continue
        if absf(q.x - pp.x) < 3.0 and absf(q.z - pp.z) < 3.0:
            near += 1
            var f: float = pp.friends.get(q.id, 0.0) + 1.0
            pp.friends[q.id] = f
            if f > 40.0 and stage(pp) >= 1 and stage(q) >= 1 and q.id != pp.mom and q.id != pp.dad and q.mom != pp.id and q.dad != pp.id:
                mile(pp, "friend", "Became friends with %s" % q.name)
    if near > 0:
        if pp.lonely > 0.3:
            pp.reward += 0.25 * pp.lonely * (0.5 + pp.social)
        pp.lonely = maxf(0.0, pp.lonely - 0.15 * near)


func best_friend(pp: Person) -> Person:
    var best: Person = null
    var bs := 40.0
    for id in pp.friends.keys():
        var q := person_by_id(id)
        if q != null and q.id != pp.partner and float(pp.friends[id]) > bs and q.mom != pp.id and q.dad != pp.id and q.id != pp.mom and q.id != pp.dad:
            bs = pp.friends[id]
            best = q
    return best


func _grieve(pp: Person) -> void:
    for q in people:
        if not q.alive:
            continue
        var rel := ""
        if q.id == pp.mom or q.id == pp.dad:
            rel = "child"
        elif q.mom == pp.id:
            rel = "mother"
        elif q.dad == pp.id:
            rel = "father"
        elif q.partner == pp.id:
            rel = "partner"
            q.partner = -1
        elif best_friend(q) == pp:
            rel = "best friend"
        if rel != "":
            q.grief = 1.0
            q.mood = maxf(-1.0, q.mood - 0.6)
            q.reward -= 0.5
            mile(q, "grief%d" % pp.id, "Lost their %s, %s" % [rel, pp.name])


func _epitaph(pp: Person, why: String) -> String:
    var parts: Array = []
    parts.append("%s of the %s lived %d days" % [pp.name, short_name(pp.tribe), int(pp.age)])
    if why == "starved":
        parts[0] += " and died of hunger"
    elif why == "fever":
        parts[0] += " and died of a fever"
    if pp.kids > 0:
        parts.append("raised %d %s%s" % [pp.kids, "child" if pp.kids == 1 else "children", (" and saw %d grandchildren" % pp.grandkids) if pp.grandkids > 0 else ""])
    var bs := 0
    for s in 4:
        if pp.skills[s] > pp.skills[bs]:
            bs = s
    if pp.skills[bs] >= 0.6:
        parts.append("mastered %s" % SKILL_NAMES[bs])
    if pp.discoveries.size() > 0:
        parts.append("discovered %s" % ", ".join(pp.discoveries))
    if pp.told.size() > 0:
        parts.append("told stories to %d young ones" % pp.told.size())
    var bf := best_friend(pp)
    if bf != null:
        parts.append("was best friends with %s" % bf.name)
    return ", ".join(parts) + "."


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
    word_lab.sample(self)
    var nt := night()
    for t in tribes:
        if not t.tech.has("granary"):
            t.stock[FOOD] *= (1.0 - 0.0015 * dt)
    # regrowth
    var boost := 5.0 if time < rain_until else 1.0
    for t in tribes:
        if time < rain_until:
            t.drought_until = minf(t.drought_until, time)
    for nd in nodes:
        if nd.rg > 0.0 and nd.amt < nd.max:
            var g: float = nd.rg * boost
            if nd.t == FOOD:
                g *= regrow_mult()
                for t in tribes:
                    var near_home: bool = absf(nd.x - t.cx) < 14.0 and absf(nd.z - t.cz) < 14.0
                    if near_home and time < t.drought_until:
                        g = 0.0
                    elif t.tech.has("farming") and near_home and Vector2(nd.x - t.cx, nd.z - t.cz).length() < 14.0:
                        g *= 3.0
            nd.amt = minf(nd.max, nd.amt + g * dt)
    for pp in people:
        if pp.alive:
            _live(pp, dt, nt)
    _birth_t += dt
    if _birth_t > 5.0:
        _birth_t = 0.0
        _births()
    faith = minf(FAITH_MAX, faith + 0.006 * faith_income() * dt)
    _society(dt)
    _prayer_t += dt
    if _prayer_t > 18.0:
        _prayer_t = 0.0
        _new_prayer()
    for i in range(prayers.size() - 1, -1, -1):
        var pr: Dictionary = prayers[i]
        if time > pr.until:
            prayers.remove_at(i)
            _believe(tribes[pr.tribe], -1.0)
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
    if chosen >= 0 and tribes[chosen].tech.has("temple"):
        faith = minf(FAITH_MAX, faith + 0.05 * dt)
    if chosen>=0:
        faith=minf(FAITH_MAX,faith+0.025*dt*Strategy.levels(tribes[chosen],"gateway"))
    _wars(dt)
    _trips_step()
    _meet_t += dt
    if _meet_t > 5.0:
        _meet_t = 0.0
        _meetings()
        _expeditions()
        _rivalry()
    _omen_t += dt
    if _omen_t > _next_omen:
        _omen_t = 0.0
        _next_omen = DAY * rng.randf_range(1.0, 1.6)
        _omen()
    if time < storm_until:
        _strike_t -= dt
        if _strike_t <= 0.0:
            _strike_t = rng.randf_range(4.0, 8.0)
            _storm_strike()


func _tech_mult(t: Dictionary, kind: int) -> float:
    var m := 1.0
    if (kind == WOOD or kind == STONE or kind == ORE) and t.tech.has("tools"):
        m *= 1.5
    if kind == FISH and t.tech.has("spears"):
        m *= 2.0
    if kind == FISH and t.tech.has("boats"):
        m *= 1.5
    if t.tech.has("metal"):
        m *= 1.4
    if t.tech.has("wheel"):
        m *= 1.1
    if kind == FISH and t.tech.has("sailing"):
        m *= 1.25
    var sec: Dictionary = t.get("secrets", {})
    if sec.has("dawn") and (kind == FOOD or kind == FISH):
        m *= 1.25
    if sec.has("stonesong") and (kind == STONE or kind == ORE):
        m *= 1.25
    if int(t.get("focus", -1)) == 3:
        m *= 0.85
    var si := SPARK_KIND.find(kind)
    if si >= 0 and t.has("tb"):
        m *= 1.0 + float(t.tb[si])
    return m * Strategy.gather_bonus(t,kind)


func _cap(t: Dictionary) -> float:
    return (8.0 if t.tech.has("baskets") else 4.0) * (1.5 if t.tech.has("wheel") else 1.0) * (1.0 + 0.10 * Strategy.levels(t,"workshop"))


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
    inp[13] = pp.lonely
    inp[14] = clampf(pp.last_reward, -1.0, 1.0)
    inp[15] = 1.0 if pp.carry_a > 0.0 and (pp.carry_t == FOOD or pp.carry_t == FISH) else 0.0
    return inp


func _live(pp: Person, dt: float, nt: float) -> void:
    var t: Dictionary = tribes[pp.tribe]
    if pp.away > 0.0:
        pp.away -= dt
        pp.age += dt / DAY
        pp.hunger = 0.3
        if pp.away <= 0.0:
            var rr := raid_of(pp) if pp.war >= 0 else {}
            var tr0 := trip_of(pp) if pp.trip >= 0 else {}
            if not tr0.is_empty() and not bool(pp.get_meta("homeward", false)):
                pp.x = float(tr0.lx) + rng.randf_range(-1.0, 1.0)
                pp.z = float(tr0.lz) + rng.randf_range(-1.0, 1.0)
            elif not tr0.is_empty():
                pp.x = float(tr0.sx) + rng.randf_range(-1.0, 1.0)
                pp.z = float(tr0.sz) + rng.randf_range(-1.0, 1.0)
                pp.trip = -1
                pp.set_meta("homeward", false)
                pp.set_meta("leg", 0)
                pp.reward += 0.4
                orders_seen["home_again"] = int(orders_seen.get("home_again", 0)) + 1
            elif not rr.is_empty() and String(rr.state) != "home":
                pp.x = float(rr.get("lx", rr.tx)) + rng.randf_range(-1.0, 1.0)
                pp.z = float(rr.get("lz", rr.tz)) + rng.randf_range(-1.0, 1.0)
            elif not rr.is_empty():
                pp.x = float(rr.sx) + rng.randf_range(-1.0, 1.0)
                pp.z = float(rr.sz) + rng.randf_range(-1.0, 1.0)
            else:
                pp.x = t.cx + rng.randf_range(-1.0, 1.0)
                pp.z = t.cz + rng.randf_range(-1.0, 1.0)
        return
    pp.working = false
    pp.whispered = maxf(0.0, pp.whispered - dt)
    pp.inspired = maxf(0.0, pp.inspired - dt)
    pp.age += dt / DAY
    var stg := stage(pp)
    pp.hunger = minf(1.0, pp.hunger + [0.005, 0.007, 0.0085, 0.0085, 0.0075][stg] * dt * (1.06 if season == 3 else 1.0))
    pp.fear = maxf(0.0, pp.fear - 0.1 * dt)
    if pp.hunger >= 1.0:
        pp.starving += dt
        pp.reward -= 0.05 * dt
    else:
        pp.starving = maxf(0.0, pp.starving - dt)
    var hold := 35.0 if t.tech.has("medicine") else 25.0
    if pp.starving > hold or pp.age > pp.life:
        _die(pp, "starved" if pp.starving > hold else "old age")
        return
    if pp.sick > 0.0:
        # a fever: weak and slow; it passes, or it kills unless the god heals them or the tribe knows medicine
        pp.sick -= dt * (3.0 if t.tech.has("medicine") else 1.0)
        pp.energy = maxf(0.05, pp.energy - 0.012 * dt)
        pp.mood = maxf(-1.0, pp.mood - 0.01 * dt)
        if pp.sick <= 0.0:
            pp.sick = 0.0
            if pp.sick_fatal and not t.tech.has("medicine") and not t.secrets.has("herbs"):
                _die(pp, "fever")
                return
            mile(pp, "recovered", "Survived a fever")
    _social(pp, dt)
    if stg != pp.stage_seen:
        pp.stage_seen = stg
        if stg > 0:
            mile(pp, "stage%d" % stg, "Became %s %s" % ["an" if stg >= 3 else "a", STAGES[stg]])
    if stg == 0:
        _baby(pp, dt, t)
        return
    if pp.war >= 0:
        _soldier(pp, dt, t)
        return
    if pp.trip >= 0:
        _voyager(pp, dt, t)
        return
    if Strategy.build_work(self, pp, dt, t):
        return
    if _obey(pp, dt, t):
        return
    pp.think_t -= dt
    if pp.think_t <= 0.0:
        # a task ends when it is done or takes too long; then the person learns from how it went and decides again
        pp.think_t = 1.0
        # learn from what happened since the last decision, then decide again
        pp.brain.plast = PLASTICITY[stg] * (1.0 + 0.10 * Strategy.levels(t,"wisdom"))
        pp.brain.temp_bonus = 0.35 if stg == 2 else 0.0
        var inp0 := senses(pp)
        pp.brain.observe(inp0, pp.reward)
        pp.brain.learn(pp.reward)
        _grow_mind(pp, t)
        pp.last_reward = pp.reward
        pp.mood = clampf(lerpf(pp.mood, clampf(pp.reward, -1.0, 1.0), 0.15) - 0.05 * pp.grief, -1.0, 1.0)
        pp.reward = 0.0
        var inp := inp0
        pp.brain.think(inp)
        pp.intent = pp.brain.choose(rng)
        # the young often copy a role model instead: they learn by watching and doing the same
        if rng.randf() < IMITATE[stg]:
            var rm := _role_model(pp)
            if rm != null and rm.intent != 5:
                pp.role = rm.id
                pp.brain.imitate(rm.intent, 1.0)
                pp.brain.suggest(rm.intent)
                pp.intent = rm.intent
                pp.copied += 1
                mile(pp, "copy", "Learned by copying %s: %s" % [rm.name, INTENTS[rm.intent].to_lower()])
        var fo: int = int(t.get("focus", -1))
        if fo >= 0 and fo <= 2 and stg >= 2 and pp.hunger < 0.7 and pp.energy > 0.25 and pp.intent != fo and rng.randf() < 0.45:
            pp.intent = fo
            pp.brain.suggest(fo)
        if not pp.order.is_empty() and ORDER_INTENT.has(String(pp.order.kind)):
            pp.intent = int(ORDER_INTENT[String(pp.order.kind)])
            pp.brain.suggest(pp.intent)
        var role_choice: int = Strategy.role_intent(pp,pp.intent)
        if role_choice != pp.intent:
            pp.intent=role_choice
            pp.brain.suggest(role_choice)
        if not pp.sequence.is_empty():
            pp.intent=pp.sequence.pop_front()
            pp.brain.suggest(pp.intent)
            mind_cue("say",pp.id,INTENTS[pp.intent])
        pp.brain.commit(pp.intent, inp)
        pp.target = -1
        if not pp.order.is_empty() and pp.order.has("node") and float(nodes[int(pp.order.node)].amt) > 0.5:
            pp.target = int(pp.order.node)   # the very tree, bush or rock you pointed at
        pp.think_t = TASK_T[pp.intent] * (0.7 + 0.6 * pp.patient)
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
                    var rate: float = (0.8 if nd.t != FISH or t.tech.has("spears") else 0.35) * (0.5 + pp.skills[sk]) * _tech_mult(t, nd.t) * (0.5 if stg <= 1 else (0.85 if stg == 4 else 1.0))
                    if pp.minds.has("planning"):
                        var ph := fmod(time / DAY, 1.0)
                        if ph > 0.55 and ph < 0.8:
                            rate *= 1.3
                    var got := minf(rate * dt, nd.amt)
                    got = minf(got, _cap(t) - pp.carry_a)
                    nd.amt -= got
                    if nd.amt < 0.5:
                        nodes_dirty = true
                    pp.carry_t = nd.t
                    pp.carry_a += got
                    pp.working = true
                    if got > 0.0:
                        mile(pp, "g%d" % nd.t, FIRST_GATHER[nd.t])
                    if pp.skills[sk] >= 0.6:
                        mile(pp, "master%d" % sk, "Mastered %s" % SKILL_NAMES[sk])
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
                    mile(pp, "home", "Brought %s home for the tribe" % RES_NAMES[kind].to_lower())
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
                pp.energy = minf(1.0, pp.energy + (0.06 + 0.06 * nt) * dt * (1.2 if t.tech.has("fire") else 1.0) * (1.0 + 0.10 * Strategy.levels(t,"life")))
                pp.reward += (pp.energy - before) * (2.0 if before < 0.4 else 0.4)
                if nt > 0.5:
                    pp.brain.sleep(dt)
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
    if not (pp.intent == 5 and nt > 0.5):
        pp.brain.fade(dt)


func _baby(pp: Person, dt: float, t: Dictionary) -> void:
    # babies stay close to their mother, are fed by the tribe, and learn by watching before they can act
    var mom := person_by_id(pp.mom)
    var tx: float = t.cx
    var tz: float = t.cz
    if mom != null and mom.alive:
        tx = mom.x + 0.6
        tz = mom.z + 0.4
    pp.intent = 5
    pp.working = false
    if Vector2(tx - pp.x, tz - pp.z).length() > 0.8:
        _walk(pp, tx, tz, dt * 0.8)
    if pp.hunger > 0.45 and t.stock[FOOD] >= 0.5 and Vector2(t.cx - pp.x, t.cz - pp.z).length() < 6.0:
        t.stock[FOOD] -= 0.5
        pp.hunger = maxf(0.0, pp.hunger - 0.5)
    elif pp.hunger > 0.6 and mom != null and mom.alive and mom.carry_a >= 0.5 and (mom.carry_t == FOOD or mom.carry_t == FISH):
        # a mother shares what she carries
        mom.carry_a -= 0.5
        pp.hunger = maxf(0.0, pp.hunger - 0.5)
    pp.energy = minf(1.0, pp.energy + 0.01 * dt)
    if pp.age > 0.25:
        mile(pp, "walk", "Took their first steps")
    if pp.age > 0.6:
        mile(pp, "word", "Said their first word: \"%s\"" % (mom.name.substr(0, 2).to_lower() + mom.name.substr(0, 2).to_lower() if mom != null else "ma"))
    pp.think_t -= dt
    if pp.think_t <= 0.0:
        pp.think_t = 1.0
        pp.brain.plast = PLASTICITY[0]
        pp.brain.think(senses(pp))
        if mom != null and mom.alive and mom.intent != 5:
            pp.brain.imitate(mom.intent, 0.4)
    pp.brain.fade(dt)


func _eat(pp: Person, value: float) -> void:
    var before := pp.hunger
    pp.hunger = maxf(0.0, pp.hunger - value)
    pp.reward += before * 1.5 - (0.2 if before < 0.2 else 0.0)


func _teach(pp: Person, dt: float) -> void:
    # around the fire, the young learn skills from the adults present and hear the elders' stories (culture)
    if stage(pp) >= 3:
        return
    var t: Dictionary = tribes[pp.tribe]
    for q in people:
        if q.alive and q.tribe == pp.tribe and stage(q) >= 3 and Vector2(q.x - t.cx, q.z - t.cz).length() < 4.0:
            for s in 4:
                if q.skills[s] > pp.skills[s]:
                    pp.skills[s] += (q.skills[s] - pp.skills[s]) * 0.02 * dt
            if stage(q) == 4 or q.brain.learned_total > pp.brain.learned_total * 2.0:
                var boost := (2.0 if t.tech.has("writing") else 1.0) * (1.5 if q.minds.has("teaching") else 1.0) * (1.2 if int(t.clevel) >= 1 else 1.0) * (2.0 if int(t.clevel) >= 3 else 1.0)
                pp.brain.hear(q.brain, (0.012 if stage(q) == 4 else 0.004) * dt * boost)
                if not q.told.has(pp.id):
                    q.told[pp.id] = true
                    mile(q, "tell", "Told stories to %s by the fire" % pp.name)
                    mile(pp, "heard", "Heard %s's stories by the fire" % q.name)


func _walk(pp: Person, tx: float, tz: float, dt: float) -> bool:
    var want := atan2(tz - pp.z, tx - pp.x)
    var d := wrapf(want - pp.hd, -PI, PI)
    pp.hd += clampf(d, -3.0 * dt, 3.0 * dt)
    return _move(pp, dt)


func _wander(pp: Person, dt: float) -> bool:
    pp.hd += rng.randf_range(-1.0, 1.0) * dt * 2.0
    return _move(pp, dt)


func hold(id: int, secs: float) -> void:
    # the god looks at them: they stop for a moment
    var pp := person_by_id(id)
    if pp != null:
        pp.set_meta("hold", time + secs)


func _move(pp: Person, dt: float) -> bool:
    if time < float(pp.get_meta("hold", 0.0)):
        return true
    var stg := stage(pp)
    var sp := 1.6 * (0.7 + 0.5 * pp.energy) * (0.55 if stg == 0 else (0.8 if stg == 1 else (0.85 if stg == 4 else 1.0)))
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
    pp.epitaph = _epitaph(pp, why)
    if lineage.has(pp.id):
        lineage[pp.id].died = time
        lineage[pp.id].alive = false
        lineage[pp.id].nh = pp.brain.nh
    if pp.heir:
        pp.heir = false
        tribes[pp.tribe].heir = -1
        log_event("%s, heir of the %s, has died. Choose a new heir." % [pp.name, short_name(pp.tribe)], pp.tribe)
        chron("family", "%s, the heir, died." % pp.name, pp.x, pp.z, pp.tribe)
    mile(pp, "", "Died %s at %d" % [{"starved": "of hunger", "fever": "of a fever", "battle": "in battle"}.get(why, "of old age"), int(pp.age)])
    if why == "starved":
        log_event("%s of the %s starved." % [pp.name, short_name(pp.tribe)], pp.tribe)
    elif why == "fever":
        log_event("%s of the %s died of the fever." % [pp.name, short_name(pp.tribe)], pp.tribe)
    elif pp.kids >= 3 or pp.discoveries.size() > 0 or pp.id == followed:
        log_event(pp.epitaph, pp.tribe)
    if pp.id == followed:
        life_feed.append("EPITAPH:" + pp.epitaph)
    _grieve(pp)
    cue("death", pp.x, pp.z)


func short_name(tk: int) -> String:
    if tk < 0 or tk >= tribes.size():
        return "?"
    return String(tribes[tk].get("short", TRIBE_DEFS[tk].short))


func island_name(tk: int) -> String:
    return String(ISLANDS[int(tribes[tk].get("isle_id", 0))][3])


func _births() -> void:
    for t in tribes:
        var pop := alive_in(t.id)
        var cap: int = (6 + mini(int(t.huts), 6) * 3) if int(t.get("isle_id", 0)) == 0 else (4 + mini(int(t.huts), 6) * 2)
        cap += 3 * Strategy.levels(t,"house")
        if pop.size() >= cap or t.stock[FOOD] < 6.0:
            continue
        # couples have children; unpaired adults fall in love with whoever they spend the most time with
        var couples: Array = []
        var single: Array = []
        for q in pop:
            if stage(q) != 3:
                continue
            var pq := person_by_id(q.partner)
            if pq != null and pq.alive:
                if q.id < pq.id and q.hunger < 0.7 and pq.hunger < 0.7 and time > q.cool_until:
                    couples.append([q, pq])
            else:
                single.append(q)
        if couples.is_empty():
            # love takes time: nobody pairs up on their first day, and at first only good friends do
            if single.size() >= 2 and time > DAY * 1.2:
                var a0 = single[rng.randi() % single.size()]
                var best = null
                var bs := -1.0
                for q in single:
                    if q != a0 and q.id != a0.mom and q.id != a0.dad and q.mom != a0.id and q.dad != a0.id and not (q.mom >= 0 and q.mom == a0.mom):
                        var f: float = float(a0.friends.get(q.id, 0.0)) + rng.randf() * 5.0
                        if f < 12.0 and time < DAY * 3.0:
                            continue
                        if f > bs:
                            bs = f
                            best = q
                if best != null:
                    a0.partner = best.id
                    best.partner = a0.id
                    loves += 1
                    complete_goal("love")
                    mile(a0, "love" if not a0.firsts.has("love") else "love%d" % best.id, "Fell in love with %s" % best.name)
                    mile(best, "love" if not best.firsts.has("love") else "love%d" % a0.id, "Fell in love with %s" % a0.name)
                    if a0.id == followed or best.id == followed:
                        log_event("%s and %s fell in love." % [a0.name, best.name], t.id)
            continue
        var cp: Array = couples[rng.randi() % couples.size()]
        var a = cp[0]
        var b = cp[1]
        a.cool_until = time + DAY * 0.9
        b.cool_until = time + DAY * 0.9
        var c := _new_person(t.id, a, b)
        c.age = 0.0
        people.append(c)
        a.kids += 1
        b.kids += 1
        for par in [a, b]:
            mile(par, "parent" if not par.firsts.has("parent") else "", ("Became a parent: %s" if not par.firsts.has("parent") else "Had another child: %s") % c.name)
            for gid in [par.mom, par.dad]:
                var g := person_by_id(gid)
                if g != null and g.alive:
                    g.grandkids += 1
                    mile(g, "grand", "Became a grandparent: %s" % c.name)
        t.stock[FOOD] -= 4.0
        t.born += 1
        births += 1
        _drift(t)
        cue("born", t.cx, t.cz)
    # a tribe that has died out is not the end: two young adults from the largest tribe set out to rebuild its camp
    for t in tribes:
        if not alive_in(t.id).is_empty():
            continue
        var donor := -1
        var dn := 7
        for o in tribes:
            var n := alive_in(o.id).size()
            if o.id != t.id and n > dn:
                dn = n
                donor = o.id
        if donor < 0:
            # nobody can be spared: newcomers arrive by canoe from beyond the sea
            if not t.has("rescued_t") or time - float(t.rescued_t) > DAY * 2.0:
                t.rescued_t = time
                for i in 3:
                    var nw := _new_person(t.id, null, null)
                    nw.age = rng.randf_range(5.5, 7.5)
                    nw.stage_seen = stage(nw)
                    nw.x = t.cx + rng.randf_range(-1.0, 1.0)
                    nw.z = t.cz + rng.randf_range(-1.0, 1.0)
                    mile(nw, "born", "Arrived by canoe to settle the %s's camp" % short_name(t.id))
                    people.append(nw)
                t.stock[FOOD] = maxf(t.stock[FOOD], 10.0)
                log_event("Newcomers arrive by canoe and settle the %s's empty camp." % short_name(t.id), t.id)
                cue("hut", t.cx, t.cz)
            continue
        var moved: Array = []
        for q in alive_in(donor):
            if stage(q) == 3 and moved.size() < 2 and q.sick <= 0.0:
                moved.append(q)
        if moved.size() < 2:
            continue
        for q in moved:
            mile(q, "settler", "Left the %s to rebuild the %s's camp" % [short_name(donor), short_name(t.id)])
            q.tribe = t.id
            q.x = t.cx + rng.randf_range(-1.0, 1.0)
            q.z = t.cz + rng.randf_range(-1.0, 1.0)
            q.carry_a = 0.0
            q.carry_t = -1
            q.target = -1
        t.stock[FOOD] = maxf(t.stock[FOOD], 8.0)
        log_event("%s and %s leave the %s to bring the %s's camp back to life." % [moved[0].name, moved[1].name, short_name(donor), short_name(t.id)], t.id)
        cue("hut", t.cx, t.cz)
    # forget the long dead
    if people.size() > 220:
        var keep: Array = []
        for q in people:
            if q.alive:
                keep.append(q)
        people = keep


# ---- breakthroughs: each tribe builds up inspiration; when it is full and an idea is within reach, they discover it
func idea_cost(t: Dictionary) -> float:
    return 26.0 + 22.0 * float(t.tech.size())


func age_index(t: Dictionary) -> int:
    var n: int = t.tech.size()
    var a := 0
    for i in AGES.size():
        if n >= int(AGES[i][0]):
            a = i
    return a


func age_name(t: Dictionary) -> String:
    return AGES[age_index(t)][1]


func island_ideas() -> int:
    var n := 0
    for t in tribes:
        n += t.tech.size()
    return n


func unlocked(kind: String) -> bool:
    if kind == "inspire":
        return island_ideas() >= 1
    if kind == "feast":
        return island_ideas() >= 3
    return true


func next_idea(t: Dictionary) -> String:
    var pop := alive_in(t.id)
    if pop.is_empty():
        return ""
    var goal: String = t.get("goal", "")
    if goal != "" and not t.tech.has(goal) and _can(t, goal, pop):
        return goal
    for tech in TECHS:
        if not t.tech.has(tech.id) and _can(t, tech.id, pop):
            return tech.id
    return ""


func tech_name(id: String) -> String:
    for tech in TECHS:
        if tech.id == id:
            return tech.name
    return id


func idea_hint(t: Dictionary) -> String:
    # what the tribe is working toward, for the interface
    var goal: String = t.get("goal", "")
    if goal != "" and not t.tech.has(goal) and next_idea(t) != goal:
        return "Goal %s: %s" % [tech_name(goal), REQ.get(goal, "")]
    var nx := next_idea(t)
    if nx != "":
        return "Next: %s" % tech_name(nx)
    for tech in TECHS:
        if not t.tech.has(tech.id):
            return "%s: %s" % [tech.name, REQ.get(tech.id, "")]
    return "Every idea known"


func idea_status(t: Dictionary, id: String) -> String:
    # for the plan: known, ready, or what it still needs
    if t.tech.has(id):
        return "known"
    if _can(t, id, alive_in(t.id)):
        return "ready"
    return "needs " + String(REQ.get(id, ""))


func idea_eta(t: Dictionary) -> float:
    # seconds until the next breakthrough at the current pace (inf when nothing is within reach)
    if next_idea(t) == "" or float(t.rate) <= 0.0:
        return INF
    return maxf(0.0, (idea_cost(t) - float(t.insp)) / float(t.rate))


func set_goal(k: int, id: String) -> String:
    var t: Dictionary = tribes[k]
    t.goal = id
    if id == "":
        return "No goal: the %s follow their own curiosity." % short_name(k)
    var st := idea_status(t, id)
    if st == "ready":
        return "Goal: %s. It is within reach: it will be their next breakthrough." % tech_name(id)
    return "Goal: %s. To get there they must %s." % [tech_name(id), String(REQ.get(id, "")).trim_prefix("know ")]


const FOCUS_NAMES := ["Food", "Wood", "Stone", "Ideas"]


func set_focus(k: int, f: int) -> String:
    tribes[k].focus = f
    if f < 0:
        return "Balanced: everyone chooses their own work."
    if f == 3:
        return "Focus on ideas: more thinking and talking, a little less gathering. Breakthroughs come faster."
    return "Focus on %s: more of your people will work at it." % FOCUS_NAMES[f].to_lower()


func idea_progress(t: Dictionary) -> float:
    return clampf(float(t.insp) / idea_cost(t), 0.0, 1.0)


func _discover() -> void:
    for t in tribes:
        var pop := alive_in(t.id)
        if pop.is_empty():
            continue
        var curious := 0.0
        var elders := 0
        for q in pop:
            curious += q.brain.cur
            if stage(q) == 4:
                elders += 1
        curious /= pop.size()
        var rate := 0.12 * (0.6 + curious) * sqrt(float(pop.size())) + 0.04 * elders
        if t.tech.has("writing"):
            rate *= 1.3
        if chosen >= 0 and t.id != chosen:
            rate *= 1.2   # rival tribes have no god to help them, so they push a little harder
        if int(t.get("focus", -1)) == 3:
            rate *= 1.4
        rate *= 1.0 + 0.15 * Strategy.levels(t,"discovery")
        t.rate = rate
        t.insp = minf(float(t.insp) + rate * 10.0, idea_cost(t) * 1.5)
        # every mind works on its own practice: insight grows, and sometimes a person finds a better way
        for q in pop:
            if stage(q) < 2:
                continue
            var sk: float = (q.skills[0] + q.skills[1] + q.skills[2] + q.skills[3]) / 4.0
            q.insight += 10.0 * (0.3 + q.brain.cur) * (0.5 + sk)
            for si in 4:
                # a ladder: the first better way comes from a little practice, each next one needs more
                var need: float = 0.08 + 0.06 * round(float(t.tb[si]) * 10.0)
                if q.sparked.has(si) or float(t.tb[si]) >= 0.5 or q.skills[si] < need:
                    continue
                if rng.randf() < 0.045 * (0.5 + q.brain.cur) * (q.skills[si] / 0.2):
                    _spark(t, q, si)
                    break
        _minds_and_culture(t, pop)
        _explore(t, pop)
        var nx := next_idea(t)
        if nx != "" and not ended and t.warned != nx and t.id != chosen and chosen >= 0 and idea_progress(t) > 0.8:
            t.warned = nx
            log_event("The %s are close to %s." % [short_name(t.id), tech_name(nx)], t.id)
        if nx != "" and float(t.insp) >= idea_cost(t):
            t.insp = float(t.insp) - idea_cost(t)
            _breakthrough(t, nx, pop)


func _announce(t: Dictionary, kind: String, name: String, desc: String, who: Person) -> void:
    # a breakthrough that is not an idea: a new way of thinking, a step of culture, a discovery, a bond between tribes, a secret
    if not ["belief", "town", "family", "disaster", "migration"].has(kind):
        chron(kind, "The %s · %s: %s" % [short_name(t.id), name, desc], who.x if who != null else float(t.cx), who.z if who != null else float(t.cz), t.id)
    _deed(who, kind, name.to_lower())
    var mine: bool = chosen < 0 or t.id == chosen
    if not mine:
        return   # the rivals' inner lives are news in the feed, not a card
    faith = minf(FAITH_MAX, faith + 8.0)
    var wx: float = who.x if who != null else float(t.cx)
    var wz: float = who.z if who != null else float(t.cz)
    breakthroughs.append({"tribe": t.id, "id": kind, "kind": kind, "name": name, "desc": desc, "who": who.name if who != null else "", "who_id": who.id if who != null else -1,
        "x": wx, "z": wz, "first": false, "age_up": false, "age_name": age_name(t)})
    cue("discover", wx, wz)


func _minds_and_culture(t: Dictionary, pop: Array) -> void:
    var elders := 0
    for q in pop:
        if stage(q) == 4:
            elders += 1
        if stage(q) < 2:
            continue
        # a growing brain sometimes grows into a new way of thinking
        var mem: float = float(q.brain.memory_count())
        if rng.randf() < 0.012 * (0.5 + q.brain.cur) * clampf(0.4 + mem / 4.0, 0.4, 2.0):
            for m in MINDS:
                var id: String = m[0]
                if q.minds.has(id):
                    continue
                var ok := true
                if id == "caring":
                    ok = q.kids > 0 or q.friends.size() >= 2
                elif id == "teaching":
                    ok = stage(q) >= 3
                elif id == "wonder":
                    ok = q.brain.cur > 0.45
                if not ok:
                    continue
                q.minds[id] = time
                mile(q, "mind_" + id, "Grew into a new way of thinking: %s" % String(m[1]).to_lower())
                if id == "wonder":
                    q.brain.cur = minf(1.0, q.brain.cur + 0.15)
                if not t.minds.has(id):
                    t.minds[id] = q.name
                    log_event("Mind breakthrough! %s of the %s: %s. They %s." % [q.name, short_name(t.id), m[1], m[2]], t.id)
                    _announce(t, "mind", m[1], "%s %s. Others who live near them may learn it too." % [q.name, m[2]], q)
                break
        _check_inventions(t, q)
        # caring: feed the hungry and nurse the sick nearby
        if q.minds.has("caring"):
            for o in pop:
                if o != q and (o.hunger > 0.75 or o.sick > 0.0) and absf(o.x - q.x) < 4.0 and absf(o.z - q.z) < 4.0:
                    if o.hunger > 0.75 and t.stock[FOOD] >= 1.0:
                        t.stock[FOOD] -= 1.0
                        o.hunger = maxf(0.0, o.hunger - 0.4)
                        mile(o, "fedby%d" % q.id, "Was fed by %s" % q.name)
                    if o.sick > 0.0:
                        o.sick = maxf(0.0, o.sick - DAY * 0.08)
                        mile(o, "nursed%d" % q.id, "Was nursed by %s" % q.name)
                    break
    # minds rub off: living near someone with a way of thinking, you may pick it up
    # culture builds up from living together; each step is a breakthrough
    t.culture = float(t.culture) + 0.2 * float(pop.size()) + 0.6 * float(elders)
    var lv: int = t.clevel
    if lv < CULTURE.size() and float(t.culture) >= float(CULTURE[lv][0]):
        t.clevel = lv + 1
        var step: Array = CULTURE[lv]
        var who = pop[rng.randi() % pop.size()]
        if lv == 3:
            t.own = NAME_A[rng.randi() % NAME_A.size()] + NAME_B[rng.randi() % NAME_B.size()]
            log_event("Culture: the %s name themselves the %s." % [short_name(t.id), t.own], t.id)
            _announce(t, "culture", "The %s" % t.own, "The People of the %s choose their own name: the %s." % [short_name(t.id), t.own], null)
        else:
            log_event("Culture: the %s have %s. %s" % [short_name(t.id), String(step[1]).to_lower(), step[2]], t.id)
            _announce(t, "culture", step[1], step[2], who)
        if lv == 1:
            for q in pop:
                q.mood = minf(1.0, q.mood + 0.2)
    # songs keep spirits up; the festival comes round every three days
    if int(t.clevel) >= 2:
        for q in pop:
            q.mood = minf(1.0, q.mood + 0.005)
    if int(t.clevel) >= 5 and time - float(t.fest_t) > DAY * 3.0:
        t.fest_t = time
        for q in pop:
            q.mood = minf(1.0, q.mood + 0.4)
            q.lonely = 0.0
        t.insp = float(t.insp) + 10.0
        log_event("The %s hold their festival. Joy and new ideas." % (t.own if t.own != "" else short_name(t.id)), t.id)
        cue("feast", t.cx, t.cz)


# situations every mind is quietly tested on, to notice when one has worked out something new for itself
const PROBES := [
    ["hungry with food nearby", {0: 0.9, 4: 1.0}],
    ["night is falling and the tribe is short of wood", {3: 0.7, 9: 1.0, 5: 0.6}],
    ["tired as night falls", {1: 0.8, 3: 0.8}],
    ["carrying a load far from home", {2: 1.0, 7: 0.1}],
    ["the tribe is running out of food", {8: 1.0, 4: 0.6}],
    ["the tribe needs stone and the hills are near", {10: 1.0, 6: 0.9}],
    ["frightened", {12: 1.0}],
    ["lonely", {13: 1.0}],
    ["holding food while hungry", {15: 1.0, 0: 0.8}],
    ["wood nearby and the tribe needs it", {5: 1.0, 9: 0.8}],
    ["rested, fed and with nothing to do", {0: 0.1, 1: 0.1, 7: 0.9, 8: 0.1, 9: 0.1, 10: 0.1}],
    ["food nearby but the tribe has plenty", {4: 1.0, 8: 0.0, 0: 0.2}],
]
var inventions: Array = []     # the minds' own discoveries, for the view


func _probe_x(spec: Dictionary) -> PackedFloat32Array:
    var xv := PackedFloat32Array([0.3, 0.3, 0.0, 0.0, 0.3, 0.3, 0.3, 0.5, 0.3, 0.3, 0.3, 0.5, 0.0, 0.2, 0.0, 0.0])
    for i in spec.keys():
        xv[int(i)] = float(spec[i])
    return xv


func _grow_mind(pp: Person, t: Dictionary) -> void:
    # a brain that keeps learning grows new neurons; one that understands its world starts to plan
    var b = pp.brain
    var total: float = b.learned_total + b.copied_total + b.told_total + b.taught_total
    b.grow_acc += total - float(pp.get_meta("lt", 0.0))
    pp.set_meta("lt", total)
    if b.grow_acc > 1.2 + 0.3 * float(b.grown) and b.plast > 0.2 and b.grow(rng):
        b.grow_acc = 0.0
        mile(pp, "neuron%d" % b.nh, "Grew a new neuron (%d now)" % b.nh)
        mind_cue("neuron", pp.id, "+1 neuron · %d" % b.nh)
        for mark in [12, 16]:
            if b.nh == mark and not t.minds.has("neurons%d" % mark):
                t.minds["neurons%d" % mark] = pp.name
                var title := "A growing mind" if mark == 12 else "A great mind"
                log_event("Mind breakthrough! %s's brain has grown to %d neurons (born with %d)." % [pp.name, b.nh, b.nh_born], t.id)
                _announce(t, "mind", title, "%s's brain grew from %d to %d neurons by learning. Their children may be born with more." % [pp.name, b.nh_born, b.nh], pp)
    var d: int = b.depth()
    if d >= 1 and not pp.minds.has("planning"):
        pp.minds["planning"] = time
        mile(pp, "plan1", "Began to think ahead before acting")
        mind_cue("plan1", pp.id, "Thinks ahead!")
        if not t.minds.has("planning"):
            t.minds["planning"] = pp.name
            log_event("Mind breakthrough! %s of the %s has begun to think ahead: they imagine what each choice will lead to." % [pp.name, short_name(t.id)], t.id)
            _announce(t, "mind", "Thinking ahead", "%s learned enough about the world to imagine what each choice leads to, and now picks by what they expect. Their world model is %d%% accurate." % [pp.name, int(b.accuracy() * 100.0)], pp)
    if d >= 2 and not pp.minds.has("planning2"):
        pp.minds["planning2"] = time
        mile(pp, "plan2", "Began to plan two steps ahead")
        mind_cue("plan2", pp.id, "Plans two steps ahead!")
        if not t.minds.has("planning2"):
            t.minds["planning2"] = pp.name
            log_event("Mind breakthrough! %s plans two steps ahead now." % pp.name, t.id)
            _announce(t, "mind", "Planning two steps ahead", "%s now weighs not just the next thing to do but the one after it, with a %d-neuron brain." % [pp.name, b.nh], pp)


func _check_inventions(t: Dictionary, q: Person) -> void:
    # has this mind worked out, on its own, a better thing to do somewhere than instinct says, and does it pay?
    var b = q.brain
    var pi := rng.randi() % PROBES.size()
    var pr: Array = PROBES[pi]
    var xv := _probe_x(pr[1])
    var mine: PackedFloat32Array = b.probe(xv)
    var inst: PackedFloat32Array = Brain.instinct_probe(xv)
    var ka := 0
    var ki := 0
    for k in Brain.NO:
        if mine[k] > mine[ka]:
            ka = k
        if inst[k] > inst[ki]:
            ki = k
    if ka == ki or mine[ka] < 0.42 or float(b.rhat[ka]) <= 0.03:
        return
    var key := "%d:%d" % [pi, ka]
    if not t.has("inv"):
        t.inv = {}
    if t.inv.has(key):
        return
    t.inv[key] = {"who": q.name, "when": pr[0], "act": INTENTS[ka], "before": INTENTS[ki], "pb": inst[ki], "pa": mine[ka], "time": time}
    q.discoveries.append("%s when %s" % [INTENTS[ka].to_lower(), pr[0]])
    t.insp = float(t.insp) + 10.0
    mile(q, "inv" + key, "Worked out: %s when %s" % [INTENTS[ka].to_lower(), pr[0]])
    log_event("Invention! %s of the %s worked out for themselves: %s when %s." % [q.name, short_name(t.id), INTENTS[ka].to_lower(), pr[0]], t.id)
    inventions.append({"tribe": t.id, "who": q.name, "key": key})
    # they act on it at once, and the people nearby watch and pick it up
    mind_cue("invent", q.id, "Invented: %s!\n%s when %s" % [INTENTS[ka], INTENTS[ka], pr[0]])
    q.intent = ka
    q.target = -1
    q.think_t = TASK_T[ka]
    for o in alive_in(t.id):
        if o == q or stage(o) < 2 or absf(o.x - q.x) > 9.0 or absf(o.z - q.z) > 9.0:
            continue
        o.brain.think(xv)
        o.brain.imitate(ka, 0.8)
        mind_cue("learn", o.id, "", q.id)
    _announce(t, "invention", "%s" % INTENTS[ka], "When %s, %s now chooses to %s. Instinct said %s (%d%%); their own learning says %s (%d%%). Nobody taught them this." % [
        pr[0], q.name, INTENTS[ka].to_lower(), INTENTS[ki].to_lower(), int(inst[ki] * 100.0), INTENTS[ka].to_lower(), int(mine[ka] * 100.0)], q)


func adopters(t: Dictionary, key: String) -> int:
    # how many of the tribe now do the same in that situation
    var parts := key.split(":")
    var pr: Array = PROBES[int(parts[0])]
    var xv := _probe_x(pr[1])
    var n := 0
    for q in alive_in(t.id):
        if stage(q) < 2:
            continue
        var pv: PackedFloat32Array = q.brain.probe(xv)
        var best := 0
        for k in Brain.NO:
            if pv[k] > pv[best]:
                best = k
        if best == int(parts[1]):
            n += 1
    return n


func display_name(tk: int) -> String:
    var t: Dictionary = tribes[tk]
    return ("%s (the %s)" % [short_name(tk), t.own]) if String(t.own) != "" else short_name(tk)


func _explore(t: Dictionary, pop: Array) -> void:
    # a cave full of ore, found by those who mine the hills
    if not t.cave and t.gathered[STONE] >= 60.0:
        t.cave = true
        var best := Vector2(t.cx, t.cz)
        var bh := -1.0
        for i in 60:
            var x := clampf(t.cx + rng.randf_range(-22.0, 22.0), 2.0, W - 2.0)
            var z := clampf(t.cz + rng.randf_range(-22.0, 22.0), 2.0, W - 2.0)
            var h := height_at(x, z)
            if land(x, z) and h > bh:
                bh = h
                best = Vector2(x, z)
        t.cave_x = best.x
        t.cave_z = best.y
        for i in 3:
            nodes.append({"t": ORE, "x": best.x + rng.randf_range(-1.5, 1.5), "z": best.y + rng.randf_range(-1.5, 1.5), "amt": 12.0, "max": 12.0, "rg": 0.002})
        var who = null
        for q in pop:
            if who == null or q.skills[2] > who.skills[2]:
                who = q
        log_event("Discovery! The %s found a cave in the hills, full of ore." % short_name(t.id), t.id)
        _announce(t, "explore", "A cave of ore", "Deep in the hills: ore for metalwork, enough for many tools.", who)
    # expeditions across the sea, once they have boats
    if not t.tech.has("boats") or pop.size() < 8 or time - float(t.exped_t) < DAY * 2.0:
        return
    var crew: Array = []
    for q in pop:
        if stage(q) == 3 and q.away <= 0.0 and q.sick <= 0.0 and crew.size() < 2:
            crew.append(q)
    if crew.size() < 2:
        return
    t.exped_t = time
    # where to: an island they have not seen yet, otherwise one where they have friends or trade
    var home_isle := int(t.get("isle_id", 0))
    var seen: Dictionary = t.get("seen_isles", {})
    var choices: Array = []
    for k in ISLANDS.size():
        if k != home_isle and not seen.has(k):
            choices.append(k)
    if choices.is_empty():
        for k in ISLANDS.size():
            if k != home_isle:
                choices.append(k)
    var dest: int = choices[rng.randi() % choices.size()]
    var landing := coast_point(dest, Vector2(float(t.cx), float(t.cz)))
    var start := coast_point(home_isle, landing)
    var dur := DAY * (0.45 if t.tech.has("sailing") else 0.9) * clampf(start.distance_to(landing) / 80.0, 0.6, 1.6)
    var ids: Array = []
    for q in crew:
        q.away = dur
        ids.append(q.id)
        mile(q, "sailed", "Paddled out to %s" % ISLANDS[dest][3])
    expeditions.append({"tribe": t.id, "ids": ids, "sx": start.x, "sz": start.y, "dx": landing.x, "dz": landing.y, "dest": dest, "t0": time, "dur": dur})
    log_event("%s and %s of the %s paddle out towards %s." % [crew[0].name, crew[1].name, short_name(t.id), ISLANDS[dest][3]], t.id)


func _expeditions() -> void:
    # canoes coming home with what they found
    var keep: Array = []
    for e in expeditions:
        if time - float(e.t0) < float(e.dur):
            keep.append(e)
            continue
        if e.get("war", false) or e.ids.is_empty():
            continue
        var t: Dictionary = tribes[int(e.tribe)]
        var who = person_by_id(int(e.ids[0]))
        var dest := int(e.get("dest", -1))
        if dest < 0:
            continue
        if not t.has("seen_isles"):
            t["seen_isles"] = {}
        var first: bool = not t.seen_isles.has(dest)
        t.seen_isles[dest] = time
        t["isle"] = true
        # who lives there: the crew meets them, learns a few words, and trades if they can talk
        var met: Array = []
        for o in tribes:
            if int(o.get("isle_id", 0)) != dest or alive_in(o.id).is_empty():
                continue
            met.append(short_name(o.id))
            var key := "%d:%d" % [t.id, o.id]
            if not understand.has(key):
                understand[key] = {}
            for c in CONCEPTS:
                if rng.randf() < 0.25:
                    understand[key][c] = o.lex[c]
            _bond(t, o, 2.0 + 4.0 * float(t.get("trade_k", 0.5)) * float(o.get("trade_k", 0.5)))
            if understanding(t.id, o.id) >= 0.25:
                t.stock[FOOD] = float(t.stock[FOOD]) + 6.0
                t.insp = float(t.insp) + 8.0
                for tech in TECHS:
                    if o.tech.has(tech.id) and not t.tech.has(tech.id):
                        t.insp = float(t.insp) + 10.0
                        break
            if not t.has("met"):
                t["met"] = {}
            if not t.met.has(o.id):
                t.met[o.id] = time
                chron("voyage", "The %s's canoe reached %s and met the %s." % [short_name(t.id), ISLANDS[dest][3], short_name(o.id)], float(e.dx), float(e.dz), t.id)
        t.stock[ORE] = float(t.stock[ORE]) + 2.0
        if first:
            var txt := "A new land across the sea: %s." % ISLANDS[dest][3]
            if not met.is_empty():
                txt += " The %s live there. The crew came back with a few of their words." % ", the ".join(PackedStringArray(met))
            log_event("Discovery! The %s's canoe found %s%s." % [short_name(t.id), ISLANDS[dest][3], (", home of the " + ", ".join(PackedStringArray(met))) if not met.is_empty() else ""], t.id)
            _announce(t, "explore", ISLANDS[dest][3], txt, who)
        else:
            t.stock[FOOD] = float(t.stock[FOOD]) + 8.0
            log_event("The %s's canoe is back from %s with goods and news." % [short_name(t.id), ISLANDS[dest][3]], t.id)
        cue("cheer", t.cx, t.cz)
    expeditions = keep


func _bond(a: Dictionary, b: Dictionary, d: float) -> float:
    var key := "%d:%d" % [mini(a.id, b.id), maxi(a.id, b.id)]
    relation[key] = float(relation.get(key, 0.0)) + d
    return float(relation[key])


func relation_of(ka: int, kb: int) -> float:
    return float(relation.get("%d:%d" % [mini(ka, kb), maxi(ka, kb)], 0.0))


func _rivalry() -> void:
    _restless()

func secret_progress(id: String) -> int:
    var t: Dictionary = tribes[maxi(chosen, 0)]
    return int(t.sc.get(id, 0))


func _secret_step(tk: int, id: String, need: int, who: Person) -> void:
    # player-taught breakthroughs: only you can make them happen
    var t: Dictionary = tribes[tk]
    if t.secrets.has(id):
        return
    t.sc[id] = int(t.sc.get(id, 0)) + 1
    if int(t.sc[id]) < need:
        return
    t.secrets[id] = time
    for sct in SECRETS:
        if sct[0] == id:
            log_event("Secret discovered! The %s learned %s. %s" % [short_name(tk), sct[1], sct[3]], tk)
            _announce(t, "secret", sct[1], sct[3], who)
    if id == "firedance":
        t.culture = float(t.culture) + 40.0
        for q in alive_in(tk):
            q.mood = 1.0
    if id == "stardream":
        t.insp = float(t.insp) + idea_cost(t) * 0.5


func is_night() -> bool:
    var ph := fmod(time / DAY, 1.0)
    return ph > 0.8 or ph < 0.03


func is_twilight() -> bool:
    var ph := fmod(time / DAY, 1.0)
    return (ph > 0.02 and ph < 0.12) or (ph > 0.7 and ph < 0.82)


func _spark(t: Dictionary, q: Person, si: int) -> void:
    q.sparked[si] = true
    var names: Array = SPARKS[si]
    var nm: String = names[mini(int(round(float(t.tb[si]) * 10.0)), names.size() - 1)]
    t.tb[si] = float(t.tb[si]) + 0.1
    t.insp = float(t.insp) + 8.0
    q.insight += 20.0
    q.mood = 1.0
    q.reward += 0.5
    sparks_total += 1
    mile(q, "spark%d" % si, "Found a better way: %s" % nm.to_lower())
    var what: String = ["gather food", "chop wood", "mine stone", "fish"][si]
    log_event("Spark! %s of the %s found \"%s\". The %s now %s %d%% faster." % [q.name, short_name(t.id), nm, short_name(t.id), what, int(round(float(t.tb[si]) * 100.0))], t.id)
    sparks.append({"tribe": t.id, "who": q.name, "name": nm, "x": q.x, "z": q.z})
    if chosen < 0 or t.id == chosen:
        faith = minf(FAITH_MAX, faith + 4.0)
    cue("spark", q.x, q.z)


func choose(k: int) -> String:
    chosen = k
    prayers = prayers.filter(func(pr): return pr.tribe == k)
    log_event("You lead the %s. Bring them to the Age of Legends before the other tribes." % short_name(k), k)
    return "You lead the %s. Help their minds: praise good work, inspire the curious, answer their prayers." % short_name(k)


func _breakthrough(t: Dictionary, id: String, pop: Array) -> void:
    var tech: Dictionary = {}
    for e in TECHS:
        if e.id == id:
            tech = e
    var first := true
    for o in tribes:
        if o.tech.has(id):
            first = false
    var age0 := age_index(t)
    var ideas0 := island_ideas()
    t.tech[id] = time
    # the inventor: someone the god inspired, otherwise the most curious hard worker
    var best = pop[0]
    var bs := -1.0
    for q in pop:
        var sc: float = q.insight + (10000.0 if q.inspired > 0.0 else 0.0) + (0.0 if stage(q) >= 2 else -5000.0)
        if sc > bs:
            bs = sc
            best = q
    best.discoveries.append(tech.name)
    best.inspired = 0.0
    best.insight = 0.0
    best.mood = 1.0
    var bonus := 20.0 if first else 12.0
    if chosen >= 0 and t.id != chosen:
        bonus = 0.0
    faith = minf(FAITH_MAX, faith + bonus)
    log_event("Breakthrough! %s of the %s discovered %s.%s +%d faith" % [best.name, short_name(t.id), tech.name, " First on the island!" if first else "", int(bonus)], t.id)
    mile(best, "disc_" + id, "Discovered %s" % String(tech.name).to_lower())
    chron("idea", "%s of the %s discovered %s.%s" % [best.name, short_name(t.id), tech.name, " First on the island." if first else ""], best.x, best.z, t.id)
    _deed(best, "idea", "discovered %s" % String(tech.name).to_lower())
    for q in pop:
        q.reward += 0.4
        q.mood = minf(1.0, q.mood + 0.3)
    var up := age_index(t) > age0
    if up:
        log_event("The %s enter the %s." % [short_name(t.id), age_name(t)], t.id)
        if age_index(t) >= 2:
            complete_goal("age")
    if age_index(t) >= LEGENDS and winner < 0:
        winner = t.id
        ended = true
        log_event("The %s reach the Age of Legends first!" % short_name(t.id), t.id)
    breakthroughs.append({"tribe": t.id, "id": id, "name": tech.name, "desc": tech.desc, "who": best.name, "who_id": best.id,
        "x": best.x, "z": best.z, "first": first, "age_up": up, "age_name": age_name(t)})
    if ideas0 < 1 and island_ideas() >= 1:
        log_event("New power: Inspire. Tap someone to give them an idea and speed up their tribe's next breakthrough.", -1)
    if ideas0 < 3 and island_ideas() >= 3:
        log_event("New power: Feast. Tap a camp to throw a feast: joy, love and new ideas.", -1)
    cue("discover", t.cx, t.cz)
    huts_dirty = true


func _meetings() -> void:
    # people of different tribes who meet share what they know: ideas spread across the island
    for a in people:
        if not a.alive or stage(a) < 2:
            continue
        for b in people:
            if not b.alive or b.tribe <= a.tribe or stage(b) < 2:
                continue
            if absf(a.x - b.x) > 3.0 or absf(a.z - b.z) > 3.0:
                continue
            var key := "%d:%d" % [a.tribe, b.tribe]
            if time - float(_met.get(key, -1e9)) < DAY:
                continue
            _met[key] = time
            mile(a, "met%d" % b.tribe, "Met %s of the %s" % [b.name, short_name(b.tribe)])
            mile(b, "met%d" % a.tribe, "Met %s of the %s" % [a.name, short_name(a.tribe)])
            var ta: Dictionary = tribes[a.tribe]
            var tb: Dictionary = tribes[b.tribe]
            var heard: Array = []
            var u := mutual_speech(a,b)
            var words := _learn_words(a, b)
            var u2 := mutual_speech(a,b)
            if u < 0.25:
                mind_cue("say", a.id, "\"%s?\"" % word(ta, "friend"))
                mind_cue("say", b.id, "\"%s...?\"" % word(tb, "friend"))
            else:
                mind_cue("say", a.id, "\"%s!\" (friend)" % word(tb, "friend"))
            if words != "":
                heard.append(words)
            if u < 0.5 and u2 >= 0.5:
                log_event("%s and %s can understand each other now." % [a.name,b.name], -1)
                chron("language", "%s and %s learned enough words to talk." % [a.name,b.name], a.x, a.z, ta.id)
                _announce(ta if (chosen < 0 or ta.id == chosen) else tb, "bond", "They understand each other", "%s and %s now share enough words to negotiate." % [a.name,b.name], a)
            u = u2
            var before := relation_of(ta.id, tb.id)
            var rel := _bond(ta, tb, 3.0)
            # trade: a tribe with plenty swaps with one in need
            for r in [FOOD, WOOD, STONE]:
                for pair in [[ta, tb], [tb, ta]]:
                    var giver: Dictionary = pair[0]
                    var taker: Dictionary = pair[1]
                    if u >= 0.25 and float(giver.stock[r]) > 30.0 and float(taker.stock[r]) < 8.0:
                        giver.trades = int(giver.get("trades", 0)) + 1
                        taker.trades = int(taker.get("trades", 0)) + 1
                        giver.stock[r] = float(giver.stock[r]) - 8.0
                        taker.stock[r] = float(taker.stock[r]) + 8.0
                        rel = _bond(ta, tb, 5.0)
                        giver.insp = float(giver.insp) + 6.0
                        taker.insp = float(taker.insp) + 6.0
                        var tk2 := "trade:%d:%d" % [mini(ta.id, tb.id), maxi(ta.id, tb.id)]
                        if not _met.has(tk2):
                            _met[tk2] = time
                            log_event("First trade! The %s give %s to the %s." % [short_name(giver.id), RES_NAMES[r], short_name(taker.id)], giver.id)
                            _announce(giver if (chosen < 0 or giver.id == chosen) else taker, "bond", "The first trade", "The %s and the %s swap what they have too much of for what they lack." % [short_name(ta.id), short_name(tb.id)], a)
            if rel >= 20.0 and u < 0.5:
                # no treaty without words to swear it in
                rel = _bond(ta, tb, 19.5 - rel)
            if before < 20.0 and rel >= 20.0:
                log_event("Peace! The %s and the %s make a treaty: no raids, and ideas flow freely between them." % [short_name(ta.id), short_name(tb.id)], -1)
                _announce(ta if (chosen < 0 or ta.id == chosen) else tb, "bond", "A peace treaty", "The %s and the %s swear friendship: no raids between them, and ideas spread twice as fast." % [short_name(ta.id), short_name(tb.id)], a)
            for pair in [[ta, tb], [tb, ta]]:
                var src: Dictionary = pair[0]
                var dst: Dictionary = pair[1]
                for tech in TECHS:
                    if src.tech.has(tech.id) and not dst.tech.has(tech.id):
                        dst.insp = float(dst.insp) + (24.0 if relation_of(ta.id, tb.id) >= 20.0 else 12.0) * (0.3 + u)
                        heard.append("the %s heard about %s" % [short_name(dst.id), tech.name])
                        break
            if heard.is_empty():
                log_event("%s of the %s and %s of the %s met and shared a meal." % [a.name, short_name(a.tribe), b.name, short_name(b.tribe)], -1)
            else:
                log_event("%s and %s met: %s." % [a.name, b.name, " and ".join(PackedStringArray(heard))], -1)
            cue("meet", a.x, a.z)


# ---- omens: the island is not always kind
func _omen() -> void:
    var opts := ["storm", "drought", "fever", "comet"]
    var k: String = opts[rng.randi() % opts.size()]
    var tk := rng.randi() % tribes.size()
    var t: Dictionary = tribes[tk]
    var pop := alive_in(tk)
    if pop.is_empty():
        return
    var text := ""
    match k:
        "storm":
            storm_until = time + 25.0
            rain_until = maxf(rain_until, time + 25.0)
            _strike_t = 2.0
            text = "A storm rolls over the island. Lightning hunts the forests."
            tk = -1
        "drought":
            t.drought_until = time + DAY
            text = "Drought at the %s's camp: the berries stop growing. Send rain." % short_name(tk)
            if chosen < 0 or tk == chosen:
                prayers.append({"tribe": tk, "kind": "rain", "kind_name": "rain to end the drought", "until": time + DAY * 0.8})
        "fever":
            var who = null
            for q in pop:
                if stage(q) >= 2 and q.sick <= 0.0:
                    who = q
                    break
            if who == null:
                return
            who.sick = DAY * 0.6
            who.sick_fatal = rng.randf() < 0.5
            mile(who, "fever", "Fell ill with a fever")
            text = "%s of the %s has a fever. Tap them and Bless to heal them." % [who.name, short_name(tk)]
            if chosen < 0 or tk == chosen:
                prayers.append({"tribe": tk, "kind": "bless", "kind_name": "healing for %s" % who.name, "until": time + DAY * 0.55})
        "comet":
            for o in tribes:
                o.insp = float(o.insp) + 15.0
            text = "A comet crosses the sky. Every tribe dreams of new ideas."
            tk = -1
    if chosen >= 0 and tribes[chosen].tech.has("astronomy"):
        text = "Your astronomers saw it coming. " + text
    omen = {"kind": k, "text": text, "tribe": tk, "until": time + 20.0}
    log_event(text, tk)
    cue("omen_" + k, t.cx, t.cz)


func _storm_strike() -> void:
    var tries := 0
    while tries < 20:
        tries += 1
        var idx := rng.randi() % maxi(1, nodes.size())
        var nd: Dictionary = nodes[idx]
        if nd.t == WOOD and nd.amt > 1.0:
            _power("lightning", nd.x, nd.z)
            cue("lightning", nd.x, nd.z)
            return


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
        "boats":
            return g[FISH] >= 25.0 and g[WOOD] >= 40.0 and t.tech.has("spears")
        "medicine":
            var elder := false
            for q in pop:
                if stage(q) == 4:
                    elder = true
            return elder and g[FOOD] >= 60.0 and t.tech.has("fire")
        "writing":
            return t.tech.size() >= 5
        "walls":
            return t.tech.has("tools") and g[WOOD] >= (40.0 if t.get("raided", false) else 60.0)
        "wheel":
            return t.tech.has("tools") and g[STONE] >= 40.0 and g[WOOD] >= 50.0
        "sailing":
            return t.tech.has("boats") and g[WOOD] >= 80.0
        "temple":
            return t.tech.size() >= 6 and t.stock[STONE] >= 30.0
        "library":
            return t.tech.has("writing")
        "astronomy":
            var elders := 0
            for q in pop:
                if stage(q) == 4:
                    elders += 1
            return t.tech.has("writing") and elders >= 2
    return false


func _build() -> void:
    for t in tribes:
        var need: float = 10.0 + float(t.huts) * 4.0
        if t.stock[WOOD] >= need and t.huts < 8:
            t.stock[WOOD] -= need
            t.huts += 1
            t.hut_pos.append(_hut_spot(t))
            huts_dirty = true
            log_event("The %s built hut number %d." % [short_name(t.id), t.huts], t.id)
            cue("hut", t.cx, t.cz)


# ---- the god's hand
func can_afford(kind: String) -> bool:
    return faith >= float(COST.get(kind, 0.0))


func power(kind: String, x: float, z: float) -> String:
    var cost: float = COST.get(kind, 0.0)
    if not unlocked(kind):
        cue("deny")
        return "%s unlocks after %s." % [kind.capitalize(), "the island's first breakthrough" if kind == "inspire" else "three breakthroughs"]
    if faith < cost:
        cue("deny")
        return "Not enough faith: %s needs %d. Answer prayers and reach goals to earn more." % [kind.capitalize(), int(cost)]
    if kind == "inspire":
        witness(kind, x, z)
        return _inspire(x, z)
    if kind == "feast":
        witness(kind, x, z)
        return _feast(x, z)
    faith -= cost
    var msg := _power(kind, x, z)
    witness(kind, x, z)
    cue(kind, x, z)
    _answer(kind, x, z, -1)
    return msg


func nearest_person(x: float, z: float, r: float) -> Person:
    var best: Person = null
    var bd := r
    for q in people:
        if q.alive:
            var d := Vector2(q.x - x, q.z - z).length()
            if d < bd:
                bd = d
                best = q
    return best


func _inspire(x: float, z: float) -> String:
    var pp := nearest_person(x, z, 3.0)
    if pp == null or stage(pp) < 2:
        cue("deny")
        return "Tap a grown-up or a teenager to inspire them."
    faith -= COST.inspire
    var t: Dictionary = tribes[pp.tribe]
    pp.inspired = DAY
    pp.mood = minf(1.0, pp.mood + 0.3)
    t.insp = float(t.insp) + idea_cost(t) * 0.35
    mile(pp, "inspired", "Was struck by an idea from the god")
    if is_night():
        _secret_step(pp.tribe, "stardream", 1, pp)
    complete_goal("inspire")
    cue("inspire", pp.x, pp.z)
    _answer("inspire", pp.x, pp.z, pp.tribe)
    var nx := next_idea(t)
    return "%s is inspired! %s" % [pp.name, ("The %s are close to %s." % [short_name(pp.tribe), tech_name(nx)]) if nx != "" else "They will lead their tribe's next breakthrough."]


func _feast(x: float, z: float) -> String:
    var tk := -1
    var bd := 16.0
    for t in tribes:
        var d := Vector2(t.cx - x, t.cz - z).length()
        if d < bd:
            bd = d
            tk = t.id
    if tk < 0:
        cue("deny")
        return "Tap close to a tribe's camp to throw a feast."
    faith -= COST.feast
    var t: Dictionary = tribes[tk]
    var pop := alive_in(tk)
    for q in pop:
        q.mood = minf(1.0, q.mood + 0.5)
        q.lonely = 0.0
        q.hunger = maxf(0.0, q.hunger - 0.3)
        q.cool_until = minf(q.cool_until, time)
        for o in pop:
            if o != q:
                q.friends[o.id] = float(q.friends.get(o.id, 0.0)) + 8.0
        mile(q, "feast", "Danced at a feast the god gave")
    t.insp = float(t.insp) + 10.0
    complete_goal("feast")
    if is_night():
        _secret_step(tk, "firedance", 2, null)
    log_event("The %s feast and dance around the fire." % short_name(tk), tk)
    cue("feast", t.cx, t.cz)
    return "The %s hold a feast: joy, new friendships and new ideas." % short_name(tk)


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
            for t in tribes:
                t.drought_until = 0.0
            return "Rain: everything regrows five times faster for a while."
        "lightning":
            for q in people.duplicate():
                if q.alive and q.war >= 0 and Vector2(q.x - x, q.z - z).length() < 3.5:
                    _hurt(q, 0.7, null)
            for q in people:
                if q.alive and Vector2(q.x - x, q.z - z).length() < 7.0:
                    q.fear = 0.35 if (q.minds.has("courage") or tribes[q.tribe].tech.has("astronomy")) else 1.0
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
        if chosen >= 0 and t.id != chosen:
            continue
        var pop := alive_in(t.id)
        if pop.is_empty():
            continue
        if t.idol:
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
            opts.append([t.id, "food", "berries"])
        if _need(t, WOOD) > 0.8:
            opts.append([t.id, "forest", "a forest"])
        if _need(t, STONE) > 0.85 and t.gathered[WOOD] > 10.0:
            opts.append([t.id, "stone", "stone"])
        if food_near < 25.0 and time > rain_until:
            opts.append([t.id, "rain", "rain"])
        var hungry := 0
        for q in pop:
            if q.hunger > 0.75:
                hungry += 1
        if hungry > 0:
            opts.append([t.id, "bless", "a blessing"])
        if unlocked("inspire") and next_idea(t) != "":
            opts.append([t.id, "inspire", "a new idea"])
        opts.append([t.id, "praise", "your guidance"])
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
        elif kind == "bless" or kind == "praise" or kind == "inspire":
            ok = tk == pr.tribe
        else:
            ok = Vector2(x - t.cx, z - t.cz).length() < 16.0
        if ok:
            prayers.remove_at(i)
            answered += 1
            _believe(t, 1.0)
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
    mile(pp, "praised" if r > 0.0 else "scolded", "Felt the god's approval" if r > 0.0 else "Felt the god's displeasure")
    if r > 0.0:
        pp.praised += 1
        pp.reward += 0.3
        if pp.intent == 0 and is_twilight():
            _secret_step(pp.tribe, "dawn", 3, pp)
        pp.insight += 10.0
        tribes[pp.tribe].insp = float(tribes[pp.tribe].insp) + 3.0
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
    pp.sequence.clear()
    faith -= COST.whisper
    pp.brain.suggest(k)
    pp.intent = k
    pp.target = -1
    pp.think_t = TASK_T[k]
    pp.whispered = 6.0
    mile(pp, "whisper", "Heard the god whisper: %s" % INTENTS[k].to_lower())
    if k == 2 and not pp.sparked.has("stonesong_heard"):
        pp.sparked["stonesong_heard"] = true
        _secret_step(pp.tribe, "stonesong", 3, pp)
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
    pp.hp = 1.0
    if pp.sick > 0.0:
        pp.sick = 0.0
        pp.sick_fatal = false
        mile(pp, "healed", "Was healed of a fever by the god")
        _secret_step(pp.tribe, "herbs", 3, pp)
    mile(pp, "blessed", "Was blessed by the god")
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


# ================================================================ the life of a people: beliefs, language, towns, families, seasons, history
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const SEASON_DAYS := 2.0
const CONCEPTS := ["food", "danger", "home", "wood", "stone", "fish", "friend", "follow me"]
const TOWN_RANKS := [[0, "camp"], [6, "village"], [12, "town"], [18, "city"]]
const POWER_GODS := {"rain": "the Rain-Giver", "lightning": "the Thunderer", "food": "the Berry-Mother", "forest": "the Tree-Father",
    "stone": "the Stone-Maker", "bless": "the Healer", "inspire": "the Whisperer", "feast": "the Feast-Giver", "praise": "the Watcher"}
const GREAT_DEEDS := ["idea", "mind", "invention", "secret", "explore"]

var chronicle: Array = []      # the island's history: {t, day, kind, text, x, z, tribe}
var snapshots: Array = []      # every half day: {t, pop, huts, belief, nh}
var lineage := {}              # everyone who ever lived: id -> {name, tribe, gen, mom, dad, nh, house, born, died, deeds, alive}
var houses := {}               # great families: name -> {founder, tribe, deeds, members}
var understand := {}           # "a:b" -> words of b that a knows: {concept: word}
var season := 0
var flood_until := 0.0
var flood_t0 := 0.0
var flood_tribe := -1
var flood_level := 0.0         # how far the sea has risen right now (world units)
var erupt_until := 0.0
var erupt_t0 := 0.0
var volcano := Vector2(-1.0, -1.0)
var quake_t := -1e9
var ruins: Array = []          # abandoned camps: {x, z, tribe}
var _season_seen := -1
var _disaster_t := 0.0
var _next_disaster := DAY * 8.0
var _snap_t := 0.0
var _walk_t := 0.0
var _soc_t := 0.0


func chron(kind: String, text: String, x: float, z: float, tk: int) -> void:
    chronicle.append({"t": time, "day": day(), "kind": kind, "text": text, "x": x, "z": z, "tribe": tk})
    if chronicle.size() > 600:
        chronicle.pop_front()


func _society_init(t: Dictionary) -> void:
    t.belief = 0.15
    t.seen = {}
    t.faith_name = ""
    t.shrines = 0
    t.statues = []
    t.idol = false
    t.doubt_said = false
    t.last_sign = 0.0
    t.lex = {}
    for c in CONCEPTS:
        t.lex[c] = _word(t.id)
    t.heat = {}
    t.hut_pos = []
    t.plots = []
    t.rank = 0
    t.moved = 0
    t.trades = 0
    t.acc0 = -1.0
    t.heir = -1
    t.hut_pos.append(_hut_spot(t))


func _word(tk: int) -> String:
    var syl: Array = SYL[tk % SYL.size()]
    var w: String = syl[rng.randi() % syl.size()] + syl[rng.randi() % syl.size()]
    if rng.randf() < 0.3:
        w += syl[rng.randi() % syl.size()]
    return w.capitalize()


func season_name() -> String:
    return SEASONS[season]


func is_winter() -> bool:
    return season == 3


func regrow_mult() -> float:
    return [1.3, 1.0, 1.5, 0.5][season]


func _society(dt: float) -> void:
    # seasons
    season = int(time / (DAY * SEASON_DAYS)) % 4
    if season != _season_seen:
        _season_seen = season
        _new_season()
    if is_winter():
        for t in tribes:
            var pop := alive_in(t.id)
            if pop.is_empty():
                continue
            # fires burn all winter: wood keeps them warm, without it they freeze
            var burn := 0.005 * float(pop.size()) * dt
            if float(t.stock[WOOD]) > burn:
                t.stock[WOOD] = float(t.stock[WOOD]) - burn
            else:
                t.stock[WOOD] = 0.0
                for q in pop:
                    q.energy = maxf(0.15, q.energy - 0.003 * dt)
                if not t.get("froze", false):
                    t.froze = true
                    log_event("The %s are freezing: no wood left for their fires." % short_name(t.id), t.id)
    # disasters
    _disaster_t += dt
    if _disaster_t > _next_disaster and time > DAY * 6.0:
        _disaster_t = 0.0
        _next_disaster = DAY * rng.randf_range(7.0, 11.0)
        _disaster()
    _disasters_step(dt)
    # where people walk becomes the streets of their town
    _walk_t += dt
    if _walk_t > 2.0:
        _walk_t = 0.0
        for q in people:
            if not q.alive or q.away > 0.0:
                continue
            var t: Dictionary = tribes[q.tribe]
            if absf(q.x - float(t.cx)) > 16.0 or absf(q.z - float(t.cz)) > 16.0:
                continue
            var key := "%d:%d" % [int(floor(q.x)), int(floor(q.z))]
            t.heat[key] = int(t.heat.get(key, 0)) + 1
    _soc_t += dt
    if _soc_t > 5.0:
        _soc_t = 0.0
        for t in tribes:
            if alive_in(t.id).is_empty():
                continue
            _beliefs(t)
            _town(t)
            _calls(t)
            _adapting(t)
    _snap_t += dt
    if _snap_t > DAY * 0.5:
        _snap_t = 0.0
        var snap := {"t": time, "pop": [], "huts": [], "belief": [], "nh": []}
        for t in tribes:
            var pop := alive_in(t.id)
            var nh := 0.0
            for q in pop:
                nh += q.brain.nh
            snap.pop.append(pop.size())
            snap.huts.append(int(t.huts))
            snap.belief.append(float(t.belief))
            snap.nh.append(nh / maxf(1.0, float(pop.size())))
        snapshots.append(snap)
        if snapshots.size() > 500:
            snapshots.pop_front()


func _new_season() -> void:
    var nm := season_name()
    var txt: String = ["Spring: the berries grow back fast.", "Summer.", "Autumn: the berries are heavy and the leaves turn gold.", "Winter: little grows, and every fire needs wood."][season]
    log_event(txt, -1)
    if season == 3:
        chron("season", "Winter %d comes." % (int(time / (DAY * SEASON_DAYS * 4.0)) + 1), -1.0, -1.0, -1)
        omen = {"kind": "winter", "text": "Winter comes. Little grows, and the fires need wood.", "tribe": -1, "until": time + 8.0}
        for t in tribes:
            t.froze = false
            # remember how well they understood the world before it changed
            t.acc0 = _tribe_accuracy(t)
            t.acc_dip = false
    cue("season")
    mind_seen["season_" + nm] = 1


func _tribe_accuracy(t: Dictionary) -> float:
    var s := 0.0
    var n := 0
    for q in alive_in(t.id):
        if stage(q) >= 2:
            s += q.brain.accuracy()
            n += 1
    return s / float(maxi(1, n))


func _adapting(t: Dictionary) -> void:
    # winter breaks what their minds expected; watch them notice, and then learn the new world
    if not is_winter() or float(t.get("acc0", -1.0)) < 0.0:
        return
    var acc := _tribe_accuracy(t)
    if not t.get("acc_dip", false) and acc < float(t.acc0) - 0.04:
        t.acc_dip = true
        log_event("Winter confuses the %s: their minds' picture of the world is only %d%% right now." % [short_name(t.id), int(acc * 100.0)], t.id)
    elif t.get("acc_dip", false) and acc >= float(t.acc0) - 0.01:
        t.acc0 = -1.0
        log_event("The %s's minds have learned how winter works (%d%%)." % [short_name(t.id), int(acc * 100.0)], t.id)
        _announce(t, "mind", "They learned winter", "The cold changed what every action leads to. Their world models went wrong, and then they relearned it: %d%% right again." % int(acc * 100.0), null)


# ---- beliefs: they learn what you are from what you do
func witness(kind: String, x: float, z: float) -> void:
    for t in tribes:
        if absf(x - float(t.cx)) < 18.0 and absf(z - float(t.cz)) < 18.0:
            t.seen[kind] = int(t.seen.get(kind, 0)) + 1
            t.last_sign = time
            if kind == "lightning":
                for q in alive_in(t.id):
                    q.fear = minf(1.0, q.fear + 0.4)
                    q.belief = clampf(q.belief + 0.05, -1.0, 1.0)


func _believe(t: Dictionary, sign: float) -> void:
    t.belief = clampf(float(t.belief) + (0.14 if sign > 0.0 else -0.06), -1.0, 1.0)
    t.last_sign = time
    for q in alive_in(t.id):
        # some trust easily, some never do
        var k: float = 0.6 + 0.8 * q.social if sign > 0.0 else 1.4 - 0.8 * q.social
        q.belief = clampf(q.belief + sign * 0.12 * k, -1.0, 1.0)


func god_name(t: Dictionary) -> String:
    var best := "praise"
    var bn := 0
    for k in t.seen.keys():
        if int(t.seen[k]) > bn and POWER_GODS.has(k):
            bn = int(t.seen[k])
            best = k
    return POWER_GODS[best]


func _beliefs(t: Dictionary) -> void:
    var pop := alive_in(t.id)
    var signs := 0
    for k in t.seen.keys():
        signs += int(t.seen[k])
    # silence breeds doubt
    if time - float(t.last_sign) > DAY * 2.0 and (chosen < 0 or t.id == chosen):
        t.belief = clampf(float(t.belief) - 0.01, -1.0, 1.0)
    var avg := 0.0
    for q in pop:
        q.belief = lerpf(q.belief, float(t.belief), 0.05)
        avg += q.belief
    avg /= float(pop.size())
    # a religion is born from what you have done for them
    if t.faith_name == "" and signs >= 3 and float(t.belief) > 0.3:
        t.faith_name = "The Way of %s" % god_name(t)
        log_event("A faith is born: the %s now follow %s." % [short_name(t.id), t.faith_name], t.id)
        chron("belief", "The %s founded %s." % [short_name(t.id), t.faith_name], t.cx, t.cz, t.id)
        _announce(t, "belief", t.faith_name, "Your miracles became a faith. They call you %s, from what you did for them most." % god_name(t), null)
    # shrines and statues for a god who answers
    var want_shrines := 1 + int(float(t.belief) * 3.0)
    if float(t.belief) > 0.35 and int(t.shrines) < want_shrines and float(t.stock[WOOD]) >= 12.0 and float(t.stock[STONE]) >= 6.0:
        t.stock[WOOD] = float(t.stock[WOOD]) - 12.0
        t.stock[STONE] = float(t.stock[STONE]) - 6.0
        t.shrines = int(t.shrines) + 1
        _plot(t, "shrine", "")
        log_event("The %s built a shrine to %s." % [short_name(t.id), god_name(t)], t.id)
        if int(t.shrines) == 1:
            chron("belief", "The %s built their first shrine." % short_name(t.id), t.cx, t.cz, t.id)
            _announce(t, "belief", "A shrine to you", "They believe enough to build: the first shrine to %s." % god_name(t), null)
    if float(t.belief) > 0.65 and t.statues.size() < 3 and float(t.stock[STONE]) >= 18.0:
        var top := ""
        var tn := 0
        for k in t.seen.keys():
            if int(t.seen[k]) > tn and not t.statues.has(k) and POWER_GODS.has(k):
                tn = int(t.seen[k])
                top = k
        if top != "":
            t.stock[STONE] = float(t.stock[STONE]) - 18.0
            t.statues.append(top)
            _plot(t, "statue", top)
            log_event("The %s carved a great statue of %s." % [short_name(t.id), POWER_GODS[top]], t.id)
            chron("belief", "The %s carved a statue of %s." % [short_name(t.id), POWER_GODS[top]], t.cx, t.cz, t.id)
            _announce(t, "belief", "A statue of %s" % POWER_GODS[top], "They carved you in stone, the way they remember you best.", null)
    # doubt, and a false god
    if float(t.belief) < -0.25 and not t.doubt_said:
        t.doubt_said = true
        log_event("Doubters rise among the %s: 'the sky does not listen'." % short_name(t.id), t.id)
        chron("belief", "Doubt spread among the %s." % short_name(t.id), t.cx, t.cz, t.id)
        _announce(t, "belief", "Doubters rise", "Too many prayers went unanswered. Some of the %s say nobody is up there." % short_name(t.id), null)
    elif float(t.belief) > 0.0:
        t.doubt_said = false
    if float(t.belief) < -0.55 and not t.idol and float(t.stock[STONE]) >= 6.0:
        t.idol = true
        t.stock[STONE] = float(t.stock[STONE]) - 6.0
        _plot(t, "idol", "")
        log_event("The %s carved a false god, a stone idol, and stopped praying to you." % short_name(t.id), t.id)
        chron("belief", "The %s turned to a stone idol." % short_name(t.id), t.cx, t.cz, t.id)
        _announce(t, "belief", "A false god", "The %s gave up on you and carved an idol. Win them back with miracles they can see." % short_name(t.id), null)
    elif t.idol and float(t.belief) > 0.1:
        t.idol = false
        for i in range(t.plots.size() - 1, -1, -1):
            if t.plots[i].k == "idol":
                t.plots.remove_at(i)
        huts_dirty = true
        log_event("The %s tore down their idol and came back to you." % short_name(t.id), t.id)
        chron("belief", "The %s tore down the idol and returned to you." % short_name(t.id), t.cx, t.cz, t.id)
        _announce(t, "belief", "They came back", "Your signs won them back: the idol is broken.", null)
    # what they say about you
    if not pop.is_empty() and rng.randf() < 0.35:
        var q: Person = pop[rng.randi() % pop.size()]
        if stage(q) >= 2:
            if q.belief > 0.45:
                mind_cue("say", q.id, "Praise %s!" % god_name(t))
            elif q.belief < -0.2:
                mind_cue("doubt", q.id, "Nobody listens up there.")


func faith_income() -> float:
    var s := 0.0
    for t in tribes:
        if chosen >= 0 and t.id != chosen:
            continue
        var n := float(alive_in(t.id).size())
        s += n * clampf(0.6 + 0.8 * float(t.belief), 0.2, 1.4) * (0.4 if t.idol else 1.0) + 0.5 * float(t.shrines)
    return s


# ---- language: words that do things
func word(t: Dictionary, c: String) -> String:
    return String(t.lex.get(c, "?"))


func _calls(t: Dictionary) -> void:
    var pop := alive_in(t.id)
    for q in pop:
        if stage(q) < 2:
            continue
        var said := float(q.get_meta("said", -1e9))
        if time - said < 15.0:
            continue
        # danger: the frightened warn the others, who run home
        if q.fear > 0.5:
            q.set_meta("said", time)
            mind_cue("say", q.id, "\"%s!\" (danger)" % word(t, "danger"))
            for o in pop:
                if o != q and absf(o.x - q.x) < 9.0 and absf(o.z - q.z) < 9.0:
                    o.fear = minf(1.0, o.fear + 0.3)
                    o.intent = 3
                    o.target = -1
                    o.think_t = TASK_T[3]
                    mind_seen["heeded"] = int(mind_seen.get("heeded", 0)) + 1
            return
        # food: someone at a full bush calls the hungry over
        if q.intent == 0 and q.target >= 0 and float(nodes[q.target].amt) > 4.0:
            var came := 0
            for o in pop:
                if o != q and o.hunger > 0.55 and stage(o) >= 1 and absf(o.x - q.x) < 11.0 and absf(o.z - q.z) < 11.0 and o.intent != 0:
                    o.intent = 0
                    o.target = q.target
                    o.think_t = TASK_T[0]
                    came += 1
            if came > 0:
                q.set_meta("said", time)
                mind_cue("say", q.id, "\"%s!\" (food)" % word(t, "food"))
                mind_seen["heeded"] = int(mind_seen.get("heeded", 0)) + came
                return
        # home: at dusk the elders call the young home
        if stage(q) == 4 and is_twilight():
            var called := 0
            for o in pop:
                if stage(o) <= 2 and absf(o.x - q.x) < 12.0 and absf(o.z - q.z) < 12.0 and o.intent != 3:
                    o.intent = 3
                    o.target = -1
                    o.think_t = TASK_T[3]
                    called += 1
            if called > 0:
                q.set_meta("said", time)
                mind_cue("say", q.id, "\"%s!\" (home)" % word(t, "home"))
                return


func _drift(t: Dictionary) -> void:
    # each generation says things a little differently: dialects grow apart
    if rng.randf() > 0.06:
        return
    var c: String = CONCEPTS[rng.randi() % CONCEPTS.size()]
    var old: String = t.lex[c]
    var syl: Array = SYL[t.id % SYL.size()]
    var w := old.to_lower()
    if w.length() > 3 and rng.randf() < 0.5:
        w = w.substr(0, w.length() - 2) + String(syl[rng.randi() % syl.size()])
    else:
        w = String(syl[rng.randi() % syl.size()]) + w.substr(2)
    t.lex[c] = w.capitalize()
    log_event("Words change: the young %s now say '%s' for %s (it was '%s')." % [short_name(t.id), t.lex[c], c, old], t.id)


func understanding(a: int, b: int) -> float:
    # how much of each other's speech two tribes follow
    var ka: Dictionary = understand.get("%d:%d" % [a, b], {})
    var kb: Dictionary = understand.get("%d:%d" % [b, a], {})
    var ta: Dictionary = tribes[a]
    var tb: Dictionary = tribes[b]
    var n := 0
    for c in CONCEPTS:
        if String(ka.get(c, "")) == String(tb.lex[c]):
            n += 1
        if String(kb.get(c, "")) == String(ta.lex[c]):
            n += 1
    return float(n) / float(2 * CONCEPTS.size())


func mutual_speech(a:Person,b:Person) -> float:
    var n=0
    for pair in [[a,b],[b,a]]:
        var other=tribes[pair[1].tribe]
        var known=pair[0].translations.get(other.id,{})
        for c in CONCEPTS:
            if known.get(c,"")==other.lex[c]:
                n+=1
    return float(n)/(2*CONCEPTS.size())

func _learn_words(a: Person, b: Person) -> String:
    word_lab.share(a,b,time)
    word_lab.share(b,a,time)
    # meeting people teaches you their words, one at a time
    var ta: Dictionary = tribes[a.tribe]
    var tb: Dictionary = tribes[b.tribe]
    var out := ""
    for pair in [[ta, tb], [tb, ta]]:
        var me: Dictionary = pair[0]
        var them: Dictionary = pair[1]
        var key := "%d:%d" % [me.id, them.id]
        if not understand.has(key):
            understand[key] = {}
        var listener=a if me.id==a.tribe else b
        if not listener.translations.has(them.id):
            listener.translations[them.id]={}
        var known: Dictionary = listener.translations[them.id]
        var miss: Array = []
        for c in CONCEPTS:
            if String(known.get(c, "")) != String(them.lex[c]):
                miss.append(c)
        if miss.is_empty():
            continue
        var picks: Array = []
        while picks.size() < 2 and not miss.is_empty():
            picks.append(miss.pop_at(rng.randi() % miss.size()))
        for c2 in picks:
            known[c2] = them.lex[c2]
            understand[key][c2]=them.lex[c2]
            if out == "":
                out = "the %s learned the %s's word for %s: '%s'" % [short_name(me.id), short_name(them.id), c2, them.lex[c2]]
    return out


# ---- towns: where they walk becomes streets; homes, shrines and markets fill in around them
func _hut_spot(t: Dictionary) -> Vector2:
    var best := Vector2(float(t.cx) + 3.0, float(t.cz))
    var bs := -1e9
    var n: int = t.get("hut_pos", []).size() + t.get("plots", []).size()
    var rmax := 4.5 + 0.55 * float(n)
    for tries in 40:
        var a := rng.randf() * TAU
        var r := rng.randf_range(3.2, rmax)
        var x: float = float(t.cx) + cos(a) * r
        var z: float = float(t.cz) + sin(a) * r
        if not land(x, z) or height_at(x, z) < 0.3 + flood_level:
            continue
        var ok := true
        for p in t.get("hut_pos", []):
            if Vector2(x, z).distance_to(p) < 2.6:
                ok = false
        for p in t.get("plots", []):
            if Vector2(x, z).distance_to(Vector2(float(p.x), float(p.z))) < 2.8:
                ok = false
        if not ok:
            continue
        # beside the busy ways, never on them; close to home; on gentle ground
        var on := float(t.get("heat", {}).get("%d:%d" % [int(floor(x)), int(floor(z))], 0))
        var near := 0.0
        for dz in [-2, 0, 2]:
            for dx in [-2, 0, 2]:
                near += float(t.get("heat", {}).get("%d:%d" % [int(floor(x)) + dx, int(floor(z)) + dz], 0))
        var slope := absf(height_at(x + 1.0, z) - height_at(x - 1.0, z)) + absf(height_at(x, z + 1.0) - height_at(x, z - 1.0))
        var sc := minf(near, 60.0) * 0.08 - on * 0.5 - r * 0.25 - slope * 2.0 + rng.randf() * 0.5
        if sc > bs:
            bs = sc
            best = Vector2(x, z)
    return best


func _plot(t: Dictionary, k: String, what: String) -> void:
    var p := _hut_spot(t)
    t.plots.append({"k": k, "x": p.x, "z": p.y, "what": what})
    huts_dirty = true


func town_rank(t: Dictionary) -> int:
    var n: int = int(t.huts) + t.plots.size()
    var r := 0
    for i in TOWN_RANKS.size():
        if n >= int(TOWN_RANKS[i][0]):
            r = i
    return r


func town_name(t: Dictionary) -> String:
    return String(TOWN_RANKS[town_rank(t)][1])


func streets(t: Dictionary) -> Array:
    # the most walked ground around a camp
    var out: Array = []
    for key in t.heat.keys():
        if int(t.heat[key]) >= 14:
            var parts: PackedStringArray = String(key).split(":")
            out.append(Vector2(float(parts[0]) + 0.5, float(parts[1]) + 0.5))
    return out


func _town(t: Dictionary) -> void:
    # more homes once there are more people to fill them
    var pop := alive_in(t.id)
    while t.hut_pos.size() < int(t.huts):
        t.hut_pos.append(_hut_spot(t))
    var need: float = 10.0 + float(t.huts) * 4.0
    if int(t.huts) >= 8 and int(t.huts) < 20 and pop.size() >= int(t.huts) + 2 and float(t.stock[WOOD]) >= need and float(t.stock[STONE]) >= 6.0:
        t.stock[WOOD] = float(t.stock[WOOD]) - need
        t.stock[STONE] = float(t.stock[STONE]) - 6.0
        t.huts = int(t.huts) + 1
        t.hut_pos.append(_hut_spot(t))
        huts_dirty = true
    var kinds := {}
    for p in t.plots:
        kinds[p.k] = int(kinds.get(p.k, 0)) + 1
    if t.tech.has("farming") and int(kinds.get("farm", 0)) < int(t.huts) / 4 and float(t.stock[WOOD]) >= 8.0:
        t.stock[WOOD] = float(t.stock[WOOD]) - 8.0
        _plot(t, "farm", "")
    if int(t.trades) >= 3 and not kinds.has("market") and float(t.stock[WOOD]) >= 15.0:
        t.stock[WOOD] = float(t.stock[WOOD]) - 15.0
        _plot(t, "market", "")
        log_event("The %s built a market for trading with the other tribes." % short_name(t.id), t.id)
    if int(t.huts) >= 10 and not kinds.has("tower") and float(t.stock[STONE]) >= 20.0:
        t.stock[STONE] = float(t.stock[STONE]) - 20.0
        _plot(t, "tower", "")
        log_event("The %s raised a lookout tower." % short_name(t.id), t.id)
    var r := town_rank(t)
    if r > int(t.rank):
        t.rank = r
        var nm := town_name(t)
        log_event("The %s's camp has grown into a %s." % [short_name(t.id), nm], t.id)
        chron("town", "The %s's home became a %s." % [short_name(t.id), nm], t.cx, t.cz, t.id)
        _announce(t, "town", "A %s" % nm, "%d homes and %d other buildings now, laid out along the paths they walk every day." % [int(t.huts), t.plots.size()], null)


# ---- families: great minds found houses, and their children carry the name
func _record(pp: Person) -> void:
    lineage[pp.id] = {"appearance":pp.appearance,"name": pp.name, "tribe": pp.tribe, "gen": pp.gen, "mom": pp.mom, "dad": pp.dad, "nh": pp.brain.nh_born,
        "house": pp.house, "born": time, "died": -1.0, "deeds": [], "alive": true}


func _inherit_house(pp: Person, a, b) -> void:
    var best := ""
    var bd := -1
    for par in [a, b]:
        if par != null and par.house != "" and houses.has(par.house) and int(houses[par.house].deeds) > bd:
            bd = int(houses[par.house].deeds)
            best = par.house
    pp.house = best
    if best != "":
        houses[best].members = int(houses[best].members) + 1


func _deed(who: Person, kind: String, what: String) -> void:
    if who == null:
        return
    if lineage.has(who.id):
        lineage[who.id].deeds.append(what)
        lineage[who.id].nh = who.brain.nh
    if not GREAT_DEEDS.has(kind):
        return
    var t: Dictionary = tribes[who.tribe]
    var great := 0
    if lineage.has(who.id):
        great = lineage[who.id].deeds.size()
    if who.house == "" and great < 3:
        return   # a house is founded by someone with a string of great deeds
    if who.house == "":
        var hn := "House of %s" % who.name
        if houses.has(hn):
            hn = "House of %s the %s" % [who.name, ["Younger", "Second", "Bold", "Wise"][rng.randi() % 4]]
        who.house = hn
        houses[hn] = {"founder": who.id, "founder_name": who.name, "tribe": who.tribe, "deeds": 1, "members": 1}
        if lineage.has(who.id):
            lineage[who.id].house = hn
        log_event("%s founds the %s." % [who.name, hn], who.tribe)
        chron("family", "%s founded the %s." % [who.name, hn], who.x, who.z, who.tribe)
        return
    var h: Dictionary = houses[who.house]
    h.deeds = int(h.deeds) + 1
    if int(h.founder) != who.id:
        var rel := relation_word(who, int(h.founder))
        log_event("The %s strikes again: %s, %s of %s, %s." % [who.house, who.name, rel, h.founder_name, what], who.tribe)
        chron("family", "%s (%s of %s) carried on the %s: %s." % [who.name, rel, h.founder_name, who.house, what], who.x, who.z, who.tribe)
        mind_seen["house_again"] = int(mind_seen.get("house_again", 0)) + 1
        if int(h.deeds) % 2 == 0:
            _announce(t, "family", "The %s again" % who.house, "%s, %s of %s, did it too: %s. Great minds run in this family." % [who.name, rel, h.founder_name, what], who)


func relation_word(pp: Person, anc: int) -> String:
    # how pp descends from anc
    var front: Array = [pp.id]
    for g in 6:
        var nxt: Array = []
        for id in front:
            if not lineage.has(id):
                continue
            for par in [int(lineage[id].mom), int(lineage[id].dad)]:
                if par == anc:
                    return ["child", "grandchild", "great-grandchild", "great-great-grandchild", "descendant", "descendant"][g]
                if par >= 0:
                    nxt.append(par)
        front = nxt
    return "kin"


func family(pp: Person) -> Dictionary:
    # parents, grandparents, children and grandchildren, for the family view
    var out := {"parents": [], "grand": [], "kids": [], "grandkids": [], "siblings": []}
    for par in [pp.mom, pp.dad]:
        if par >= 0 and lineage.has(par):
            out.parents.append(par)
            for gp in [int(lineage[par].mom), int(lineage[par].dad)]:
                if gp >= 0 and lineage.has(gp):
                    out.grand.append(gp)
    for id in lineage.keys():
        var e: Dictionary = lineage[id]
        if int(id) == pp.id:
            continue
        if int(e.mom) == pp.id or int(e.dad) == pp.id:
            out.kids.append(id)
        elif pp.mom >= 0 and (int(e.mom) == pp.mom or int(e.dad) == pp.dad):
            out.siblings.append(id)
    for k in out.kids:
        for id in lineage.keys():
            var e2: Dictionary = lineage[id]
            if int(e2.mom) == int(k) or int(e2.dad) == int(k):
                out.grandkids.append(id)
    return out


func bless_heir(pp: Person) -> String:
    var t: Dictionary = tribes[pp.tribe]
    if stage(pp) < 2:
        return "Only a grown person can be an heir."
    if faith < 10.0:
        cue("deny")
        return "Not enough faith: naming an heir needs 10."
    if pp.crowned_once:
        return "This person has already received the heir blessing."
    pp.crowned_once = true
    faith -= 10.0
    if int(t.heir) >= 0:
        var old := person_by_id(int(t.heir))
        if old != null:
            old.heir = false
    t.heir = pp.id
    pp.heir = true
    pp.life += 4.0
    pp.mood = 1.0
    pp.brain.grow(rng)
    pp.brain.grow(rng)
    if lineage.has(pp.id):
        lineage[pp.id].deeds.append("named heir by the god")
    mind_cue("heir", pp.id, "Chosen heir")
    log_event("You named %s heir of the %s. Their mind grows, and they will live longer." % [pp.name, short_name(t.id)], t.id)
    chron("family", "%s was named heir of the %s." % [pp.name, short_name(t.id)], pp.x, pp.z, t.id)
    _believe(t, 1.0)
    cue("bless", pp.x, pp.z)
    return "%s is your heir: +2 neurons, a longer life, and the tribe's trust in you grows." % pp.name


# ---- disasters: floods, a volcano, earthquakes, and the tribes that must move
func _disaster() -> void:
    var opts: Array = ["quake"]
    var low := -1
    var lh := 1e9
    for t in tribes:
        if alive_in(t.id).is_empty():
            continue
        var h := height_at(float(t.cx), float(t.cz))
        if h < lh:
            lh = h
            low = t.id
    if low >= 0 and lh < 3.0:
        opts.append("flood")
        opts.append("flood")
    if volcano.x < 0.0:
        var best := 0.0
        for i in heights.size():
            if heights[i] > best:
                best = heights[i]
                volcano = Vector2(float(i % W) + 0.5, float(i / W) + 0.5)
    if heights.size() > 0 and height_at(volcano.x, volcano.y) > 6.0:
        opts.append("volcano")
        opts.append("volcano")
    var k: String = opts[rng.randi() % opts.size()]
    if k == "flood":
        flood_until = time + DAY * 0.8
        flood_t0 = time
        flood_tribe = low
        var t: Dictionary = tribes[low]
        log_event("Flood! The sea rises over the %s's shore." % short_name(low), low)
        chron("disaster", "A great flood rose over the %s's shore." % short_name(low), t.cx, t.cz, low)
        omen = {"kind": "flood", "text": "The sea is rising over the %s's shore!" % short_name(low), "tribe": low, "until": time + 10.0}
        _announce(t, "disaster", "The sea rises", "A flood is coming over the shore. If the camp is too low, they will have to move.", null)
        cue("flood", t.cx, t.cz)
    elif k == "volcano":
        erupt_until = time + DAY * 0.6
        erupt_t0 = time
        log_event("The mountain wakes! Fire and ash pour from the peak.", -1)
        chron("disaster", "The volcano erupted.", volcano.x, volcano.y, -1)
        omen = {"kind": "volcano", "text": "The mountain is erupting!", "tribe": -1, "until": time + 10.0}
        cue("volcano", volcano.x, volcano.y)
        # forests near the peak burn; whoever is close runs
        for nd in nodes:
            if (nd.t == WOOD or nd.t == FOOD) and Vector2(float(nd.x) - volcano.x, float(nd.z) - volcano.y).length() < 13.0:
                nd.amt = 0.0
        nodes_dirty = true
        for t in tribes:
            if alive_in(t.id).is_empty():
                continue
            if Vector2(float(t.cx) - volcano.x, float(t.cz) - volcano.y).length() < 16.0:
                _migrate(t, "the volcano")
            else:
                _announce(t, "disaster", "The mountain erupts", "Fire and ash pour from the peak. The forests near it are burning.", null)
        for q in people:
            if q.alive and Vector2(q.x - volcano.x, q.z - volcano.y).length() < 20.0:
                q.fear = 1.0
    else:
        quake_t = time
        log_event("Earthquake! The ground shakes and homes fall.", -1)
        chron("disaster", "An earthquake shook the island.", -1.0, -1.0, -1)
        omen = {"kind": "quake", "text": "Earthquake! Homes are falling.", "tribe": -1, "until": time + 8.0}
        cue("quake")
        for t in tribes:
            if alive_in(t.id).is_empty():
                continue
            var lost := 0
            if int(t.huts) > 2 and not t.tech.has("walls"):
                lost = mini(2, int(t.huts) - 2)
                t.huts = int(t.huts) - lost
                for i in lost:
                    t.hut_pos.pop_back()
            for q in alive_in(t.id):
                q.fear = minf(1.0, q.fear + 0.6)
            if lost > 0:
                log_event("The %s lost %d homes in the earthquake." % [short_name(t.id), lost], t.id)
                _announce(t, "disaster", "Earthquake", "The ground shook and %d homes fell. They will rebuild." % lost, null)
        huts_dirty = true


func _disasters_step(dt: float) -> void:
    if time < flood_until:
        var f := (time - flood_t0) / (flood_until - flood_t0)
        flood_level = 1.4 * sin(PI * clampf(f, 0.0, 1.0))
        for nd in nodes:
            if nd.t != FISH and height_at(float(nd.x), float(nd.z)) < flood_level and float(nd.amt) > 0.0:
                nd.amt = 0.0
                nodes_dirty = true
        for q in people:
            if q.alive and height_at(q.x, q.z) < flood_level + 0.3:
                q.fear = minf(1.0, q.fear + 0.5 * dt)
        if flood_tribe >= 0:
            var t: Dictionary = tribes[flood_tribe]
            if height_at(float(t.cx), float(t.cz)) < flood_level + 0.2 and not alive_in(t.id).is_empty():
                _migrate(t, "the flood")
                flood_tribe = -1
    elif flood_level > 0.0:
        flood_level = 0.0


func _migrate(t: Dictionary, why: String) -> void:
    # the home is lost: they choose higher, safer ground and start again
    var best := Vector2(float(t.cx), float(t.cz))
    var bs := -1e9
    for tries in 500:
        var x := rng.randf_range(6.0, W - 7.0)
        var z := rng.randf_range(6.0, W - 7.0)
        if not land(x, z):
            continue
        var h := height_at(x, z)
        if h < 2.2 or biome_at(x, z) == B_SNOW or biome_at(x, z) == B_MOUNTAIN:
            continue
        if Vector2(x - float(t.cx), z - float(t.cz)).length() < 12.0:
            continue   # somewhere else: the old home is lost
        var sc := -Vector2(x - float(t.cx), z - float(t.cz)).length() * 0.3
        if volcano.x >= 0.0 and Vector2(x - volcano.x, z - volcano.y).length() < 20.0:
            sc -= 50.0
        for o in tribes:
            if o.id != t.id and Vector2(x - float(o.cx), z - float(o.cz)).length() < 20.0:
                sc -= 40.0
        sc += rng.randf()
        if sc > bs:
            bs = sc
            best = Vector2(x, z)
    ruins.append({"x": t.cx, "z": t.cz, "tribe": t.id})
    var from_x: float = t.cx
    var from_z: float = t.cz
    t.cx = best.x
    t.cz = best.y
    t.moved = int(t.moved) + 1
    t.huts = maxi(1, int(t.huts) / 2)
    t.hut_pos = []
    t.plots = []
    t.shrines = 0
    t.statues = []
    t.idol = false
    t.heat = {}
    for i in int(t.huts):
        t.hut_pos.append(_hut_spot(t))
    for q in alive_in(t.id):
        q.target = -1
        q.intent = 3
        q.think_t = TASK_T[3]
    huts_dirty = true
    log_event("Migration! %s drove the %s from their home. They carry what they can to higher ground." % [why.capitalize(), short_name(t.id)], t.id)
    chron("migration", "%s drove the %s to a new home." % [why.capitalize(), short_name(t.id)], from_x, from_z, t.id)
    _announce(t, "migration", "A new home", "%s took their camp. They saved half their homes and are rebuilding on higher ground." % why.capitalize(), null)


# ================================================================ war: raids by land and sea, defenders, wounds, loot
var raids: Array = []          # {id, from, to, ids, state, tx, tz, sea, lx, lz, t0, n0, loot, by_player, dead, fell}
var _raid_n := 0
var war_seen := {}             # for the tests: what happened in battle


func weapon(t: Dictionary) -> float:
    return (1.0 + (0.35 if t.tech.has("spears") else 0.0) + (0.3 if t.tech.has("metal") else 0.0)) * (1.0 + 0.10 * Strategy.levels(t,"barracks"))


func raid_of(pp: Person) -> Dictionary:
    for r in raids:
        if int(r.id) == pp.war:
            return r
    return {}


func can_reach(a: Dictionary, b: Dictionary) -> bool:
    return int(a.get("isle_id", 0)) == int(b.get("isle_id", 0)) or a.tech.has("boats")


func order_raid(target: int) -> String:
    # the player sends warriors against another people
    if chosen < 0:
        return "Choose your people first."
    var a: Dictionary = tribes[chosen]
    if target == chosen or target < 0 or target >= tribes.size():
        return "Tap another people's camp to send your warriors there."
    var b: Dictionary = tribes[target]
    if alive_in(target).is_empty():
        return "Nobody lives there any more."
    if not can_reach(a, b):
        return "The %s live across the sea. Your people need Boats to raid them." % short_name(target)
    for r in raids:
        if int(r.from) == chosen:
            return "Your warriors are already out."
    if time - float(a.get("war_t", -1e9)) < DAY * 0.4:
        return "Your people need time to recover before another raid."
    var treaty: bool = relation_of(chosen, target) >= 20.0
    var msg := start_raid(a, b, true)
    if msg != "" and treaty:
        _bond(a, b, -40.0)
        log_event("The %s broke their treaty with the %s." % [short_name(chosen), short_name(target)], chosen)
        msg += " You broke your treaty with them."
    return msg


func start_raid(a: Dictionary, b: Dictionary, by_player: bool) -> String:
    var pop := alive_in(a.id)
    var cand: Array = []
    for q in pop:
        if stage(q) == 3 and q.sick <= 0.0 and q.away <= 0.0 and q.war < 0 and q.hp > 0.6:
            cand.append(q)
    if cand.size() < 3:
        return "Too few fighters: at least three healthy adults are needed."
    cand.sort_custom(func(x, y): return x.bold > y.bold)
    var n := clampi(cand.size() / 2, 3, 7)
    var party: Array = cand.slice(0, n)
    _raid_n += 1
    var sea := int(a.get("isle_id", 0)) != int(b.get("isle_id", 0))
    var r := {"id": _raid_n, "from": a.id, "to": b.id, "ids": [], "state": "sail" if sea else "march", "tx": float(b.cx), "tz": float(b.cz),
        "sea": sea, "t0": time, "n0": n, "loot": [0.0, 0.0, 0.0], "by_player": by_player, "dead": 0, "fell": 0, "sx": float(a.cx), "sz": float(a.cz)}
    if sea:
        var landing := coast_point(int(b.get("isle_id", 0)), Vector2(float(a.cx), float(a.cz)))
        var start := coast_point(int(a.get("isle_id", 0)), landing)
        r["lx"] = landing.x
        r["lz"] = landing.y
        r["sx"] = start.x
        r["sz"] = start.y
        r["dur"] = DAY * 0.35 * clampf(start.distance_to(landing) / 80.0, 0.6, 1.6)
        expeditions.append({"tribe": a.id, "ids": [], "sx": start.x, "sz": start.y, "dx": landing.x, "dz": landing.y, "dest": -1, "t0": time, "dur": float(r.dur) * 2.0, "war": true})
    for q in party:
        q.war = int(r.id)
        q.target = -1
        r.ids.append(q.id)
        if sea:
            q.away = float(r.dur)
        mile(q, "raid%d" % r.id, "Went to war against the %s" % short_name(b.id))
    raids.append(r)
    a["war_t"] = time
    _bond(a, b, -12.0)
    b["raided"] = true
    war_seen["raids"] = int(war_seen.get("raids", 0)) + 1
    mind_cue("say", party[0].id, "\"%s!\" (to war)" % word(a, "danger"))
    log_event("War! %d warriors of the %s set out against the %s%s." % [n, short_name(a.id), short_name(b.id), " by canoe" if sea else ""], a.id)
    chron("war", "The %s raided the %s." % [short_name(a.id), short_name(b.id)], float(b.cx), float(b.cz), a.id)
    if chosen == b.id:
        _announce(b, "war", "Raiders are coming", "%d warriors of the %s are on their way%s. Your people will defend their homes. Lightning and blessings can turn a battle." % [n, short_name(a.id), " by sea" if sea else ""], null)
        omen = {"kind": "war", "text": "The %s are coming to raid your camp!" % short_name(a.id), "tribe": b.id, "until": time + 10.0}
    elif chosen == a.id:
        _announce(a, "war", "To war", "%d of your bravest set out against the %s%s." % [n, short_name(b.id), " by canoe" if sea else ""], party[0])
    cue("raid", float(a.cx), float(a.cz))
    return "%d warriors set out against the %s." % [n, short_name(b.id)]


func _soldier(pp: Person, dt: float, t: Dictionary) -> void:
    # a person at war: march, fight, loot, come home
    var r := raid_of(pp)
    if r.is_empty():
        pp.war = -1
        return
    pp.working = false
    var attacker: bool = int(r.from) == pp.tribe
    var st := String(r.state)
    if not attacker:
        # a defender: fight the nearest raider close to home, otherwise stand down
        var foe := _nearest_foe(pp, int(r.from), 12.0)
        if foe == null or st == "home":
            pp.war = -1
            return
        _close_and_strike(pp, foe, dt, t)
        return
    if st == "march" or st == "fight":
        var foe2 := _nearest_foe(pp, int(r.to), 9.0)
        if foe2 != null and Vector2(pp.x - float(r.tx), pp.z - float(r.tz)).length() < 16.0:
            r.state = "fight"
            _call_defenders(r)
            _close_and_strike(pp, foe2, dt, t)
            return
        var d := Vector2(float(r.tx) - pp.x, float(r.tz) - pp.z).length()
        if d > 1.8:
            pp.intent = 6
            _walk(pp, float(r.tx), float(r.tz), dt)
            pp.set_meta("marching", true)
            return
        # in the camp and nobody left to stop them: take what they can carry and burn a home
        if st == "fight" or st == "march":
            _plunder(r)
        return
    if st == "home":
        var hx: float = float(r.sx) if bool(r.sea) else float(t.cx)
        var hz: float = float(r.sz) if bool(r.sea) else float(t.cz)
        if Vector2(hx - pp.x, hz - pp.z).length() > 1.8:
            pp.intent = 3
            _walk(pp, hx, hz, dt)
            return
        _arrive_home(pp, r, t)


func _nearest_foe(pp: Person, foe_tribe: int, maxd: float) -> Person:
    var best: Person = null
    var bd := maxd
    for q in alive_in(foe_tribe):
        if stage(q) < 2 or q.away > 0.0:
            continue
        var d := Vector2(q.x - pp.x, q.z - pp.z).length()
        if d < bd:
            bd = d
            best = q
    return best


func _call_defenders(r: Dictionary) -> void:
    var b: Dictionary = tribes[int(r.to)]
    for q in alive_in(b.id):
        if stage(q) >= 3 and q.war < 0 and q.hp > 0.3 and Vector2(q.x - float(b.cx), q.z - float(b.cz)).length() < 18.0:
            q.war = int(r.id)
            q.target = -1
            mile(q, "defend%d" % int(r.id), "Defended home against the %s" % short_name(int(r.from)))


func _close_and_strike(pp: Person, foe: Person, dt: float, t: Dictionary) -> void:
    var d := Vector2(foe.x - pp.x, foe.z - pp.z).length()
    if d > 1.1:
        _walk(pp, foe.x, foe.z, dt)
        pp.set_meta("marching", true)
        return
    pp.set_meta("marching", false)
    pp.hd = atan2(foe.z - pp.z, foe.x - pp.x)
    pp.working = true
    pp.intent = 1
    var cd := float(pp.get_meta("strike", 0.0)) - dt
    if cd > 0.0:
        pp.set_meta("strike", cd)
        return
    pp.set_meta("strike", rng.randf_range(0.8, 1.2))
    var ft: Dictionary = tribes[foe.tribe]
    var dmg := 0.2 * weapon(t) * (0.75 + 0.5 * pp.bold) * rng.randf_range(0.7, 1.3) * (1.1 if pp.heir else 1.0)
    var defending_walls: bool = ft.tech.has("walls") and Vector2(foe.x - float(ft.cx), foe.z - float(ft.cz)).length() < 12.0
    if defending_walls:
        dmg *= 0.6
    _hurt(foe, dmg, pp)


func _hurt(q: Person, dmg: float, by: Person) -> void:
    q.hp -= dmg
    q.fear = minf(1.0, q.fear + 0.2)
    mind_cue("hit", q.id, "")
    cue("hit", q.x, q.z)
    war_seen["hits"] = int(war_seen.get("hits", 0)) + 1
    if q.hp > 0.0:
        return
    var r := raid_of(q)
    if rng.randf() < 0.45:
        mind_cue("fell", q.id, "Fell in battle")
        war_seen["fell"] = int(war_seen.get("fell", 0)) + 1
        if not r.is_empty():
            r.fell = int(r.fell) + 1
            if int(r.from) == q.tribe:
                r.dead = int(r.dead) + 1
        _die(q, "battle")
    else:
        # wounded: out of the fight, limping home
        q.hp = 0.15
        q.war = -1
        q.intent = 3
        q.target = -1
        q.energy = 0.2
        mind_cue("say", q.id, "Wounded!")
        mile(q, "wounded", "Was wounded in battle%s" % (" by %s" % by.name if by != null else ""))
        war_seen["wounded"] = int(war_seen.get("wounded", 0)) + 1
        if not r.is_empty() and int(r.from) == q.tribe:
            r.dead = int(r.dead) + 1


func _plunder(r: Dictionary) -> void:
    if String(r.state) == "home":
        return
    var a: Dictionary = tribes[int(r.from)]
    var b: Dictionary = tribes[int(r.to)]
    for k in 3:
        var took := float(b.stock[k]) * 0.35
        b.stock[k] = float(b.stock[k]) - took
        r.loot[k] = float(r.loot[k]) + took
    var burnt := 0
    if int(b.huts) > 1:
        b.huts = int(b.huts) - 1
        if b.hut_pos.size() > int(b.huts):
            b.hut_pos.pop_back()
        burnt = 1
        huts_dirty = true
    r.state = "home"
    r["won"] = true
    war_seen["plunder"] = int(war_seen.get("plunder", 0)) + 1
    log_event("The %s plundered the %s's camp: %d food, %d wood, %d stone%s." % [short_name(a.id), short_name(b.id), int(r.loot[0]), int(r.loot[1]), int(r.loot[2]), " and burned a home" if burnt > 0 else ""], b.id)
    chron("war", "The %s plundered the %s." % [short_name(a.id), short_name(b.id)], float(b.cx), float(b.cz), a.id)
    cue("raid", float(b.cx), float(b.cz))
    if chosen == b.id:
        _announce(b, "war", "Your camp was plundered", "The %s broke through: they took %d food and %s." % [short_name(a.id), int(r.loot[0]), "burned a home" if burnt > 0 else "much of your stores"], null)
    elif chosen == a.id:
        _announce(a, "war", "Victory", "Your warriors broke into the %s's camp and are coming home with %d food, %d wood and %d stone." % [short_name(b.id), int(r.loot[0]), int(r.loot[1]), int(r.loot[2])], null)


func _arrive_home(pp: Person, r: Dictionary, t: Dictionary) -> void:
    if bool(r.sea) and float(pp.get_meta("sailed_home", 0.0)) <= 0.0:
        # back in the canoe
        pp.set_meta("sailed_home", 1.0)
        pp.away = float(r.get("dur", DAY * 0.3))
        return
    pp.war = -1
    pp.set_meta("sailed_home", 0.0)
    pp.reward += 0.5 if r.get("won", false) else -0.2
    if not r.get("paid", false):
        r["paid"] = true
        for k in 3:
            t.stock[k] = float(t.stock[k]) + float(r.loot[k])


func _wars(dt: float) -> void:
    # the course of each raid, and new raids by the restless
    var keep: Array = []
    for r in raids:
        var a: Dictionary = tribes[int(r.from)]
        var b: Dictionary = tribes[int(r.to)]
        var alive := 0
        var out := 0
        for id in r.ids:
            var q := person_by_id(int(id))
            if q != null and q.alive and q.war == int(r.id):
                alive += 1
                if q.away <= 0.0:
                    out += 1
        if String(r.state) == "sail":
            if out > 0:
                r.state = "march"
        # too many fallen: retreat
        if (String(r.state) == "march" or String(r.state) == "fight") and alive <= int(r.n0) / 2 and int(r.dead) > 0:
            r.state = "home"
            r["won"] = false
            war_seen["repelled"] = int(war_seen.get("repelled", 0)) + 1
            log_event("The %s drove off the raiders of the %s!" % [short_name(b.id), short_name(a.id)], b.id)
            chron("war", "The %s drove off the %s's raiders." % [short_name(b.id), short_name(a.id)], float(b.cx), float(b.cz), b.id)
            b.insp = float(b.insp) + 10.0
            if chosen == b.id:
                _announce(b, "war", "Raiders driven off", "Your people stood together and drove the %s away. %d of the raiders fell." % [short_name(a.id), int(r.fell)], null)
            elif chosen == a.id:
                _announce(a, "war", "Defeat", "The %s fought back too hard. Your warriors are coming home without loot." % short_name(b.id), null)
        if alive == 0 and String(r.state) != "sail":
            continue
        if time - float(r.t0) > DAY * 3.0:
            for id in r.ids:
                var q2 := person_by_id(int(id))
                if q2 != null and q2.war == int(r.id):
                    q2.war = -1
            continue
        keep.append(r)
    raids = keep
    for q in people:
        if q.alive and q.war < 0 and q.hp < 1.0:
            q.hp = minf(1.0, q.hp + 0.01 * dt)


func _restless() -> void:
    # tribes with fighting in their blood raid the weak, the rich and those they hate
    for a in tribes:
        if a.id == chosen or ended:
            continue
        var pop := alive_in(a.id)
        if pop.size() < 6 or time < DAY * 2.0 or time - float(a.get("war_t", -1e9)) < DAY * 1.5:
            continue
        var busy := false
        for r in raids:
            if int(r.from) == a.id:
                busy = true
        if busy:
            continue
        var hungry: float = 2.0 if float(a.stock[FOOD]) < 6.0 else 1.0
        if rng.randf() > float(a.get("aggr", 0.3)) * 0.03 * hungry:
            continue
        var best: Dictionary = {}
        var bs := -1e9
        for b in tribes:
            if b.id == a.id or alive_in(b.id).is_empty() or not can_reach(a, b) or relation_of(a.id, b.id) >= 20.0:
                continue
            var sc := float(b.stock[FOOD]) * 0.5 - float(alive_in(b.id).size()) * 2.0 - relation_of(a.id, b.id) * 0.5
            if int(b.get("isle_id", 0)) != int(a.get("isle_id", 0)):
                sc -= 10.0
            if b.tech.has("walls"):
                sc -= 15.0
            sc += rng.randf() * 4.0
            if sc > bs:
                bs = sc
                best = b
        if not best.is_empty():
            start_raid(a, best, false)


# ================================================================ the god's hand: orders to people, and voyages you send
const ORDER_INTENT := {"food": 0, "wood": 1, "stone": 2, "home": 3, "rest": 5, "explore": 6}
const ORDER_WORDS := {"food": "gather food", "wood": "gather wood", "stone": "gather stone", "home": "go home", "rest": "rest",
    "explore": "explore", "goto": "go there"}
var trips: Array = []          # voyages the player sent: {id, tribe, ids, dest, sx, sz, lx, lz, pts, dur, t0, met}
var _trip_n := 0
var orders_seen := {}          # for the tests


func order(pp: Person, kind: String, x := -1.0, z := -1.0) -> String:
    # tell one person what to do; how much they trust you decides whether they listen
    if pp == null or not pp.alive:
        return ""
    if chosen >= 0 and pp.tribe != chosen:
        return "%s is not one of your people." % pp.name
    if stage(pp) < 1:
        return "%s is only a baby." % pp.name
    if pp.away > 0.0 or pp.trip >= 0:
        return "%s is away across the sea." % pp.name
    var t: Dictionary = tribes[pp.tribe]
    if float(t.belief) < -0.45 and rng.randf() < 0.6:
        mind_cue("doubt", pp.id, "Why should I?")
        return "%s ignores you: the %s doubt you. Win back their faith." % [pp.name, short_name(pp.tribe)]
    if pp.war >= 0 and kind != "home":
        return "%s is fighting." % pp.name
    if kind == "home" and pp.war >= 0:
        pp.war = -1
    pp.remove_meta("rts_role")
    pp.order = {"kind": kind, "x": x, "z": z, "until": time + (25.0 if kind == "goto" else 45.0), "t0": time}
    pp.target = -1
    pp.think_t = 0.0
    if ORDER_INTENT.has(kind):
        pp.intent = int(ORDER_INTENT[kind])
        pp.brain.suggest(pp.intent)
    mind_cue("say", pp.id, ["Yes!", "I will.", "Right away.", "As you say."][rng.randi() % 4])
    orders_seen[kind] = int(orders_seen.get(kind, 0)) + 1
    mile(pp, "order_" + kind, "Was asked by the god to %s" % ORDER_WORDS.get(kind, kind))
    return "%s will %s." % [pp.name, ORDER_WORDS.get(kind, kind)]


func order_all(kind: String, x := -1.0, z := -1.0) -> String:
    # call the whole tribe: home, or to one place
    if chosen < 0:
        return "Choose your people first."
    var n := 0
    for q in alive_in(chosen):
        if stage(q) >= 1 and q.away <= 0.0 and q.trip < 0:
            var jx := x + rng.randf_range(-2.0, 2.0) if x >= 0.0 else x
            var jz := z + rng.randf_range(-2.0, 2.0) if z >= 0.0 else z
            if order(q, kind, jx, jz).contains(" will "):
                n += 1
    return "%d of your people answer the call." % n if n > 0 else "Nobody answers."


func _obey(pp: Person, dt: float, t: Dictionary) -> bool:
    # an order in progress; true while it decides what the person does this moment
    if pp.order.is_empty():
        return false
    if time > float(pp.order.until):
        pp.reward += 0.25   # doing what the god asked feels right
        pp.belief = clampf(pp.belief + 0.03, -1.0, 1.0)
        pp.order = {}
        return false
    var k := String(pp.order.kind)
    if k == "goto":
        var gx := float(pp.order.x)
        var gz := float(pp.order.z)
        if Vector2(gx - pp.x, gz - pp.z).length() > 1.0:
            _walk(pp, gx, gz, dt)
        else:
            pp.working = false
        return true
    return false


func order_voyage(dest: int) -> String:
    # send a crew of your people to another island: they land, explore on foot, meet whoever lives there, and come back
    if chosen < 0:
        return "Choose your people first."
    var t: Dictionary = tribes[chosen]
    if dest < 0 or dest >= ISLANDS.size():
        return "Tap an island across the sea."
    if dest == int(t.get("isle_id", 0)):
        return "That is your own island. Tap one across the sea."
    for tr in trips:
        if int(tr.tribe) == chosen:
            return "Your canoe is already out."
    var raft: bool = not t.tech.has("boats")
    if raft and faith < 20.0:
        cue("deny")
        return "Without Boats your people would drown. Guide a raft across for 20 faith, or let them discover Boats."
    var cand: Array = []
    for q in alive_in(chosen):
        if stage(q) == 3 and q.sick <= 0.0 and q.away <= 0.0 and q.war < 0 and q.trip < 0:
            cand.append(q)
    if cand.size() < 2:
        return "Too few adults free to sail."
    cand.sort_custom(func(a, b): return a.bold + 0.05 * a.brain.nh > b.bold + 0.05 * b.brain.nh)
    var crew: Array = cand.slice(0, mini(3, cand.size()))
    if raft:
        faith -= 20.0
    _trip_n += 1
    var landing := coast_point(dest, Vector2(float(t.cx), float(t.cz)))
    var start := coast_point(int(t.get("isle_id", 0)), landing)
    var il: Array = ISLANDS[dest]
    var pts: Array = []
    for i in 4:
        var best := Vector2(float(il[0]), float(il[1]))
        for tries in 60:
            var a := rng.randf() * TAU
            var r := rng.randf_range(0.2, 0.7) * float(il[2])
            var p := Vector2(float(il[0]) + cos(a) * r, float(il[1]) + sin(a) * r)
            if land(p.x, p.y) and island_at(p.x, p.y) == dest:
                best = p
                break
        pts.append(best)
    var dur := DAY * (0.25 if t.tech.has("sailing") else 0.4) * clampf(start.distance_to(landing) / 80.0, 0.6, 1.6)
    var tr := {"id": _trip_n, "tribe": chosen, "ids": [], "dest": dest, "sx": start.x, "sz": start.y, "lx": landing.x, "lz": landing.y,
        "pts": pts, "dur": dur, "t0": time, "met": {}}
    for q in crew:
        q.trip = int(tr.id)
        q.order = {}
        q.away = dur
        q.set_meta("leg", 0)
        tr.ids.append(q.id)
        mile(q, "voyage%d" % tr.id, "Sailed for %s at the god's word" % il[3])
    trips.append(tr)
    expeditions.append({"tribe": chosen, "ids": [], "sx": start.x, "sz": start.y, "dx": landing.x, "dz": landing.y, "dest": -1, "t0": time, "dur": dur, "war": true})
    orders_seen["voyage"] = int(orders_seen.get("voyage", 0)) + 1
    log_event("%s leads a canoe of the %s to %s%s." % [crew[0].name, short_name(chosen), il[3], " on a raft you guide" if raft else ""], chosen)
    return "%s and %d others paddle for %s. Tap one of them and press Follow to go with them." % [crew[0].name, crew.size() - 1, il[3]]


func trip_of(pp: Person) -> Dictionary:
    for tr in trips:
        if int(tr.id) == pp.trip:
            return tr
    return {}


func _voyager(pp: Person, dt: float, t: Dictionary) -> void:
    # on foot on a far island: walk from place to place, meet the people there, then back to the canoe
    var tr := trip_of(pp)
    if tr.is_empty():
        pp.trip = -1
        return
    var leg := int(pp.get_meta("leg", 0))
    var pts: Array = tr.pts
    pp.intent = 6
    var dest := Vector2(float(tr.lx), float(tr.lz))
    if leg < pts.size():
        dest = pts[leg]
    var leg_t := float(pp.get_meta("leg_t", 0.0)) + dt
    pp.set_meta("leg_t", leg_t)
    var stuck: bool = leg_t > DAY * 0.2   # a bay or a cliff in the way: give up on that spot
    if Vector2(dest.x - pp.x, dest.y - pp.z).length() > 1.4 and not stuck:
        _walk(pp, dest.x, dest.y, dt)
    elif leg < pts.size():
        pp.set_meta("leg_t", 0.0)
        pp.set_meta("leg", leg + 1)
        mile(pp, "saw%d_%d" % [tr.id, leg], "Explored %s" % ISLANDS[int(tr.dest)][3])
        orders_seen["explored"] = int(orders_seen.get("explored", 0)) + 1
    else:
        # back at the canoe: sail home
        pp.set_meta("leg_t", 0.0)
        pp.away = float(tr.dur)
        pp.set_meta("homeward", true)
        return
    # whoever they come across
    for o in tribes:
        if o.id == t.id or int(o.get("isle_id", 0)) != int(tr.dest) or tr.met.has(o.id):
            continue
        for q in alive_in(o.id):
            if Vector2(q.x - pp.x, q.z - pp.z).length() < 4.0 or Vector2(float(o.cx) - pp.x, float(o.cz) - pp.z).length() < 9.0:
                tr.met[o.id] = true
                _contact(t, o, pp, q, int(tr.dest))
                break


func _contact(t: Dictionary, o: Dictionary, pp: Person, q: Person, dest: int) -> void:
    var words := _learn_words(pp, q)
    _learn_words(pp, q)
    _bond(t, o, 4.0)
    mind_cue("say", pp.id, "\"%s!\" (friend)" % word(t, "friend"))
    mind_cue("say", q.id, "\"%s?\"" % word(o, "friend"))
    if not t.has("seen_isles"):
        t["seen_isles"] = {}
    var first: bool = not t.seen_isles.has(dest)
    t.seen_isles[dest] = time
    if not t.has("met"):
        t["met"] = {}
    var new_people: bool = not t.met.has(o.id)
    t.met[o.id] = time
    orders_seen["contact"] = int(orders_seen.get("contact", 0)) + 1
    log_event("%s met the %s on %s%s." % [pp.name, short_name(o.id), ISLANDS[dest][3], (": " + words) if words != "" else ""], t.id)
    if new_people:
        chron("voyage", "%s of the %s met the %s on %s." % [pp.name, short_name(t.id), short_name(o.id), ISLANDS[dest][3]], pp.x, pp.z, t.id)
        _announce(t, "explore", "The %s" % short_name(o.id), "%s found the %s living on %s. %s %s" % [pp.name, o.name, ISLANDS[dest][3],
            ("They are known to be warlike." if float(o.get("aggr", 0.3)) > 0.6 else ("They seem peaceful." if float(o.get("aggr", 0.3)) < 0.25 else "They watch your people carefully.")),
            ("They already know a few of your words." if understanding(t.id, o.id) > 0.1 else "Not one word is the same.")], pp)


func _trips_step() -> void:
    var keep: Array = []
    for tr in trips:
        var any := false
        for id in tr.ids:
            var q := person_by_id(int(id))
            if q != null and q.alive and q.trip == int(tr.id):
                any = true
        if any and time - float(tr.t0) < DAY * 4.0:
            keep.append(tr)
        else:
            for id in tr.ids:
                var q2 := person_by_id(int(id))
                if q2 != null and q2.trip == int(tr.id):
                    q2.trip = -1
            if not tr.get("told", false):
                tr["told"] = true
                var t: Dictionary = tribes[int(tr.tribe)]
                log_event("The canoe is home from %s." % ISLANDS[int(tr.dest)][3], t.id)
    trips = keep
