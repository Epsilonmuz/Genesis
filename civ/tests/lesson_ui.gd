extends SceneTree

func _initialize():
    run.call_deferred()

func run():
    var game = load("res://main.tscn").instantiate()
    root.add_child(game)
    await process_frame
    game.speed=0
    game.intro=false
    game.selected_id = game.sim.people[0].id
    game.inspector.show()
    game._tab(true)
    var panel = game.mind_box.get_child(-1)
    panel.entry.text="casa"
    panel.action.select(3)
    panel.teach()
    panel.mark()
    game.brain_view.selected=0
    game.sim.faith=50
    panel.speak()
    panel.cinema()
    game.sim.word_lab.sample(game.sim)
    panel._process(0.5)
    panel.chart.queue_redraw()
    await process_frame
    var ok = panel.probe()==3 and game.sim.people[0].intent==3 and game.follow and panel.detail.text.contains("casa") and panel.detail.text.contains("plastic")
    print("Lesson UI ",ok)
    game.queue_free()
    await process_frame
    quit(0 if ok else 1)
