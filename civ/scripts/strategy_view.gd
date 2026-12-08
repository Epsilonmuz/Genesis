extends RefCounted
const Rules = preload("res://scripts/strategy_rules.gd")
const GOLD = Color(1.0,0.83,0.45)
const GREEN = Color(0.4,0.94,0.63)
const RED = Color(1.0,0.36,0.3)
const STONE = Color(0.69,0.64,0.54)
const WOOD = Color(0.36,0.22,0.12)
const BLUE = Color(0.24,0.64,0.86)
var host
var panel: PanelContainer
var body: VBoxContainer
var status: Label
var resources: Label
var command: Button
var group: Dictionary={}
var page := "build"
var mode := ""
var pending := ""
var preview: Node3D
var preview_mat: StandardMaterial3D
var point := Vector3(-1,-1,-1)
var models := {}
var visual_root: Node3D
var marks := {}
var due := 0.0
var focused := -1
var selected_tribe := -1

func setup(h) -> void:
    host=h
    visual_root=Node3D.new()
    host.add_child(visual_root)
    var row := HBoxContainer.new()
    host.top_panel.get_child(0).add_child(row)
    resources=host._label("Choose your tribe",13,GOLD)
    resources.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    resources.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    resources.clip_text=true
    row.add_child(resources)
    command=host._button("Command",toggle)
    command.custom_minimum_size=Vector2(82,36)
    row.add_child(command)
    panel=PanelContainer.new()
    panel.add_theme_stylebox_override("panel",host._panel_style(0.97,16,GOLD))
    host.ui_root.add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.offset_left=10
    panel.offset_right=-10
    panel.offset_top=10
    panel.offset_bottom=-10
    var wrap:=VBoxContainer.new()
    wrap.add_theme_constant_override("separation",8)
    panel.add_child(wrap)
    var header:=HBoxContainer.new()
    wrap.add_child(header)
    var title: Label=host._label("COMMAND CENTER",20,GOLD)
    title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    header.add_child(title)
    header.add_child(host._button("Close",toggle))
    status=host._label("",14,GREEN)
    status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    wrap.add_child(status)
    var tabs:=HFlowContainer.new()
    wrap.add_child(tabs)
    for item in [["build","Build"],["workers","Workers"],["sites","Landmarks"]]:
        tabs.add_child(host._button(item[1],open_page.bind(item[0])))
    var scroll:=ScrollContainer.new()
    scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    wrap.add_child(scroll)
    body=VBoxContainer.new()
    body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation",7)
    scroll.add_child(body)
    panel.hide()
    preview=Node3D.new()
    host.add_child(preview)
    var ghost:=BoxMesh.new()
    ghost.size=Vector3(3.3,0.18,3.3)
    var m:=MeshInstance3D.new()
    m.mesh=ghost
    preview_mat=StandardMaterial3D.new()
    preview_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    preview_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    m.material_override=preview_mat
    preview.add_child(m)
    preview.hide()

func historical() -> bool:
    return host.get_tree().has_meta("present")

func toggle() -> void:
    if mode!="":
        cancel()
        host._show_banner("Command cancelled.")
        return
    panel.visible=not panel.visible
    if panel.visible:
        host.divine.cancel()
        host.divine.panel.hide()
        host.ui_root.move_child(panel,-1)
        rebuild()

func open_page(which: String) -> void:
    page=which
    rebuild()

func label(txt: String,col:=Color.WHITE,size:=14) -> Label:
    var l: Label=host._label(txt,size,col)
    l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    body.add_child(l)
    return l

func button(txt: String,cb: Callable,enabled:=true) -> Button:
    var b: Button=host._button(txt,cb)
    b.disabled=not enabled
    body.add_child(b)
    return b

func price_text(price: Array) -> String:
    return "%d wood · %d stone · %d ore · %d food" % [price[1],price[2],price[3],price[0]]

func rebuild() -> void:
    for c in body.get_children():
        body.remove_child(c)
        c.queue_free()
    if host.sim.chosen<0:
        label("Choose your people first.",GOLD)
        return
    var t: Dictionary=host.sim.tribes[host.sim.chosen]
    if historical():
        label("Historical visit: strategy commands are disabled.",GOLD)
    match page:
        "build":
            label("BUILD YOUR SETTLEMENT",GOLD,19)
            label("Pay resources, pick a site, then assign workers. Foundations do not finish by themselves.")
            for kind in Rules.DEFS:
                var d: Dictionary=Rules.DEFS[kind]
                var reason:=Rules.requirement(t,kind,host.divine.data.claimed)
                label(d.name,GOLD,17)
                label(d.desc+"\n"+price_text(Rules.cost(kind)))
                if reason!="":
                    label(reason,RED)
                else:
                    button("Place "+String(d.name),arm.bind("place",kind),not historical() and Rules.affordable(t,Rules.cost(kind)) and Rules.sites(t).size()<Rules.MAX_SITES)
                body.add_child(HSeparator.new())
        "workers":
            label("WORKER GROUP",GOLD,19)
            label("Select individuals or tap people in the world. Roles persist until reassigned. People still eat, rest and learn.")
            var row:=HFlowContainer.new()
            body.add_child(row)
            for item in [["All",func(): select_all()],["Clear",clear_group],["Pick on map",func(): arm("group","")]]:
                row.add_child(host._button(item[0],item[1]))
            var actions:=HFlowContainer.new()
            body.add_child(actions)
            for role in Rules.ROLES:
                var b: Button=host._button(role.capitalize(),assign_group.bind(role))
                b.disabled=historical()
                actions.add_child(b)
            button("Move group to location",arm.bind("move",""),not historical())
            for p in host.sim.alive_in(t.id):
                if host.sim.stage(p)<1:
                    continue
                var b:=CheckButton.new()
                b.text=p.name+" · "+String(p.get_meta("rts_role","auto")).capitalize()+" · "+host.sim.stage_name(p)
                b.button_pressed=group.has(p.id)
                b.toggled.connect(group_toggle.bind(p.id))
                body.add_child(b)
        "sites":
            label("YOUR BUILDINGS & WONDERS",GOLD,19)
            label("Tap a structure to fly to it, inspect its progress, upgrade it or use its power.")
            button("Inspect in the world",arm.bind("inspect",""))
            for s in Rules.sites(t):
                var d: Dictionary=Rules.DEFS[s.kind]
                label("%s  ·  Level %d" % [d.name,s.level],GOLD,17)
                label(d.desc)
                button("View building",view_site.bind(int(s.id)))
                if int(s.target)>int(s.level):
                    var bar:=ProgressBar.new()
                    bar.max_value=float(s.need)
                    bar.value=float(s.work)
                    bar.show_percentage=true
                    bar.set_meta("rts_site",int(s.id))
                    body.add_child(bar)
                    label("Assign Builder workers to finish.",GREEN)
                elif int(s.level)<3:
                    var price:=Rules.cost(s.kind,int(s.level)+1)
                    label("Upgrade: "+price_text(price))
                    button("Upgrade to level "+str(int(s.level)+1),upgrade_site.bind(int(s.id)),not historical() and Rules.affordable(t,price))
                if int(s.level)>0:
                    if s.kind=="observatory":
                        label("Next scheduled omen check in %.0f simulated seconds. %s." % [maxf(0.0,host.sim._next_omen-host.sim._omen_t),host.sim.season_name()],BLUE)
                    elif s.kind=="gateway":
                        button("Open world gateway",open_gateway,not historical())
                    elif s.kind in ["wisdom","ancestors","discovery","life"]:
                        button("Activate · 5 faith",activate_site.bind(int(s.id)),not historical() and host.sim.faith>=5.0 and host.sim.time>=float(s.cooldown))
                body.add_child(HSeparator.new())
    update_status()

func clear_group() -> void:
    group.clear()
    rebuild()

func select_all() -> void:
    group.clear()
    if host.sim.chosen>=0:
        for p in host.sim.alive_in(host.sim.chosen):
            if host.sim.stage(p)>=1:
                group[p.id]=true
    rebuild()

func group_toggle(on: bool,id: int) -> void:
    if on:
        group[id]=true
    else:
        group.erase(id)
    update_status()

func assign_group(role: String) -> void:
    if historical():
        return
    var count:=0
    for id in group:
        if Rules.assign(host.sim,host.sim.person_by_id(id),role):
            count+=1
    host._show_banner("%d assigned to %s." % [count,role])
    host._haptic(20)
    rebuild()

func arm(which: String,kind: String) -> void:
    if historical() and which!="inspect":
        return
    if host.sim.chosen<0:
        return
    cancel()
    host.divine.cancel()
    host._set_tool("select")
    host.inspector.hide()
    mode=which
    pending=kind
    panel.hide()
    command.text="Done" if mode=="group" else "Cancel"
    match which:
        "place": host._show_banner("Tap to preview a foundation. Tap the same spot again to confirm.")
        "group": host._show_banner("Tap villagers to toggle selection. Press Done to assign roles.")
        "move": host._show_banner("Tap dry land on your island to move the group.")
        "inspect": host._show_banner("Tap one of your buildings.")
    host._haptic(10)

func cancel() -> void:
    var old:=mode
    mode=""
    pending=""
    point=Vector3(-1,-1,-1)
    if is_instance_valid(preview):
        preview.hide()
    if is_instance_valid(command):
        command.text="Command"
    if old=="group":
        page="workers"
        panel.show()
        rebuild()

func tap(sp: Vector2) -> bool:
    if mode=="":
        return false
    if host.tool!="select" or host.divine.mode!="":
        cancel()
        return false
    var sim=host.sim
    if mode=="group":
        var p=host._person_at_screen(sp)
        if p!=null and p.tribe==sim.chosen and sim.stage(p)>=1:
            group_toggle(not group.has(p.id),p.id)
            host._haptic(12)
        return true
    var pos: Vector3=host._pick(sp)
    if pos.x<0.0:
        return true
    var t: Dictionary=sim.tribes[sim.chosen]
    if mode=="place":
        var why:=Rules.placement(sim,t,pos.x,pos.z)
        if why=="" and point.x>=0 and Vector2(pos.x-point.x,pos.z-point.z).length()<1.5:
            var msg:=Rules.place(sim,pending,point.x,point.z,host.divine.data.claimed)
            if msg=="":
                host._ring_pulse(point,GOLD)
                host.audio.play("hut",-3.0)
                host._haptic(45)
                host._show_banner("Foundation placed. Assign Builder workers.")
                cancel()
                page="workers"
                panel.show()
                rebuild()
                sync_models()
                return true
            why=msg
        point=Vector3(pos.x,sim.height_at(pos.x,pos.z)+0.1,pos.z)
        preview.position=point
        preview_mat.albedo_color=Color(0.4,1,0.5,0.5) if why=="" else Color(1,0.2,0.15,0.5)
        preview.show()
        host._show_banner("Tap again to build." if why=="" else why)
        return true
    if mode=="move":
        if not sim.land(pos.x,pos.z) or sim.island_at(pos.x,pos.z)!=int(t.isle_id):
            host._show_banner("Choose dry land on your island.")
            return true
        var n:=0
        for id in group:
            var p=sim.person_by_id(id)
            if p!=null and p.alive and sim.island_at(p.x,p.z)==int(t.isle_id):
                var msg: String=sim.order(p,"goto",pos.x,pos.z)
                if msg.contains(" will "):
                    n+=1
        host._ring_pulse(pos,BLUE)
        host._show_banner("%d people answer." % n)
        cancel()
        return true
    if mode=="inspect":
        var best:=-1
        var dist:=4.0
        for s in Rules.sites(t):
            var d:=Vector2(pos.x-float(s.x),pos.z-float(s.z)).length()
            if d<dist:
                dist=d
                best=int(s.id)
        if best>=0:
            cancel()
            page="sites"
            panel.show()
            rebuild()
            view_site(best)
        return true
    return false

func view_site(id: int) -> void:
    var t: Dictionary=host.sim.tribes[host.sim.chosen]
    var s: Dictionary=Rules.sites(t)[id]
    host.target=Vector3(s.x,0,s.z)
    host.dist=13.0
    host.pitch=0.55
    host.follow=false
    host.intro=false
    panel.hide()
    host._show_banner("%s · Level %d · %s" % [Rules.DEFS[s.kind].name,s.level,Rules.DEFS[s.kind].desc])
    host._ring_pulse(Vector3(s.x,host.sim.height_at(s.x,s.z),s.z),GOLD)

func upgrade_site(id: int) -> void:
    if historical():
        return
    var msg:=Rules.upgrade(host.sim,host.sim.tribes[host.sim.chosen],id)
    host._show_banner("Upgrade commissioned. Assign Builder workers." if msg=="" else msg)
    rebuild()

func activate_site(id: int) -> void:
    if historical():
        return
    var t: Dictionary=host.sim.tribes[host.sim.chosen]
    var msg:=Rules.activate(host.sim,t,id)
    if msg=="":
        var s: Dictionary=Rules.sites(t)[id]
        var pos:=Vector3(float(s.x),host.sim.height_at(s.x,s.z),float(s.z))
        host._pillar_fx(pos,GOLD)
        host.audio.play("discover",-5.0)
        host._haptic(55)
        view_site(id)
    else:
        host._show_banner(msg)
    rebuild()

func open_gateway() -> void:
    panel.hide()
    host.divine.active_tab="worlds"
    host.divine.panel.show()
    host.ui_root.move_child(host.divine.panel,-1)
    host.divine.rebuild()

func update_status() -> void:
    if host.sim.chosen<0:
        resources.text="Choose your tribe"
        status.text=""
        return
    var t: Dictionary=host.sim.tribes[host.sim.chosen]
    resources.text="Food %d   Wood %d   Stone %d   Ore %d" % [int(t.stock[0]),int(t.stock[1]),int(t.stock[2]),int(t.stock[3])]
    status.text="%d villagers selected · %d structures · %s" % [group.size(),Rules.sites(t).size(),resources.text]

func mesh(parent: Node3D,shape: Mesh,col: Color,pos: Vector3,emission:=0.0) -> MeshInstance3D:
    var m:=MeshInstance3D.new()
    m.mesh=shape
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=col
    mat.roughness=0.75
    if emission>0.0:
        mat.emission_enabled=true
        mat.emission=col
        mat.emission_energy_multiplier=emission
    m.material_override=mat
    parent.add_child(m)
    m.position=pos
    return m

func block(parent: Node3D,size: Vector3,col: Color,pos: Vector3) -> MeshInstance3D:
    var b:=BoxMesh.new()
    b.size=size
    return mesh(parent,b,col,pos)

func column(parent: Node3D,r: float,h: float,col: Color,pos: Vector3) -> MeshInstance3D:
    var c:=CylinderMesh.new()
    c.top_radius=r
    c.bottom_radius=r*1.12
    c.height=h
    c.radial_segments=12
    return mesh(parent,c,col,pos)

func roof(parent: Node3D,size: Vector3,col: Color,pos: Vector3) -> void:
    var r:=PrismMesh.new()
    r.size=size
    mesh(parent,r,col,pos)

func make_structure(s: Dictionary,col: Color) -> Node3D:
    var root:=Node3D.new()
    visual_root.add_child(root)
    var base:=block(root,Vector3(3.5,0.28,3.5),STONE,Vector3(0,0.14,0))
    var upper:=Node3D.new()
    upper.name="Upper"
    root.add_child(upper)
    match String(s.kind):
        "farm":
            for i in 3:
                block(upper,Vector3(0.7,0.16,2.7),WOOD,Vector3(-1.0+i,0.3,0))
                for j in 3:
                    var leaf:=SphereMesh.new()
                    leaf.radius=0.25
                    leaf.height=0.5
                    mesh(upper,leaf,GREEN,Vector3(-1.0+i,0.55,-0.9+j*0.9))
        "lumber","quarry","workshop":
            for x in [-1.1,1.1]:
                for z in [-1.1,1.1]:
                    column(upper,0.14,1.9,WOOD,Vector3(x,1.2,z))
            roof(upper,Vector3(3,0.8,2.9),col,Vector3(0,2.5,0))
            for i in 3:
                block(upper,Vector3(0.55,0.4,1.3),WOOD if s.kind=="lumber" else STONE,Vector3(-0.9+i*0.9,0.5,0))
        "house","barracks":
            block(upper,Vector3(2.8,1.7,2.4),WOOD if s.kind=="house" else STONE,Vector3(0,1.1,0))
            roof(upper,Vector3(3.2,1.1,2.8),col,Vector3(0,2.3,0))
            block(upper,Vector3(0.7,1.1,0.12),Color(0.15,0.1,0.08),Vector3(0,0.83,1.22))
            if s.kind=="barracks":
                for x in [-1.3,1.3]:
                    column(upper,0.25,2.9,STONE,Vector3(x,1.7,0.9))
        "wisdom","ancestors":
            block(upper,Vector3(3.1,0.22,3.1),STONE,Vector3(0,0.39,0))
            for x in [-1.2,1.2]:
                for z in [-1.2,1.2]:
                    column(upper,0.22,2.4,STONE,Vector3(x,1.7,z))
            block(upper,Vector3(3.1,0.25,3.1),col,Vector3(0,3.0,0))
            roof(upper,Vector3(3.2,0.8,3.2),GOLD,Vector3(0,3.5,0))
            column(upper,0.48,0.9,GOLD,Vector3(0,0.95,0))
        "discovery","observatory":
            column(upper,1.0,3.3,STONE,Vector3(0,1.9,0))
            column(upper,1.35,0.35,col,Vector3(0,3.7,0))
            var ring:=TorusMesh.new()
            ring.inner_radius=0.65
            ring.outer_radius=0.8
            var rr:=mesh(upper,ring,GOLD,Vector3(0,4.2,0),0.6)
            rr.rotation.x=0.8
        "life":
            column(upper,1.4,0.35,STONE,Vector3(0,0.48,0))
            column(upper,1.2,0.12,BLUE,Vector3(0,0.72,0))
            column(upper,0.23,1.7,GOLD,Vector3(0,1.4,0))
            var orb:=SphereMesh.new()
            orb.radius=0.43
            orb.height=0.86
            mesh(upper,orb,BLUE,Vector3(0,2.4,0),0.9)
        "gateway":
            for x in [-1.15,1.15]:
                column(upper,0.3,3.0,STONE,Vector3(x,1.8,0))
            var ring:=TorusMesh.new()
            ring.inner_radius=1.0
            ring.outer_radius=1.25
            var rr:=mesh(upper,ring,BLUE,Vector3(0,2.1,0),1.0)
            rr.rotation.x=PI*0.5
    for i in range(1,int(s.level)):
        column(upper,0.17,0.45,GOLD,Vector3(-1.2+i*0.8,0.56,1.45))
    var tag:=Label3D.new()
    tag.name="Tag"
    tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    tag.font_size=24
    tag.pixel_size=0.009
    tag.modulate=GOLD
    root.add_child(tag)
    tag.position=Vector3(0,4.9,0)
    return root

func sync_models() -> void:
    for t in host.sim.tribes:
        for s in Rules.sites(t):
            var key:=str(t.id)+":"+str(s.id)
            var fresh:=not models.has(key)
            if fresh or int(models[key].level)!=int(s.level):
                if not fresh:
                    models[key].root.queue_free()
                var root:=make_structure(s,t.color)
                models[key]={"root":root,"level":int(s.level)}
                if not fresh and int(s.level)>0:
                    host._pillar_fx(Vector3(s.x,host.sim.height_at(s.x,s.z),s.z),GOLD)
                    if int(t.id)==host.sim.chosen:
                        host._toast(String(Rules.DEFS[s.kind].name)+" completed!",GOLD,true)
                        host._haptic(55)
            var root: Node3D=models[key].root
            root.position=Vector3(s.x,host.sim.height_at(s.x,s.z),s.z)
            var upper: Node3D=root.get_node("Upper")
            var tag: Label3D=root.get_node("Tag")
            var ratio:=clampf(float(s.work)/maxf(1.0,float(s.need)),0.0,1.0)
            if int(s.level)==0:
                upper.scale=Vector3(1,maxf(0.05,ratio),1)
            else:
                upper.scale=Vector3.ONE*(1.0+0.08*float(int(s.level)-1))
            tag.text=String(Rules.DEFS[s.kind].name)+"  "+("%d%%" % int(ratio*100) if s.target>s.level else "Lv."+str(s.level))

func sync_group() -> void:
    for id in group.keys():
        var p=host.sim.person_by_id(id)
        if p==null or not p.alive or p.tribe!=host.sim.chosen:
            group.erase(id)
            continue
        if not marks.has(id):
            var ring:=TorusMesh.new()
            ring.inner_radius=0.46
            ring.outer_radius=0.54
            marks[id]=mesh(visual_root,ring,GREEN,Vector3.ZERO,0.6)
        marks[id].position=Vector3(p.x,host.sim.height_at(p.x,p.z)+0.09,p.z)
    for id in marks.keys():
        if not group.has(id):
            marks[id].queue_free()
            marks.erase(id)

func tick(dt: float) -> void:
    if host.sim.chosen!=selected_tribe:
        selected_tribe=host.sim.chosen
        group.clear()
    if mode!="" and (host.tool!="select" or host.divine.mode!=""):
        cancel()
    sync_group()
    due-=dt
    if due>0.0:
        return
    due=0.25
    update_status()
    sync_models()
    refresh_progress()

func refresh_progress() -> void:
    if not panel.visible or page!="sites" or host.sim.chosen<0:
        return
    var sites: Array=Rules.sites(host.sim.tribes[host.sim.chosen])
    for child in body.get_children():
        if child is ProgressBar and child.has_meta("rts_site"):
            var id: int=child.get_meta("rts_site")
            if id>=0 and id<sites.size():
                child.value=float(sites[id].work)
                if int(sites[id].level)==int(sites[id].target):
                    rebuild()
                    return
