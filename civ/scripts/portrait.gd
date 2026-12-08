extends Control

var world

func _ready():
    custom_minimum_size.y=176
    mouse_filter=Control.MOUSE_FILTER_PASS

func face(id:int, center:Vector2, scale_factor:float):
    var sim=world.sim
    if not sim.lineage.has(id):
        return
    var life=sim.lineage[id]
    var p=sim.person_by_id(id)
    var g=life.appearance
    var tint=sim.tribes[life.tribe].color
    var skin=Color("#78402f").lerp(Color("#f5c491"),g.x)
    var hair=Color("#201827").lerp(Color("#a45b30"),g.y)
    var mood=p.mood if p!=null else 0.0
    var elder=p==null or sim.stage(p)>=4
    if elder:
        hair=hair.lerp(Color("#ddd5c8"),0.76)
    draw_set_transform(center,0,Vector2.ONE*scale_factor)
    draw_circle(Vector2.ZERO,46,tint.darkened(0.67))
    draw_arc(Vector2.ZERO,46,0,TAU,60,tint,2,true)
    draw_colored_polygon(PackedVector2Array([Vector2(-31,31),Vector2(0,13),Vector2(31,31),Vector2(0,44)]),tint)
    draw_circle(Vector2.ZERO,27,skin)
    draw_arc(Vector2(0,-3),23,PI,TAU,30,hair,12,true)
    for i in 6:
        draw_circle(Vector2(-20+8*i,-16-abs(sin(i+g.z))*6),8+4*g.y,hair)
    for sign_x in [-1,1]:
        var eye=Vector2(sign_x*(8+g.z*5),1)
        draw_circle(eye,4,Color.WHITE)
        draw_circle(eye,2.8,Color("#241c26"))
        draw_line(eye+Vector2(-5,-7-sign_x*mood*3),eye+Vector2(5,-7+sign_x*mood*3),hair,2,true)
        if elder:
            draw_line(eye+Vector2(-3,6),eye+Vector2(4,7),skin.darkened(0.27),1,true)
    draw_polyline(PackedVector2Array([Vector2(-8,15-mood*7),Vector2(0,16),Vector2(8,15-mood*7)]),Color("#572728"),2,true)
    if p!=null and p.heir:
        draw_colored_polygon(PackedVector2Array([Vector2(-16,-30),Vector2(-20,-48),Vector2(-6,-40),Vector2(0,-54),Vector2(7,-40),Vector2(20,-48),Vector2(16,-30)]),Color.GOLD)
    draw_string(ThemeDB.fallback_font,Vector2(-74,67),life.name+(" †" if not life.alive else ""),HORIZONTAL_ALIGNMENT_CENTER,148,17,Color.WHITE)
    draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _draw():
    var p=world.sim.person_by_id(world.selected_id)
    if p==null:
        return
    draw_rect(Rect2(Vector2.ZERO,size),Color("#101f32"))
    var c=Vector2(size.x*0.5,95)
    for pair in [[p.mom,-1],[p.dad,1]]:
        if pair[0]>=0:
            var pos=Vector2(c.x+pair[1]*size.x*0.34,48)
            draw_line(c,pos,Color("#8aafbb"),2,true)
            face(pair[0],pos,0.76)
    face(p.id,c,1.0)

func _gui_input(event):
    if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
        return
    var p=world.sim.person_by_id(world.selected_id)
    if p==null:
        return
    for pair in [[p.mom,-1],[p.dad,1]]:
        var pos=Vector2(size.x*0.5+pair[1]*size.x*0.34,48)
        if pair[0]>=0 and event.position.distance_to(pos)<44:
            var parent=world.sim.person_by_id(pair[0])
            if parent!=null and parent.alive:
                world._select(parent.id)
            else:
                var life=world.sim.lineage[pair[0]]
                world._show_banner(life.name+" · "+", ".join(life.deeds))
            accept_event()
            return
