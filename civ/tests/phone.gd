extends SceneTree

func _initialize():
    run.call_deferred()

func run():
    var game=load("res://main.tscn").instantiate()
    root.add_child(game)
    game.speed=0
    var ok=true
    for viewport_size in [Vector2i(390,844),Vector2i(430,932),Vector2i(1280,720)]:
        root.content_scale_size=viewport_size
        root.size=viewport_size
        for i in 4:
            await process_frame
        game._layout()
        for i in 4:
            await process_frame
        var width=game.ui_root.size.x
        print("Layout ",width," rightmost ",game.top_panel.get_rect().end.x)
        ok=ok and abs(width-minf(viewport_size.x,420) if viewport_size.x<viewport_size.y else width-viewport_size.x)<2
        for button in [game.btn_plan,game.btn_pause,game.btn_sound,game.btn_speed]:
            print(button.text,button.is_visible_in_tree(),button.get_global_rect())
            ok=ok and button.is_visible_in_tree() and button.get_global_rect().end.x<=width+1
    print("Phone controls ",ok)
    quit(0 if ok else 1)
