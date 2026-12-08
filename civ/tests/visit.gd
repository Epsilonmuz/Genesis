extends SceneTree

func _initialize():
    run.call_deferred()

func run():
    change_scene_to_file("res://main.tscn")
    for i in 6:
        await process_frame
    var game=current_scene
    game.sim.choose(0)
    game.speed=0
    game.archive.open()
    game.archive.sample()
    game.sim.faith=77
    game.sim.word_lab.teach(game.sim.people[0],"casa",3,game.sim.time)
    if not game.archive.save(game.sim,"user://test-only.bin"):
        quit(1)
        return
    var saved=game.archive.load_slot("user://test-only.bin")
    if saved==null or saved.word_lab.recall(saved.people[0],"casa",saved.time)!=3:
        quit(1)
        return
    game.archive.visit()
    for i in 8:
        await process_frame
    var past=current_scene
    if past==game or past.speed!=0 or past.sim.faith==77 or past.people_nodes.is_empty():
        quit(1)
        return
    past.archive.open()
    past.archive.back()
    for i in 8:
        await process_frame
    var live=current_scene
    var ok=live.sim.faith==77 and not has_meta("present") and live.archive.timeline.size()>0
    print("3D visit and return ",ok)
    quit(0 if ok else 1)
