extends SceneTree
const Archive=preload("res://scripts/archive.gd")
func _initialize():
    var s=preload("res://scripts/sim.gd").new()
    s.generate(73)
    s.choose(0)
    for i in 120:
        s.step(0.1)
    s.word_lab.teach(s.people[0],"casa",3,s.time)
    var blob=Archive.capture(s)
    var r=Archive.restore(blob)
    if r==null or r.word_lab.recall(r.people[0],"casa",r.time)!=3 or r.rng.state!=s.rng.state:
        quit(1)
        return
    for i in 100:
        s.step(0.1)
        r.step(0.1)
    var ok=r.rng.state==s.rng.state and r.people[0].x==s.people[0].x and r.people[0].brain.pl==s.people[0].brain.pl and r.tribes==s.tribes
    print("Deterministic continuation ",ok," bytes ",blob.size())
    quit(0 if ok else 1)
