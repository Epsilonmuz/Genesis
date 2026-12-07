extends Node3D
## Genesis Tribes: a low-poly island where three tribes of learning people live, gather, build and discover.
## You are the guiding god: shape the land, send rain or lightning, and watch their brains learn.

const Sim := preload("res://scripts/sim.gd")
const BrainView := preload("res://scripts/brain_view.gd")
const Audio := preload("res://scripts/audio.gd")

var sim = null
var audio = null
var intro := true             # the camera drifts around the first tribe until you touch the screen
var work_t := 0.0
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
var lbl_faith: Label
var goal_btn: Button
var prayer_box: VBoxContainer
var whisper_box: HFlowContainer
var goals_panel: PanelContainer
var goals_list: VBoxContainer
var btn_pause: Button
var btn_speed: Button
var btn_sound: Button
var ins_lessons: Label
var prayer_sig := ""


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
    audio = Audio.new()
    add_child(audio)
    _build_env()
    _build_terrain()
    _build_water()
    _build_foam()
    _build_fx()
    _build_resources()
    _build_camps()
    _build_selection()
    cam = Camera3D.new()
    cam.fov = 50.0
    cam.far = 800.0
    add_child(cam)
    # open close to the first tribe so the people are visible from the start
    target = Vector3(sim.tribes[0].cx, 0, sim.tribes[0].cz)
    dist = 34.0
    pitch = 0.75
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
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_energy = 0.7
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.fog_enabled = true
    env.fog_light_color = Color(0.6, 0.75, 0.9)
    env.fog_density = 0.0025
    env.glow_enabled = true
    env.glow_intensity = 0.7
    env.adjustment_enabled = true
    env.adjustment_saturation = 1.2
    env.adjustment_contrast = 1.05
    we.environment = env
    add_child(we)
    sun = DirectionalLight3D.new()
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 140.0
    sun.light_energy = 1.2
    add_child(sun)


func _biome_color(b: int, h: float, i: int) -> Color:
    var j := float((i * 2654435761) % 1000) / 1000.0 * 0.08 - 0.04
    var c := Color(0.94, 0.96, 1.0)
    if b == Sim.B_WATER:
        # the sea floor fades from pale sand to deep blue-green with depth
        c = Color(0.62, 0.6, 0.45).lerp(Color(0.02, 0.16, 0.24), clampf(-h * 5.0, 0.0, 1.0))
    elif b == Sim.B_BEACH:
        c = Color(0.84, 0.75, 0.52)
    elif b == Sim.B_GRASS:
        c = Color(0.4, 0.62, 0.26)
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
uniform vec3 deep : source_color = vec3(0.01, 0.13, 0.26);
uniform vec3 shallow : source_color = vec3(0.05, 0.38, 0.5);
void vertex() {
    VERTEX.y += sin(VERTEX.x * 0.18 + TIME * 1.1) * 0.07 + cos(VERTEX.z * 0.14 + TIME * 0.8) * 0.07;
}
void fragment() {
    float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
    float ripple = sin(UV.x * 900.0 + TIME * 1.7) * sin(UV.y * 800.0 - TIME * 1.3) * 0.5 + 0.5;
    ALBEDO = mix(mix(deep, shallow, 0.4), vec3(0.6, 0.8, 0.95), f * 0.5) + ripple * 0.03;
    ALPHA = 0.72;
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


var sway_mats: Array = []


func _sway_mat(amount: float) -> ShaderMaterial:
    # leaves move in the wind; stronger when it rains
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
uniform float amount = 0.07;
uniform float wind = 1.0;
void vertex() {
    vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float h = VERTEX.y + 0.8;
    float s = sin(TIME * 1.4 * wind + wp.x * 0.35 + wp.z * 0.27) + 0.4 * sin(TIME * 3.1 + wp.z);
    VERTEX.x += s * amount * h * wind;
    VERTEX.z += s * amount * 0.6 * h * wind;
}
void fragment() {
    ALBEDO = COLOR.rgb;
    ROUGHNESS = 0.9;
}
"""
    var m := ShaderMaterial.new()
    m.shader = sh
    m.set_shader_parameter("amount", amount)
    sway_mats.append(m)
    return m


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
    foliage_mm.material_override = _sway_mat(0.07)
    res_mm[Sim.FOOD] = _mm(bush)
    res_mm[Sim.FOOD].material_override = _sway_mat(0.03)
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
        # fire pit: flames and smoke once the tribe has discovered fire
        _camp_fx(root, t.id)
        audio.add_fire(root.position + Vector3(0, 0.5, 0))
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
        _tech_buildings(k)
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


var pmesh := {}


func _pm(key: String, size: Vector3) -> Mesh:
    if pmesh.has(key):
        return pmesh[key]
    var m: Mesh
    if key.begins_with("sph"):
        var sm := SphereMesh.new()
        sm.radius = size.x
        sm.height = size.y
        sm.radial_segments = 8
        sm.rings = 4
        m = sm
    else:
        var bm := BoxMesh.new()
        bm.size = size
        m = bm
    pmesh[key] = m
    return m


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, nm := "") -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = mat
    mi.position = pos
    if nm != "":
        mi.name = nm
    parent.add_child(mi)
    return mi


func _pivot(parent: Node3D, nm: String, pos: Vector3) -> Node3D:
    var p := Node3D.new()
    p.name = nm
    p.position = pos
    parent.add_child(p)
    return p


func _person_node(pp) -> Node3D:
    # a small low-poly person: torso in the tribe's colour, head, hair, and arms and legs on pivots so they can walk and work
    var n := Node3D.new()
    var body := _pivot(n, "Body", Vector3.ZERO)
    var tc: Color = sim.tribes[pp.tribe].color
    var skin := _mat("skin%d" % (pp.id % 3), [Color(0.95, 0.78, 0.62), Color(0.72, 0.52, 0.36), Color(0.5, 0.34, 0.24)][pp.id % 3])
    var cloth := _mat("cloth%d" % pp.tribe, tc.darkened(0.1))
    var trous := _mat("trousers", Color(0.32, 0.24, 0.17))
    var hair := _mat("hair%d" % (pp.id % 4), [Color(0.12, 0.08, 0.05), Color(0.35, 0.2, 0.1), Color(0.75, 0.6, 0.3), Color(0.55, 0.55, 0.55)][pp.id % 4])
    _part(body, _pm("torso", Vector3(0.34, 0.4, 0.2)), cloth, Vector3(0, 0.62, 0))
    _part(body, _pm("sph_head", Vector3(0.14, 0.28, 0)), skin, Vector3(0, 0.97, 0))
    var hr := _part(body, _pm("sph_hair", Vector3(0.15, 0.3, 0)), hair, Vector3(0, 1.03, -0.02))
    hr.scale = Vector3(1.0, 0.62, 1.0)
    var al := _pivot(body, "ArmL", Vector3(-0.22, 0.8, 0))
    _part(al, _pm("arm", Vector3(0.09, 0.36, 0.09)), cloth, Vector3(0, -0.18, 0))
    var ar := _pivot(body, "ArmR", Vector3(0.22, 0.8, 0))
    _part(ar, _pm("arm", Vector3(0.09, 0.36, 0.09)), cloth, Vector3(0, -0.18, 0))
    var tool_n := _pivot(ar, "Tool", Vector3(0, -0.36, 0))
    _part(tool_n, _pm("stick", Vector3(0.04, 0.04, 0.5)), _mat("wood", Color(0.45, 0.3, 0.16)), Vector3(0, 0, 0.2))
    _part(tool_n, _pm("toolhead", Vector3(0.05, 0.16, 0.1)), _mat("iron", Color(0.55, 0.58, 0.62)), Vector3(0, 0.03, 0.44), "Head")
    tool_n.visible = false
    var ll := _pivot(body, "LegL", Vector3(-0.09, 0.42, 0))
    _part(ll, _pm("leg", Vector3(0.12, 0.42, 0.13)), trous, Vector3(0, -0.21, 0))
    var lr := _pivot(body, "LegR", Vector3(0.09, 0.42, 0))
    _part(lr, _pm("leg", Vector3(0.12, 0.42, 0.13)), trous, Vector3(0, -0.21, 0))
    var carry := _part(body, _pm("carry", Vector3(0.24, 0.2, 0.2)), skin, Vector3(0, 1.3, 0), "Carry")
    carry.visible = false
    var idea := Label3D.new()
    idea.name = "Idea"
    idea.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    idea.font_size = 44
    idea.pixel_size = 0.006
    idea.outline_size = 10
    idea.no_depth_test = true
    idea.modulate = Color(1.0, 0.88, 0.45)
    idea.position = Vector3(0, 1.75, 0)
    idea.visible = false
    n.add_child(idea)
    n.position = Vector3(pp.x, sim.height_at(pp.x, pp.z), pp.z)
    n.scale = Vector3.ONE * 1.5
    add_child(n)
    return n


func _animate(n: Node3D, pp, moved: bool, tnow: float) -> void:
    var body: Node3D = n.get_node("Body")
    var al: Node3D = body.get_node("ArmL")
    var ar: Node3D = body.get_node("ArmR")
    var ll: Node3D = body.get_node("LegL")
    var lr: Node3D = body.get_node("LegR")
    var tool_n: Node3D = ar.get_node("Tool")
    var ph := tnow * 9.0 + float(pp.id)
    var a_l := 0.0
    var a_r := 0.0
    var l_l := 0.0
    var l_r := 0.0
    var sit := 0.0
    tool_n.visible = (pp.intent == 1 or pp.intent == 2) and not moved
    if moved:
        var sw := sin(ph) * 0.65
        l_l = sw
        l_r = -sw
        a_l = -sw * 0.8
        a_r = sw * 0.8
    elif pp.working:
        if pp.intent == 1 or pp.intent == 2:
            # swing the axe or pick: raise forward, strike down
            var k := absf(sin(tnow * 5.0 + pp.id))
            a_r = -2.4 * k - 0.3
            a_l = -0.6 * k - 0.2
        else:
            a_l = -0.9 + 0.25 * sin(tnow * 6.0 + pp.id)
            a_r = -0.9 - 0.25 * sin(tnow * 6.0 + pp.id)
    elif pp.intent == 4:
        a_r = -2.0 - 0.3 * absf(sin(tnow * 4.0 + pp.id))
    elif pp.intent == 5:
        sit = 1.0
    else:
        a_l = 0.05 * sin(tnow * 1.5 + pp.id)
        a_r = -a_l
    if sit > 0.0:
        l_l = -1.45
        l_r = -1.45
        a_l = -0.3
        a_r = -0.3
    al.rotation.x = lerpf(al.rotation.x, a_l, 0.3)
    ar.rotation.x = lerpf(ar.rotation.x, a_r, 0.3)
    ll.rotation.x = lerpf(ll.rotation.x, l_l, 0.3)
    lr.rotation.x = lerpf(lr.rotation.x, l_r, 0.3)
    body.position.y = lerpf(body.position.y, -0.3 * sit + (absf(sin(ph)) * 0.04 if moved else 0.0), 0.3)
    var hd: MeshInstance3D = tool_n.get_node("Head")
    hd.scale = Vector3(1.0, 1.0, 1.0) if pp.intent == 1 else Vector3(1.0, 0.35, 3.0)
    var idea: Label3D = n.get_node("Idea")
    idea.visible = pp.whispered > 0.0
    if idea.visible:
        idea.text = Sim.INTENTS[pp.intent]


# ---------------------------------------------------------------- weather, sky and effects
var clouds: Array = []
var stars: MultiMeshInstance3D
var star_mat: StandardMaterial3D
var rain_fx: CPUParticles3D
var flash := 0.0
var beams: Array = []          # per tribe: prayer beam MeshInstance3D
var flames: Array = []         # per tribe: [fire particles, smoke particles, stone ring]
var built := {}                # "tribe:tech" -> true once its building is placed
var dayk_now := 1.0


func _build_fx() -> void:
    # drifting clouds that cast moving shadows
    var cm := _mat("cloud", Color(1, 1, 1))
    var crng := RandomNumberGenerator.new()
    crng.seed = 5
    for i in 9:
        var c := Node3D.new()
        for k in 5:
            var mi := MeshInstance3D.new()
            var sm := SphereMesh.new()
            sm.radius = crng.randf_range(2.0, 3.6)
            sm.height = sm.radius * 1.3
            sm.radial_segments = 7
            sm.rings = 4
            mi.mesh = sm
            mi.material_override = cm
            mi.position = Vector3(k * 2.6 - 5.0, crng.randf_range(-0.6, 0.8), crng.randf_range(-1.5, 1.5))
            c.add_child(mi)
        c.position = Vector3(crng.randf_range(-40, 136), crng.randf_range(30, 38), crng.randf_range(-20, 116))
        c.scale = Vector3.ONE * crng.randf_range(0.8, 1.4)
        add_child(c)
        clouds.append(c)
    # stars on a far dome, shown at night
    var qm := SphereMesh.new()
    qm.radius = 0.9
    qm.height = 1.8
    qm.radial_segments = 4
    qm.rings = 2
    stars = _mm(qm, false)
    star_mat = StandardMaterial3D.new()
    star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    star_mat.albedo_color = Color(1, 1, 1, 1)
    star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    stars.material_override = star_mat
    stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    stars.multimesh.instance_count = 260
    for i in 260:
        var u := crng.randf()
        var v := crng.randf_range(0.12, 1.0)
        var dir := Vector3(cos(u * TAU) * sqrt(1.0 - v * v), v, sin(u * TAU) * sqrt(1.0 - v * v))
        var sc := crng.randf_range(0.5, 1.4)
        stars.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc, sc)), Vector3(48, 0, 48) + dir * 330.0))
    # rain that follows the camera
    rain_fx = CPUParticles3D.new()
    var drop := BoxMesh.new()
    drop.size = Vector3(0.03, 0.7, 0.03)
    rain_fx.mesh = drop
    var rm := StandardMaterial3D.new()
    rm.albedo_color = Color(0.7, 0.8, 1.0, 0.45)
    rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    rain_fx.material_override = rm
    rain_fx.amount = 700
    rain_fx.lifetime = 1.2
    rain_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    rain_fx.emission_box_extents = Vector3(40, 1, 40)
    rain_fx.direction = Vector3(0.1, -1, 0)
    rain_fx.spread = 3.0
    rain_fx.initial_velocity_min = 24.0
    rain_fx.initial_velocity_max = 30.0
    rain_fx.gravity = Vector3(0, -10, 0)
    rain_fx.emitting = false
    rain_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(rain_fx)


func _build_foam() -> void:
    # a band of surf where the sea meets the land
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var n := 0
    for z in range(1, Sim.W - 1):
        for x in range(1, Sim.W - 1):
            var i: int = z * Sim.W + x
            if sim.biomes[i] != Sim.B_WATER:
                continue
            var coast := false
            for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
                if sim.biomes[(z + d[1]) * Sim.W + x + d[0]] != Sim.B_WATER:
                    coast = true
            if not coast:
                continue
            n += 1
            var ph := float((i * 7919) % 100) / 100.0
            var y := 0.12
            var corners := [Vector2(x, z), Vector2(x + 1, z), Vector2(x + 1, z + 1), Vector2(x, z + 1)]
            var vs: Array = []
            var cs: Array = []
            for cn in corners:
                # surf is strongest at corners that touch land and fades out to sea
                var cx: int = int((cn as Vector2).x)
                var cz: int = int((cn as Vector2).y)
                var touch := 0.0
                for dz in [-1, 0]:
                    for dx in [-1, 0]:
                        var xx: int = clampi(cx + dx, 0, Sim.W - 1)
                        var zz: int = clampi(cz + dz, 0, Sim.W - 1)
                        if sim.biomes[zz * Sim.W + xx] != Sim.B_WATER:
                            touch = 1.0
                vs.append(Vector3(cx, y, cz))
                cs.append(Color(ph, touch, 0))
            for idx in [0, 1, 2, 0, 2, 3]:
                st.set_color(cs[idx])
                st.set_uv(Vector2((vs[idx] as Vector3).x, (vs[idx] as Vector3).z))
                st.add_vertex(vs[idx])
    if n == 0:
        return
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
    float w = sin(TIME * 1.6 + COLOR.r * 6.28) * 0.5 + 0.5;
    float grain = sin(UV.x * 7.0 + TIME) * sin(UV.y * 6.0 - TIME * 0.8) * 0.5 + 0.5;
    ALBEDO = vec3(0.92, 0.97, 1.0);
    ALPHA = (0.25 + 0.45 * w) * (0.6 + 0.4 * grain) * COLOR.g;
}
"""
    var m := ShaderMaterial.new()
    m.shader = sh
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    mi.material_override = m
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)


func _particles(mesh_r: float, col: Color, emit: float, amount: int, life: float, vel: float, grow: float) -> CPUParticles3D:
    var p := CPUParticles3D.new()
    var sm := SphereMesh.new()
    sm.radius = mesh_r
    sm.height = mesh_r * 2.0
    sm.radial_segments = 6
    sm.rings = 3
    p.mesh = sm
    var m := StandardMaterial3D.new()
    m.vertex_color_use_as_albedo = true
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if emit > 0.0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
    p.material_override = m
    p.amount = amount
    p.lifetime = life
    p.direction = Vector3(0, 1, 0)
    p.spread = 18.0
    p.initial_velocity_min = vel * 0.6
    p.initial_velocity_max = vel
    p.gravity = Vector3(0.25, 0.3, 0)
    p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
    p.emission_sphere_radius = 0.15
    var curve := Curve.new()
    curve.add_point(Vector2(0, 0.4))
    curve.add_point(Vector2(1, grow))
    p.scale_amount_curve = curve
    var grad := Gradient.new()
    grad.set_color(0, Color(col.r, col.g, col.b, 0.9))
    grad.set_color(1, Color(col.r, col.g, col.b, 0.0))
    p.color_ramp = grad
    p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return p


func _camp_fx(root: Node3D, k: int) -> void:
    var ring := Node3D.new()
    for i in 7:
        var a := TAU * i / 7.0
        var st := MeshInstance3D.new()
        st.mesh = _pm("sph_stone", Vector3(0.14, 0.2, 0))
        st.material_override = _mat("ringstone", Color(0.45, 0.44, 0.42))
        st.position = Vector3(cos(a) * 0.42, 0.06, sin(a) * 0.42)
        ring.add_child(st)
    root.add_child(ring)
    var fire := _particles(0.12, Color(1.0, 0.55, 0.15), 1.0, 26, 0.7, 1.6, 0.1)
    fire.position = Vector3(0, 0.15, 0)
    var fg := Gradient.new()
    fg.set_color(0, Color(1.0, 0.9, 0.4, 1.0))
    fg.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
    fire.color_ramp = fg
    root.add_child(fire)
    var smoke := _particles(0.3, Color(0.55, 0.55, 0.58), 0.0, 14, 4.0, 0.9, 3.2)
    smoke.position = Vector3(0, 0.8, 0)
    root.add_child(smoke)
    var beam := MeshInstance3D.new()
    var cyl := CylinderMesh.new()
    cyl.top_radius = 0.9
    cyl.bottom_radius = 0.5
    cyl.height = 40.0
    cyl.radial_segments = 12
    cyl.cap_top = false
    cyl.cap_bottom = false
    beam.mesh = cyl
    var bm := StandardMaterial3D.new()
    bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    bm.cull_mode = BaseMaterial3D.CULL_DISABLED
    bm.albedo_color = Color(1.0, 0.85, 0.4, 0.35)
    beam.material_override = bm
    beam.position = Vector3(0, 20.0, 0)
    beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    beam.visible = false
    root.add_child(beam)
    var lbl := Label3D.new()
    lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    lbl.font_size = 64
    lbl.pixel_size = 0.012
    lbl.outline_size = 14
    lbl.no_depth_test = true
    lbl.modulate = Color(1.0, 0.88, 0.5)
    lbl.position = Vector3(0, 5.5, 0)
    lbl.visible = false
    root.add_child(lbl)
    beams.append([beam, lbl])
    flames.append([fire, smoke])


func _sync_fx(dt: float) -> void:
    var t := Time.get_ticks_msec() / 1000.0
    var raining: bool = sim.time < sim.rain_until
    for c in clouds:
        var cn: Node3D = c
        cn.position.x += dt * 1.2 * maxf(speed, 0.3)
        if cn.position.x > 150.0:
            cn.position.x = -55.0
    var cm: StandardMaterial3D = _mat("cloud", Color(1, 1, 1))
    var grey := 0.45 if raining else 1.0
    cm.albedo_color = Color(0.25, 0.27, 0.38).lerp(Color(grey, grey, grey * 1.02), dayk_now)
    star_mat.albedo_color = Color(1, 1, 1, clampf(1.0 - dayk_now * 2.5, 0.0, 1.0))
    stars.visible = dayk_now < 0.4
    rain_fx.emitting = raining
    rain_fx.position = Vector3(target.x, 26.0, target.z)
    for m in sway_mats:
        (m as ShaderMaterial).set_shader_parameter("wind", 2.2 if raining else 1.0)
    for k in sim.tribes.size():
        var tr: Dictionary = sim.tribes[k]
        var lit: bool = tr.tech.has("fire")
        flames[k][0].emitting = lit
        flames[k][1].emitting = lit
        fire_lights[k].visible = lit
        var praying := ""
        for pr in sim.prayers:
            if pr.tribe == k:
                praying = String(pr.kind_name)
        var beam: MeshInstance3D = beams[k][0]
        var lbl: Label3D = beams[k][1]
        beam.visible = praying != ""
        lbl.visible = praying != ""
        if praying != "":
            var bmat := beam.material_override as StandardMaterial3D
            var bc := bmat.albedo_color
            bc.a = 0.2 + 0.15 * sin(t * 3.0)
            bmat.albedo_color = bc
            lbl.text = "The %s pray for\n%s" % [sim.short_name(k), praying]
    if flash > 0.0:
        flash = maxf(0.0, flash - dt * 3.0)


func _lightning_fx(p: Vector3) -> void:
    var bolt := Node3D.new()
    add_child(bolt)
    var m := _mat("bolt", Color(0.85, 0.9, 1.0), 6.0)
    var cur := Vector3(p.x + randf_range(-4, 4), 40.0, p.z + randf_range(-4, 4))
    var end := p
    for i in 10:
        var nxt := cur.lerp(end, 1.0 / float(10 - i)) + (Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)) if i < 9 else Vector3.ZERO)
        var seg := MeshInstance3D.new()
        var bx := BoxMesh.new()
        var seg_len := cur.distance_to(nxt)
        bx.size = Vector3(0.18, 0.18, seg_len)
        seg.mesh = bx
        seg.material_override = m
        seg.position = (cur + nxt) * 0.5
        bolt.add_child(seg)
        seg.look_at_from_position(seg.position, nxt, Vector3.UP if absf((nxt - cur).normalized().y) < 0.99 else Vector3.RIGHT)
        cur = nxt
    flash = 1.0
    var tw := create_tween()
    tw.tween_interval(0.25)
    tw.tween_callback(bolt.queue_free)
    var burst := _particles(0.25, Color(1.0, 0.5, 0.1), 1.0, 30, 0.9, 5.0, 0.2)
    burst.one_shot = true
    burst.explosiveness = 0.9
    burst.spread = 70.0
    burst.position = p
    add_child(burst)
    burst.emitting = true
    var tw2 := create_tween()
    tw2.tween_interval(1.5)
    tw2.tween_callback(burst.queue_free)


func _sparkle(p: Vector3, col: Color) -> void:
    var s := _particles(0.07, col, 1.0, 24, 1.2, 3.0, 0.3)
    s.one_shot = true
    s.explosiveness = 0.8
    s.spread = 50.0
    s.gravity = Vector3(0, 1.0, 0)
    s.position = p + Vector3(0, 1.2, 0)
    add_child(s)
    s.emitting = true
    var tw := create_tween()
    tw.tween_interval(1.8)
    tw.tween_callback(s.queue_free)


func _tech_buildings(k: int) -> void:
    # what a tribe knows shows in its camp: fields, a granary, a forge, drying racks
    var t: Dictionary = sim.tribes[k]
    var root: Node3D = camp_nodes[k]
    for id in t.tech.keys():
        var key := "%d:%s" % [k, id]
        if built.has(key):
            continue
        built[key] = true
        var a := 4.2 + float(Sim.TECHS.map(func(e): return e.id).find(id)) * 0.9
        var r := 6.0
        var wx: float = t.cx + cos(a) * r
        var wz: float = t.cz + sin(a) * r
        if not sim.land(wx, wz):
            r = 4.5
            wx = t.cx + cos(a) * r
            wz = t.cz + sin(a) * r
        var node := Node3D.new()
        node.position = Vector3(cos(a) * r, sim.height_at(wx, wz) - root.position.y, sin(a) * r)
        root.add_child(node)
        if id == "farming":
            for row in 4:
                var soil := MeshInstance3D.new()
                soil.mesh = _pm("furrow", Vector3(2.6, 0.12, 0.38))
                soil.material_override = _mat("soil", Color(0.42, 0.3, 0.18))
                soil.position = Vector3(0, 0.05, row * 0.55 - 0.8)
                node.add_child(soil)
                for c in 5:
                    var sprout := MeshInstance3D.new()
                    sprout.mesh = _pm("sph_sprout", Vector3(0.13, 0.3, 0))
                    sprout.material_override = _mat("crop", Color(0.55, 0.78, 0.25))
                    sprout.position = Vector3(c * 0.5 - 1.0, 0.2, row * 0.55 - 0.8)
                    node.add_child(sprout)
        elif id == "granary":
            for lx in [-0.4, 0.4]:
                for lz in [-0.4, 0.4]:
                    _part(node, _pm("stilt", Vector3(0.1, 0.6, 0.1)), _mat("wood", Color(0.45, 0.3, 0.16)), Vector3(lx, 0.3, lz))
            _part(node, _pm("granbox", Vector3(1.1, 0.8, 1.1)), _mat("hutwall", Color(0.78, 0.66, 0.46)), Vector3(0, 1.0, 0))
            var roof := _part(node, null, _mat("roof%d" % k, (t.color as Color).darkened(0.35)), Vector3(0, 1.7, 0))
            var rm := CylinderMesh.new()
            rm.top_radius = 0.0
            rm.bottom_radius = 0.95
            rm.height = 0.7
            rm.radial_segments = 4
            roof.mesh = rm
            roof.rotation.y = PI / 4.0
        elif id == "metal":
            _part(node, _pm("forge", Vector3(1.0, 0.8, 0.9)), _mat("forgestone", Color(0.4, 0.38, 0.37)), Vector3(0, 0.4, 0))
            _part(node, _pm("forgemouth", Vector3(0.4, 0.3, 0.05)), _mat("embers", Color(1.0, 0.45, 0.1), 4.0), Vector3(0, 0.35, 0.46))
            var sm := _particles(0.2, Color(0.4, 0.4, 0.42), 0.0, 8, 3.0, 0.8, 2.5)
            sm.position = Vector3(0, 0.9, 0)
            node.add_child(sm)
        elif id == "spears" or id == "baskets" or id == "tools":
            # a rack with what they made
            _part(node, _pm("rackbar", Vector3(1.4, 0.07, 0.07)), _mat("wood", Color(0.45, 0.3, 0.16)), Vector3(0, 1.0, 0))
            _part(node, _pm("rackleg", Vector3(0.07, 1.0, 0.07)), _mat("wood", Color(0.45, 0.3, 0.16)), Vector3(-0.65, 0.5, 0))
            _part(node, _pm("rackleg", Vector3(0.07, 1.0, 0.07)), _mat("wood", Color(0.45, 0.3, 0.16)), Vector3(0.65, 0.5, 0))
            for i in 3:
                if id == "baskets":
                    _part(node, _pm("sph_basket", Vector3(0.18, 0.24, 0)), _mat("straw", Color(0.85, 0.7, 0.4)), Vector3(i * 0.45 - 0.45, 0.12, 0.3))
                else:
                    var sp := _part(node, _pm("spear", Vector3(0.04, 1.3, 0.04)), _mat("wood", Color(0.45, 0.3, 0.16)), Vector3(i * 0.4 - 0.4, 0.65, 0.12))
                    sp.rotation.x = -0.25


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
    _sync_fx(dt)
    _sounds(dt)
    if intro:
        yaw += dt * 0.06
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
        var moved := n.position.distance_to(goal) > 0.01 and speed > 0.0
        n.position = n.position.lerp(goal, minf(1.0, dt * 10.0))
        n.rotation.y = lerp_angle(n.rotation.y, -pp.hd + PI / 2.0, minf(1.0, dt * 8.0))
        var sc := 0.95 if pp.age < 3.0 else 1.5
        n.scale = Vector3(sc, sc, sc)
        _animate(n, pp, moved, tnow)
        var carry: MeshInstance3D = n.get_node("Body/Carry")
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
    dayk_now = dayk
    var wet := 0.55 if sim.time < sim.rain_until else 1.0
    sun.light_energy = (0.22 + 0.78 * dayk) * wet + flash * 3.0
    sun.light_color = Color(0.5, 0.58, 0.85).lerp(Color(1.0, 0.92, 0.8), dayk)
    env.adjustment_saturation = lerpf(0.9, 1.15, dayk)
    sun.rotation = Vector3(deg_to_rad(-12.0 - 58.0 * dayk), deg_to_rad(ph * 360.0), 0)
    sky_mat.sky_top_color = Color(0.02, 0.03, 0.1).lerp(Color(0.22, 0.45, 0.82), dayk)
    sky_mat.sky_horizon_color = Color(0.08, 0.08, 0.2).lerp(Color(0.72, 0.82, 0.92), dayk)
    sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
    sky_mat.ground_bottom_color = Color(0.02, 0.04, 0.08).lerp(Color(0.2, 0.3, 0.4), dayk)
    env.ambient_light_energy = 0.35 + 0.3 * dayk + flash * 2.0
    env.ambient_light_color = Color(0.3, 0.36, 0.6).lerp(Color(0.62, 0.64, 0.66), dayk)
    env.fog_light_color = Color(0.1, 0.12, 0.25).lerp(Color(0.62, 0.76, 0.9), dayk)
    for l in fire_lights:
        l.light_energy = 0.6 + 2.2 * (1.0 - dayk) + randf() * 0.15


func _sounds(dt: float) -> void:
    audio.dayk = dayk_now
    audio.raining = sim.time < sim.rain_until
    audio.cam_dist = dist
    audio.focus = target
    var lv: Array = []
    for t in sim.tribes:
        lv.append(1.0 if t.tech.has("fire") else 0.0)
    audio.set_fires(lv)
    # cues from the simulation: births, discoveries, prayers ...
    for c in sim.sfx:
        var k: String = c.k
        var pos := Vector3(float(c.x), 0.0, float(c.z))
        if pos.x >= 0.0:
            pos.y = sim.height_at(pos.x, pos.z) + 1.0
        match k:
            "food":
                audio.play_at("bloom", pos, 2.0)
            "forest":
                audio.play_at("grove", pos, 2.0)
            "stone":
                audio.play_at("rumble", pos, 4.0)
            "rain":
                audio.play("rumble", -6.0, 0.6)
            "lightning":
                audio.play("thunder", 0.0, randf_range(0.85, 1.1))
                _lightning_fx(pos)
            "born":
                audio.play_at("born", pos, 0.0)
            "death":
                audio.play_at("death", pos, -4.0)
            "discover":
                audio.play("discover", -2.0)
            "hut":
                audio.play_at("hut", pos, 0.0)
            "prayer":
                audio.play("prayer", -6.0)
            "answered":
                audio.play("answered", -2.0)
                _sparkle(pos, Color(1.0, 0.85, 0.4))
            "forgotten":
                audio.play("death", -10.0, 0.8)
            "goal":
                audio.play("goal", -1.0)
            "praise":
                audio.play("praise", -3.0)
                _sparkle(pos, Color(1.0, 0.9, 0.5))
            "scold":
                audio.play("scold", -3.0)
                _sparkle(pos, Color(0.5, 0.35, 0.8))
            "whisper":
                audio.play("whisper", -2.0)
            "bless":
                audio.play("bless", -3.0)
                _sparkle(pos, Color(0.7, 1.0, 0.8))
            "deny":
                audio.play("deny", -4.0)
    sim.sfx.clear()
    # the sound of work near what you are looking at
    work_t -= dt
    if work_t <= 0.0 and speed > 0.0:
        work_t = randf_range(0.18, 0.4) / minf(speed, 3.0)
        var near: Array = []
        for pp in sim.people:
            if pp.alive and pp.working and pp.target >= 0 and absf(pp.x - target.x) < 30.0 and absf(pp.z - target.z) < 30.0:
                near.append(pp)
        if not near.is_empty():
            var w = near[randi() % near.size()]
            var nt: int = sim.nodes[w.target].t
            var nm := "rustle"
            if nt == Sim.WOOD:
                nm = "chop"
            elif nt == Sim.STONE or nt == Sim.ORE:
                nm = "mine"
            elif nt == Sim.FISH:
                nm = "splash"
            audio.play_at(nm, Vector3(w.x, sim.height_at(w.x, w.z) + 0.8, w.z), -3.0, randf_range(0.9, 1.12))


func _update_camera(_dt: float) -> void:
    pitch = clampf(pitch, 0.35, 1.45)
    dist = clampf(dist, 10.0, 150.0)
    target.x = clampf(target.x, 0.0, Sim.W)
    target.z = clampf(target.z, 0.0, Sim.W)
    target.y = maxf(sim.height_at(target.x, target.z), 0.0)
    var off := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw)) * dist
    cam.position = target + off
    cam.look_at(target, Vector3.UP)
    # with the person sheet open on a phone, lift the view so what you look at sits in the upper half
    var sheet := inspector != null and inspector.visible and get_viewport().get_visible_rect().size.x < 820.0
    cam.v_offset = lerpf(cam.v_offset, -0.2 * dist if sheet else 0.0, 0.15)


# ---------------------------------------------------------------- input
func _unhandled_input(ev: InputEvent) -> void:
    if ev is InputEventMouseButton or ev is InputEventScreenTouch:
        intro = false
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
    if id >= 0:
        follow = true
        sim.complete_goal("look")
        audio.play("click", -6.0, 1.4)
    if id < 0:
        follow = false
        whisper_box.visible = false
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
    b.pressed.connect(func(): audio.play("click", -10.0))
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
    lbl_faith = Label.new()
    lbl_faith.add_theme_font_size_override("font_size", 15)
    lbl_faith.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
    flow.add_child(lbl_faith)
    for t in sim.tribes:
        var l := Label.new()
        l.add_theme_font_size_override("font_size", 15)
        l.add_theme_color_override("font_color", (t.color as Color).lightened(0.25))
        flow.add_child(l)
        tribe_lbls.append(l)
    goal_btn = Button.new()
    goal_btn.flat = true
    goal_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
    goal_btn.focus_mode = Control.FOCUS_NONE
    goal_btn.add_theme_font_size_override("font_size", 14)
    goal_btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
    goal_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    goal_btn.custom_minimum_size = Vector2(0, 30)
    goal_btn.pressed.connect(func(): goals_panel.visible = not goals_panel.visible)
    topv.add_child(goal_btn)
    var sp := Control.new()
    sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hb.add_child(sp)
    btn_sound = _button("Sound", func(): _toggle_sound(), true)
    btn_sound.custom_minimum_size = Vector2(62, 40)
    btn_sound.button_pressed = true
    hb.add_child(btn_sound)
    btn_pause = _button("II", func(): _set_speed(0.0 if speed > 0.0 else last_speed), true)
    btn_pause.custom_minimum_size = Vector2(44, 40)
    hb.add_child(btn_pause)
    btn_speed = _button("1x", func(): _cycle_speed())
    btn_speed.custom_minimum_size = Vector2(52, 40)
    hb.add_child(btn_speed)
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
        var cost: float = Sim.COST.get(id, 0.0)
        var b := _button(tl[0] + ("\n%d" % int(cost) if cost > 0.0 else "\npeople"), func(): _set_tool(id), true)
        b.custom_minimum_size = Vector2(56, 56)
        b.add_theme_font_size_override("font_size", 13)
        tb.add_child(b)
        tool_btns[id] = b
    _set_tool("select")

    # prayers: what the tribes are asking for right now
    prayer_box = VBoxContainer.new()
    prayer_box.anchor_top = 1.0
    prayer_box.anchor_bottom = 1.0
    prayer_box.anchor_right = 1.0
    prayer_box.offset_left = 10
    prayer_box.offset_right = -10
    prayer_box.offset_bottom = -92
    prayer_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
    prayer_box.add_theme_constant_override("separation", 6)
    root.add_child(prayer_box)

    # goals list
    goals_panel = PanelContainer.new()
    goals_panel.add_theme_stylebox_override("panel", _panel_style(0.92))
    goals_panel.anchor_left = 0.5
    goals_panel.anchor_right = 0.5
    goals_panel.anchor_top = 0.5
    goals_panel.anchor_bottom = 0.5
    goals_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    goals_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    goals_panel.custom_minimum_size = Vector2(340, 0)
    goals_panel.visible = false
    root.add_child(goals_panel)
    var gv := VBoxContainer.new()
    goals_panel.add_child(gv)
    var gt := Label.new()
    gt.text = "Goals"
    gt.add_theme_font_size_override("font_size", 24)
    gv.add_child(gt)
    goals_list = VBoxContainer.new()
    gv.add_child(goals_list)
    var gh := Label.new()
    gh.text = "Each goal gives 10 faith. Answered prayers give 15. A growing people slowly gives more."
    gh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    gh.custom_minimum_size = Vector2(316, 0)
    gh.add_theme_font_size_override("font_size", 13)
    gh.add_theme_color_override("font_color", Color(0.7, 0.8, 0.85))
    gv.add_child(gh)
    gv.add_child(_button("Close", func(): goals_panel.visible = false))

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
    var teach := Label.new()
    teach.text = "Praise or scold what they are doing now: their brain learns to do it more, or less, in moments like this."
    teach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    teach.add_theme_font_size_override("font_size", 13)
    teach.add_theme_color_override("font_color", Color(1.0, 0.88, 0.6))
    vb.add_child(teach)
    var row1 := HBoxContainer.new()
    vb.add_child(row1)
    var bp := _button("Praise", func(): _teach(1.0))
    bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row1.add_child(bp)
    var bs := _button("Scold", func(): _teach(-1.0))
    bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row1.add_child(bs)
    var bw := _button("Whisper", func(): whisper_box.visible = not whisper_box.visible)
    bw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row1.add_child(bw)
    whisper_box = HFlowContainer.new()
    whisper_box.visible = false
    vb.add_child(whisper_box)
    for k in Sim.INTENTS.size():
        var kk: int = k
        var wb := _button(Sim.INTENTS[k], func(): _whisper(kk))
        wb.custom_minimum_size = Vector2(0, 40)
        wb.add_theme_font_size_override("font_size", 13)
        whisper_box.add_child(wb)
    ins_lessons = Label.new()
    ins_lessons.add_theme_font_size_override("font_size", 13)
    ins_lessons.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
    vb.add_child(ins_lessons)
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
    row.add_child(_button("Bless 5", func(): _bless()))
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


var last_speed := 1.0


func _set_speed(v: float) -> void:
    speed = v
    if v > 0.0:
        last_speed = v
    btn_pause.button_pressed = v <= 0.0
    btn_speed.text = "%dx" % int(last_speed)


func _cycle_speed() -> void:
    var nxt := 3.0 if last_speed < 2.0 else (10.0 if last_speed < 5.0 else 1.0)
    _set_speed(nxt)


func _toggle_sound() -> void:
    audio.set_muted(not btn_sound.button_pressed)
    btn_sound.text = "Sound" if btn_sound.button_pressed else "Muted"


func _teach(r: float) -> void:
    var pp = sim.person_by_id(selected_id)
    if pp != null and pp.alive:
        _show_banner(sim.praise(pp, r))
        _update_ui()


func _whisper(k: int) -> void:
    var pp = sim.person_by_id(selected_id)
    if pp != null and pp.alive:
        _show_banner(sim.whisper(pp, k))
        whisper_box.visible = false
        _update_ui()


func _go_to_prayer(pr: Dictionary) -> void:
    var t: Dictionary = sim.tribes[pr.tribe]
    target = Vector3(t.cx, 0, t.cz)
    dist = minf(dist, 40.0)
    intro = false
    var kind: String = pr.kind
    if kind == "food" or kind == "forest" or kind == "stone":
        _set_tool(kind)
        _show_banner("Tap near the %s's camp to answer." % sim.short_name(pr.tribe))
    elif kind == "rain":
        _show_banner("Press Rain to answer.")
    elif kind == "bless":
        _set_tool("select")
        _show_banner("Tap one of the %s, then press Bless." % sim.short_name(pr.tribe))
    else:
        _set_tool("select")
        _show_banner("Tap one of the %s while they work, then press Praise." % sim.short_name(pr.tribe))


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
        _show_banner("Tap the island to use %s (%d faith)" % [String(tool_btns[id].text).split("\n")[0], int(Sim.COST.get(id, 0.0))])


func _bless() -> void:
    var pp = sim.person_by_id(selected_id)
    if pp != null and pp.alive:
        _show_banner(sim.bless(pp))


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
    var vsz := get_viewport().get_visible_rect().size
    banner.offset_top = below + 60.0
    banner.add_theme_font_size_override("font_size", 20 if vsz.x < 820.0 else 28)
    if inspector != null:
        if vsz.x < 820.0:
            # phone: a sheet over the lower part of the screen, so the person stays visible above it
            inspector.anchor_left = 0.0
            inspector.offset_left = 10.0
            inspector.offset_top = maxf(below + 10.0, vsz.y * 0.5)
        else:
            inspector.anchor_left = 1.0
            inspector.offset_left = -400.0
            inspector.offset_top = below + 10.0
    # on a narrow screen the open inspector and the feed would overlap
    var narrow := get_viewport().get_visible_rect().size.x < 820.0
    feed.visible = not (inspector.visible and narrow)
    prayer_box.visible = not ((inspector.visible or goals_panel.visible) and narrow)
    lbl_faith.text = "Faith %d" % int(sim.faith)
    var ng: String = sim.next_goal()
    goal_btn.text = ("Goal: %s  (%d/%d)" % [ng, sim.goals.size(), Sim.GOALS.size()]) if ng != "" else "All goals reached! (%d/%d)" % [sim.goals.size(), Sim.GOALS.size()]
    for k in tool_btns.keys():
        var c: float = Sim.COST.get(k, 0.0)
        (tool_btns[k] as Button).modulate = Color(1, 1, 1, 1.0 if sim.faith >= c else 0.45)
    _update_prayers()
    if goals_panel.visible:
        for c in goals_list.get_children():
            c.queue_free()
        for g in Sim.GOALS:
            var gl := Label.new()
            var done: bool = sim.goals.has(g.id)
            gl.text = ("Done   " if done else "         ") + String(g.text)
            gl.add_theme_font_size_override("font_size", 15)
            gl.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if done else Color(0.75, 0.78, 0.82))
            goals_list.add_child(gl)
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
    ins_lessons.text = "Lessons from you: praised %d, scolded %d · taught %.1f" % [pp.praised, pp.scolded, b.taught_total]


func _update_prayers() -> void:
    var sig := ""
    for pr in sim.prayers:
        sig += "%d%s%d;" % [pr.tribe, pr.kind, int(pr.until - sim.time)]
    if sig == prayer_sig:
        return
    prayer_sig = sig
    for c in prayer_box.get_children():
        c.queue_free()
    for pr in sim.prayers:
        var t: Dictionary = sim.tribes[pr.tribe]
        var prd: Dictionary = pr
        var b := Button.new()
        b.focus_mode = Control.FOCUS_NONE
        b.text = "The %s pray for %s  ·  %ds" % [sim.short_name(pr.tribe), pr.kind_name, maxi(0, int(pr.until - sim.time))]
        b.clip_text = true
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.add_theme_font_size_override("font_size", 14)
        b.add_theme_color_override("font_color", (t.color as Color).lightened(0.4))
        b.add_theme_stylebox_override("normal", _panel_style(0.85))
        b.custom_minimum_size = Vector2(0, 44)
        b.pressed.connect(func(): _go_to_prayer(prd))
        prayer_box.add_child(b)
