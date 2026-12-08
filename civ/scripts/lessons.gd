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
    if teacher.tribe==pupil.tribe:
        for tribe in teacher.translations:
            if not pupil.translations.has(tribe):
                pupil.translations[tribe]={}
            for concept in teacher.translations[tribe]:
                var heard=teacher.translations[tribe][concept]
                if pupil.translations[tribe].get(concept,"")!=heard:
                    pupil.translations[tribe][concept]=heard
                    break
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
    var nearby={}
    for p in sim.people:
        if not p.alive:
            continue
        dots.append(Vector3(p.x,p.z,p.tribe))
        # A successful action can acquire a local name. Keep inventions sparse.
        if p.last_reward>0.3 and not p.firsts.has("coined") and p.intent>=0 and p.intent<7:
            var syllables=sim.SYL[p.tribe]
            var coined=syllables[p.id%syllables.size()]+syllables[p.intent%syllables.size()]
            if not p.words.has(coined):
                teach(p,coined,p.intent,sim.time,p.name)
                p.firsts["coined"]=true
                sim.mile(p,"word_origin","Coined "+coined+" for "+sim.INTENTS[p.intent])
        var cell=Vector2i(floori(p.x/4),floori(p.z/4))
        for dx in range(-1,2):
            for dz in range(-1,2):
                var other=nearby.get(cell+Vector2i(dx,dz))
                if other==null or other.tribe!=p.tribe or Vector2(other.x-p.x,other.z-p.z).length()>4:
                    continue
                share(other,p,sim.time)
                share(p,other,sim.time)
        nearby[cell]=p
        for id in [p.mom,p.dad]:
            if id < 0:
                continue
            var parent = sim.person_by_id(id)
            if parent != null and parent.alive and not parent.words.is_empty() and Vector2(parent.x-p.x,parent.z-p.z).length() <= 4:
                share(parent,p,sim.time)
    frames.append({"at":sim.time,"dots":dots,"homes":homes})
    if frames.size() > 180:
        frames.pop_front()

# Segment unseen phrases using only this listener's remembered vocabulary.
# Prefer the fewest chunks, so a taught idiom overrides its component words.
func interpret(p, raw:String, now:float) -> Array:
    var tokens=raw.to_lower().replace(","," ").replace("."," ").split(" ",false)
    if tokens.is_empty() or tokens.size()>24:
        return []
    var paths={0:[]}
    for i in tokens.size():
        if not paths.has(i):
            continue
        for j in range(i+1,tokens.size()+1):
            var phrase=" ".join(tokens.slice(i,j))
            if phrase.length()>32:
                break
            var k=recall(p,phrase,now)
            if k<0:
                continue
            var candidate=paths[i]+[k]
            if not paths.has(j) or candidate.size()<paths[j].size():
                paths[j]=candidate
    return paths.get(tokens.size(),[])

func say(sim,p,raw:String) -> String:
    var actions=interpret(p,raw,sim.time)
    if actions.is_empty():
        return "Some words are unknown or ambiguous."
    var cost=actions.size()*sim.COST.whisper
    if sim.faith<cost:
        return "Need %d faith for the whole phrase." % cost
    var first=actions.pop_front()
    var result=sim.whisper(p,first)
    sim.faith-=actions.size()*sim.COST.whisper
    p.sequence=actions
    return result+"  %d more intentions queued." % actions.size()
