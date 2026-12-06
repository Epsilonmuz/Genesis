extends Node3D
## Genesis Tribes: a low-poly island where three tribes of learning people live, gather, build and discover.
## You are the guiding god: shape the land, send rain or lightning, and watch their brains learn.

const Sim := preload("res://scripts/sim.gd")
const BrainView := preload("res://scripts/brain_view.gd")

var sim = null
var speed := 1.0
var acc := 0.0
var cam: Camera3D
var target := Vector3(48, 0, 48)
var yaw := 0.7
var pitch := 0.95
var dist := 75.0
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var res_mm := {}            # resource type -> MultiMeshInstance3D
var foliage_mm: MultiMeshInstance3D
var people_nodes := {}      # id -> Node3D
var camp_nodes: Array = []  # per tribe: Node3D holding fire, totem and huts
var fire_lights: Array = []
var mats := {}
var sel_ring: MeshInstance3D
var sel_label: Label3D
var selected_id := -1
var tool := "select"
var follow := false
var res_timer := 0.0
var ui_timer := 0.0
var last_event_count := 0

# input state
var dragging := false
var rotating := false
var drag_moved := 0.0
var touches := {}
var pinch_d := 0.0
var pinch_a := 0.0

# ui
var lbl_day: Label
var tribe_lbls: Array = []
var feed: VBoxContainer
var top_panel: PanelContainer
var banner: Label
var banner_t := 0.0
var inspector: PanelContainer
var ins_name: Label
var ins_sub: Label
var ins_hunger: ProgressBar
var ins_energy: ProgressBar
var ins_text: Label
var ins_reader: Label
var brain_view
var tool_btns := {}
var speed_btns := {}


func _fit_ui() -> void:
    # keep the interface a readable size on any screen: a phone gets about 390 points across
    var root := get_tree().root
    var px := Vector2(root.size)
    if px.x < 2.0 or px.y < 2.0:
        return
    var sc := DisplayServer.screen_get_scale()
    if OS.has_feature("web"):
        sc = maxf(sc, float(JavaScriptBridge.eval("window.devicePixelRatio || 1", true)))
    if px.x < px.y:
        sc = maxf(sc, px.x / 420.0)  # portrait phone: about 400 points across
    sc = clampf(sc, 1.0, 4.0)
    sc = minf(sc, minf(px.x, px.y) / 370.0)
    sc = maxf(sc, 1.0)
    root.content_scale_size = Vector2i(int(px.x / sc), int(px.y / sc))
    if inspector != null:
        inspector.offset_left = -minf(400.0, px.x / sc - 20.0)
    print("ui scale %.2f for %dx%d" % [sc, int(px.x), int(px.y)])


func _ready() -> void:
    get_tree().root.size_changed.connect(_fit_ui)
    _fit_ui()
    sim = Sim.new()
    # an island number can be given in the page address (?seed=123) to share or replay a world
    var sd := int(Time.get_unix_time_from_system()) % 100000
    if OS.has_feature("web"):
        var q = JavaScriptBridge.eval("new URLSearchParams(location.search).get('seed') || ''", true)
        if q is String and String(q).is_valid_int():
            sd = int(q)
    sim.generate(sd)
    sim.time = Sim.DAY * 0.1  # begin in the early morning light
    print("island seed %d" % sd)
    _build_env()
    _build_terrain()
    _build_water()
    _build_resources()
    _build_camps()
    _build_selection()
    cam = Camera3D.new()
    cam.fov = 50.0
    cam.far = 800.0
    add_child(cam)
    target = Vector3(Sim.W / 2.0, 0, Sim.W / 2.0)
    _build_ui()
    _fit_ui()
    _update_camera(1.0)


# ---------------------------------------------------------------- world building
func _mat(key: String, col: Color, emit := 0.0) -> StandardMaterial3D:
    if mats.has(key):
        return mats[key]
    var m := StandardMaterial3D.new()
    m.albedo_color = col
    m.roughness = 0.9
    if emit > 0.0:
        m.emission_enabled = true
        m.emission = col
        m.emission_energy_multiplier = emit
    mats[key] = m
    return m


func _vc_mat() -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.vertex_color_use_as_albedo = true
    m.roughness = 0.95
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    return m


func _build_env() -> void:
    var we := WorldEnvironment.new()
    env = Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    sky_mat = ProceduralSkyMaterial.new()
    sky.sky_material = sky_mat
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.7
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.fog_enabled = true
    env.fog_light_color = Color(0.6, 0.75, 0.9)
    env.fog_density = 0.004
    env.glow_enabled = true
    env.glow_intensity = 0.7
    we.environment = env
    add_child(we)
    sun = DirectionalLight3D.new()
    sun.shadow_enabled = true
    sun.light_energy = 1.2
    add_child(sun)


func _biome_color(b: int, h: float, i: int) -> Color:
    var j := float((i * 2654435761) % 1000) / 1000.0 * 0.08 - 0.04
    var c := Color(0.94, 0.96, 1.0)
    if b == Sim.B_WATER:
        c = Color(0.55, 0.52, 0.38).darkened(clampf(-h * 2.5, 0.0, 0.7))
    elif b == Sim.B_BEACH:
        c = Color(0.93, 0.85, 0.6)
    elif b == Sim.B_GRASS:
        c = Color(0.46, 0.72, 0.3)
    elif b == Sim.B_FOREST:
        c = Color(0.24, 0.5, 0.24)
    elif b == Sim.B_HILLS:
        c = Color(0.56, 0.6, 0.38)
    elif b == Sim.B_MOUNTAIN:
        c = Color(0.5, 0.47, 0.46)
    return Color(clampf(c.r + j, 0, 1), clampf(c.g + j, 0, 1), clampf(c.b + j, 0, 1))


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
    var n := (b - a).cross(c - a).normalized()
    if n.y < 0.0:
        n = -n
    st.set_color(col)
    st.set_normal(n)
    st.add_vertex(a)
    st.set_color(col)
    st.set_normal(n)
    st.add_vertex(b)
    st.set_color(col)
    st.set_normal(n)
    st.add_vertex(c)


func _gv(x: int, z: int) -> Vector3:
    return Vector3(x + 0.5, sim.heights[z * Sim.W + x] * Sim.HS, z + 0.5)


func _build_terrain() -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for z in Sim.W - 1:
        for x in Sim.W - 1:
            var i: int = z * Sim.W + x
            var col := _biome_color(sim.biomes[i], sim.heights[i], i)
            var a := _gv(x, z)
            var b := _gv(x + 1, z)
            var c := _gv(x + 1, z + 1)
            var d := _gv(x, z + 1)
            _tri(st, a, b, c, col)
            _tri(st, a, c, d, col.darkened(0.04))
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    mi.material_override = _vc_mat()
    add_child(mi)


func _build_water() -> void:
    var pm := PlaneMesh.new()
    pm.size = Vector2(420, 420)
    pm.subdivide_width = 80
    pm.subdivide_depth = 80
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.03, 0.2, 0.34);
uniform vec3 shallow : source_color = vec3(0.12, 0.55, 0.62);
void vertex() {
    VERTEX.y += sin(VERTEX.x * 0.18 + TIME * 1.1) * 0.07 + cos(VERTEX.z * 0.14 + TIME * 0.8) * 0.07;
}
void fragment() {
    float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
    float ripple = sin(UV.x * 900.0 + TIME * 1.7) * sin(UV.y * 800.0 - TIME * 1.3) * 0.5 + 0.5;
    ALBEDO = mix(mix(deep, shallow, 0.35), vec3(0.75, 0.9, 1.0), f * 0.6) + ripple * 0.025;
    ALPHA = 0.8;
    ROUGHNESS = 0.06;
    SPECULAR = 0.7;
}
"""
    var sm := ShaderMaterial.new()
    sm.shader = sh
    pm.material = sm
    var mi := MeshInstance3D.new()
    mi.mesh = pm
    mi.position = Vector3(Sim.W / 2.0, 0.05, Sim.W / 2.0)
    add_child(mi)


func _mm(mesh: Mesh, col_mat := true) -> MultiMeshInstance3D:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = col_mat
    mm.mesh = mesh
    var mmi := MultiMeshInstance3D.new()
    mmi.multimesh = mm
    if col_mat:
        mmi.material_override = _vc_mat()
    add_child(mmi)
    return mmi


func _build_resources() -> void:
    var trunk := CylinderMesh.new()
    trunk.top_radius = 0.07
    trunk.bottom_radius = 0.12
    trunk.height = 0.9
    trunk.radial_segments = 6
    var cone := CylinderMesh.new()
    cone.top_radius = 0.0
    cone.bottom_radius = 0.6
    cone.height = 1.5
    cone.radial_segments = 7
    var bush := SphereMesh.new()
    bush.radius = 0.38
    bush.height = 0.55
    bush.radial_segments = 8
    bush.rings = 4
    var rock := SphereMesh.new()
    rock.radius = 0.4
    rock.height = 0.6
    rock.radial_segments = 5
    rock.rings = 3
    var ore := PrismMesh.new()
    ore.size = Vector3(0.35, 0.7, 0.35)
    var fish := CylinderMesh.new()
    fish.top_radius = 0.45
    fish.bottom_radius = 0.45
    fish.height = 0.04
    fish.radial_segments = 12
    res_mm[Sim.WOOD] = _mm(trunk)
    foliage_mm = _mm(cone)
    res_mm[Sim.FOOD] = _mm(bush)
    res_mm[Sim.STONE] = _mm(rock)
    res_mm[Sim.ORE] = _mm(ore)
    res_mm[Sim.FISH] = _mm(fish)
    _sync_resources()


func _sync_resources() -> void:
    var by := {Sim.FOOD: [], Sim.WOOD: [], Sim.STONE: [], Sim.ORE: [], Sim.FISH: []}
    for i in sim.nodes.size():
        var nd: Dictionary = sim.nodes[i]
        by[int(nd.t)].append(i)
    for t in by.keys():
        var list: Array = by[t]
        var mm: MultiMesh = res_mm[t].multimesh
        mm.instance_count = list.size()
        if t == Sim.WOOD:
            foliage_mm.multimesh.instance_count = list.size()
        for k in list.size():
            var nd: Dictionary = sim.nodes[list[k]]
            var full: float = clampf(float(nd.amt) / float(nd.max), 0.0, 1.0)
            var sc := 0.25 + 0.75 * full
            var h0: float = sim.height_at(nd.x, nd.z)
            var rot := float(list[k] % 17) * 0.37
            var bs := Basis(Vector3.UP, rot).scaled(Vector3(sc, sc, sc))
            var col: Color
            if t == Sim.WOOD:
                col = Color(0.42, 0.28, 0.16)
                mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, rot), Vector3(nd.x, h0 + 0.45, nd.z)))
                var g := 0.35 + float(list[k] % 7) * 0.03
                var fol := Color(0.15, g, 0.18) if full > 0.1 else Color(0.25, 0.2, 0.12)
                foliage_mm.multimesh.set_instance_transform(k, Transform3D(bs.scaled(Vector3(1, 1.0 + 0.2 * float(list[k] % 3), 1)), Vector3(nd.x, h0 + 0.9 + 0.75 * sc, nd.z)))
                foliage_mm.multimesh.set_instance_color(k, fol)
            elif t == Sim.FOOD:
                col = Color(0.75, 0.2, 0.35).lerp(Color(0.3, 0.45, 0.25), 1.0 - full)
                mm.set_instance_transform(k, Transform3D(bs, Vector3(nd.x, h0 + 0.2, nd.z)))
            elif t == Sim.STONE:
                col = Color(0.58, 0.58, 0.6)
                mm.set_instance_transform(k, Transform3D(bs.scaled(Vector3(1.2, 0.8, 1.0)), Vector3(nd.x, h0 + 0.15, nd.z)))
            elif t == Sim.ORE:
                col = Color(0.55, 0.35, 0.9)
                mm.set_instance_transform(k, Transform3D(bs, Vector3(nd.x, h0 + 0.3, nd.z)))
            else:
                col = Color(0.75, 0.95, 1.0, 0.8) if full > 0.2 else Color(0.5, 0.6, 0.7)
                mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(sc, 1, sc)), Vector3(nd.x, maxf(h0, 0.05) + 0.06, nd.z)))
            mm.set_instance_color(k, col)
    sim.nodes_dirty = false


func _build_camps() -> void:
    for t in sim.tribes:
        var root := Node3D.new()
        var h0: float = sim.height_at(t.cx, t.cz)
        root.position = Vector3(t.cx, h0, t.cz)
        add_child(root)
        camp_nodes.append(root)
        var col: Color = t.color
        # totem with the tribe's colour
        var pole := MeshInstance3D.new()
        var pm := CylinderMesh.new()
        pm.top_radius = 0.06
        pm.bottom_radius = 0.09
        pm.height = 2.6
        pole.mesh = pm
        pole.material_override = _mat("pole", Color(0.35, 0.24, 0.15))
        pole.position = Vector3(1.2, 1.3, 0)
        root.add_child(pole)
        var flag := MeshInstance3D.new()
        var fm := SphereMesh.new()
        fm.radius = 0.22
        fm.height = 0.44
        flag.mesh = fm
        flag.material_override = _mat("tribe%d" % t.id, col, 1.2)
        flag.position = Vector3(1.2, 2.7, 0)
        root.add_child(flag)
        # fire
        var fire := MeshInstance3D.new()
        var cm := CylinderMesh.new()
        cm.top_radius = 0.0
        cm.bottom_radius = 0.3
        cm.height = 0.6
        fire.mesh = cm
        fire.material_override = _mat("fire", Color(1.0, 0.55, 0.15), 3.0)
        fire.position = Vector3(0, 0.3, 0)
        root.add_child(fire)
        var light := OmniLight3D.new()
        light.light_color = Color(1.0, 0.6, 0.3)
        light.omni_range = 9.0
        light.light_energy = 1.0
        light.position = Vector3(0, 1.0, 0)
        root.add_child(light)
        fire_lights.append(light)
    _sync_huts()


func _sync_huts() -> void:
    for k in sim.tribes.size():
        var t: Dictionary = sim.tribes[k]
        var root: Node3D = camp_nodes[k]
        var have := 0
        for c in root.get_children():
            if String(c.name).begins_with("Hut"):
                have += 1
        for n in range(have, int(t.huts)):
            var hut := Node3D.new()
            hut.name = "Hut%d" % n
            var a := n * 2.4 + 0.6
            var r := 3.0 + 0.4 * (n % 3)
            var hx: float = t.cx + cos(a) * r
            var hz: float = t.cz + sin(a) * r
            hut.position = Vector3(cos(a) * r, sim.height_at(hx, hz) - root.position.y, sin(a) * r)
            var base := MeshInstance3D.new()
            var bm := CylinderMesh.new()
            bm.top_radius = 0.6
            bm.bottom_radius = 0.65
            bm.height = 0.7
            bm.radial_segments = 8
            base.mesh = bm
            base.material_override = _mat("hutwall", Color(0.78, 0.66, 0.46))
            base.position = Vector3(0, 0.35, 0)
            hut.add_child(base)
            var roof := MeshInstance3D.new()
            var rm := CylinderMesh.new()
            rm.top_radius = 0.0
            rm.bottom_radius = 0.95
            rm.height = 0.8
            rm.radial_segments = 8
            roof.mesh = rm
            roof.material_override = _mat("roof%d" % k, (t.color as Color).darkened(0.35))
            roof.position = Vector3(0, 1.1, 0)
            hut.add_child(roof)
            root.add_child(hut)
    sim.huts_dirty = false


func _build_selection() -> void:
    sel_ring = MeshInstance3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 0.42
    tm.outer_radius = 0.52
    sel_ring.mesh = tm
    sel_ring.material_override = _mat("sel", Color(1.0, 0.9, 0.5), 2.0)
    sel_ring.visible = false
    add_child(sel_ring)
    sel_label = Label3D.new()
    sel_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    sel_label.font_size = 40
    sel_label.pixel_size = 0.01
    sel_label.outline_size = 10
    sel_label.no_depth_test = true
    sel_label.visible = false
    add_child(sel_label)


func _person_node(pp) -> Node3D:
    var n := Node3D.new()
    var body := MeshInstance3D.new()
    var cm := CapsuleMesh.new()
    cm.radius = 0.16
    cm.height = 0.64
    cm.radial_segments = 8
    cm.rings = 2
    body.mesh = cm
    body.material_override = _mat("body%d" % pp.tribe, sim.tribes[pp.tribe].color, 0.15)
    body.position = Vector3(0, 0.34, 0)
    n.add_child(body)
    var head := MeshInstance3D.new()
    var hm := SphereMesh.new()
    hm.radius = 0.13
    hm.height = 0.26
    hm.radial_segments = 8
    hm.rings = 4
    head.mesh = hm
    head.material_override = _mat("skin%d" % (pp.id % 3), [Color(0.95, 0.78, 0.62), Color(0.72, 0.52, 0.36), Color(0.5, 0.34, 0.24)][pp.id % 3])
    head.position = Vector3(0, 0.78, 0)
    n.add_child(head)
    var carry := MeshInstance3D.new()
    var bx := BoxMesh.new()
    bx.size = Vector3(0.2, 0.2, 0.2)
    carry.mesh = bx
    carry.name = "Carry"
    carry.position = Vector3(0, 1.05, 0)
    carry.visible = false
    n.add_child(carry)
    n.position = Vector3(pp.x, sim.height_at(pp.x, pp.z), pp.z)
    n.scale = Vector3.ONE * 1.7
    add_child(n)
    return n


# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
    if speed > 0.0:
        acc += dt * speed
        var n := 0
        while acc >= 0.1 and n < 80:
            sim.step(0.1)
            acc -= 0.1
            n += 1
        if n >= 80:
            acc = 0.0
    _sync_people(dt)
    res_timer += dt
    if res_timer > 0.5 or sim.nodes_dirty:
        res_timer = 0.0
        _sync_resources()
    if sim.huts_dirty:
        _sync_huts()
    _day_night()
    if follow and selected_id >= 0:
        var pp = sim.person_by_id(selected_id)
        if pp != null and pp.alive:
            target = target.lerp(Vector3(pp.x, 0, pp.z), minf(1.0, dt * 3.0))
    _update_camera(dt)
    ui_timer += dt
    if ui_timer > 0.2:
        ui_timer = 0.0
        _update_ui()
    if banner_t > 0.0:
        banner_t -= dt
        banner.modulate.a = clampf(banner_t, 0.0, 1.0)


func _sync_people(dt: float) -> void:
    var seen := {}
    var tnow := Time.get_ticks_msec() / 1000.0
    for pp in sim.people:
        if not pp.alive:
            continue
        seen[pp.id] = true
        var n: Node3D
        if people_nodes.has(pp.id):
            n = people_nodes[pp.id]
        else:
            n = _person_node(pp)
            people_nodes[pp.id] = n
        var goal := Vector3(pp.x, sim.height_at(pp.x, pp.z), pp.z)
        var moved := n.position.distance_to(goal) > 0.01
        n.position = n.position.lerp(goal, minf(1.0, dt * 10.0))
        if moved:
            n.position.y += absf(sin(tnow * 10.0 + pp.id)) * 0.06
        n.rotation.y = -pp.hd + PI / 2.0
        var sc := 1.1 if pp.age < 3.0 else 1.7
        n.scale = Vector3(sc, sc, sc)
        var carry: MeshInstance3D = n.get_node("Carry")
        carry.visible = pp.carry_a > 0.0
        if carry.visible:
            carry.material_override = _mat("carry%d" % pp.carry_t, [Color(0.8, 0.2, 0.35), Color(0.45, 0.3, 0.15), Color(0.6, 0.6, 0.62), Color(0.55, 0.35, 0.9), Color(0.6, 0.85, 1.0)][clampi(pp.carry_t, 0, 4)])
    for id in people_nodes.keys():
        if not seen.has(id):
            people_nodes[id].queue_free()
            people_nodes.erase(id)
            if id == selected_id:
                selected_id = -1
    if selected_id >= 0 and people_nodes.has(selected_id):
        var n: Node3D = people_nodes[selected_id]
        sel_ring.visible = true
        sel_ring.position = n.position + Vector3(0, 0.05, 0)
        sel_label.visible = true
        sel_label.position = n.position + Vector3(0, 1.6, 0)
    else:
        sel_ring.visible = false
        sel_label.visible = false


func _day_night() -> void:
    var ph := fmod(sim.time / Sim.DAY, 1.0)
    var dayk := clampf(1.8 * sin(PI * (ph - 0.03) / 0.78), 0.0, 1.0)  # quick dawn, long bright day
    sun.light_energy = 0.12 + 1.15 * dayk
    sun.light_color = Color(0.55, 0.62, 1.0).lerp(Color(1.0, 0.93, 0.82), dayk)
    sun.rotation = Vector3(deg_to_rad(-12.0 - 58.0 * dayk), deg_to_rad(ph * 360.0), 0)
    sky_mat.sky_top_color = Color(0.02, 0.03, 0.1).lerp(Color(0.22, 0.45, 0.82), dayk)
    sky_mat.sky_horizon_color = Color(0.08, 0.08, 0.2).lerp(Color(0.72, 0.82, 0.92), dayk)
    sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
    sky_mat.ground_bottom_color = Color(0.02, 0.04, 0.08).lerp(Color(0.2, 0.3, 0.4), dayk)
    env.ambient_light_energy = 0.25 + 0.55 * dayk
    env.fog_light_color = Color(0.1, 0.12, 0.25).lerp(Color(0.62, 0.76, 0.9), dayk)
    for l in fire_lights:
        l.light_energy = 0.6 + 2.2 * (1.0 - dayk) + randf() * 0.15


func _update_camera(_dt: float) -> void:
    pitch = clampf(pitch, 0.35, 1.45)
    dist = clampf(dist, 10.0, 150.0)
    target.x = clampf(target.x, 0.0, Sim.W)
    target.z = clampf(target.z, 0.0, Sim.W)
    target.y = maxf(sim.height_at(target.x, target.z), 0.0)
    var off := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw)) * dist
    cam.position = target + off
    cam.look_at(target, Vector3.UP)


# ---------------------------------------------------------------- input
func _unhandled_input(ev: InputEvent) -> void:
    var mb := ev as InputEventMouseButton
    if mb != null:
        if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
            dist *= 0.9
        elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
            dist *= 1.1
        elif mb.button_index == MOUSE_BUTTON_LEFT:
            if mb.pressed:
                dragging = true
                drag_moved = 0.0
            else:
                if dragging and drag_moved < 12.0 and touches.size() < 2:
                    _tap(mb.position)
                dragging = false
        elif mb.button_index == MOUSE_BUTTON_RIGHT:
            rotating = mb.pressed
        return
    var mm := ev as InputEventMouseMotion
    if mm != null:
        if rotating:
            yaw -= mm.relative.x * 0.005
            pitch += mm.relative.y * 0.004
        elif dragging and touches.size() < 2:
            drag_moved += mm.relative.length()
            if drag_moved >= 12.0:
                _pan(mm.relative)
        return
    var tc := ev as InputEventScreenTouch
    if tc != null:
        if tc.pressed:
            touches[tc.index] = tc.position
        else:
            touches.erase(tc.index)
        if touches.size() == 2:
            var ps: Array = touches.values()
            pinch_d = (ps[0] as Vector2).distance_to(ps[1])
            pinch_a = ((ps[1] as Vector2) - (ps[0] as Vector2)).angle()
            dragging = false
        return
    var sd := ev as InputEventScreenDrag
    if sd != null:
        touches[sd.index] = sd.position
        if touches.size() == 2:
            var ps: Array = touches.values()
            var d := (ps[0] as Vector2).distance_to(ps[1])
            var a := ((ps[1] as Vector2) - (ps[0] as Vector2)).angle()
            if pinch_d > 0.0 and d > 0.0:
                dist *= pinch_d / d
            yaw -= wrapf(a - pinch_a, -PI, PI)
            pinch_d = d
            pinch_a = a
            dragging = false
        return
    var mg := ev as InputEventMagnifyGesture
    if mg != null:
        dist /= maxf(0.2, mg.factor)
        return
    var pg := ev as InputEventPanGesture
    if pg != null:
        _pan(-pg.delta * 8.0)


func _pan(rel: Vector2) -> void:
    var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
    var right := Vector3(cos(yaw), 0, -sin(yaw))
    target -= (right * rel.x - fwd * rel.y) * dist * 0.0022
    follow = false


func _pick(sp: Vector2) -> Vector3:
    var o := cam.project_ray_origin(sp)
    var d := cam.project_ray_normal(sp)
    var t := 0.0
    while t < 500.0:
        var p := o + d * t
        var inside := p.x > 0 and p.z > 0 and p.x < Sim.W and p.z < Sim.W
        var hh := maxf(sim.height_at(p.x, p.z), 0.0) if inside else 0.0
        if p.y <= hh:
            return p
        t += 0.35
    return Vector3(-1, -1, -1)


func _tap(sp: Vector2) -> void:
    var p := _pick(sp)
    if p.x < 0:
        return
    var best = null
    var bd := 2.2
    for pp in sim.people:
        if pp.alive:
            var d := Vector2(pp.x - p.x, pp.z - p.z).length()
            if d < bd:
                bd = d
                best = pp
    if tool == "select" or best != null and tool == "select":
        if best != null:
            _select(best.id)
        else:
            _select(-1)
        return
    var msg: String = sim.power(tool, p.x, p.z)
    if msg != "":
        _show_banner(msg)
    _ring_fx(p)


func _ring_fx(p: Vector3) -> void:
    var ring := MeshInstance3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 0.9
    tm.outer_radius = 1.05
    ring.mesh = tm
    ring.material_override = _mat("fx", Color(0.6, 0.95, 1.0), 2.5)
    ring.position = p + Vector3(0, 0.2, 0)
    add_child(ring)
    var tw := create_tween()
    tw.tween_property(ring, "scale", Vector3(4, 1, 4), 0.8)
    tw.parallel().tween_property(ring, "transparency", 1.0, 0.8)
    tw.tween_callback(ring.queue_free)


func _select(id: int) -> void:
    selected_id = id
    sim.watch_id = id
    sim.watch_x.clear()
    sim.watch_h.clear()
    brain_view.selected = -1
    ins_reader.text = "Tap a neuron (circle in the middle) to read what it responds to."
    inspector.visible = id >= 0
    if id < 0:
        follow = false
    _update_ui()


# ---------------------------------------------------------------- ui
func _panel_style(alpha := 0.82) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.04, 0.09, 0.14, alpha)
    sb.corner_radius_top_left = 14
    sb.corner_radius_top_right = 14
    sb.corner_radius_bottom_left = 14
    sb.corner_radius_bottom_right = 14
    sb.content_margin_left = 12
    sb.content_margin_right = 12
    sb.content_margin_top = 8
    sb.content_margin_bottom = 8
    sb.border_color = Color(0.3, 0.45, 0.55, 0.5)
    sb.border_width_bottom = 1
    sb.border_width_top = 1
    sb.border_width_left = 1
    sb.border_width_right = 1
    return sb


func _button(text: String, cb: Callable, toggle := false) -> Button:
    var b := Button.new()
    b.text = text
    b.toggle_mode = toggle
    b.custom_minimum_size = Vector2(64, 46)
    b.focus_mode = Control.FOCUS_NONE
    b.pressed.connect(cb)
    return b


func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var root := Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var th := Theme.new()
    th.default_font_size = 17
    root.theme = th
    layer.add_child(root)

    # top bar: day, tribes, speed
    var top := PanelContainer.new()
    top.add_theme_stylebox_override("panel", _panel_style())
    top.anchor_left = 0.0
    top.anchor_right = 1.0
    top.offset_left = 10
    top.offset_right = -10
    top.offset_top = 10
    root.add_child(top)
    top_panel = top
    # two rows so it fits a phone: day and speed on top, tribes wrapping below
    var topv := VBoxContainer.new()
    top.add_child(topv)
    var hb := HBoxContainer.new()
    hb.add_theme_constant_override("separation", 12)
    topv.add_child(hb)
    lbl_day = Label.new()
    lbl_day.add_theme_font_size_override("font_size", 16)
    hb.add_child(lbl_day)
    var flow := HFlowContainer.new()
    flow.add_theme_constant_override("h_separation", 22)
    topv.add_child(flow)
    for t in sim.tribes:
        var l := Label.new()
        l.add_theme_font_size_override("font_size", 15)
        l.add_theme_color_override("font_color", (t.color as Color).lightened(0.25))
        flow.add_child(l)
        tribe_lbls.append(l)
    var sp := Control.new()
    sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hb.add_child(sp)
    for s in [["II", 0.0], ["1x", 1.0], ["3x", 3.0], ["10x", 10.0]]:
        var v: float = s[1]
        var b := _button(s[0], func(): _set_speed(v), true)
        b.custom_minimum_size = Vector2(44, 40)
        hb.add_child(b)
        speed_btns[v] = b
    _set_speed(1.0)

    # event feed
    feed = VBoxContainer.new()
    feed.position = Vector2(14, 108)
    feed.custom_minimum_size = Vector2(320, 0)
    feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(feed)

    banner = Label.new()
    banner.anchor_left = 0.0
    banner.anchor_right = 1.0
    banner.offset_top = 150
    banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    banner.add_theme_font_size_override("font_size", 28)
    banner.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
    banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
    banner.add_theme_constant_override("outline_size", 8)
    banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
    banner.modulate.a = 0.0
    root.add_child(banner)

    # god tools
    var tools := PanelContainer.new()
    tools.add_theme_stylebox_override("panel", _panel_style())
    tools.anchor_left = 0.5
    tools.anchor_right = 0.5
    tools.anchor_top = 1.0
    tools.anchor_bottom = 1.0
    tools.grow_horizontal = Control.GROW_DIRECTION_BOTH
    tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
    tools.offset_bottom = -10
    root.add_child(tools)
    var tb := HBoxContainer.new()
    tb.add_theme_constant_override("separation", 4)
    tools.add_child(tb)
    for tl in [["Select", "select"], ["Berries", "food"], ["Forest", "forest"], ["Stone", "stone"], ["Rain", "rain"], ["Lightning", "lightning"]]:
        var id: String = tl[1]
        var b := _button(tl[0], func(): _set_tool(id), true)
        b.custom_minimum_size = Vector2(56, 52)
        b.add_theme_font_size_override("font_size", 14)
        tb.add_child(b)
        tool_btns[id] = b
    _set_tool("select")

    # inspector: a person's life and live brain
    inspector = PanelContainer.new()
    inspector.add_theme_stylebox_override("panel", _panel_style(0.88))
    inspector.anchor_left = 1.0
    inspector.anchor_right = 1.0
    inspector.anchor_bottom = 1.0
    inspector.offset_left = -400
    inspector.offset_right = -10
    inspector.offset_top = 120
    inspector.offset_bottom = -84
    inspector.visible = false
    root.add_child(inspector)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    inspector.add_child(scroll)
    var vb := VBoxContainer.new()
    vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    vb.add_theme_constant_override("separation", 6)
    scroll.add_child(vb)
    ins_name = Label.new()
    ins_name.add_theme_font_size_override("font_size", 26)
    vb.add_child(ins_name)
    ins_sub = Label.new()
    ins_sub.add_theme_color_override("font_color", Color(0.7, 0.8, 0.85))
    ins_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    vb.add_child(ins_sub)
    ins_hunger = _bar(vb, "Hunger", Color(1.0, 0.55, 0.45))
    ins_energy = _bar(vb, "Energy", Color(0.45, 0.9, 0.75))
    ins_text = Label.new()
    ins_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    ins_text.add_theme_font_size_override("font_size", 15)
    vb.add_child(ins_text)
    brain_view = BrainView.new()
    brain_view.sim = sim
    vb.add_child(brain_view)
    ins_reader = Label.new()
    ins_reader.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    ins_reader.add_theme_font_size_override("font_size", 14)
    ins_reader.add_theme_color_override("font_color", Color(0.75, 0.7, 1.0))
    vb.add_child(ins_reader)
    brain_view.neuron_read.connect(func(txt): ins_reader.text = txt)
    var row := HBoxContainer.new()
    vb.add_child(row)
    row.add_child(_button("Follow", func(): follow = not follow))
    row.add_child(_button("Bless", func(): _bless()))
    row.add_child(_button("Close", func(): _select(-1)))


func _bar(parent: Control, label: String, col: Color) -> ProgressBar:
    var hb := HBoxContainer.new()
    parent.add_child(hb)
    var l := Label.new()
    l.text = label
    l.custom_minimum_size = Vector2(80, 0)
    l.add_theme_font_size_override("font_size", 14)
    hb.add_child(l)
    var pb := ProgressBar.new()
    pb.max_value = 1.0
    pb.step = 0.01
    pb.show_percentage = false
    pb.custom_minimum_size = Vector2(220, 14)
    pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var fill := StyleBoxFlat.new()
    fill.bg_color = col
    fill.corner_radius_top_left = 6
    fill.corner_radius_top_right = 6
    fill.corner_radius_bottom_left = 6
    fill.corner_radius_bottom_right = 6
    pb.add_theme_stylebox_override("fill", fill)
    hb.add_child(pb)
    return pb


func _set_speed(v: float) -> void:
    speed = v
    for k in speed_btns.keys():
        speed_btns[k].button_pressed = is_equal_approx(float(k), v)


func _set_tool(id: String) -> void:
    tool = id
    for k in tool_btns.keys():
        tool_btns[k].button_pressed = k == id
    if id == "rain":
        _show_banner(sim.power("rain", 0, 0))
        tool = "select"
        tool_btns["rain"].button_pressed = false
        tool_btns["select"].button_pressed = true
    elif id != "select":
        _show_banner("Tap the island to use %s" % tool_btns[id].text)


func _bless() -> void:
    var pp = sim.person_by_id(selected_id)
    if pp != null:
        pp.hunger = 0.0
        pp.energy = 1.0
        pp.fear = 0.0
        _show_banner("%s feels blessed." % pp.name)


func _show_banner(text: String) -> void:
    banner.text = text
    banner_t = 3.5
    banner.modulate.a = 1.0


func _update_ui() -> void:
    var ph := fmod(sim.time / Sim.DAY, 1.0)
    var hr := int(fmod(ph * 24.0 + 6.0, 24.0))  # the island wakes at dawn, about 6:00
    lbl_day.text = "Day %d · %02d:00" % [sim.day(), hr]
    # keep the event feed and banner just below the top bar, whatever its height
    var below := top_panel.get_rect().end.y
    feed.position.y = below + 8.0
    banner.offset_top = below + 60.0
    if inspector != null:
        inspector.offset_top = below + 10.0
    # on a narrow screen the open inspector and the feed would overlap
    feed.visible = not (inspector.visible and get_viewport().get_visible_rect().size.x < 820.0)
    for k in sim.tribes.size():
        var t: Dictionary = sim.tribes[k]
        tribe_lbls[k].text = "%s %d  ·  food %d  wood %d  stone %d%s" % [sim.short_name(k), sim.alive_in(k).size(), int(t.stock[0]), int(t.stock[1]), int(t.stock[2]), ("  ·  " + str(t.tech.size()) + " ideas") if t.tech.size() > 0 else ""]
    # event feed: the latest five; new discoveries also show as a banner
    if sim.event_total != last_event_count:
        var fresh_n: int = mini(sim.event_total - last_event_count, sim.events.size())
        var newest: Array = sim.events.slice(sim.events.size() - fresh_n)
        for e in newest:
            if "discovered" in String(e.text):
                _show_banner(e.text)
        last_event_count = sim.event_total
        for c in feed.get_children():
            c.queue_free()
        for e in sim.events.slice(maxi(0, sim.events.size() - (5 if get_viewport().get_visible_rect().size.x > 600.0 else 3))):
            var l := Label.new()
            l.text = e.text
            l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            l.custom_minimum_size = Vector2(minf(560.0, get_viewport().get_visible_rect().size.x - 28.0), 0)
            l.add_theme_font_size_override("font_size", 14)
            var tk: int = e.tribe
            l.add_theme_color_override("font_color", (sim.tribes[tk].color as Color).lightened(0.35) if tk >= 0 else Color(0.85, 0.9, 0.95))
            l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
            l.add_theme_constant_override("outline_size", 5)
            feed.add_child(l)
    if selected_id < 0:
        return
    var pp = sim.person_by_id(selected_id)
    if pp == null or not pp.alive:
        _select(-1)
        return
    var t: Dictionary = sim.tribes[pp.tribe]
    ins_name.text = pp.name
    ins_name.add_theme_color_override("font_color", (t.color as Color).lightened(0.3))
    sel_label.text = pp.name
    ins_sub.text = "%s · %s · age %.1f · generation %d · %d children" % [t.name, "child" if pp.age < 3.0 else "adult", pp.age, pp.gen, pp.kids]
    ins_hunger.value = pp.hunger
    ins_energy.value = pp.energy
    var b = pp.brain
    var know := ", ".join(pp.discoveries) if pp.discoveries.size() > 0 else "nothing yet"
    ins_text.text = "Doing: %s%s\nSkills: forage %d%% · wood %d%% · stone %d%% · fishing %d%%\nBrain: %d memory neurons · curiosity %d%% · learning rate %.2f · culture %d%%\nLearned so far: %.1f (gold lines)   Discovered: %s" % [
        Sim.INTENTS[pp.intent], (" (carrying %.1f %s)" % [pp.carry_a, Sim.RES_NAMES[pp.carry_t]]) if pp.carry_a > 0.0 else "",
        int(pp.skills[0] * 100), int(pp.skills[1] * 100), int(pp.skills[2] * 100), int(pp.skills[3] * 100),
        b.memory_count(), int(b.cur * 100), b.lr, int(b.culture * 100), b.learned_total, know]
    brain_view.person = pp
