extends RefCounted

var frames := []
var next_sample := 0.0

func key(raw: String) -> String:
    return raw.strip_edges().to_lower().left(32)

func teach(p, raw: String, action: int, now: float, source := "You") -> void:
    var w := key(raw)
    if w.is_empty() or action < 0 or action >= 7:
        return
    var m = p.words.get(w, {"scores": [0.,0.,0.,0.,0.,0.,0.], "at": now})
    for i in 7:
        m.scores[i] *= decay(p, now - m.at)
    m.scores[action] += 1.0
    m.at = now
    m.source = source
    p.words[w] = m

func decay(p, elapsed: float) -> float:
    return pow(0.5, maxf(0,elapsed) / p.retention)

func recall(p, raw: String, now: float) -> int:
    var m = p.words.get(key(raw))
    if m == null:
        return -1
    var best = m.scores.max()
    if m.scores.count(best) != 1 or best * decay(p,now-m.at) < 0.35:
        return -1
    return m.scores.find(best)

func share(teacher, pupil, now: float) -> void:
    for w in teacher.words:
        var k := recall(teacher,w,now)
        if k >= 0 and recall(pupil,w,now) != k:
            teach(pupil,w,k,now,teacher.name)
            return

func sample(sim) -> void:
    if sim.time < next_sample:
        return
    next_sample = sim.time + 5.0
    var dots := []
    var homes := []
    for t in sim.tribes:
        for h in t.hut_pos:
            homes.append(h)
    for p in sim.people:
        if not p.alive:
            continue
        dots.append(Vector3(p.x,p.z,p.tribe))
        for id in [p.mom,p.dad]:
            if id < 0:
                continue
            var parent = sim.person_by_id(id)
            if parent != null and parent.alive and not parent.words.is_empty() and Vector2(parent.x-p.x,parent.z-p.z).length() <= 4:
                share(parent,p,sim.time)
    frames.append({"at":sim.time,"dots":dots,"homes":homes})
    if frames.size() > 180:
        frames.pop_front()
