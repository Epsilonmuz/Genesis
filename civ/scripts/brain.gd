extends RefCounted
## A person's brain.
## Three layers of "knowing", each one inherited or learned differently:
##   instincts  wi  : inputs -> intents, genetic (evolves across generations)
##   network    w1,w2 with memory neurons (time constant tau), genetic
##   experience pl  : learned during life from rewards (policy gradient on eligibility traces);
##                    children inherit part of it from their parents (culture)

const NI := 16
const NH := 8
const NO := 7

const IN_NAMES := ["Hunger", "Tired", "Carrying", "Night", "Food near", "Wood near", "Stone near", "Home near",
    "Tribe needs food", "Tribe needs wood", "Tribe needs stone", "Age", "Fear", "Crowd", "Last reward", "Holds food"]
const OUT_NAMES := ["Forage", "Chop wood", "Mine", "Go home", "Eat", "Rest", "Explore"]

var wi := PackedFloat32Array()
var w1 := PackedFloat32Array()
var w2 := PackedFloat32Array()
var tau := PackedFloat32Array()
var pl := PackedFloat32Array()
var tr := PackedFloat32Array()
var lr := 0.06
var cur := 0.5
var culture := 0.5

var x := PackedFloat32Array()
var h := PackedFloat32Array()
var o := PackedFloat32Array()
var p := PackedFloat32Array()
var base := 0.0
var choice := -1
var learned_total := 0.0
var taught_total := 0.0     # how much the god's praise and scolding changed this brain


func _init() -> void:
    wi.resize(NI * NO)
    w1.resize((NI + 1) * NH)
    w2.resize((NH + 1) * NO)
    tau.resize(NH)
    pl.resize((NH + 1) * NO)
    tr.resize((NH + 1) * NO)
    x.resize(NI)
    h.resize(NH)
    o.resize(NO)
    p.resize(NO)
    for j in NH:
        tau[j] = 1.0


static func instinct(i: int, k: int) -> float:
    # what a newborn already "knows": hunger -> eat, carrying -> go home, tired or night -> rest ...
    var T := {
        "0,4": 2.2, "0,0": 0.8,
        "1,5": 2.0,
        "2,3": 1.8, "2,0": -0.9, "2,1": -0.9, "2,2": -0.9,
        "3,5": 1.2, "3,3": 0.4,
        "4,0": 0.6, "5,1": 0.5, "6,2": 0.4, "7,5": 0.2,
        "8,0": 1.2, "9,1": 1.0, "10,2": 0.8,
        "12,3": 1.5, "12,6": -0.8,
        "15,4": 0.6,
    }
    return float(T.get("%d,%d" % [i, k], 0.0))


func setup_random(rng: RandomNumberGenerator) -> void:
    for i in NI:
        for k in NO:
            wi[i * NO + k] = instinct(i, k) * rng.randf_range(0.6, 1.4) + rng.randfn(0.0, 0.25)
    for n in w1.size():
        w1[n] = rng.randfn(0.0, 0.5)
    for n in w2.size():
        w2[n] = rng.randfn(0.0, 0.3)
    for j in NH:
        tau[j] = 1.0 if rng.randf() < 0.5 else rng.randf_range(2.0, 6.0)
    lr = rng.randf_range(0.02, 0.12)
    cur = rng.randf()
    culture = rng.randf_range(0.2, 0.8)


func inherit(a, b, rng: RandomNumberGenerator, mut: float) -> void:
    # genes: each weight from one parent, sometimes mutated. experience: a share of both parents' learning (culture)
    for n in wi.size():
        wi[n] = _gene(a.wi[n], b.wi[n], rng, mut, 0.3)
    for n in w1.size():
        w1[n] = _gene(a.w1[n], b.w1[n], rng, mut, 0.4)
    for n in w2.size():
        w2[n] = _gene(a.w2[n], b.w2[n], rng, mut, 0.3)
    for j in NH:
        var t0: float = a.tau[j] if rng.randf() < 0.5 else b.tau[j]
        if rng.randf() < mut:
            t0 = clampf(t0 * (0.7 if rng.randf() < 0.5 else 1.4), 1.0, 10.0)
        tau[j] = t0
    lr = clampf(_gene(a.lr, b.lr, rng, mut, 0.02), 0.0, 0.3)
    cur = clampf(_gene(a.cur, b.cur, rng, mut, 0.1), 0.0, 1.0)
    culture = clampf(_gene(a.culture, b.culture, rng, mut, 0.1), 0.0, 1.0)
    for n in pl.size():
        pl[n] = (a.pl[n] + b.pl[n]) * 0.5 * culture


func _gene(va: float, vb: float, rng: RandomNumberGenerator, mut: float, size: float) -> float:
    var v := va if rng.randf() < 0.5 else vb
    if rng.randf() < mut:
        v += rng.randfn(0.0, size)
    return clampf(v, -5.0, 5.0)


func think(inp: PackedFloat32Array) -> void:
    for i in NI:
        x[i] = inp[i]
    for j in NH:
        var z := w1[NI * NH + j]
        for i in NI:
            z += w1[i * NH + j] * x[i]
        h[j] += (tanh(z) - h[j]) / maxf(1.0, tau[j])
    _policy()


func _policy() -> void:
    var temp := 0.45 + 0.8 * cur
    var mx := -1e9
    for k in NO:
        var v := w2[NH * NO + k] + pl[NH * NO + k]
        for i in NI:
            v += wi[i * NO + k] * x[i]
        for j in NH:
            v += (w2[j * NO + k] + pl[j * NO + k]) * h[j]
        o[k] = v
        mx = maxf(mx, v / temp)
    var sum := 0.0
    for k in NO:
        p[k] = exp(o[k] / temp - mx)
        sum += p[k]
    for k in NO:
        p[k] /= sum


func choose(rng: RandomNumberGenerator) -> int:
    var u := rng.randf()
    var acc := 0.0
    choice = NO - 1
    for k in NO:
        acc += p[k]
        if u <= acc:
            choice = k
            break
    _trace()
    return choice


func _trace() -> void:
    # eligibility traces: which hidden activity led to which choice
    for j in NH + 1:
        var hj := h[j] if j < NH else 1.0
        for k in NO:
            var g := (1.0 if k == choice else 0.0) - p[k]
            tr[j * NO + k] = 0.6 * tr[j * NO + k] + hj * g


func suggest(k: int) -> void:
    # a whispered idea: the person does k now, and later learns from how it turned out like any choice of their own
    choice = clampi(k, 0, NO - 1)
    _trace()


func train(r: float) -> float:
    # a direct lesson (praise r > 0, scolding r < 0) about the last choice, in the current situation.
    # It changes the learned weights the same way a reward does, but at once and strongly.
    if choice < 0:
        return 0.0
    var before := p[choice]
    for j in NH + 1:
        var hj := h[j] if j < NH else 1.0
        for k in NO:
            var g := (1.0 if k == choice else 0.0) - p[k]
            var d := 0.12 * r * hj * g
            pl[j * NO + k] = clampf(pl[j * NO + k] + d, -3.0, 3.0)
            taught_total += absf(d)
    _policy()
    return p[choice] - before


func learn(r: float) -> void:
    base += 0.05 * (r - base)
    var adv := r - base
    if absf(adv) < 0.0001 or lr <= 0.0:
        return
    for n in pl.size():
        var d := lr * adv * tr[n]
        pl[n] = clampf(pl[n] + d, -3.0, 3.0)
        learned_total += absf(d)


func memory_count() -> int:
    var c := 0
    for j in NH:
        if tau[j] > 1.5:
            c += 1
    return c


func to_dict() -> Dictionary:
    return {"wi": Array(wi), "w1": Array(w1), "w2": Array(w2), "tau": Array(tau), "pl": Array(pl), "lr": lr, "cur": cur, "culture": culture}


func from_dict(d: Dictionary) -> void:
    wi = PackedFloat32Array(d.get("wi", wi))
    w1 = PackedFloat32Array(d.get("w1", w1))
    w2 = PackedFloat32Array(d.get("w2", w2))
    tau = PackedFloat32Array(d.get("tau", tau))
    pl = PackedFloat32Array(d.get("pl", pl))
    lr = float(d.get("lr", lr))
    cur = float(d.get("cur", cur))
    culture = float(d.get("culture", culture))
