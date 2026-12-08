extends SceneTree

var failures := 0

func check(ok, message):
    print("PASS " if ok else "FAIL ",message)
    if not ok:
        failures += 1

func _initialize():
    var sim = preload("res://scripts/sim.gd").new()
    sim.generate(12345)
    var a = sim.people[0]
    var b = sim.people[1]
    var c = sim._new_person(0,a,b)
    var lab = sim.word_lab
    lab.teach(a," Casa ",3,0)
    check(lab.recall(a,"CASA",0)==3 and lab.recall(b,"casa",0)==-1,"individual recall")
    check(lab.recall(a,"casa",a.retention)==3 and lab.recall(a,"casa",2*a.retention)==-1,"retention and forgetting")
    check(c.words.is_empty() and c.retention >= 45 and c.retention <= 240,"bounded inherited trait without inherited vocabulary")
    c.x=a.x
    c.z=a.z
    if not sim.people.has(c):
        sim.people.append(c)
    lab.sample(sim)
    check(lab.recall(c,"casa",0)==3,"nearby child learns")
    lab.teach(a,"casa",1,0)
    check(lab.recall(a,"casa",0)==-1,"ambiguous word")
    a.age=10
    sim.faith=50
    sim.bless_heir(a)
    var life=a.life
    sim.bless_heir(a)
    check(a.crowned_once and a.life==life and sim.faith==40,"one blessing per life")
    for i in 185:
        sim.time+=5
        lab.sample(sim)
    check(lab.frames.size()==180,"bounded history")
    sim.generate(12345)
    check(sim.word_lab.frames.is_empty(),"reset history")
    quit(failures)
