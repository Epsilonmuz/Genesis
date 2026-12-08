extends Node3D
## Genesis Tribes: a low-poly island where three tribes of learning people live, gather, build and discover.
## You are the guiding god: shape the land, send rain or lightning, and watch their brains learn.

const Sim := preload("res://scripts/sim.gd")
const BrainView := preload("res://scripts/brain_view.gd")
const Audio := preload("res://scripts/audio.gd")
const DivineWorld := preload("res://scripts/divine_world.gd")
var strategy = preload("res://scripts/strategy_view.gd").new()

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
var sky_mat: ShaderMaterial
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
var ins_life: Label
var ins_story: Label
var btn_follow_life: Button
var epitaph_panel: PanelContainer
var epitaph_label: Label
var epitaph_kids: Array = []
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
    # keep the interface clear of the notch, the Dynamic Island and the home bar
    var sa := DisplayServer.get_display_safe_area()
    var ss := DisplayServer.screen_get_size()
    if sa.size.x > 0 and ss.x > 0 and not OS.has_feature("web"):
        var k := px.x / float(ss.x) / sc
        safe = Vector4(sa.position.x * k, sa.position.y * k, (ss.x - sa.end.x) * k, (ss.y - sa.end.y) * k * 0.6)
    _layout()
    print("ui scale %.2f for %dx%d" % [sc, int(px.x), int(px.y)])


var hq := false       # Forward+ on the iPhone's Metal GPU (or a desktop): ambient occlusion, bounce light, volumetric fog
var phone_web := false  # a phone's browser: lighter scenery, slightly lower resolution


var archive = preload("res://scripts/archive.gd").new()
var divine = preload("res://scripts/divine.gd").new()

func _ready() -> void:
    archive.host=self
    hq = RenderingServer.get_current_rendering_method() != "gl_compatibility"
    phone_web = OS.has_feature("web_ios") or OS.has_feature("web_android")
    if phone_web:
        get_viewport().scaling_3d_scale = 0.8
    if OS.has_feature("ios"):
        Engine.max_fps = 120   # ProMotion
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
    # ?days=N in the page address skips ahead (to preview a later island); the latest breakthrough is still celebrated
    if OS.has_feature("web"):
        var qd = JavaScriptBridge.eval("new URLSearchParams(location.search).get('days') || ''", true)
        if qd is String and String(qd).is_valid_float():
            sim.choose(0)
            while sim.time < Sim.DAY * (0.1 + float(qd)):
                sim.step(0.1)
            if sim.breakthroughs.size() > 1:
                sim.breakthroughs = [sim.breakthroughs.back()]
            sim.faith = maxf(sim.faith, 60.0)
        # ?open=plan|history|person opens a screen a few seconds in (for previews)
        var qo = JavaScriptBridge.eval("new URLSearchParams(location.search).get('open') || ''", true)
        print("preview param open=", qo)
        if qo is String:
            open_req = String(qo)
    var arriving=get_tree().has_meta("arrival")
    if arriving:
        sim=get_tree().get_meta("arrival")
        archive.timeline=get_tree().get_meta("timeline",[])
        get_tree().remove_meta("arrival")
        get_tree().remove_meta("timeline")
        if get_tree().has_meta("returning"):
            get_tree().remove_meta("returning")
        intro=false
        open_req=""
    print("island seed %d" % sim.seed_value)
    audio = Audio.new()
    add_child(audio)
    _build_env()
    _build_terrain()
    _build_water()
    _build_fx()
    _build_resources()
    _build_grass()
    _build_camps()
    _build_selection()
    cam = Camera3D.new()
    if hq:
        # a camera lens: the far distance softens, like a real photograph
        var ca := CameraAttributesPractical.new()
        ca.dof_blur_far_enabled = true
        ca.dof_blur_far_distance = 70.0
        ca.dof_blur_far_transition = 50.0
        ca.dof_blur_amount = 0.05
        cam.attributes = ca
    cam.fov = 50.0
    cam.far = 800.0
    add_child(cam)
    # open close to the first tribe so the people are visible from the start
    target = Vector3(sim.tribes[0].cx, 0, sim.tribes[0].cz)
    dist = 24.0
    pitch = 0.6
    _build_ui()
    divine.setup(self)
    strategy.setup(self)
    if arriving:
        _set_speed(0.0)
        _show_banner("Paused historical visit. Plan → Archive to return." if get_tree().has_meta("present") else "Island restored. Press play to continue.")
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
    var ssh := Shader.new()
    ssh.code = """
shader_type sky;
uniform sampler2D pano : source_color, filter_linear;
uniform float day = 1.0;
uniform float warm = 0.0;
uniform vec3 tint = vec3(1.0);
void sky() {
    vec3 d = EYEDIR;
    float u = atan(d.x, -d.z) / 6.2831853 + 0.5;
    float v = acos(clamp(d.y, -1.0, 1.0)) / 3.14159265;
    vec3 hd = min(texture(pano, vec2(u, min(v, 0.497))).rgb, vec3(4.0));
    float hz = 1.0 - clamp(d.y * 3.0, 0.0, 1.0);
    hd = mix(hd, hd * vec3(1.45, 0.82, 0.55), warm * hz);
    hd = mix(hd, hd * vec3(1.15, 0.9, 0.8), warm * 0.5);
    vec3 night = mix(vec3(0.02, 0.03, 0.07), vec3(0.004, 0.008, 0.025), clamp(d.y, 0.0, 1.0));
    float star = step(0.9982, fract(sin(dot(floor(d * 320.0), vec3(12.9898, 78.233, 45.164))) * 43758.5453));
    night += star * clamp(d.y * 4.0, 0.0, 1.0) * 0.9;
    vec3 col = mix(night, hd * tint, day);
    if (LIGHT0_ENABLED) {
        float s = dot(d, LIGHT0_DIRECTION);
        col += LIGHT0_COLOR * (smoothstep(0.9994, 0.9998, s) * 8.0 + pow(max(s, 0.0), 200.0) * 0.6) * day;
    }
    COLOR = col;
}
"""
    sky_mat = ShaderMaterial.new()
    sky_mat.shader = ssh
    sky_mat.set_shader_parameter("pano", load(REAL + "sky/kloofendal_48d_partly_cloudy_puresky.hdr"))
    sky.sky_material = sky_mat
    sky.radiance_size = Sky.RADIANCE_SIZE_256
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_energy = 0.7
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.05
    env.fog_enabled = true
    env.fog_light_color = Color(0.6, 0.75, 0.9)
    env.fog_density = 0.0035
    env.fog_sun_scatter = 0.35
    env.glow_enabled = true
    env.glow_intensity = 0.6
    env.glow_bloom = 0.04
    env.adjustment_enabled = true
    env.adjustment_saturation = 1.15
    env.adjustment_contrast = 1.06
    sun = DirectionalLight3D.new()
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 70.0 if OS.has_feature("web_ios") or OS.has_feature("web_android") else 110.0
    sun.light_energy = 1.2
    sun.shadow_blur = 1.2
    if hq:
        # the iPhone's GPU: contact shadows, light bouncing off the ground and mist that catches the sun
        env.ssao_enabled = true
        env.ssao_radius = 1.4
        env.ssao_intensity = 2.2
        env.ssao_power = 1.6
        env.ssil_enabled = true
        env.ssil_radius = 4.0
        env.ssil_intensity = 0.8
        env.volumetric_fog_enabled = true
        env.volumetric_fog_density = 0.006
        env.volumetric_fog_albedo = Color(0.92, 0.88, 0.82)
        env.volumetric_fog_anisotropy = 0.5
        env.volumetric_fog_length = 90.0
        env.fog_density = 0.0015
        env.tonemap_mode = Environment.TONE_MAPPER_ACES
        env.tonemap_white = 6.0
        env.glow_intensity = 0.8
        env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
        env.ambient_light_sky_contribution = 0.85
        sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
        sun.shadow_blur = 1.6
        RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
        get_viewport().msaa_3d = Viewport.MSAA_4X
    we.environment = env
    add_child(we)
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
        # dry meadows to lush green, by how wet the ground is
        c = Color(0.62, 0.66, 0.3).lerp(Color(0.33, 0.6, 0.24), clampf(sim.moist[i] * 1.6 - 0.3, 0.0, 1.0))
    elif b == Sim.B_FOREST:
        c = Color(0.22, 0.46, 0.22).lerp(Color(0.3, 0.52, 0.2), clampf(sim.moist[i] - 0.4, 0.0, 1.0))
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


const REAL := "res://assets/real/"


func _rtex(name: String) -> Texture2D:
    return load(REAL + "textures/" + name)


func _real_meshes(id: String) -> Array:
    # every mesh of a photo-scanned Poly Haven model, each centred on its own origin
    var ps: PackedScene = load(REAL + "models/%s/%s.gltf" % [id, id])
    var inst := ps.instantiate()
    var out: Array = []
    _collect_meshes(inst, out)
    inst.free()
    return out


func _collect_meshes(n: Node, out: Array) -> void:
    if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
        out.append((n as MeshInstance3D).mesh)
    for c in n.get_children():
        _collect_meshes(c, out)


func _biome_w(b: int) -> Color:
    # how much sand, meadow, forest floor and rock a biome shows
    if b == Sim.B_WATER or b == Sim.B_BEACH:
        return Color(1, 0, 0, 0)
    if b == Sim.B_GRASS:
        return Color(0, 1, 0, 0)
    if b == Sim.B_FOREST:
        return Color(0, 0.2, 0.8, 0)
    if b == Sim.B_HILLS:
        return Color(0, 0.55, 0.1, 0.35)
    return Color(0, 0.1, 0, 0.9)


func _cell_w(wts: Array, x: float, z: float) -> Color:
    var n := Sim.W
    var fx := clampf(x - 0.5, 0.0, n - 1.001)
    var fz := clampf(z - 0.5, 0.0, n - 1.001)
    var x0 := int(fx)
    var z0 := int(fz)
    var tx := fx - x0
    var tz := fz - z0
    var a: Color = wts[z0 * n + x0]
    var b: Color = wts[z0 * n + x0 + 1]
    var c: Color = wts[(z0 + 1) * n + x0]
    var d: Color = wts[(z0 + 1) * n + x0 + 1]
    return a.lerp(b, tx).lerp(c.lerp(d, tx), tz)


func _build_terrain() -> void:
    # smooth ground painted with photo-scanned sand, meadow, forest floor and rock, blended by biome and slope
    var n := Sim.W
    var wts: Array = []
    wts.resize(n * n)
    var snow_h := 1e9
    for z in n:
        for x in n:
            var acc := Color(0, 0, 0, 0)
            for dz in range(-1, 2):
                for dx in range(-1, 2):
                    acc += _biome_w(sim.biomes[clampi(z + dz, 0, n - 1) * n + clampi(x + dx, 0, n - 1)])
            wts[z * n + x] = acc / 9.0
            if sim.biomes[z * n + x] == Sim.B_SNOW:
                snow_h = minf(snow_h, sim.heights[z * n + x] * Sim.HS)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var step := 0.5
    var cnt := int((n - 1) / step) + 1
    for j in cnt:
        for i in cnt:
            var x := 0.5 + i * step
            var z := 0.5 + j * step
            var h: float = sim.height_at(x, z)
            var gx: float = sim.height_at(x + 0.5, z) - sim.height_at(x - 0.5, z)
            var gz: float = sim.height_at(x, z + 0.5) - sim.height_at(x, z - 0.5)
            var nrm := Vector3(-gx, 1.0, -gz).normalized()
            var w := _cell_w(wts, x, z)
            var steep := clampf((0.88 - nrm.y) * 4.0, 0.0, 1.0)
            if h > 0.3:
                w = w.lerp(Color(0, 0, 0, 1), steep)
            st.set_color(w)
            st.set_normal(nrm)
            st.set_uv(Vector2(x, z))
            st.add_vertex(Vector3(x, h, z))
    for j in cnt - 1:
        for i in cnt - 1:
            var a := j * cnt + i
            var b := a + 1
            var c := a + cnt
            var d := c + 1
            st.add_index(a)
            st.add_index(b)
            st.add_index(d)
            st.add_index(a)
            st.add_index(d)
            st.add_index(c)
    st.generate_tangents()
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
uniform sampler2D sand_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D vary : filter_linear, repeat_enable;
uniform float tile = 0.32;
uniform float snow_h = 1000.0;
uniform vec3 realm_tint = vec3(1.0);
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wnrm = NORMAL;
}
void fragment() {
    vec2 uv = wpos.xz * tile;
    vec2 uv2 = wpos.xz * tile * 0.29 + vec2(0.31, 0.77);
    vec4 w = max(COLOR, vec4(0.0));
    float big = texture(vary, wpos.xz * 0.012).r;
    vec3 sa = mix(texture(sand_a, uv).rgb, texture(sand_a, uv2).rgb, 0.45);
    vec3 ga = mix(texture(grass_a, uv).rgb, texture(grass_a, uv2).rgb, 0.45);
    vec3 fa = mix(texture(forest_a, uv).rgb, texture(forest_a, uv2).rgb, 0.45);
    vec3 ra = mix(texture(rock_a, uv * 0.5).rgb, texture(rock_a, uv2 * 0.5).rgb, 0.35);
    // height blending: the brighter, raised parts of each material win at the edges, like real ground
    vec4 hw = w * vec4(dot(sa, vec3(0.33)) + 0.35, dot(ga, vec3(0.33)) + 0.35, dot(fa, vec3(0.33)) + 0.35, dot(ra, vec3(0.33)) + 0.35);
    hw = pow(hw, vec4(4.0));
    hw /= max(hw.x + hw.y + hw.z + hw.w, 1e-5);
    vec3 alb = sa * hw.x + ga * hw.y + fa * hw.z + ra * hw.w;
    vec3 nm = texture(sand_n, uv).rgb * hw.x + texture(grass_n, uv).rgb * hw.y + texture(forest_n, uv).rgb * hw.z + texture(rock_n, uv * 0.5).rgb * hw.w;
    alb *= 0.8 + 0.4 * big;
    float wet = (1.0 - smoothstep(-0.1, 0.5, wpos.y)) * hw.x;
    alb *= mix(1.0, 0.52, wet);
    float snow = smoothstep(snow_h - 0.6, snow_h + 0.8, wpos.y + big * 1.5) * smoothstep(0.55, 0.8, wnrm.y);
    alb = mix(alb, vec3(0.92, 0.94, 0.98), snow);
    ALBEDO = alb * realm_tint;
    NORMAL_MAP = mix(nm, vec3(0.5, 0.5, 1.0), snow * 0.7);
    NORMAL_MAP_DEPTH = 1.2;
    ROUGHNESS = mix(mix(0.92, 0.28, wet), 0.6, snow);
    SPECULAR = 0.35;
}
"""
    var m := ShaderMaterial.new()
    m.shader = sh
    for pair in [["sand", "coast_sand_01"], ["grass", "rocky_terrain_02"], ["forest", "forest_leaves_02"], ["rock", "aerial_rocks_02"]]:
        m.set_shader_parameter(pair[0] + "_a", _rtex(pair[1] + "_Diffuse.jpg"))
        m.set_shader_parameter(pair[0] + "_n", _rtex(pair[1] + "_nor_gl.jpg"))
    var nz := NoiseTexture2D.new()
    nz.width = 256
    nz.height = 256
    nz.seamless = true
    var fn := FastNoiseLite.new()
    fn.frequency = 0.012
    fn.fractal_octaves = 3
    nz.noise = fn
    m.set_shader_parameter("vary", nz)
    m.set_shader_parameter("snow_h", snow_h)
    var realm_color: Color = DivineWorld.world_color(sim)
    m.set_shader_parameter("realm_tint", Vector3(realm_color.r, realm_color.g, realm_color.b))
    terrain_mat = m
    snow_base = snow_h
    mi.material_override = m
    add_child(mi)


func _slope_col(col: Color, a: Vector3, b: Vector3, c: Vector3, bio: int) -> Color:
    # steep faces show bare rock; high ground is a little lighter
    if bio == Sim.B_WATER or bio == Sim.B_BEACH:
        return col
    var n := (b - a).cross(c - a).normalized()
    var steep := clampf((0.86 - absf(n.y)) * 3.0, 0.0, 1.0)
    var out := col.lerp(Color(0.5, 0.46, 0.42), steep)
    return out.lightened(clampf((a.y - 3.0) / 20.0, 0.0, 0.12))


func _build_water() -> void:
    # the sea is coloured by how deep the floor is under it: turquoise over sand, deep blue offshore
    var img := Image.create(Sim.W, Sim.W, false, Image.FORMAT_RGB8)
    for z in Sim.W:
        for x in Sim.W:
            var h: float = sim.heights[z * Sim.W + x]
            img.set_pixel(x, z, Color(clampf(h + 0.6, 0.0, 1.0), 0, 0))
    img.resize(Sim.W * 4, Sim.W * 4, Image.INTERPOLATE_CUBIC)
    var hmap := ImageTexture.create_from_image(img)
    var pm := PlaneMesh.new()
    pm.size = Vector2(420, 420)
    pm.subdivide_width = 90
    pm.subdivide_depth = 90
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float W = 96.0;
uniform vec3 deep : source_color = vec3(0.02, 0.12, 0.3);
uniform vec3 mid : source_color = vec3(0.03, 0.38, 0.52);
uniform vec3 shallow : source_color = vec3(0.3, 0.8, 0.74);
uniform sampler2D n1 : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D n2 : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foamtex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
void vertex() {
    VERTEX.y += sin(VERTEX.x * 0.18 + TIME * 1.1) * 0.07 + cos(VERTEX.z * 0.14 + TIME * 0.8) * 0.07;
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    vec2 uv = wpos.xz / W;
    float h = -0.6;
    if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
        h = texture(hmap, uv).r - 0.6;
    }
    float depth = clamp(-h * 3.0, 0.0, 1.0);
    vec3 col = mix(shallow, mid, smoothstep(0.0, 0.3, depth));
    col = mix(col, deep, smoothstep(0.3, 1.0, depth));
    float ripple = sin(wpos.x * 1.3 + TIME * 1.7) * sin(wpos.z * 1.1 - TIME * 1.3) * 0.5 + 0.5;
    float caustic = pow(sin(wpos.x * 2.1 + TIME * 1.2 + sin(wpos.z * 1.7 + TIME)) * 0.5 + 0.5, 6.0) * (1.0 - depth);
    float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
    col += ripple * 0.015 + caustic * 0.1;
    col = mix(col, vec3(0.66, 0.78, 0.9), f * 0.35);
    vec3 na = texture(n1, wpos.xz * 0.045 + vec2(TIME * 0.011, TIME * 0.006)).rgb;
    vec3 nb = texture(n2, wpos.xz * 0.09 - vec2(TIME * 0.008, -TIME * 0.012)).rgb;
    NORMAL_MAP = normalize((na + nb) * 0.5 * 2.0 - 1.0) * 0.5 + 0.5;
    NORMAL_MAP_DEPTH = 0.7;
    // foam: a broken white line that breathes along the shore
    float shore = 1.0 - smoothstep(0.0, 0.16, depth);
    float fpat = texture(foamtex, wpos.xz * 0.22 + vec2(TIME * 0.02, 0.0)).r;
    float wave = 0.5 + 0.5 * sin(TIME * 1.3 - depth * 45.0);
    float foam = shore * smoothstep(0.42, 0.7, fpat * 0.8 + wave * 0.45);
    col = mix(col, vec3(0.95, 0.97, 0.98), foam * 0.85);
    ALBEDO = col;
    ALPHA = max(mix(0.55, 0.94, depth), foam);
    ROUGHNESS = mix(0.02, 0.7, foam);
    SPECULAR = 0.9;
}
"""
    var sm := ShaderMaterial.new()
    sm.shader = sh
    sm.set_shader_parameter("hmap", hmap)
    sm.set_shader_parameter("W", float(Sim.W))
    for k in 3:
        var nt := NoiseTexture2D.new()
        nt.width = 512
        nt.height = 512
        nt.seamless = true
        var wn := FastNoiseLite.new()
        wn.frequency = [0.02, 0.035, 0.05][k]
        wn.fractal_octaves = 4
        wn.seed = 7 + k
        nt.noise = wn
        if k < 2:
            nt.as_normal_map = true
            nt.bump_strength = 6.0
        nt.generate_mipmaps = true
        sm.set_shader_parameter(["n1", "n2", "foamtex"][k], nt)
    pm.material = sm
    var mi := MeshInstance3D.new()
    mi.mesh = pm
    mi.position = Vector3(Sim.W / 2.0, 0.05, Sim.W / 2.0)
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    sea_mi = mi


var sway_mats: Array = []
var terrain_mat: ShaderMaterial
var snow_base := 1000.0
var snow_now := -1.0
var sea_mi: MeshInstance3D
var leaf_mats: Array = []
var leaf_tint := Color(1, 1, 1)


func _sway_mat(amount: float) -> ShaderMaterial:
    # leaves move in the wind; stronger when it rains
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
uniform float amount = 0.07;
uniform float wind = 1.0;
uniform vec3 season = vec3(1.0);
uniform vec3 focus = vec3(-1000.0);
uniform float cut_r = 3.2;
void see_through(vec3 vtx, mat4 inv_view, vec2 fc) {
    // leaves between the camera and the person you look at open up, so they never vanish under the canopy
    vec3 wp = (inv_view * vec4(vtx, 1.0)).xyz;
    vec3 cp = inv_view[3].xyz;
    vec3 seg = focus - cp;
    float l2 = max(dot(seg, seg), 0.001);
    float tt = clamp(dot(wp - cp, seg) / l2, 0.0, 1.0);
    float d = length(wp - (cp + seg * tt));
    float r = cut_r * (0.35 + 0.65 * tt);
    if (tt < 0.985 && d < r) {
        float edge = smoothstep(r * 0.55, r, d);
        float dither = fract(dot(floor(fc), vec2(0.5, 0.25)) + 0.125);
        if (dither >= edge * 0.9) {
            discard;
        }
    }
}
void vertex() {
    vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float h = VERTEX.y + 0.8;
    float s = sin(TIME * 1.4 * wind + wp.x * 0.35 + wp.z * 0.27) + 0.4 * sin(TIME * 3.1 + wp.z);
    VERTEX.x += s * amount * h * wind;
    VERTEX.z += s * amount * 0.6 * h * wind;
}
void fragment() {
    see_through(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy);
    ALBEDO = COLOR.rgb * season;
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


const KK := "res://assets/kaykit/"
const TRIBE_KIT := ["blue", "green", "red"]
var kk_mesh := {}
var kk_scenes := {}
var res_groups := {}        # name -> MultiMeshInstance3D
var atlas_tex: Texture2D


func _first_mesh(n: Node) -> MeshInstance3D:
    if n is MeshInstance3D:
        return n
    for c in n.get_children():
        var r := _first_mesh(c)
        if r != null:
            return r
    return null


func _kk_mesh(name: String) -> Mesh:
    # the mesh of a single-object KayKit model, for multimeshes
    if kk_mesh.has(name):
        return kk_mesh[name]
    var ps: PackedScene = load(KK + "env/" + name + ".gltf")
    var inst := ps.instantiate()
    var mi := _first_mesh(inst)
    var m: Mesh = mi.mesh if mi != null else null
    inst.free()
    kk_mesh[name] = m
    return m


func _kk(name: String, sc: float) -> Node3D:
    # a whole KayKit model (buildings, props), scaled to the island
    if not kk_scenes.has(name):
        kk_scenes[name] = load(KK + "env/" + name + ".gltf")
    var ps: PackedScene = kk_scenes[name]
    var n: Node3D = ps.instantiate()
    n.scale = Vector3.ONE * sc
    return n


func _atlas_sway(amount: float) -> ShaderMaterial:
    # KayKit's colour atlas, with leaves that move in the wind
    if atlas_tex == null:
        atlas_tex = load(KK + "env/hexagons_medieval.png")
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float amount = 0.05;
uniform float wind = 1.0;
uniform vec3 season = vec3(1.0);
uniform vec3 focus = vec3(-1000.0);
uniform float cut_r = 3.2;
void see_through(vec3 vtx, mat4 inv_view, vec2 fc) {
    // leaves between the camera and the person you look at open up, so they never vanish under the canopy
    vec3 wp = (inv_view * vec4(vtx, 1.0)).xyz;
    vec3 cp = inv_view[3].xyz;
    vec3 seg = focus - cp;
    float l2 = max(dot(seg, seg), 0.001);
    float tt = clamp(dot(wp - cp, seg) / l2, 0.0, 1.0);
    float d = length(wp - (cp + seg * tt));
    float r = cut_r * (0.35 + 0.65 * tt);
    if (tt < 0.985 && d < r) {
        float edge = smoothstep(r * 0.55, r, d);
        float dither = fract(dot(floor(fc), vec2(0.5, 0.25)) + 0.125);
        if (dither >= edge * 0.9) {
            discard;
        }
    }
}
void vertex() {
    vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
    float h = max(VERTEX.y, 0.0);
    float s = sin(TIME * 1.4 * wind + wp.x * 0.35 + wp.z * 0.27) + 0.4 * sin(TIME * 3.1 + wp.z);
    VERTEX.x += s * amount * h * h * wind;
    VERTEX.z += s * amount * 0.6 * h * h * wind;
}
void fragment() {
    see_through(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy);
    ALBEDO = texture(tex, UV).rgb * season;
    ROUGHNESS = 0.85;
}
"""
    var m := ShaderMaterial.new()
    m.shader = sh
    m.set_shader_parameter("tex", atlas_tex)
    m.set_shader_parameter("amount", amount)
    sway_mats.append(m)
    return m


func _group(name: String, mesh: Mesh, mat: Material) -> MultiMeshInstance3D:
    var mmi := _mm(mesh, false)
    if mat != null:
        mmi.material_override = mat
    res_groups[name] = mmi
    return mmi


var tree_meshes: Array = []


func _bark_mat() -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_texture = _rtex("bark_brown_02_Diffuse.jpg")
    m.normal_enabled = true
    m.normal_texture = _rtex("bark_brown_02_nor_gl.jpg")
    m.uv1_scale = Vector3(2.0, 1.0, 1.0)
    m.albedo_color = Color(1.45, 1.35, 1.25)
    m.roughness = 0.9
    m.rim_enabled = true
    m.rim = 0.25
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    return m


func _leaf_mat(tex: Texture2D, tint: Color) -> ShaderMaterial:
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
render_mode cull_back;
uniform sampler2D leaves : source_color, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float wind = 1.0;
uniform vec3 season = vec3(1.0);
uniform vec3 focus = vec3(-1000.0);
uniform float cut_r = 3.2;
void see_through(vec3 vtx, mat4 inv_view, vec2 fc) {
    // leaves between the camera and the person you look at open up, so they never vanish under the canopy
    vec3 wp = (inv_view * vec4(vtx, 1.0)).xyz;
    vec3 cp = inv_view[3].xyz;
    vec3 seg = focus - cp;
    float l2 = max(dot(seg, seg), 0.001);
    float tt = clamp(dot(wp - cp, seg) / l2, 0.0, 1.0);
    float d = length(wp - (cp + seg * tt));
    float r = cut_r * (0.35 + 0.65 * tt);
    if (tt < 0.985 && d < r) {
        float edge = smoothstep(r * 0.55, r, d);
        float dither = fract(dot(floor(fc), vec2(0.5, 0.25)) + 0.125);
        if (dither >= edge * 0.9) {
            discard;
        }
    }
}
void vertex() {
    vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
    float h = max(VERTEX.y - 1.2, 0.0);
    float s = sin(TIME * 1.3 * wind + wp.x * 0.3 + wp.z * 0.4) + 0.5 * sin(TIME * 2.9 + VERTEX.x * 2.0 + wp.z);
    VERTEX.x += s * 0.035 * h * wind;
    VERTEX.z += s * 0.025 * h * wind;
}
void fragment() {
    see_through(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy);
    vec4 c = texture(leaves, UV);
    ALBEDO = c.rgb * tint * season;
    ALPHA = c.a;
    ALPHA_SCISSOR_THRESHOLD = 0.5;
    ROUGHNESS = 0.7;
    SPECULAR = 0.25;
}
"""
    var m := ShaderMaterial.new()
    m.shader = sh
    m.set_shader_parameter("leaves", tex)
    m.set_shader_parameter("tint", tint)
    sway_mats.append(m)
    return m


func _tube(st: SurfaceTool, pts: Array, r0: float, r1: float, seg: int, vlen: float) -> void:
    # a tapered tube along a list of points (a trunk or a branch)
    var base := st.get_meta("vcount", 0) as int
    var rings := pts.size()
    for r in rings:
        var t := float(r) / float(rings - 1)
        var c: Vector3 = pts[r]
        var dir: Vector3 = ((pts[mini(r + 1, rings - 1)] as Vector3) - (pts[maxi(r - 1, 0)] as Vector3)).normalized()
        var side := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
        var up := side.cross(dir).normalized()
        var rad := lerpf(r0, r1, t)
        for k in seg + 1:
            var a := float(k) / float(seg) * TAU
            var nrm := (side * cos(a) + up * sin(a)).normalized()
            st.set_normal(nrm)
            st.set_uv(Vector2(float(k) / float(seg), t * vlen))
            st.add_vertex(c + nrm * rad)
    for r in rings - 1:
        for k in seg:
            var a := base + r * (seg + 1) + k
            var b := a + seg + 1
            st.add_index(a)
            st.add_index(b)
            st.add_index(a + 1)
            st.add_index(a + 1)
            st.add_index(b)
            st.add_index(b + 1)
    st.set_meta("vcount", base + rings * (seg + 1))


func _make_tree(seed: int, bark: Material, leaves: Material) -> ArrayMesh:
    # a tree from real bark and real leaves: a leaning trunk, a few limbs and a crown of leaf clusters
    var rng := RandomNumberGenerator.new()
    rng.seed = seed
    var am := ArrayMesh.new()
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var hgt := rng.randf_range(2.8, 3.6)
    var lean := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
    var pts: Array = []
    for r in 7:
        var t := float(r) / 6.0
        pts.append(lean * t * t + Vector3(0, hgt * t, 0))
    _tube(st, pts, 0.2, 0.07, 8, hgt * 0.6)
    var top: Vector3 = pts[6]
    var limbs: Array = []
    for b in 4:
        var t0 := rng.randf_range(0.55, 0.85)
        var p0: Vector3 = lean * t0 * t0 + Vector3(0, hgt * t0, 0)
        var ang := rng.randf() * TAU
        var d := Vector3(cos(ang), rng.randf_range(0.5, 0.9), sin(ang)).normalized()
        var ln := rng.randf_range(0.9, 1.4)
        _tube(st, [p0, p0 + d * ln * 0.5 + Vector3(0, 0.1, 0), p0 + d * ln + Vector3(0, 0.25, 0)], 0.07, 0.025, 5, ln * 0.6)
        limbs.append(p0 + d * ln + Vector3(0, 0.25, 0))
    st.generate_tangents()
    st.commit(am)
    am.surface_set_material(0, bark)
    var cst := SurfaceTool.new()
    cst.begin(Mesh.PRIMITIVE_TRIANGLES)
    var centre := top + Vector3(0, 0.3, 0)
    var rad := rng.randf_range(1.5, 1.9)
    var vi := 0
    var anchors: Array = [centre]
    anchors.append_array(limbs)
    for k in 30:
        var anc: Vector3 = anchors[k % anchors.size()]
        var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 1.0), rng.randf_range(-1, 1)).normalized()
        var p := anc.lerp(centre, 0.4) + Vector3(dir.x * rad, dir.y * rad * 0.7, dir.z * rad) * rng.randf_range(0.3, 0.85)
        var sz := rng.randf_range(1.1, 1.6)
        var face := (p - centre + Vector3(rng.randf_range(-0.6, 0.6), 0.6, rng.randf_range(-0.6, 0.6))).normalized()
        var t1 := face.cross(Vector3.UP if absf(face.y) < 0.95 else Vector3.RIGHT).normalized()
        var t2 := face.cross(t1).normalized()
        var rot := rng.randf() * TAU
        var u := t1 * cos(rot) + t2 * sin(rot)
        var v := u.cross(face).normalized()
        var corners := [p - u * sz * 0.5 - v * sz * 0.5, p + u * sz * 0.5 - v * sz * 0.5, p + u * sz * 0.5 + v * sz * 0.5, p - u * sz * 0.5 + v * sz * 0.5]
        var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
        # both sides of the card, each lit as part of a round crown
        for side in 2:
            for q in 4:
                var cp: Vector3 = corners[q]
                cst.set_normal(((cp - centre) * Vector3(1, 1.3, 1)).normalized())
                cst.set_uv(uvs[q])
                cst.add_vertex(cp)
            if side == 0:
                for ix in [0, 1, 2, 0, 2, 3]:
                    cst.add_index(vi + ix)
            else:
                for ix in [0, 2, 1, 0, 3, 2]:
                    cst.add_index(vi + ix)
            vi += 4
    cst.commit(am)
    am.surface_set_material(1, leaves)
    return am


func _build_resources() -> void:
    var bark := _bark_mat()
    var la := _leaf_mat(_rtex("leaf_cluster_a.png"), Color(1, 1, 1))
    var lb := _leaf_mat(_rtex("leaf_cluster_b.png"), Color(0.95, 1.0, 0.9))
    leaf_mats = [[la, Color(1, 1, 1)], [lb, Color(0.95, 1.0, 0.9)]]
    tree_meshes = [_make_tree(11, bark, la), _make_tree(23, bark, lb), _make_tree(37, bark, la)]
    var bush := SphereMesh.new()
    bush.radius = 0.5
    bush.height = 0.8
    bush.radial_segments = 9
    bush.rings = 5
    var berry := SphereMesh.new()
    berry.radius = 0.09
    berry.height = 0.18
    berry.radial_segments = 6
    berry.rings = 3
    var ore := PrismMesh.new()
    ore.size = Vector3(0.35, 0.7, 0.35)
    var fish := SphereMesh.new()
    fish.radius = 0.1
    fish.height = 0.2
    fish.radial_segments = 6
    fish.rings = 3
    for k in 3:
        _group(["treeA", "treeB", "treeC"][k], tree_meshes[k], null)
    _group("stump", _real_meshes("tree_stump_01")[0], null)
    var rocks := _real_meshes("rock_moss_set_02")
    _group("rockA", rocks[0], null)
    _group("rockC", rocks[2], null)
    _group("rockE", rocks[4 % rocks.size()], null)
    _group("bush", _real_meshes("shrub_03")[0], null)
    var brm := _mm(berry)
    brm.material_override = _vc_mat()
    (brm.material_override as StandardMaterial3D).roughness = 0.35
    res_groups["berry"] = brm
    res_groups["ore"] = _mm(ore)
    res_groups["fish"] = _mm(fish)
    _sync_resources()


func _sync_resources() -> void:
    var xf := {}
    var cols := {"berry": [], "ore": [], "fish": []}
    for k in res_groups.keys():
        xf[k] = []
    for i in sim.nodes.size():
        var nd: Dictionary = sim.nodes[i]
        var full: float = clampf(float(nd.amt) / float(nd.max), 0.0, 1.0)
        var h0: float = sim.height_at(nd.x, nd.z)
        var rot := float(i % 17) * 0.37
        var t: int = nd.t
        if t == Sim.WOOD:
            if full > 0.1:
                var sc := (0.7 + 0.35 * full) * (0.9 + 0.05 * float(i % 5))
                xf[["treeA", "treeB", "treeC"][i % 3]].append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(sc, sc, sc)), Vector3(nd.x, h0 - 0.05, nd.z)))
            else:
                xf["stump"].append(Transform3D(Basis(Vector3.UP, rot), Vector3(nd.x, h0 + 0.1, nd.z)))
        elif t == Sim.STONE:
            var sc2 := 1.7 * (0.45 + 0.55 * full)
            xf[["rockA", "rockC", "rockE"][i % 3]].append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(sc2, sc2 * 1.3, sc2)), Vector3(nd.x, h0 - 0.08, nd.z)))
        elif t == Sim.FOOD:
            var sc3 := 2.6 + 0.6 * full
            xf["bush"].append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(sc3, sc3, sc3)), Vector3(nd.x, h0 - 0.02, nd.z)))
            sc3 = 0.75 + 0.25 * full
            var nb := int(round(full * 7.0))
            for q in nb:
                var ba := rot + float(q) * 2.4
                var bh := 0.12 + 0.22 * float((q * 3) % 4) / 3.0
                var br := 0.42 * sc3 * (1.0 - bh * 0.8)
                xf["berry"].append(Transform3D(Basis(), Vector3(nd.x + cos(ba) * br * 0.8, h0 + 0.25 + bh * sc3 * 1.2, nd.z + sin(ba) * br * 0.8)))
                cols["berry"].append(Color(0.86, 0.08, 0.22) if q % 3 != 0 else Color(0.55, 0.12, 0.5))
        elif t == Sim.ORE:
            var sc4 := 0.35 + 0.65 * full
            xf["ore"].append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(sc4, sc4, sc4)), Vector3(nd.x, h0 + 0.3, nd.z)))
            cols["ore"].append(Color(0.55, 0.35, 0.9))
        else:
            # a small school of dark fish just under the surface; fewer as they are caught
            var nf := int(round(1.0 + full * 5.0))
            for q in nf:
                var fa: float = rot + float(q) * 1.26 + float(sim.time) * 0.15
                var fr := 0.35 + 0.25 * float(q % 3)
                xf["fish"].append(Transform3D(Basis(Vector3.UP, -fa).scaled(Vector3(1.0, 0.45, 2.6)), Vector3(nd.x + cos(fa) * fr, -0.22 - 0.06 * float(q % 2), nd.z + sin(fa) * fr)))
                cols["fish"].append(Color(0.16, 0.22, 0.26))
    for k in res_groups.keys():
        var mm: MultiMesh = res_groups[k].multimesh
        var list: Array = xf[k]
        mm.instance_count = list.size()
        for j in list.size():
            mm.set_instance_transform(j, list[j])
            if cols.has(k):
                mm.set_instance_color(j, cols[k][j])
    sim.nodes_dirty = false


func _build_grass() -> void:
    # tens of thousands of grass tufts and wildflowers that move in the wind
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for k in 4:
        var a := float(k) * TAU / 4.0 + 0.4
        var dir := Vector3(cos(a), 0, sin(a))
        var side := Vector3(-dir.z, 0, dir.x) * 0.07
        var base := dir * 0.06
        var tip := dir * 0.22 + Vector3(0, 0.42 + 0.08 * float(k % 2), 0)
        for v in [[base - side, Color(0.82, 0.86, 0.74)], [base + side, Color(0.82, 0.86, 0.74)], [tip, Color(1.25, 1.25, 1.05)]]:
            st.set_color(v[1])
            st.set_normal(Vector3.UP)
            st.add_vertex(v[0])
    var tuft := st.commit()
    var sh := Shader.new()
    sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform float wind = 1.0;
uniform vec3 season = vec3(1.0);
void vertex() {
    vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
    float h = max(VERTEX.y, 0.0);
    float s = sin(TIME * 1.8 * wind + wp.x * 0.5 + wp.z * 0.4) + 0.5 * sin(TIME * 3.3 + wp.z * 0.8);
    VERTEX.x += s * 0.14 * h * wind;
    VERTEX.z += s * 0.08 * h * wind;
    NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
    ALBEDO = COLOR.rgb * season;
    ROUGHNESS = 0.95;
}
"""
    var gm := ShaderMaterial.new()
    gm.shader = sh
    sway_mats.append(gm)
    var grass := _mm(tuft)
    grass.material_override = gm
    grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var fl := SphereMesh.new()
    fl.radius = 0.08
    fl.height = 0.12
    fl.radial_segments = 5
    fl.rings = 2
    var flowers := _mm(fl)
    flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var rng := RandomNumberGenerator.new()
    rng.seed = sim.seed_value + 99
    var gx: Array = []
    var gc: Array = []
    var fx: Array = []
    var fc: Array = []
    var tries := 9000 if hq else (1500 if phone_web else 4000)
    var petals := [Color(1, 1, 0.95), Color(1.0, 0.85, 0.3), Color(1.0, 0.55, 0.7), Color(0.7, 0.6, 1.0), Color(1.0, 0.45, 0.35)]
    for n in tries:
        var x := rng.randf_range(1.0, Sim.W - 1.0)
        var z := rng.randf_range(1.0, Sim.W - 1.0)
        var b: int = sim.biome_at(x, z)
        var keep := 0.0
        if b == Sim.B_GRASS:
            keep = 1.0
        elif b == Sim.B_FOREST:
            keep = 0.45
        elif b == Sim.B_HILLS:
            keep = 0.3
        if rng.randf() > keep:
            continue
        var near_camp := false
        for t in sim.tribes:
            if absf(t.cx - x) < 2.6 and absf(t.cz - z) < 2.6:
                near_camp = true
        if near_camp:
            continue
        var y: float = sim.height_at(x, z)
        if y < 0.2:
            continue
        var sc := rng.randf_range(0.7, 1.5)
        var i: int = sim.cell(x, z)
        var base := _biome_color(b, sim.heights[i], i).lerp(Color(0.5, 0.55, 0.3), 0.6).lightened(0.12)
        gx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.3), sc)), Vector3(x, y - 0.03, z)))
        gc.append(base)
        if b == Sim.B_GRASS and rng.randf() < 0.025:
            fx.append(Transform3D(Basis(), Vector3(x + 0.15, y + 0.32 * sc, z)))
            fc.append(petals[rng.randi() % petals.size()])
    # a real forest around the trees people can chop, and scanned grass and ferns on the ground
    var forest: Array = [[], [], []]
    var clumps: Array = [[], []]
    var ferns: Array = [[], []]
    var n_trees := 700 if hq else (160 if phone_web else 320)
    var n_clumps := 1500 if hq else (90 if phone_web else 300)
    var n_ferns := 500 if hq else (40 if phone_web else 120)
    var tries2 := 0
    while tries2 < 40000 and (n_trees > 0 or n_clumps > 0 or n_ferns > 0):
        tries2 += 1
        var x := rng.randf_range(1.0, Sim.W - 1.0)
        var z := rng.randf_range(1.0, Sim.W - 1.0)
        var b: int = sim.biome_at(x, z)
        var y: float = sim.height_at(x, z)
        if y < 0.35:
            continue
        var camp := false
        for t in sim.tribes:
            if absf(t.cx - x) < 4.0 and absf(t.cz - z) < 4.0:
                camp = true
        if b == Sim.B_FOREST and n_trees > 0 and not camp and rng.randf() < 0.6:
            var sc := rng.randf_range(0.8, 1.25)
            forest[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.15), sc)), Vector3(x, y - 0.05, z)))
            n_trees -= 1
        elif (b == Sim.B_GRASS or b == Sim.B_HILLS) and n_clumps > 0:
            var sc := rng.randf_range(2.0, 3.2)
            clumps[rng.randi() % 2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(x, y - 0.02, z)))
            n_clumps -= 1
        elif b == Sim.B_FOREST and n_ferns > 0:
            var sc := rng.randf_range(1.4, 2.2)
            ferns[rng.randi() % 2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(x, y - 0.03, z)))
            n_ferns -= 1
    var gm2 := _real_meshes("grass_medium_02")
    var fm := _real_meshes("fern_02")
    var sets := [[tree_meshes[0], forest[0]], [tree_meshes[1], forest[1]], [tree_meshes[2], forest[2]],
        [gm2[3 % gm2.size()], clumps[0]], [gm2[4 % gm2.size()], clumps[1]], [fm[0], ferns[0]], [fm[1 % fm.size()], ferns[1]]]
    for pair in sets:
        var mmi := _mm(pair[0], false)
        var arr: Array = pair[1]
        mmi.multimesh.instance_count = arr.size()
        for j in arr.size():
            mmi.multimesh.set_instance_transform(j, arr[j])
    grass.multimesh.instance_count = gx.size()
    for j in gx.size():
        grass.multimesh.set_instance_transform(j, gx[j])
        grass.multimesh.set_instance_color(j, gc[j])
    flowers.multimesh.instance_count = fx.size()
    for j in fx.size():
        flowers.multimesh.set_instance_transform(j, fx[j])
        flowers.multimesh.set_instance_color(j, fc[j])


func _build_camps() -> void:
    for t in sim.tribes:
        _build_camp(t)
    _sync_huts()


func _build_camp(t: Dictionary) -> void:
    # one tribe's home: banner, stockpiles, fire; built again elsewhere when they have to move
    for _once in 1:
        var root := Node3D.new()
        var h0: float = sim.height_at(t.cx, t.cz)
        root.position = Vector3(t.cx, h0, t.cz)
        add_child(root)
        if camp_nodes.size() > int(t.id):
            camp_nodes[int(t.id)] = root
        else:
            camp_nodes.append(root)
        var col: Color = t.color
        # the tribe's banner
        var flag := _banner(col)
        flag.position = Vector3(1.4, 0, 0.4)
        root.add_child(flag)
        # stockpiles that grow with what the tribe has gathered
        var lumber := _log_pile()
        lumber.name = "PileWood"
        lumber.position = Vector3(-1.6, 0, 1.2)
        root.add_child(lumber)
        var stonepile := _stone_pile()
        stonepile.name = "PileStone"
        stonepile.position = Vector3(-1.8, 0, -1.0)
        root.add_child(stonepile)
        var sack := _food_baskets()
        sack.name = "PileFood"
        sack.position = Vector3(0.9, 0, -1.5)
        root.add_child(sack)
        # fire pit: flames and smoke once the tribe has discovered fire
        _camp_fx(root, t.id)
        audio.add_fire(root.position + Vector3(0, 0.5, 0))
        var light := OmniLight3D.new()
        light.light_color = Color(1.0, 0.6, 0.3)
        light.omni_range = 9.0
        light.light_energy = 1.0
        light.position = Vector3(0, 1.0, 0)
        root.add_child(light)
        if fire_lights.size() > int(t.id):
            fire_lights[int(t.id)] = light
        else:
            fire_lights.append(light)


var hut_style := {}


var camp_moved := {}
var plot_sig := {}
var ruin_n := 0


func _sync_huts() -> void:
    for k in sim.tribes.size():
        var t0: Dictionary = sim.tribes[k]
        if int(camp_moved.get(k, 0)) != int(t0.get("moved", 0)):
            # they moved: the old camp stays behind as ruins, a new one rises on higher ground
            camp_moved[k] = int(t0.get("moved", 0))
            (camp_nodes[k] as Node3D).queue_free()
            _build_camp(t0)
            hut_style.erase(k)
            plot_sig.erase(k)
            for key in built.keys():
                if String(key).begins_with("%d:" % k):
                    built.erase(key)
    while ruin_n < sim.ruins.size():
        var ru: Dictionary = sim.ruins[ruin_n]
        ruin_n += 1
        add_child(_ruin(float(ru.x), float(ru.z)))
    for k in sim.tribes.size():
        var t: Dictionary = sim.tribes[k]
        var root: Node3D = camp_nodes[k]
        var ag: int = sim.age_index(t)
        var style := "round" if ag < 2 else ("timber" if ag < 4 else "stone")
        if hut_style.get(k, "") != style:
            # better homes replace the tents when the tribe learns to work stone and wood
            for c in root.get_children():
                if String(c.name).begins_with("Hut"):
                    c.free()
            hut_style[k] = style
        var have := 0
        for c in root.get_children():
            if String(c.name).begins_with("Hut"):
                have += 1
        if have > int(t.huts):
            # homes lost to an earthquake
            for c in root.get_children():
                if String(c.name).begins_with("Hut") and int(String(c.name).substr(3)) >= int(t.huts):
                    c.free()
            have = int(t.huts)
        var hp: Array = t.get("hut_pos", [])
        for n in range(have, int(t.huts)):
            var a := n * 2.4 + 0.6
            var r := 3.8 + 0.7 * (n % 3)
            if n < hp.size():
                var v: Vector2 = hp[n]
                a = atan2(v.y - float(t.cz), v.x - float(t.cx))
                r = Vector2(v.x - float(t.cx), v.y - float(t.cz)).length()
            var hx: float = t.cx + cos(a) * r
            var hz: float = t.cz + sin(a) * r
            # homes stand on dry land: turn around the camp until there is ground
            for tries in 12:
                if sim.land(hx, hz) and sim.height_at(hx, hz) > 0.25:
                    break
                a += 0.55
                r = maxf(2.8, r - 0.1)
                hx = t.cx + cos(a) * r
                hz = t.cz + sin(a) * r
            var hut: Node3D = _home(style, n)
            hut.name = "Hut%d" % n
            hut.position = Vector3(cos(a) * r, sim.height_at(hx, hz) - root.position.y - 0.05, sin(a) * r)
            hut.rotation.y = -a + PI / 2.0
            root.add_child(hut)
        _tech_buildings(k)
        _plots(k)
    sim.huts_dirty = false
    _sync_streets()


func _plots(k: int) -> void:
    # shrines, statues, an idol, fields, a market and a tower, where the town plan put them
    var t: Dictionary = sim.tribes[k]
    var root: Node3D = camp_nodes[k]
    var sig := ""
    for p in t.get("plots", []):
        sig += "%s%.0f%.0f|" % [p.k, float(p.x), float(p.z)]
    if String(plot_sig.get(k, "")) == sig:
        return
    plot_sig[k] = sig
    for c in root.get_children():
        if String(c.name).begins_with("Plot"):
            c.free()
    var i := 0
    for p in t.get("plots", []):
        var node: Node3D
        match String(p.k):
            "shrine":
                node = _shrine()
            "statue":
                node = _statue(String(p.what))
            "idol":
                node = _idol()
            "farm":
                node = _field()
            "market":
                node = _market(t.color)
            "tower":
                node = _tower()
            _:
                continue
        node.name = "Plot%d" % i
        i += 1
        var px: float = float(p.x)
        var pz: float = float(p.z)
        node.position = Vector3(px - root.position.x, sim.height_at(px, pz) - root.position.y - 0.05, pz - root.position.z)
        node.rotation.y = atan2(root.position.x - px, root.position.z - pz)
        root.add_child(node)


var street_mm := {}
var street_t := 0.0


func _sync_streets() -> void:
    # the ground they walk most is worn into paths of bare earth
    for k in sim.tribes.size():
        var t: Dictionary = sim.tribes[k]
        var cells: Array = sim.streets(t)
        if not street_mm.has(k):
            var mmi := MultiMeshInstance3D.new()
            var mm := MultiMesh.new()
            mm.transform_format = MultiMesh.TRANSFORM_3D
            var pm := PlaneMesh.new()
            pm.size = Vector2(1.25, 1.25)
            mm.mesh = pm
            mmi.multimesh = mm
            var m := _rmat("brown_mud_02", 0.5, Color(0.92, 0.85, 0.75))
            mmi.material_override = m
            mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            add_child(mmi)
            street_mm[k] = mmi
        var mm2: MultiMesh = (street_mm[k] as MultiMeshInstance3D).multimesh
        mm2.instance_count = cells.size()
        for j in cells.size():
            var c: Vector2 = cells[j]
            var h: float = sim.height_at(c.x, c.y)
            var nrm := Vector3(sim.height_at(c.x - 0.5, c.y) - sim.height_at(c.x + 0.5, c.y), 1.0, sim.height_at(c.x, c.y - 0.5) - sim.height_at(c.x, c.y + 0.5)).normalized()
            var bz := Vector3.FORWARD.slide(nrm).normalized()
            var bx := nrm.cross(bz).normalized()
            var b := Basis(bx, nrm, -bz).rotated(nrm, float(j % 7) * 0.4)
            mm2.set_instance_transform(j, Transform3D(b, Vector3(c.x, h + 0.06, c.y)))


func _shrine() -> Node3D:
    var n := Node3D.new()
    var stone := _rmat("rock_wall_08", 0.6)
    var wood := _rmat("rough_wood", 0.6)
    _mpart(n, _box(Vector3(1.6, 0.35, 1.6)), stone, Vector3(0, 0.17, 0))
    for c in [Vector2(-0.6, -0.6), Vector2(0.6, -0.6), Vector2(-0.6, 0.6), Vector2(0.6, 0.6)]:
        _mpart(n, _cyl(0.07, 0.08, 1.5, 6), wood, Vector3(c.x, 1.05, c.y))
    var roof := PrismMesh.new()
    roof.size = Vector3(1.9, 0.7, 1.9)
    _mpart(n, roof, _rmat("thatch_roof_angled", 0.9), Vector3(0, 2.1, 0))
    _mpart(n, _box(Vector3(0.45, 0.5, 0.45)), stone, Vector3(0, 0.6, 0))
    var flame := _mpart(n, _pm("sph_flame", Vector3(0.1, 0.22, 0)), _mat("candle", Color(1.0, 0.7, 0.3), 4.0), Vector3(0, 0.98, 0))
    flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var l := OmniLight3D.new()
    l.light_color = Color(1.0, 0.7, 0.4)
    l.light_energy = 0.8
    l.omni_range = 4.0
    l.position = Vector3(0, 1.2, 0)
    n.add_child(l)
    return n


const STATUE_SIGN := {"rain": [Color(0.4, 0.7, 1.0), "drop"], "lightning": [Color(1.0, 0.9, 0.4), "bolt"], "food": [Color(0.85, 0.15, 0.25), "berries"],
    "forest": [Color(0.3, 0.8, 0.35), "tree"], "stone": [Color(0.7, 0.68, 0.64), "rock"], "bless": [Color(1.0, 0.95, 0.75), "sun"],
    "inspire": [Color(1.0, 0.85, 0.4), "sun"], "feast": [Color(1.0, 0.6, 0.3), "berries"], "praise": [Color(1.0, 0.9, 0.6), "sun"]}


func _statue(kind: String) -> Node3D:
    # the god in stone, arms raised, holding what they remember you for
    var n := Node3D.new()
    var stone := _rmat("aerial_rocks_02", 0.5, Color(1.05, 1.02, 0.98))
    _mpart(n, _box(Vector3(1.3, 0.9, 1.3)), _rmat("rock_wall_08", 0.5), Vector3(0, 0.45, 0))
    _mpart(n, _cyl(0.32, 0.45, 1.5, 10), stone, Vector3(0, 1.65, 0))
    _mpart(n, _pm("sph_head", Vector3(0.3, 0.6, 0)), stone, Vector3(0, 2.62, 0))
    _mpart(n, _cyl(0.1, 0.12, 0.95, 6), stone, Vector3(-0.42, 2.55, 0), Vector3(0, 0, 0.45))
    _mpart(n, _cyl(0.1, 0.12, 0.95, 6), stone, Vector3(0.42, 2.55, 0), Vector3(0, 0, -0.45))
    var sg: Array = STATUE_SIGN.get(kind, [Color(1, 0.9, 0.6), "sun"])
    var col: Color = sg[0]
    var glow := _mat("sign_" + kind, col, 2.5)
    match String(sg[1]):
        "drop":
            _mpart(n, _pm("sph_drop", Vector3(0.22, 0.5, 0)), glow, Vector3(0, 3.35, 0))
        "bolt":
            _mpart(n, _box(Vector3(0.1, 0.45, 0.08)), glow, Vector3(-0.08, 3.5, 0), Vector3(0, 0, 0.5))
            _mpart(n, _box(Vector3(0.1, 0.45, 0.08)), glow, Vector3(0.08, 3.15, 0), Vector3(0, 0, 0.5))
        "berries":
            for b in 4:
                _mpart(n, _pm("sph_berry", Vector3(0.12, 0.24, 0)), glow, Vector3(0.14 * cos(b * 1.6), 3.3 + 0.1 * (b % 2), 0.14 * sin(b * 1.6)))
        "tree":
            var cone := _cyl(0.0, 0.32, 0.7, 8)
            _mpart(n, cone, glow, Vector3(0, 3.45, 0))
        "rock":
            _mpart(n, _box(Vector3(0.4, 0.35, 0.35)), glow, Vector3(0, 3.3, 0), Vector3(0.3, 0.5, 0.2))
        _:
            _mpart(n, _pm("sph_sun", Vector3(0.25, 0.5, 0)), glow, Vector3(0, 3.4, 0))
    n.scale = Vector3.ONE * 1.25
    return n


func _idol() -> Node3D:
    # a crude stone face with glowing eyes, in a ring of stones
    var n := Node3D.new()
    var dark := _rmat("aerial_rocks_02", 0.6, Color(0.45, 0.42, 0.4))
    _mpart(n, _box(Vector3(0.9, 2.2, 0.7)), dark, Vector3(0, 1.1, 0), Vector3(0, 0, 0.04))
    _mpart(n, _box(Vector3(1.1, 0.3, 0.85)), dark, Vector3(0, 2.3, 0))
    for e in [-0.2, 0.2]:
        _mpart(n, _pm("sph_eye", Vector3(0.08, 0.16, 0)), _mat("idol_eye", Color(1.0, 0.2, 0.1), 4.0), Vector3(e, 1.75, 0.36))
    _mpart(n, _box(Vector3(0.5, 0.1, 0.05)), _mat("doorway", Color(0.06, 0.05, 0.04)), Vector3(0, 1.3, 0.36))
    for i in 7:
        var a := float(i) / 7.0 * TAU
        _mpart(n, _box(Vector3(0.35, 0.4, 0.3)), dark, Vector3(cos(a) * 1.3, 0.2, sin(a) * 1.3), Vector3(0, a, 0.1))
    return n


func _market(col: Color) -> Node3D:
    var n := Node3D.new()
    var wood := _rmat("rough_wood", 0.6)
    var cloth := StandardMaterial3D.new()
    cloth.albedo_color = col.lerp(Color(0.95, 0.9, 0.8), 0.35)
    cloth.roughness = 0.95
    for st in 2:
        var ox := -1.0 + 2.0 * float(st)
        for c in [Vector2(-0.6, -0.5), Vector2(0.6, -0.5), Vector2(-0.6, 0.5), Vector2(0.6, 0.5)]:
            _mpart(n, _cyl(0.05, 0.06, 1.4, 6), wood, Vector3(ox + c.x, 0.7, c.y))
        _mpart(n, _box(Vector3(1.5, 0.06, 1.3)), cloth, Vector3(ox, 1.45, 0), Vector3(0.15, 0, 0))
        _mpart(n, _box(Vector3(1.3, 0.12, 0.6)), wood, Vector3(ox, 0.75, 0.2))
        var bk := _food_baskets()
        bk.scale = Vector3.ONE * 0.5
        bk.position = Vector3(ox, 0.82, 0.2)
        n.add_child(bk)
    return n


func _tower() -> Node3D:
    var n := Node3D.new()
    var wood := _rmat("rough_wood", 0.6)
    for c in [Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]:
        _mpart(n, _cyl(0.09, 0.12, 5.0, 6), wood, Vector3(c.x, 2.5, c.y))
    _mpart(n, _box(Vector3(2.0, 0.15, 2.0)), wood, Vector3(0, 4.3, 0))
    _mpart(n, _box(Vector3(2.0, 0.6, 0.08)), wood, Vector3(0, 4.65, 1.0))
    _mpart(n, _box(Vector3(2.0, 0.6, 0.08)), wood, Vector3(0, 4.65, -1.0))
    var roof := PrismMesh.new()
    roof.size = Vector3(2.4, 0.9, 2.4)
    _mpart(n, roof, _rmat("thatch_roof_angled", 0.9), Vector3(0, 5.6, 0))
    for r in 8:
        _mpart(n, _box(Vector3(0.6, 0.05, 0.08)), wood, Vector3(0, 0.4 + 0.5 * float(r), 0.78))
    return n


func _ruin(x: float, z: float) -> Node3D:
    # what is left of a camp: tumbled stones and burnt timbers
    var n := Node3D.new()
    n.position = Vector3(x, sim.height_at(x, z), z)
    var stone := _rmat("rock_wall_08", 0.5, Color(0.7, 0.68, 0.66))
    var burnt := _rmat("rough_wood", 0.6, Color(0.25, 0.22, 0.2))
    for i in 9:
        var a := float(i) * 2.1
        var r := 1.5 + float(i % 4) * 0.9
        _mpart(n, _box(Vector3(0.6, 0.3 + 0.25 * float(i % 3), 0.4)), stone, Vector3(cos(a) * r, 0.15, sin(a) * r), Vector3(0.2 * float(i % 2), a, 0.25))
    for i in 4:
        var a2 := float(i) * 1.7 + 0.4
        _mpart(n, _cyl(0.08, 0.1, 1.8, 6), burnt, Vector3(cos(a2) * 2.2, 0.12, sin(a2) * 2.2), Vector3(PI / 2.0, a2, 0))
    return n


func _sync_piles() -> void:
    for k in sim.tribes.size():
        var root: Node3D = camp_nodes[k]
        var st: Array = sim.tribes[k].stock
        (root.get_node("PileWood") as Node3D).scale = Vector3.ONE * (0.5 + 1.0 * clampf(float(st[1]) / 30.0, 0.0, 1.0))
        (root.get_node("PileStone") as Node3D).scale = Vector3.ONE * (0.5 + 1.0 * clampf(float(st[2]) / 30.0, 0.0, 1.0))
        (root.get_node("PileFood") as Node3D).scale = Vector3.ONE * (0.7 + 0.8 * clampf(float(st[0]) / 25.0, 0.0, 1.0))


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
    for i in 5:
        var d := MeshInstance3D.new()
        d.mesh = _pm("sph_path", Vector3(0.1, 0.2, 0))
        d.material_override = _mat("path", Color(0.55, 0.85, 1.0), 2.5)
        d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        d.visible = false
        add_child(d)
        path_dots.append(d)


var pmesh := {}
var path_dots: Array = []
var fx_budget := 0.0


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


const CHAR_KIT := ["Rogue_Hooded", "Barbarian", "Knight"]
const HIDE_PARTS := ["Shield", "Sword", "Crossbow", "Knife", "Throwable", "Mug", "Axe", "Spellbook", "Wand", "Staff"]
var char_scenes := {}
var cheer := {}          # person id -> time until which they cheer
var press_spots := {}    # person id -> where they were when the finger came down


func _person_node(pp) -> Node3D:
    # each tribe has its own look; about one in five is a shaman in robes
    var n := Node3D.new()
    # everyone looks different: body, height, build and colouring vary person to person
    var hrng := RandomNumberGenerator.new()
    hrng.seed = int(pp.id) * 7919 + 13
    if _human_ready():
        return _person_human(pp, n, hrng)
    var kinds := ["Rogue_Hooded", "Barbarian", "Knight", "Mage"]
    var kind: String = kinds[hrng.randi() % kinds.size()]
    if not char_scenes.has(kind):
        var ps: PackedScene = load(KK + "characters/" + kind + ".glb")
        char_scenes[kind] = ps
        var probe := ps.instantiate()
        var aps := probe.find_children("*", "AnimationPlayer", true, false)
        if aps.size() > 0:
            var ap0: AnimationPlayer = aps[0]
            for an in ap0.get_animation_list():
                if not String(an).contains("Death"):
                    ap0.get_animation(an).loop_mode = Animation.LOOP_LINEAR
        probe.free()
    var model: Node3D = (char_scenes[kind] as PackedScene).instantiate()
    model.name = "Model"
    model.scale = Vector3.ONE * 0.8
    n.add_child(model)
    var tc: Color = sim.tribes[pp.tribe].color
    var tones := [Color(1.0, 0.92, 0.84), Color(0.86, 0.72, 0.6), Color(0.7, 0.55, 0.44), Color(0.55, 0.42, 0.34), Color(0.95, 0.85, 0.75), Color(0.8, 0.66, 0.52)]
    var person_tint: Color=tones[3].lerp(tones[0],pp.appearance.x).lerp(tc,0.12)
    n.set_meta("h", 0.88+0.22*pp.appearance.y)
    n.set_meta("w", 0.9+0.22*pp.appearance.z)
    _tribe_disc(n, tc)
    var axe: Node3D = null
    for m in model.find_children("*", "MeshInstance3D", true, false):
        var mi: MeshInstance3D = m
        var nm := String(mi.name)
        for hp in HIDE_PARTS:
            if nm.contains(hp):
                mi.visible = false
        if nm == "1H_Axe":
            axe = mi
        var base := mi.get_active_material(0)
        if base is StandardMaterial3D:
            var tm := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
            if nm.contains("Cape") or nm.contains("Hat"):
                tm.albedo_color = tc.lightened(0.35)
            else:
                tm.albedo_color = person_tint
            mi.material_override = tm
    var aps2 := model.find_children("*", "AnimationPlayer", true, false)
    n.set_meta("ap", aps2[0] if aps2.size() > 0 else null)
    if axe != null:
        n.set_meta("axe", axe)
    n.set_meta("anim", "")
    return _person_common(n, pp)


# ---------------------------------------------------------------- realistic people (Quaternius, CC0)
const PEOPLE := "res://assets/people/"
const HUMAN_ANIM := {"Idle": "Idle", "Cheer": "Dance", "Running_A": "Jog_Fwd", "Walking_A": "Walk", "1H_Melee_Attack_Chop": "Sword_Attack",
    "Interact": "Interact", "PickUp": "PickUp_Table", "Use_Item": "Idle_Talking", "Lie_Idle": "Sitting_Idle", "Sit_Floor_Idle": "Sitting_Idle"}
const SKIN_TONES := [Color(0.36, 0.24, 0.17), Color(0.47, 0.32, 0.23), Color(0.6, 0.42, 0.3), Color(0.72, 0.52, 0.38),
    Color(0.84, 0.64, 0.5), Color(0.93, 0.76, 0.62), Color(0.98, 0.8, 0.68), Color(1.0, 0.86, 0.74)]   # dark to light
const HAIR_TINTS := [Color(1, 1, 1), Color(0.55, 0.45, 0.38), Color(0.28, 0.22, 0.19), Color(0.16, 0.13, 0.12), Color(1.25, 1.0, 0.62), Color(1.15, 0.62, 0.38)]
var human_ok := -1
var anim_lib: AnimationLibrary
var human_scenes := {}
var skin_mats := {}
var cloth_mats := {}
var hair_mats := {}
var skin_shader: Shader


func _human_ready() -> bool:
    # the realistic people are used when their files are in the build
    if human_ok < 0:
        human_ok = 0
        if ResourceLoader.exists(PEOPLE + "outfits/Male_Peasant.gltf") and ResourceLoader.exists(PEOPLE + "animations.glb") and ResourceLoader.exists(PEOPLE + "Head_Male.gltf"):
            var a: Node = (load(PEOPLE + "animations.glb") as PackedScene).instantiate()
            var aps := a.find_children("*", "AnimationPlayer", true, false)
            if aps.size() > 0:
                var src: AnimationPlayer = aps[0]
                anim_lib = AnimationLibrary.new()
                for nm in src.get_animation_list():
                    var an: Animation = src.get_animation(nm)
                    if not String(nm).begins_with("Death"):
                        an.loop_mode = Animation.LOOP_LINEAR
                    anim_lib.add_animation(nm, an)
                human_ok = 1
            a.free()
        print("people: realistic" if human_ok == 1 else "people: kit")
    return human_ok == 1


func _hscene(path: String) -> PackedScene:
    if not human_scenes.has(path):
        human_scenes[path] = load(path)
    return human_scenes[path]


func _graft(path: String, sk: Skeleton3D) -> Array:
    # take the skinned meshes of another file (a head, a hairstyle) and drive them with this skeleton
    var out: Array = []
    if not ResourceLoader.exists(path):
        return out
    var src: Node = _hscene(path).instantiate()
    for m in src.find_children("*", "MeshInstance3D", true, false):
        var mi: MeshInstance3D = m
        mi.get_parent().remove_child(mi)
        mi.owner = null
        sk.add_child(mi)
        mi.skeleton = NodePath("..")
        out.append(mi)
    src.free()
    return out


func _skin_mat(base: Material, tone: int) -> Material:
    # one skin colour for face, arms and legs: the texture's detail, tinted to the person's tone
    if not (base is StandardMaterial3D) or (base as StandardMaterial3D).albedo_texture == null:
        return base
    var sm := base as StandardMaterial3D
    var key := "%d:%d" % [sm.get_instance_id(), tone]
    if skin_mats.has(key):
        return skin_mats[key]
    if skin_shader == null:
        skin_shader = Shader.new()
        skin_shader.code = """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(0.8, 0.6, 0.5);
uniform float has_normal = 0.0;
void fragment() {
    vec3 c = texture(albedo_tex, UV).rgb;
    float l = dot(c, vec3(0.299, 0.587, 0.114));
    float sat = length(c - vec3(l));
    // skin keeps its shading detail but takes the person's tone; dark cloth and lips stay dark
    ALBEDO = mix(c, tone * clamp(l / 0.32, 0.0, 1.6), smoothstep(0.03, 0.09, sat) * smoothstep(0.08, 0.2, l));
    if (has_normal > 0.5) {
        NORMAL_MAP = texture(normal_tex, UV).rgb;
    }
    ROUGHNESS = 0.62;
    SPECULAR = 0.35;
    BACKLIGHT = tone * 0.25;
}
"""
    var m := ShaderMaterial.new()
    m.shader = skin_shader
    m.set_shader_parameter("albedo_tex", sm.albedo_texture)
    if sm.normal_texture != null:
        m.set_shader_parameter("normal_tex", sm.normal_texture)
        m.set_shader_parameter("has_normal", 1.0)
    m.set_shader_parameter("tone", SKIN_TONES[tone])
    skin_mats[key] = m
    return m


func _cloth_mat(base: Material, tribe: int, variant: int) -> Material:
    # their clothes: one of the outfit's colourways, dyed a little toward the tribe's colour
    if not (base is StandardMaterial3D):
        return base
    var key := "%d:%d:%d" % [base.get_instance_id(), tribe, variant]
    if cloth_mats.has(key):
        return cloth_mats[key]
    var m := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
    if variant == 1:
        var path := ""
        if m.albedo_texture != null and m.albedo_texture.resource_path.contains("Peasant"):
            path = PEOPLE + "outfits/T_Peasant_2_BaseColor.jpg"
        elif m.albedo_texture != null and m.albedo_texture.resource_path.contains("Ranger"):
            path = PEOPLE + "outfits/T_Ranger_3_BaseColor.jpg"
        if path != "" and ResourceLoader.exists(path):
            m.albedo_texture = load(path)
    var tc: Color = sim.tribes[tribe].color
    m.albedo_color = Color(1, 1, 1).lerp(tc.lightened(0.25), 0.28)
    cloth_mats[key] = m
    return m


func _person_human(pp, n: Node3D, hrng: RandomNumberGenerator) -> Node3D:
    # a real-looking person: a body in peasant's or ranger's clothes, a face, hair, a skin tone of their own
    var male := hrng.randf() < 0.5
    var sx := "Male" if male else "Female"
    var outfit: String = ["Peasant", "Peasant", "Peasant", "Ranger"][hrng.randi() % 4]
    var model: Node3D = _hscene(PEOPLE + "outfits/%s_%s.gltf" % [sx, outfit]).instantiate()
    model.name = "Model"
    n.add_child(model)
    var sks := model.find_children("*", "Skeleton3D", true, false)
    if sks.is_empty():
        return _person_common(n, pp)
    var sk: Skeleton3D = sks[0]
    # their inherited looks: skin from dark to light, height, build
    var tone := clampi(int(float(pp.appearance.x) * float(SKIN_TONES.size())), 0, SKIN_TONES.size() - 1)
    var variant := hrng.randi() % 2
    var tribe: int = pp.tribe
    # clothes and the skin showing between them
    for m in model.find_children("*", "MeshInstance3D", true, false):
        var mi: MeshInstance3D = m
        for si in mi.get_surface_override_material_count():
            var base := mi.get_active_material(si)
            var bn := String(base.resource_name) if base != null else ""
            if bn.contains("Regular") or bn.contains("Superhero"):
                mi.set_surface_override_material(si, _skin_mat(base, tone))
            else:
                mi.set_surface_override_material(si, _cloth_mat(base, tribe, variant))
    # a face, eyes and eyebrows
    for mi2 in _graft(PEOPLE + "Head_%s.gltf" % sx, sk):
        var hm: MeshInstance3D = mi2
        for si in hm.get_surface_override_material_count():
            var base2 := hm.get_active_material(si)
            var bn2 := String(base2.resource_name) if base2 != null else ""
            if bn2.contains("Superhero") or bn2.contains("Regular"):
                hm.set_surface_override_material(si, _skin_mat(base2, tone))
        hm.visibility_range_end = 40.0 if String(hm.name).contains("Eye") else 120.0
        if String(hm.name).contains("Eye"):
            hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # hair, and a beard on some men
    var styles: Array = ["Hair_SimpleParted", "Hair_Buzzed", "Hair_Long", "Hair_SimpleParted"] if male else ["Hair_Long", "Hair_Buns", "Hair_BuzzedFemale", "Hair_Long"]
    var hair_tint: Color = HAIR_TINTS[hrng.randi() % HAIR_TINTS.size()]
    var pieces: Array = _graft(PEOPLE + "hair/%s.gltf" % styles[hrng.randi() % styles.size()], sk)
    if male and hrng.randf() < 0.45:
        pieces.append_array(_graft(PEOPLE + "hair/Hair_Beard.gltf", sk))
    for m2 in model.find_children("*", "MeshInstance3D", true, false):
        (m2 as MeshInstance3D).visibility_range_end = 120.0
    for p in pieces:
        var hp: MeshInstance3D = p
        hp.visibility_range_end = 70.0
        for si in hp.get_surface_override_material_count():
            var hb := hp.get_active_material(si)
            if hb is StandardMaterial3D:
                var key := "%d:%s" % [hb.get_instance_id(), hair_tint.to_html()]
                if not hair_mats.has(key):
                    var hmm := (hb as StandardMaterial3D).duplicate() as StandardMaterial3D
                    hmm.albedo_color = hair_tint
                    hair_mats[key] = hmm
                hp.set_surface_override_material(si, hair_mats[key])
    # a tool in the hand for chopping and mining
    var att := BoneAttachment3D.new()
    att.bone_name = "RightHand"
    sk.add_child(att)
    var axe := Node3D.new()
    axe.name = "Axe"
    var wood := _rmat("rough_wood", 0.6)
    _mpart(axe, _cyl(0.018, 0.022, 0.62, 6), wood, Vector3(0, 0.22, 0))
    _mpart(axe, _box(Vector3(0.05, 0.12, 0.16)), _mat("axe_head", Color(0.45, 0.46, 0.48)), Vector3(0, 0.48, 0.06))
    axe.rotation = Vector3(0.0, 0.0, -PI / 2.0)
    axe.position = Vector3(0.04, 0.08, 0.02)
    axe.visible = false
    att.add_child(axe)
    n.set_meta("axe", axe)
    # their own way of moving: the shared library of motions
    var ap := AnimationPlayer.new()
    ap.name = "AP"
    model.add_child(ap)
    ap.root_node = NodePath("..")
    ap.add_animation_library("", anim_lib)
    ap.playback_default_blend_time = 0.25
    n.set_meta("ap", ap)
    n.set_meta("human", true)
    n.set_meta("anim", "")
    n.set_meta("h", (0.9 + 0.16 * float(pp.appearance.y)) * (1.0 if male else 0.95))
    n.set_meta("w", 0.94 + 0.14 * float(pp.appearance.z))
    _tribe_disc(n, sim.tribes[tribe].color)
    return _person_common(n, pp)


func _lineup() -> void:
    # a preview: eight of the island's people side by side on open ground
    var spot := Vector3(48, 0, 48)
    var best := -1e9
    for i in 400:
        var x := randf_range(8.0, Sim.W - 8.0)
        var z := randf_range(8.0, Sim.W - 8.0)
        if not sim.land(x, z) or sim.height_at(x, z) < 0.6:
            continue
        var clear := 0.0
        for nd in sim.nodes:
            if absf(float(nd.x) - x) < 9.0 and absf(float(nd.z) - z) < 9.0:
                clear -= 1.0
        var flat := -absf(sim.height_at(x + 3.0, z) - sim.height_at(x - 3.0, z)) * 3.0
        if clear + flat > best:
            best = clear + flat
            spot = Vector3(x, 0, z)
    var row: Array = []
    for q in sim.people:
        if q.alive and sim.stage(q) >= 3 and row.size() < 8:
            row.append(q)
    var anims := ["Idle", "Walk", "Idle_Talking", "Dance", "Idle", "Interact", "Sword_Attack", "Idle"]
    for i in row.size():
        var nd2: Node3D = _person_node(row[i])
        add_child(nd2)
        var x2 := spot.x + (float(i) - 3.5) * 1.1
        nd2.position = Vector3(x2, sim.height_at(x2, spot.z), spot.z)
        nd2.rotation.y = 0.0
        var ap = nd2.get_meta("ap") if nd2.has_meta("ap") else null
        if ap != null and (ap as AnimationPlayer).has_animation(anims[i]):
            (ap as AnimationPlayer).play(anims[i])
    for q in people_nodes.keys():
        (people_nodes[q] as Node3D).visible = false
    intro = false
    follow = false
    target = spot
    yaw = 0.0
    pitch = 0.1
    dist = 7.5
    cam_ready = false


func _tribe_disc(n: Node3D, tc: Color) -> void:
    # a disc of tribe colour at their feet, so you can tell the tribes apart
    var disc := MeshInstance3D.new()
    var dm := CylinderMesh.new()
    dm.top_radius = 0.42
    dm.bottom_radius = 0.42
    dm.height = 0.02
    dm.radial_segments = 16
    disc.mesh = dm
    var dmat := StandardMaterial3D.new()
    dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    dmat.albedo_color = Color(tc.r, tc.g, tc.b, 0.45)
    disc.material_override = dmat
    disc.position = Vector3(0, 0.04, 0)
    disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.add_child(disc)


func _person_common(n: Node3D, pp) -> Node3D:
    # what every person carries above them: a load, an idea, a plan, a halo, a crown
    var carry := _part(n, _pm("carry", Vector3(0.3, 0.24, 0.24)), _mat("carry0", Color(0.8, 0.2, 0.35)), Vector3(0, 2.0, 0), "Carry")
    carry.visible = false
    var idea := Label3D.new()
    idea.name = "Idea"
    idea.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    idea.font_size = 44
    idea.pixel_size = 0.006
    idea.outline_size = 10
    idea.no_depth_test = true
    idea.modulate = Color(1.0, 0.88, 0.45)
    idea.position = Vector3(0, 2.5, 0)
    idea.visible = false
    n.add_child(idea)
    var tagl := Label3D.new()
    tagl.name = "Tag"
    tagl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tagl.font_size = 34
    tagl.outline_size = 9
    tagl.no_depth_test = true
    tagl.position = Vector3(0, 2.65, 0)
    tagl.visible = false
    n.add_child(tagl)
    var plan := Label3D.new()
    plan.name = "Plan"
    plan.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    plan.font_size = 36
    plan.pixel_size = 0.006
    plan.outline_size = 9
    plan.no_depth_test = true
    plan.modulate = Color(0.62, 0.86, 1.0, 0.9)
    plan.position = Vector3(0, 2.35, 0)
    plan.visible = false
    n.add_child(plan)
    var halo := MeshInstance3D.new()
    halo.name = "Halo"
    var ht := TorusMesh.new()
    ht.inner_radius = 0.13
    ht.outer_radius = 0.15
    ht.rings = 12
    ht.ring_segments = 6
    halo.mesh = ht
    halo.material_override = _mat("halo", Color(1.0, 0.78, 0.3), 0.5)
    halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    halo.position = Vector3(0, 2.08, 0)
    halo.visible = false
    n.add_child(halo)
    var crown := Node3D.new()
    crown.name = "Crown"
    var gold := _mat("crown", Color(1.0, 0.78, 0.25), 0.8)
    gold.metallic = 0.9
    gold.roughness = 0.3
    _mpart(crown, _cyl(0.15, 0.14, 0.09, 12), gold, Vector3.ZERO)
    for i in 5:
        var a := float(i) / 5.0 * TAU
        _mpart(crown, _cyl(0.0, 0.035, 0.12, 4), gold, Vector3(cos(a) * 0.13, 0.1, sin(a) * 0.13))
    crown.position = Vector3(0, 1.93, 0)
    crown.visible = false
    n.add_child(crown)
    n.position = Vector3(pp.x, sim.height_at(pp.x, pp.z), pp.z)
    add_child(n)
    return n


const SHORT_INTENT := ["Food", "Wood", "Stone", "Home", "Eat", "Rest", "Explore"]


func _animate(n: Node3D, pp, moved: bool, tnow: float) -> void:
    var ap = n.get_meta("ap") if n.has_meta("ap") else null
    var want := "Idle"
    if cheer.has(pp.id) and tnow < float(cheer[pp.id]):
        want = "Cheer"
    elif moved:
        want = "Running_A" if (pp.fear > 0.4 or pp.war >= 0) else "Walking_A"
    elif pp.working:
        if pp.intent == 1 or pp.intent == 2:
            want = "1H_Melee_Attack_Chop"
        elif pp.target >= 0 and pp.target < sim.nodes.size() and int(sim.nodes[pp.target].t) == Sim.FISH:
            want = "Interact"
        else:
            want = "PickUp"
    elif pp.intent == 4:
        want = "Use_Item"
    elif pp.intent == 5:
        want = "Lie_Idle" if sim.night() > 0.5 else "Sit_Floor_Idle"
    if n.has_meta("human"):
        want = String(HUMAN_ANIM.get(want, "Idle"))
    if ap != null:
        var player: AnimationPlayer = ap
        if String(n.get_meta("anim")) != want and player.has_animation(want):
            player.play(want, 0.25)
            n.set_meta("anim", want)
        player.speed_scale = clampf(speed, 0.0, 2.5)
    var axe = n.get_meta("axe") if n.has_meta("axe") else null
    if axe != null:
        (axe as Node3D).visible = (pp.intent == 1 or (pp.intent == 2 and n.has_meta("human"))) and pp.working
    n.visible = pp.away <= 0.0
    var idea: Label3D = n.get_node("Idea")
    var forming: String = next_inventor.get(pp.tribe, {}).get(pp.id, "")
    idea.visible = pp.whispered > 0.0 or forming != ""
    if pp.whispered > 0.0:
        idea.text = Sim.INTENTS[pp.intent]
        idea.modulate = Color(1.0, 0.88, 0.45)
    elif forming != "":
        # their mind is close to the tribe's next breakthrough
        idea.text = "Idea forming: %s" % forming
        idea.modulate = Color(1.0, 0.95, 0.6, 0.65 + 0.35 * sin(Time.get_ticks_msec() / 250.0))
    # up close you can read what the planners are thinking, and see whose brains have grown
    var br = pp.brain
    var near := cam_d < 32.0 and n.position.distance_to(cam_t) < 16.0 and n.visible
    var tag: Label3D = n.get_node_or_null("Tag")
    if tag != null:
        var starred: bool = favs.has(pp.id)
        tag.visible = n.visible and (starred or (names_on and near and (sim.chosen < 0 or pp.tribe == sim.chosen)))
        if tag.visible:
            tag.text = ("* " + pp.name) if starred else pp.name
            tag.modulate = Color(1.0, 0.85, 0.3) if starred else Color(1, 1, 1, 0.85)
            tag.fixed_size = starred
            tag.pixel_size = 0.0011 if starred else 0.005
    var plan_l: Label3D = n.get_node("Plan")
    plan_l.visible = near and not idea.visible and br.plan.size() > 0 and br.depth() >= 1 and pp.id != selected_id
    if plan_l.visible:
        var steps: Array = []
        for a in br.plan:
            var w: String = SHORT_INTENT[int(a)]
            if not steps.has(w):
                steps.append(w)
        plan_l.text = "thinks: " + ", then ".join(steps)
    var crown: Node3D = n.get_node("Crown")
    crown.visible = pp.heir
    var halo: MeshInstance3D = n.get_node("Halo")
    halo.visible = near and br.grown >= 2 and not pp.heir
    if halo.visible:
        var hs := 0.8 + 0.06 * float(br.grown)
        halo.scale = Vector3(hs, 1.0, hs)
        halo.material_override = _mat("halo2", Color(1.0, 0.85, 0.45), 1.1) if br.nh >= 16 else _mat("halo", Color(1.0, 0.78, 0.3), 0.5)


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
    for i in 10:
        var c := MeshInstance3D.new()
        c.mesh = _kk_mesh("cloud_big" if i % 2 == 0 else "cloud_small")
        c.material_override = cm
        c.position = Vector3(crng.randf_range(-40, 136), crng.randf_range(30, 38), crng.randf_range(-20, 116))
        c.scale = Vector3.ONE * crng.randf_range(3.0, 5.0)
        c.rotation.y = crng.randf() * TAU
        # never seen, never in the way: the real sky has the clouds; these only cast their moving shadows
        c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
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
    lbl.font_size = 48
    lbl.pixel_size = 0.006
    lbl.outline_size = 12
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
            lbl.text = "Praying"
    if flash > 0.0:
        flash = maxf(0.0, flash - dt * 3.0)
    for f in fans:
        (f as Node3D).rotate_object_local(Vector3(0, 0, 1), dt * 1.5 * maxf(speed, 0.2))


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


var fans: Array = []


func _tech_buildings(k: int) -> void:
    # every breakthrough changes the camp: a workbench, baskets, a spear rack, a granary on stilts, fields of grain,
    # a forge, canoes on the shore, an herb garden and a carved stone of stories
    var t: Dictionary = sim.tribes[k]
    var root: Node3D = camp_nodes[k]
    for id in t.tech.keys():
        var key := "%d:%s" % [k, id]
        if built.has(key) or id == "fire":
            continue
        built[key] = true
        var a := 4.0 + float(Sim.TECHS.map(func(e): return e.id).find(id)) * 0.95
        var r := 7.5
        var wx: float = t.cx + cos(a) * r
        var wz: float = t.cz + sin(a) * r
        if id == "boats":
            # down to the nearest water
            for tries in 24:
                var aa := float(tries) / 24.0 * TAU
                for rr in [6.0, 8.0, 10.0, 12.0]:
                    var x2: float = t.cx + cos(aa) * rr
                    var z2: float = t.cz + sin(aa) * rr
                    if not sim.land(x2, z2):
                        a = aa
                        r = rr - 1.2
                        break
                if r != 7.5:
                    break
            wx = t.cx + cos(a) * r
            wz = t.cz + sin(a) * r
        elif not sim.land(wx, wz):
            r = 5.5
            wx = t.cx + cos(a) * r
            wz = t.cz + sin(a) * r
        var node := Node3D.new()
        node.position = Vector3(cos(a) * r, sim.height_at(wx, wz) - root.position.y - 0.05, sin(a) * r)
        node.rotation.y = -a - PI / 2.0
        root.add_child(node)
        match id:
            "tools":
                node.add_child(_workbench())
            "baskets":
                node.add_child(_food_baskets())
            "spears":
                node.add_child(_spear_rack())
            "granary":
                node.add_child(_granary())
            "farming":
                node.add_child(_field())
            "metal":
                node.add_child(_forge())
                var sm := _particles(0.2, Color(0.4, 0.4, 0.42), 0.0, 8, 3.0, 0.8, 2.5)
                sm.position = Vector3(0.3, 1.8, 0)
                node.add_child(sm)
            "boats":
                node.add_child(_canoe())
                var c2 := _canoe()
                c2.position = Vector3(1.2, 0, 0.6)
                c2.rotation.y = 0.3
                node.add_child(c2)
            "medicine":
                node.add_child(_herb_garden())
            "writing":
                node.add_child(_story_stone())
            "walls":
                # a palisade all round the camp, with a gate
                node.position = Vector3.ZERO
                node.rotation = Vector3.ZERO
                node.add_child(_palisade(t))
            "wheel":
                node.add_child(_cart())
            "sailing":
                node.add_child(_sailboat())
            "temple":
                node.add_child(_temple())
            "library":
                node.add_child(_library())
            "astronomy":
                node.add_child(_observatory())
        # the new building rises out of the ground
        node.scale = Vector3(1, 0.05, 1)
        create_tween().tween_property(node, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


var sea_boats := {}     # expedition start time -> canoe node
var caves := {}


func _sync_sea() -> void:
    # canoes paddling out and back; caves opening in the hills
    var live := {}
    for e in sim.expeditions:
        var key := "%d:%.1f" % [int(e.tribe), float(e.t0)]
        live[key] = true
        if not sea_boats.has(key):
            var b := _canoe()
            add_child(b)
            sea_boats[key] = b
        var f := clampf((sim.time - float(e.t0)) / float(e.dur), 0.0, 1.0)
        var go := f < 0.5
        var k := f * 2.0 if go else (1.0 - f) * 2.0
        var a := Vector3(float(e.sx), 0.05, float(e.sz))
        var to := Vector3(float(e.get("dx", e.sx)), 0.05, float(e.get("dz", e.sz)))
        var boat: Node3D = sea_boats[key]
        boat.position = a.lerp(to, smoothstep(0.0, 1.0, k)) + Vector3(0, sin(Time.get_ticks_msec() / 400.0) * 0.06, 0)
        var dir := (to - a) if go else (a - to)
        boat.rotation.y = atan2(dir.x, dir.z)
    for key in sea_boats.keys():
        if not live.has(key):
            (sea_boats[key] as Node3D).queue_free()
            sea_boats.erase(key)
    for t in sim.tribes:
        if t.cave and not caves.has(t.id):
            var c := Node3D.new()
            c.position = Vector3(float(t.cave_x), sim.height_at(float(t.cave_x), float(t.cave_z)) - 0.3, float(t.cave_z))
            add_child(c)
            var arch := SphereMesh.new()
            arch.radius = 1.6
            arch.height = 2.6
            _mpart(c, arch, _rmat("aerial_rocks_02", 0.4), Vector3.ZERO)
            _mpart(c, _box(Vector3(1.1, 1.3, 0.3)), _mat("cave_dark", Color(0.03, 0.03, 0.03)), Vector3(0, 0.5, 1.45))
            caves[t.id] = c


# ---------------------------------------------------------------- real-material buildings
var rmats := {}


func _rmat(name: String, scale := 1.0, tint := Color.WHITE) -> StandardMaterial3D:
    # a photo-scanned material that wraps any shape (triplanar), so simple shapes read as real thatch, timber and stone
    var key := "%s:%.2f:%s" % [name, scale, tint.to_html()]
    if rmats.has(key):
        return rmats[key]
    var m := StandardMaterial3D.new()
    var path := REAL + "textures/" + name + "_Diffuse.jpg"
    if ResourceLoader.exists(path):
        m.albedo_texture = load(path)
        if ResourceLoader.exists(REAL + "textures/" + name + "_nor_gl.jpg"):
            m.normal_enabled = true
            m.normal_texture = load(REAL + "textures/" + name + "_nor_gl.jpg")
    m.albedo_color = tint
    m.uv1_triplanar = true
    m.uv1_world_triplanar = true
    m.uv1_scale = Vector3.ONE * scale
    m.roughness = 0.9
    m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    rmats[key] = m
    return m


func _mpart(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = mat
    mi.position = pos
    mi.rotation = rot
    parent.add_child(mi)
    return mi


func _cyl(r0: float, r1: float, h: float, seg := 12) -> CylinderMesh:
    var c := CylinderMesh.new()
    c.top_radius = r0
    c.bottom_radius = r1
    c.height = h
    c.radial_segments = seg
    c.rings = 1
    return c


func _box(sz: Vector3) -> BoxMesh:
    var b := BoxMesh.new()
    b.size = sz
    return b


func _home(style: String, n: int) -> Node3D:
    var h := Node3D.new()
    var thatch := _rmat("thatch_roof_angled", 0.9, Color(1.05, 1.0, 0.9))
    var dark := _mat("doorway", Color(0.06, 0.05, 0.04))
    if style == "round":
        # a round hut of mud and timber under a thick thatch cone
        _mpart(h, _cyl(1.15, 1.2, 1.2, 14), _rmat("wood_planks_dirt", 0.8, Color(0.9, 0.85, 0.78)), Vector3(0, 0.6, 0))
        _mpart(h, _cyl(0.06, 1.65, 1.5, 16), thatch, Vector3(0, 1.95, 0))
        _mpart(h, _box(Vector3(0.55, 0.85, 0.12)), dark, Vector3(0, 0.43, 1.15))
    elif style == "timber":
        # a timber house with a pitched thatch roof
        _mpart(h, _box(Vector3(2.6, 1.5, 2.0)), _rmat("wood_planks_dirt", 0.7), Vector3(0, 0.75, 0))
        var roof := PrismMesh.new()
        roof.size = Vector3(3.1, 1.2, 2.4)
        _mpart(h, roof, thatch, Vector3(0, 2.1, 0))
        _mpart(h, _box(Vector3(0.6, 1.0, 0.1)), dark, Vector3(0, 0.5, 1.01))
        _mpart(h, _box(Vector3(0.45, 0.4, 0.1)), dark, Vector3(0.85, 0.95, 1.01))
    else:
        # a stone house with a chimney
        _mpart(h, _box(Vector3(2.8, 1.7, 2.2)), _rmat("rock_wall_08", 0.5), Vector3(0, 0.85, 0))
        var roof2 := PrismMesh.new()
        roof2.size = Vector3(3.3, 1.3, 2.6)
        _mpart(h, roof2, thatch, Vector3(0, 2.35, 0))
        _mpart(h, _box(Vector3(0.45, 1.4, 0.45)), _rmat("rock_wall_08", 0.5), Vector3(0.9, 2.5, -0.4))
        _mpart(h, _box(Vector3(0.65, 1.05, 0.1)), dark, Vector3(-0.4, 0.52, 1.11))
        _mpart(h, _box(Vector3(0.45, 0.45, 0.1)), _mat("window_glow", Color(1.0, 0.75, 0.4), 1.5), Vector3(0.7, 1.05, 1.11))
    h.scale = Vector3.ONE * (0.95 + 0.1 * float(n % 3))
    return h


func _banner(col: Color) -> Node3D:
    var f := Node3D.new()
    _mpart(f, _cyl(0.05, 0.07, 3.4, 6), _rmat("rough_wood", 1.0), Vector3(0, 1.7, 0))
    _mpart(f, _box(Vector3(1.2, 0.8, 0.03)), _mat("banner%s" % col.to_html(), col), Vector3(0.62, 2.9, 0))
    return f


func _log_pile() -> Node3D:
    var p := Node3D.new()
    var bark := _bark_mat()
    for i in 6:
        var row := 0 if i < 3 else (1 if i < 5 else 2)
        var off: float = float(i - [0, 3, 5][row]) - [1.0, 0.5, 0.0][row]
        _mpart(p, _cyl(0.17, 0.17, 1.8, 8), bark, Vector3(off * 0.36, 0.17 + 0.3 * row, 0), Vector3(PI / 2.0, 0, 0))
    return p


func _stone_pile() -> Node3D:
    var p := Node3D.new()
    var rocks := _real_meshes("rock_moss_set_02")
    for i in 4:
        var mi := MeshInstance3D.new()
        mi.mesh = rocks[i % rocks.size()]
        mi.scale = Vector3.ONE * (0.45 - 0.05 * i)
        mi.position = Vector3([0.0, 0.5, -0.4, 0.1][i], 0.0 if i < 3 else 0.25, [0.0, 0.3, 0.35, 0.15][i])
        mi.rotation.y = float(i) * 1.7
        p.add_child(mi)
    return p


func _food_baskets() -> Node3D:
    var p := Node3D.new()
    var weave := _rmat("thatch_roof_angled", 3.0, Color(0.95, 0.8, 0.6))
    var berry := _mat("berrypile", Color(0.75, 0.08, 0.2))
    for i in 3:
        var bp := Vector3([0.0, 0.6, -0.4][i], 0, [0.0, 0.2, 0.5][i])
        _mpart(p, _cyl(0.32, 0.24, 0.4, 12), weave, bp + Vector3(0, 0.2, 0))
        var top := SphereMesh.new()
        top.radius = 0.28
        top.height = 0.22
        _mpart(p, top, berry, bp + Vector3(0, 0.4, 0))
    return p


func _workbench() -> Node3D:
    var p := Node3D.new()
    var wood := _rmat("rough_wood", 1.2)
    _mpart(p, _box(Vector3(1.6, 0.12, 0.8)), _rmat("wood_planks_dirt", 1.0), Vector3(0, 0.82, 0))
    for lx in [-0.7, 0.7]:
        for lz in [-0.32, 0.32]:
            _mpart(p, _box(Vector3(0.1, 0.8, 0.1)), wood, Vector3(lx, 0.4, lz))
    _mpart(p, _cyl(0.35, 0.38, 0.6, 10), _bark_mat(), Vector3(1.4, 0.3, 0.2))
    _mpart(p, _box(Vector3(0.3, 0.12, 0.2)), _rmat("rock_wall_08", 2.0), Vector3(0.2, 0.94, 0.1))
    return p


func _spear_rack() -> Node3D:
    var p := Node3D.new()
    var wood := _rmat("rough_wood", 1.2)
    for px in [-0.7, 0.7]:
        _mpart(p, _cyl(0.05, 0.06, 1.5, 6), wood, Vector3(px, 0.75, 0))
    _mpart(p, _cyl(0.04, 0.04, 1.6, 6), wood, Vector3(0, 1.35, 0), Vector3(0, 0, PI / 2.0))
    for i in 5:
        _mpart(p, _cyl(0.02, 0.03, 2.1, 5), wood, Vector3(-0.5 + 0.25 * i, 1.0, -0.25), Vector3(-0.25, 0, 0))
        _mpart(p, _cyl(0.0, 0.05, 0.2, 5), _rmat("rock_wall_08", 2.0), Vector3(-0.5 + 0.25 * i, 2.04, -0.0), Vector3(-0.25, 0, 0))
    return p


func _granary() -> Node3D:
    var p := Node3D.new()
    var wood := _rmat("rough_wood", 1.0)
    for sx in [-0.6, 0.6]:
        for sz in [-0.6, 0.6]:
            _mpart(p, _cyl(0.07, 0.08, 1.0, 6), wood, Vector3(sx, 0.5, sz))
    var hut := _home("round", 0)
    hut.scale = Vector3(0.75, 0.8, 0.75)
    hut.position = Vector3(0, 1.0, 0)
    p.add_child(hut)
    return p


func _field() -> Node3D:
    # ploughed soil with rows of grain
    var p := Node3D.new()
    var soil := "plowed_field" if ResourceLoader.exists(REAL + "textures/plowed_field_Diffuse.jpg") else "brown_mud_02"
    _mpart(p, _box(Vector3(5.0, 0.15, 3.6)), _rmat(soil, 0.5), Vector3(0, 0.02, 0))
    var gm := _real_meshes("grass_medium_02")
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = gm[4 % gm.size()]
    mm.instance_count = 8 * 6
    for i in 8:
        for j in 6:
            mm.set_instance_transform(i * 6 + j, Transform3D(Basis(Vector3.UP, float(i * 7 + j) * 0.9).scaled(Vector3(2.2, 3.0, 2.2)), Vector3(-2.1 + 0.6 * i, 0.08, -1.4 + 0.56 * j)))
    var mmi := MultiMeshInstance3D.new()
    mmi.multimesh = mm
    var src := mm.mesh.surface_get_material(0)
    if src is StandardMaterial3D:
        # ripening grain: the same scanned grass, turned gold
        var gold := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
        gold.albedo_color = Color(1.25, 0.95, 0.45)
        mmi.material_override = gold
    p.add_child(mmi)
    return p


func _forge() -> Node3D:
    var p := Node3D.new()
    var stone := _rmat("rock_wall_08", 0.6)
    _mpart(p, _box(Vector3(1.6, 1.1, 1.3)), stone, Vector3(0, 0.55, 0))
    _mpart(p, _cyl(0.25, 0.32, 1.2, 8), stone, Vector3(0.3, 1.6, -0.2))
    _mpart(p, _box(Vector3(0.6, 0.45, 0.1)), _mat("forge_glow", Color(1.0, 0.45, 0.1), 4.0), Vector3(0, 0.45, 0.66))
    _mpart(p, _box(Vector3(0.5, 0.35, 0.3)), _rmat("rock_wall_08", 2.0, Color(0.35, 0.35, 0.38)), Vector3(1.2, 0.18, 0.4))
    var l := OmniLight3D.new()
    l.light_color = Color(1.0, 0.5, 0.2)
    l.light_energy = 1.6
    l.omni_range = 4.0
    l.position = Vector3(0, 0.6, 1.0)
    p.add_child(l)
    return p


func _canoe() -> Node3D:
    var p := Node3D.new()
    var hull := _mpart(p, _cyl(0.42, 0.42, 3.4, 12), _rmat("rough_wood", 1.0, Color(0.8, 0.65, 0.5)), Vector3(0, 0.05, 0), Vector3(PI / 2.0, 0, 0))
    hull.scale = Vector3(1.0, 1.0, 0.45)
    _mpart(p, _cyl(0.025, 0.025, 1.8, 5), _rmat("rough_wood", 1.0), Vector3(0.5, 0.25, 0.3), Vector3(0.3, 0, 1.2))
    return p


func _herb_garden() -> Node3D:
    var p := Node3D.new()
    _mpart(p, _box(Vector3(2.4, 0.12, 1.6)), _rmat("brown_mud_02", 0.6), Vector3(0, 0.02, 0))
    var fm := _real_meshes("fern_02")
    for i in 6:
        var mi := MeshInstance3D.new()
        mi.mesh = fm[i % fm.size()]
        mi.scale = Vector3.ONE * 1.2
        mi.position = Vector3(-0.8 + 0.8 * (i % 3), 0.08, -0.4 + 0.8 * (i / 3))
        p.add_child(mi)
    return p


func _palisade(t: Dictionary) -> Node3D:
    var p := Node3D.new()
    var wood := _bark_mat()
    var rad := 9.5
    var n := 64
    var root_y: float = sim.height_at(t.cx, t.cz)
    for i in n:
        var a := float(i) / float(n) * TAU
        if absf(wrapf(a - 0.6, -PI, PI)) < 0.16:
            continue   # the gate
        var x: float = t.cx + cos(a) * rad
        var z: float = t.cz + sin(a) * rad
        if not sim.land(x, z):
            continue
        var h := 1.9 + 0.25 * sin(float(i) * 3.7)
        _mpart(p, _cyl(0.07, 0.13, h, 6), wood, Vector3(cos(a) * rad, sim.height_at(x, z) - root_y + h * 0.5 - 0.1, sin(a) * rad))
    return p


func _cart() -> Node3D:
    var p := Node3D.new()
    var wood := _rmat("wood_planks_dirt", 1.0)
    _mpart(p, _box(Vector3(1.6, 0.35, 1.0)), wood, Vector3(0, 0.75, 0))
    for wx in [-0.55, 0.55]:
        for wz in [-0.56, 0.56]:
            _mpart(p, _cyl(0.38, 0.38, 0.08, 14), _rmat("rough_wood", 1.0), Vector3(wx, 0.38, wz), Vector3(PI / 2.0, 0, 0))
    _mpart(p, _cyl(0.04, 0.04, 1.4, 5), _rmat("rough_wood", 1.0), Vector3(1.4, 0.6, 0), Vector3(0, 0, PI / 2.0 - 0.3))
    for i in 3:
        _mpart(p, _cyl(0.12, 0.12, 1.2, 6), _bark_mat(), Vector3(-0.3 + 0.3 * i, 1.05, 0), Vector3(PI / 2.0, 0, 0))
    return p


func _sailboat() -> Node3D:
    var p := _canoe()
    p.scale = Vector3(1.3, 1.3, 1.3)
    _mpart(p, _cyl(0.04, 0.05, 2.8, 6), _rmat("rough_wood", 1.0), Vector3(0, 1.4, 0))
    var sail := _mpart(p, _box(Vector3(0.02, 1.9, 1.3)), _mat("sail", Color(0.92, 0.88, 0.78)), Vector3(0.05, 1.7, 0.5))
    sail.rotation.y = 0.1
    return p


func _temple() -> Node3D:
    var p := Node3D.new()
    var stone := _rmat("rock_wall_08", 0.45, Color(1.05, 1.02, 0.97))
    _mpart(p, _box(Vector3(4.2, 0.4, 3.2)), stone, Vector3(0, 0.2, 0))
    _mpart(p, _box(Vector3(3.6, 0.3, 2.6)), stone, Vector3(0, 0.55, 0))
    for px in [-1.4, -0.47, 0.47, 1.4]:
        for pz in [-1.0, 1.0]:
            _mpart(p, _cyl(0.17, 0.2, 2.2, 10), stone, Vector3(px, 1.8, pz))
    var roof := PrismMesh.new()
    roof.size = Vector3(4.0, 0.9, 2.9)
    _mpart(p, roof, stone, Vector3(0, 3.35, 0))
    _mpart(p, _box(Vector3(0.5, 0.5, 0.5)), _mat("altar_glow", Color(1.0, 0.85, 0.5), 2.5), Vector3(0, 1.0, 0))
    return p


func _library() -> Node3D:
    var p := _home("stone", 0)
    p.scale = Vector3(1.15, 1.25, 1.15)
    _mpart(p, _box(Vector3(0.9, 0.12, 0.6)), _rmat("wood_planks_dirt", 1.0), Vector3(-1.9, 0.55, 0.6))
    return p


func _observatory() -> Node3D:
    var p := Node3D.new()
    var stone := _rmat("rock_wall_08", 0.5)
    _mpart(p, _cyl(0.9, 1.1, 3.6, 14), stone, Vector3(0, 1.8, 0))
    var dome := SphereMesh.new()
    dome.radius = 1.0
    dome.height = 1.2
    _mpart(p, dome, _rmat("thatch_roof_angled", 0.9), Vector3(0, 3.7, 0))
    _mpart(p, _cyl(0.06, 0.08, 1.4, 6), _rmat("rough_wood", 1.0), Vector3(0.5, 4.3, 0.2), Vector3(0.5, 0, 0.6))
    return p


func _story_stone() -> Node3D:
    var p := Node3D.new()
    _mpart(p, _box(Vector3(0.9, 2.6, 0.5)), _rmat("rock_wall_08", 0.35, Color(0.85, 0.83, 0.8)), Vector3(0, 1.25, 0), Vector3(0, 0, 0.04))
    _mpart(p, _box(Vector3(1.6, 0.3, 1.0)), _rmat("rock_wall_08", 0.6), Vector3(0, 0.1, 0))
    return p


# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
    if sim.chosen>=0:
        archive.sample()
    _celebrate(dt)
    divine.tick(dt)
    _fade_toasts()
    _sync_sea()
    var sp := speed
    if slow_t > 0.0:
        # a breakthrough: the world slows down for a moment
        slow_t -= dt
        sp = minf(speed, 0.3)
    if sp > 0.0:
        acc += dt * sp
        var n := 0
        while acc >= 0.1 and n < 80:
            sim.step(0.1)
            acc -= 0.1
            n += 1
        if n >= 80:
            acc = 0.0
    _sync_people(dt)
    strategy.tick(dt)
    _sync_fx(dt)
    _sounds(dt)
    if intro:
        yaw += dt * 0.06
    res_timer += dt
    if res_timer > 0.5 or sim.nodes_dirty:
        res_timer = 0.0
        _sync_resources()
        _sync_piles()
    if sim.huts_dirty:
        _sync_huts()
    street_t += dt
    if street_t > 8.0:
        street_t = 0.0
        _sync_streets()
    _day_night()
    _seasons(dt)
    _replay_step(dt)
    _track(dt)
    if open_req != "":
        open_t -= dt
        if open_t <= 0.0:
            var what := open_req
            open_req = ""
            print("preview opens ", what)
            bt_queue.clear()
            bt_t = 0.0
            if bt_panel != null:
                bt_panel.visible = false
            if what == "plan":
                _toggle_plan()
            elif what == "history":
                _toggle_history()
            elif what == "war":
                sim.start_raid(sim.tribes[1], sim.tribes[0], false)
                target = Vector3(float(sim.tribes[0].cx), 0, float(sim.tribes[0].cz))
                dist = 16.0
                pitch = 0.5
                intro = false
            elif what == "people":
                _toggle_people()
            elif what == "map":
                _toggle_map()
            elif what == "orders":
                for q in sim.alive_in(maxi(0, sim.chosen)):
                    if sim.stage(q) >= 3:
                        _select(q.id)
                        favs[q.id] = true
                        break
            elif what == "lineup":
                _lineup()
            elif what == "person":
                for q in sim.alive_in(maxi(0, sim.chosen)):
                    if sim.stage(q) >= 3:
                        _select(q.id)
                        dist = 7.5
                        pitch = 0.2
                        inspector.visible = false
                        break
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
        banner_panel.modulate.a = clampf(banner_t, 0.0, 1.0)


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
        var sc: float = [0.45, 0.65, 0.85, 1.0, 0.93][sim.stage(pp)]
        var hh: float = n.get_meta("h", 1.0)
        var ww: float = n.get_meta("w", 1.0)
        n.scale = Vector3(sc * ww, sc * hh, sc * ww)
        _animate(n, pp, moved, tnow)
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
        sel_label.position = n.position + Vector3(0, 2.6, 0)
        _show_path(n)
    else:
        sel_ring.visible = false
        sel_label.visible = false
        for d in path_dots:
            d.visible = false
    _mind_events(dt)


func _show_path(n: Node3D) -> void:
    var pp = sim.person_by_id(selected_id)
    var ok: bool = pp != null and pp.target >= 0 and pp.target < sim.nodes.size()
    var to := Vector3.ZERO
    if ok:
        var nd: Dictionary = sim.nodes[pp.target]
        to = Vector3(float(nd.x), 0.0, float(nd.z))
        ok = Vector2(to.x - n.position.x, to.z - n.position.z).length() > 1.2
    var tt := Time.get_ticks_msec() / 1000.0
    for i in path_dots.size():
        var d: MeshInstance3D = path_dots[i]
        d.visible = ok
        if ok:
            var f := fmod((float(i) + 0.5) / float(path_dots.size()) + tt * 0.25, 1.0)
            var p := n.position.lerp(to, f)
            p.y = maxf(sim.height_at(p.x, p.z), 0.0) + 0.25
            d.position = p


func _float_text(pos: Vector3, txt: String, col: Color, size: int, life: float) -> void:
    var l := Label3D.new()
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.font_size = size
    l.pixel_size = 0.006
    l.outline_size = 12
    l.no_depth_test = true
    l.modulate = col
    l.text = txt
    l.position = pos
    add_child(l)
    var tw := create_tween().set_parallel(true)
    tw.tween_property(l, "position", pos + Vector3(0, 1.6, 0), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    tw.tween_property(l, "modulate:a", 0.0, life * 0.4).set_delay(life * 0.6)
    tw.chain().tween_callback(l.queue_free)


func _burst(pos: Vector3, col: Color, amount: int, vel: float, spread: float) -> void:
    var b := _particles(0.06, col, 1.0, amount, 1.2, vel, 0.1)
    b.one_shot = true
    b.explosiveness = 0.85
    b.spread = spread
    b.gravity = Vector3(0, -1.5, 0)
    b.position = pos
    add_child(b)
    b.emitting = true
    var tw := create_tween()
    tw.tween_interval(2.0)
    tw.tween_callback(b.queue_free)


func _ring_pulse(pos: Vector3, col: Color) -> void:
    var r := MeshInstance3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 0.9
    tm.outer_radius = 1.0
    r.mesh = tm
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.albedo_color = col
    r.material_override = m
    r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    r.position = pos + Vector3(0, 0.15, 0)
    r.scale = Vector3(0.3, 1.0, 0.3)
    add_child(r)
    var tw := create_tween().set_parallel(true)
    tw.tween_property(r, "scale", Vector3(3.5, 1.0, 3.5), 1.6).set_ease(Tween.EASE_OUT)
    tw.tween_property(m, "albedo_color:a", 0.0, 1.6)
    tw.chain().tween_callback(r.queue_free)


func _beam(a: Vector3, b: Vector3, col: Color) -> void:
    var seg := MeshInstance3D.new()
    var bx := BoxMesh.new()
    bx.size = Vector3(0.05, 0.05, maxf(0.1, a.distance_to(b)))
    seg.mesh = bx
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    m.albedo_color = col
    seg.material_override = m
    seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(seg)
    seg.look_at_from_position((a + b) * 0.5, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
    var tw := create_tween()
    tw.tween_interval(1.2)
    tw.tween_property(m, "albedo_color:a", 0.0, 1.0)
    tw.tween_callback(seg.queue_free)


func _mind_events(dt: float) -> void:
    # what happens inside their heads shows up in the world: sparks, rings, light, and people showing each other
    fx_budget = minf(fx_budget + dt * 4.0, 8.0)
    for e in sim.mind_fx:
        if not people_nodes.has(int(e.id)):
            continue
        var n: Node3D = people_nodes[int(e.id)]
        var head := n.position + Vector3(0, 2.0 * n.scale.y, 0)
        var close := cam_d < 60.0 and n.position.distance_to(cam_t) < 40.0
        var pp = sim.person_by_id(int(e.id))
        var mine: bool = pp != null and (sim.chosen < 0 or pp.tribe == sim.chosen)
        match String(e.k):
            "neuron":
                if close and fx_budget >= 1.0:
                    fx_budget -= 1.0
                    _burst(head, Color(1.0, 0.85, 0.35), 18, 1.6, 180.0)
                    _float_text(head + Vector3(0, 0.3, 0), String(e.txt), Color(1.0, 0.88, 0.45), 34, 2.2)
            "plan1", "plan2":
                if close and fx_budget >= 1.5:
                    fx_budget -= 1.5
                    _ring_pulse(n.position, Color(0.55, 0.85, 1.0, 0.9) if e.k == "plan1" else Color(0.75, 0.6, 1.0, 0.9))
                    _float_text(head + Vector3(0, 0.4, 0), String(e.txt), Color(0.65, 0.88, 1.0), 40, 2.8)
            "invent":
                _burst(head, Color(1.0, 0.92, 0.5), 60, 4.0, 180.0)
                _ring_pulse(n.position, Color(1.0, 0.85, 0.4, 0.95))
                if Time.get_ticks_msec() / 1000.0 > invent_text_t:
                    invent_text_t = Time.get_ticks_msec() / 1000.0 + 4.0
                    _float_text(head + Vector3(0, 0.5, 0), String(e.txt).split("\n")[0], Color(1.0, 0.9, 0.5), 44, 4.0)
                var lt := OmniLight3D.new()
                lt.light_color = Color(1.0, 0.85, 0.5)
                lt.light_energy = 6.0
                lt.omni_range = 9.0
                lt.position = head + Vector3(0, 0.8, 0)
                add_child(lt)
                var tw := create_tween()
                tw.tween_property(lt, "light_energy", 0.0, 2.5)
                tw.tween_callback(lt.queue_free)
                cheer[int(e.id)] = Time.get_ticks_msec() / 1000.0 + 2.5
                audio.play_at("answered", head, -4.0)
                if mine and touches.is_empty() and not dragging:
                    target = n.position
                    dist = minf(dist, 20.0)
                    follow = false
            "hit":
                if close and fx_budget >= 0.3:
                    fx_budget -= 0.3
                    _burst(head, Color(0.85, 0.15, 0.1), 10, 1.4, 120.0)
            "fell":
                _burst(head, Color(0.5, 0.1, 0.08), 24, 1.6, 180.0)
                _float_text(head + Vector3(0, 0.3, 0), "Fell in battle", Color(0.85, 0.8, 0.8), 34, 3.0)
            "say", "doubt":
                if close and fx_budget >= 0.5:
                    fx_budget -= 0.5
                    _float_text(head + Vector3(0, 0.35, 0), String(e.txt), Color(1, 1, 1, 0.95) if e.k == "say" else Color(0.72, 0.74, 0.82, 0.95), 30, 2.6)
            "heir":
                _burst(head, Color(1.0, 0.85, 0.35), 50, 3.0, 180.0)
                _ring_pulse(n.position, Color(1.0, 0.85, 0.4, 0.95))
                _float_text(head + Vector3(0, 0.5, 0), "Chosen heir", Color(1.0, 0.88, 0.45), 44, 4.0)
            "learn":
                if people_nodes.has(int(e.from)):
                    var src: Node3D = people_nodes[int(e.from)]
                    _beam(src.position + Vector3(0, 1.8 * src.scale.y, 0), head, Color(1.0, 0.85, 0.4, 0.8))
                    _burst(head, Color(1.0, 0.85, 0.4), 8, 1.0, 120.0)
    sim.mind_fx.clear()


var open_req := ""
var invent_text_t := 0.0
var open_t := 0.3
var snow_fx: CPUParticles3D
var volcano_fx: Node3D
var volcano_smoke: CPUParticles3D
var volcano_fire: CPUParticles3D
var volcano_light: OmniLight3D


func _seasons(dt: float) -> void:
    # winter whitens the island and the snow falls; autumn turns the leaves gold; floods raise the sea; the mountain burns
    var k := 1.0 - exp(-dt * 0.8)
    var winter: bool = sim.is_winter()
    var want_snow: float = 0.7 if winter else snow_base
    if DivineWorld.world_name(sim) == "Glacius":
        want_snow = minf(want_snow, 2.4)
    if snow_now < 0.0:
        snow_now = minf(snow_base, 40.0)
    snow_now = lerpf(snow_now, minf(want_snow, 40.0), k)
    if terrain_mat != null:
        terrain_mat.set_shader_parameter("snow_h", snow_base if snow_now > 39.0 else snow_now)
    var tints := [Color(0.9, 1.12, 0.85), Color(1, 1, 1), Color(1.55, 0.85, 0.32), Color(1.6, 1.7, 1.85)]
    leaf_tint = leaf_tint.lerp(tints[sim.season], k)
    # look through the canopy at the person you chose, or at the middle of the view when zoomed in
    var fp := Vector3(-1000, -1000, -1000)
    if selected_id >= 0 and people_nodes.has(selected_id):
        fp = (people_nodes[selected_id] as Node3D).position + Vector3(0, 1.0, 0)
    elif dist < 40.0:
        fp = cam_t + Vector3(0, 1.0, 0)
    var cr := clampf(dist * 0.12, 2.6, 5.0)
    for sm in sway_mats:
        (sm as ShaderMaterial).set_shader_parameter("season", Vector3(leaf_tint.r, leaf_tint.g, leaf_tint.b))
        (sm as ShaderMaterial).set_shader_parameter("focus", fp)
        (sm as ShaderMaterial).set_shader_parameter("cut_r", cr)
    if snow_fx == null:
        snow_fx = _particles(0.035, Color(1, 1, 1), 1.0, 500 if not phone_web else 250, 5.0, 1.2, 1.0)
        snow_fx.direction = Vector3(0, -1, 0)
        snow_fx.spread = 10.0
        snow_fx.gravity = Vector3(0.4, -1.2, 0.2)
        snow_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        snow_fx.emission_box_extents = Vector3(28, 1, 28)
        snow_fx.emitting = false
        add_child(snow_fx)
    snow_fx.position = cam_t + Vector3(0, 16, 0)
    snow_fx.emitting = winter or DivineWorld.world_name(sim) == "Glacius"
    if sea_mi != null:
        sea_mi.position.y = lerpf(sea_mi.position.y, 0.05 + float(sim.flood_level), minf(1.0, dt * 2.0))
    # the volcano
    var erupting: bool = sim.time < float(sim.erupt_until)
    if volcano_fx == null and sim.volcano.x >= 0.0 and float(sim.erupt_t0) > 0.0:
        volcano_fx = Node3D.new()
        var top := Vector3(sim.volcano.x, sim.height_at(sim.volcano.x, sim.volcano.y), sim.volcano.y)
        volcano_fx.position = top
        add_child(volcano_fx)
        var crater := _mpart(volcano_fx, _cyl(1.6, 2.2, 0.5, 14), _mat("lava", Color(1.0, 0.35, 0.05), 6.0), Vector3(0, 0.1, 0))
        crater.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        for i in 5:
            var a := float(i) / 5.0 * TAU + 0.3
            var flow := _mpart(volcano_fx, _box(Vector3(0.5, 0.15, 5.0)), _mat("lava", Color(1.0, 0.35, 0.05), 6.0), Vector3(cos(a) * 3.0, -1.2, sin(a) * 3.0), Vector3(0.45, -a + PI / 2.0, 0))
            flow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        volcano_smoke = _particles(1.2, Color(0.25, 0.24, 0.24), 0.0, 60, 9.0, 4.0, 6.0)
        volcano_smoke.position = Vector3(0, 1.0, 0)
        volcano_fx.add_child(volcano_smoke)
        volcano_fire = _particles(0.18, Color(1.0, 0.5, 0.1), 3.0, 120, 2.2, 9.0, 0.3)
        volcano_fire.spread = 35.0
        volcano_fire.gravity = Vector3(0, -6.0, 0)
        volcano_fire.position = Vector3(0, 0.5, 0)
        volcano_fx.add_child(volcano_fire)
        volcano_light = OmniLight3D.new()
        volcano_light.light_color = Color(1.0, 0.45, 0.15)
        volcano_light.omni_range = 26.0
        volcano_light.position = Vector3(0, 3.0, 0)
        volcano_fx.add_child(volcano_light)
    if volcano_fx != null:
        var after: float = sim.time - float(sim.erupt_until)
        volcano_fire.emitting = erupting
        volcano_smoke.emitting = erupting or after < Sim.DAY * 2.0
        volcano_light.light_energy = lerpf(volcano_light.light_energy, 5.0 if erupting else (0.6 if after < Sim.DAY * 2.0 else 0.0), k)
        for c in volcano_fx.get_children():
            if c is MeshInstance3D:
                (c as MeshInstance3D).visible = erupting or after < Sim.DAY * 2.0


func _day_night() -> void:
    var ph := fmod(sim.time / Sim.DAY, 1.0)
    var e := sin(PI * (ph - 0.03) / 0.78)               # height of the sun: 0 at dawn and dusk, 1 at noon
    var dayk := clampf(1.8 * e, 0.0, 1.0)               # quick dawn, long bright day
    dayk_now = dayk
    # golden hour: a low sun turns the light, the sky and the mist warm
    var warm := clampf(1.0 - absf(e - 0.12) / 0.3, 0.0, 1.0) if e > -0.05 else 0.0
    var wet := 0.55 if sim.time < sim.rain_until else 1.0
    if sim.time < sim.rain_until:
        warm *= 0.3
    sun.light_energy = (0.22 + 0.9 * dayk) * wet + flash * 3.0
    var sc := Color(0.5, 0.58, 0.85).lerp(Color(1.0, 0.95, 0.86), dayk)
    sun.light_color = sc.lerp(Color(1.0, 0.6, 0.34), warm * 0.85).lerp(DivineWorld.world_color(sim), 0.35)
    env.adjustment_saturation = lerpf(0.9, 1.15, dayk) + warm * 0.1
    sun.rotation = Vector3(deg_to_rad(-8.0 - 62.0 * clampf(e, 0.0, 1.0)), deg_to_rad(ph * 360.0), 0)
    var top := Color(0.02, 0.03, 0.1).lerp(Color(0.24, 0.48, 0.86), dayk)
    var hor := Color(0.08, 0.08, 0.2).lerp(Color(0.74, 0.84, 0.94), dayk)
    sky_mat.set_shader_parameter("day", dayk)
    sky_mat.set_shader_parameter("warm", warm)
    sky_mat.set_shader_parameter("tint", Color(1, 1, 1).lerp(Color(0.55, 0.58, 0.64), 1.0 - wet) if wet < 1.0 else Color(1, 1, 1))
    env.ambient_light_energy = 0.32 + 0.32 * dayk + flash * 2.0
    env.ambient_light_color = Color(0.3, 0.36, 0.6).lerp(Color(0.64, 0.68, 0.72), dayk).lerp(Color(0.85, 0.62, 0.5), warm * 0.4)
    env.fog_light_color = Color(0.1, 0.12, 0.25).lerp(Color(0.66, 0.78, 0.92), dayk).lerp(Color(0.98, 0.68, 0.5), warm * 0.6)
    if hq:
        env.volumetric_fog_albedo = Color(0.92, 0.9, 0.86).lerp(Color(1.0, 0.75, 0.55), warm)
    for l in fire_lights:
        l.light_energy = 0.6 + 2.4 * (1.0 - dayk) + randf() * 0.15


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
            "hit":
                audio.play_at("chop", pos, 0.0, randf_range(0.7, 0.9))
            "flood":
                audio.play("rumble", -2.0, 0.5)
            "volcano":
                audio.play("thunder", 2.0, 0.55)
                audio.play("rumble", 2.0, 0.4)
                _haptic(300)
            "quake":
                audio.play("rumble", 4.0, 0.35)
                _haptic(400)
            "season":
                audio.play("whisper", -6.0, 0.6)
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
                _haptic(50)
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
                audio.play("answered", -4.0)
                audio.play("cheer", -6.0)
                _cheer_near(pos, 2.5)
                _sparkle(pos, Color(1.0, 0.85, 0.4))
            "forgotten":
                audio.play("death", -10.0, 0.8)
            "goal":
                audio.play("goal", -1.0)
                audio.play("cheer", -10.0)
            "praise":
                audio.play("praise", -3.0)
                if selected_id >= 0:
                    cheer[selected_id] = Time.get_ticks_msec() / 1000.0 + 1.8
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
            "milestone":
                audio.play("born", -8.0, 1.25)
                _sparkle(pos, Color(0.6, 0.85, 1.0))
            "raid":
                audio.play("deny", -2.0, 0.6)
                _haptic(40)
            "spark":
                audio.play("discover", -9.0, 1.6)
                _sparkle(pos + Vector3(0, 1.6, 0), Color(1.0, 0.92, 0.5))
                _sparkle(pos + Vector3(0, 2.2, 0), Color(1.0, 1.0, 0.8))
                _haptic(15)
            "meet":
                audio.play_at("born", pos, -8.0, 1.5)
                _sparkle(pos, Color(0.9, 0.9, 1.0))
            "inspire":
                audio.play("discover", -6.0, 1.3)
                _sparkle(pos, Color(1.0, 0.9, 0.4))
                _sparkle(pos + Vector3(0, 0.8, 0), Color(1.0, 1.0, 0.7))
                _haptic(25)
            "feast":
                audio.play("cheer", -2.0)
                audio.play("answered", -6.0, 0.9)
                _cheer_near(pos, 5.0)
                for i in 5:
                    _sparkle(pos + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), [Color(1, 0.6, 0.3), Color(1, 0.9, 0.4), Color(0.9, 0.5, 1.0)][i % 3])
                _haptic(30)
            "omen_storm":
                audio.play("thunder", -2.0, 0.8)
            "omen_comet":
                audio.play("prayer", -6.0, 1.25)
            "omen_drought", "omen_fever":
                audio.play("deny", -6.0, 0.7)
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


func _cheer_near(pos: Vector3, secs: float) -> void:
    var until := Time.get_ticks_msec() / 1000.0 + secs
    for pp in sim.people:
        if pp.alive and absf(pp.x - pos.x) < 12.0 and absf(pp.z - pos.z) < 12.0:
            cheer[pp.id] = until


# the camera glides: input and the game set where it should be (target, dist, yaw, pitch); what you see eases there
var cam_t := Vector3.ZERO
var cam_d := 30.0
var cam_yaw := 0.0
var cam_pitch := 0.6
var cam_ready := false
var cam_lift := 0.0
var lift_want := 0.0
var lift_frame := 0


func _canopy_lift(p: Vector3) -> float:
    # if the eye would sit inside a tree crown, or crowns would stand between it and what it looks at,
    # rise until it sees over them (checked every few frames)
    lift_frame += 1
    if lift_frame % 5 != 0:
        return lift_want
    lift_want = 0.0
    var probes: Array = []
    for f in [0.0, 0.15, 0.3, 0.45]:
        probes.append([p.lerp(cam_t, f), 1.0 / (1.0 - f)])
    for nd in sim.nodes:
        if int(nd.t) != Sim.WOOD or float(nd.amt) <= 0.0:
            continue
        for pr in probes:
            var q: Vector3 = pr[0]
            var dx: float = q.x - float(nd.x)
            var dz: float = q.z - float(nd.z)
            if dx * dx + dz * dz > 12.0:
                continue
            var top: float = maxf(sim.height_at(float(nd.x), float(nd.z)), 0.0) + 8.5
            lift_want = maxf(lift_want, (top - q.y) * float(pr[1]))
    lift_want = minf(lift_want, 25.0)
    return lift_want
var pan_vel := Vector2.ZERO        # flick momentum, in screen units per second
var touch_mode := false            # a finger has touched the screen: ignore the mouse events the browser copies from it
var touch_multi := false           # this gesture has used two fingers: no tap at the end of it
var touch_start := Vector2.ZERO
var touch_t0 := 0.0
var last_tap_t := -10.0
var last_tap_p := Vector2.ZERO
var pinch_mid := Vector2.ZERO


func _update_camera(dt: float) -> void:
    pitch = clampf(pitch, 0.28, 1.45)
    dist = clampf(dist, 8.0, 150.0)
    # momentum after a flick, fading out
    if pan_vel.length() > 1.0 and touches.is_empty() and not dragging:
        _pan(pan_vel * dt)
        pan_vel *= exp(-dt * 4.0)
    target.x = clampf(target.x, 0.0, Sim.W)
    target.z = clampf(target.z, 0.0, Sim.W)
    target.y = maxf(sim.height_at(target.x, target.z), 0.0)
    if not cam_ready:
        cam_t = target
        cam_d = dist
        cam_yaw = yaw
        cam_pitch = pitch
        cam_ready = true
    var k := 1.0 - exp(-dt * 10.0)
    cam_t = cam_t.lerp(target, k)
    cam_d = lerpf(cam_d, dist, k)
    cam_yaw = cam_yaw + wrapf(yaw - cam_yaw, -PI, PI) * k
    cam_pitch = lerpf(cam_pitch, pitch, k)
    var off := Vector3(cos(cam_pitch) * sin(cam_yaw), sin(cam_pitch), cos(cam_pitch) * cos(cam_yaw)) * cam_d
    cam.position = cam_t + off
    cam_lift = lerpf(cam_lift, _canopy_lift(cam.position), 1.0 - exp(-dt * 6.0))
    cam.position.y += cam_lift
    cam.look_at(cam_t, Vector3.UP)
    var qk: float = sim.time - float(sim.quake_t)
    cam.h_offset = randf_range(-0.35, 0.35) * (1.0 - qk / 4.0) if qk >= 0.0 and qk < 4.0 else 0.0
    # with the person sheet open on a phone, lift the view so what you look at sits in the upper half
    var sheet := inspector != null and inspector.visible and ui_root != null and ui_root.size.x < 640.0
    cam.v_offset = lerpf(cam.v_offset, -0.2 * cam_d if sheet else 0.0, 0.15)


# ---------------------------------------------------------------- input
func _unhandled_input(ev: InputEvent) -> void:
    if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and strategy.mode != "":
        strategy.cancel()
        return
    if divine.input(ev):
        return
    if ev is InputEventMouseButton or ev is InputEventScreenTouch:
        intro = false
        if replaying and ev.is_pressed():
            _stop_replay()
    # ---- touch: one finger drags the ground, two fingers pinch to zoom, twist to turn and slide up or down to tilt;
    # tap to select or use a power, double-tap to zoom in there
    var tc := ev as InputEventScreenTouch
    if tc != null:
        touch_mode = true
        var now := Time.get_ticks_msec() / 1000.0
        if tc.pressed:
            touches[tc.index] = tc.position
            pan_vel = Vector2.ZERO
            if touches.size() == 1:
                touch_multi = false
                touch_start = tc.position
                touch_t0 = now
                drag_moved = 0.0
                _remember_press()
            elif touches.size() == 2:
                touch_multi = true
                _pinch_reset()
        else:
            touches.erase(tc.index)
            if touches.is_empty():
                var quick := now - touch_t0 < 0.45
                if not touch_multi and quick and tc.position.distance_to(touch_start) < 16.0:
                    if strategy.mode == "" and now - last_tap_t < 0.32 and tc.position.distance_to(last_tap_p) < 40.0:
                        _double_tap(tc.position)
                        last_tap_t = -10.0
                    else:
                        _tap(tc.position)
                        last_tap_t = now
                        last_tap_p = tc.position
                elif touch_multi:
                    pan_vel = Vector2.ZERO
            elif touches.size() == 1:
                # one finger left after a pinch: carry on from where it is, no jump
                pan_vel = Vector2.ZERO
            elif touches.size() >= 2:
                _pinch_reset()
        return
    var sd := ev as InputEventScreenDrag
    if sd != null:
        touch_mode = true
        touches[sd.index] = sd.position
        if touches.size() == 1 and not touch_multi:
            drag_moved = sd.position.distance_to(touch_start)
            if drag_moved >= 10.0:
                _pan(sd.relative)
                pan_vel = pan_vel.lerp(sd.relative / maxf(get_process_delta_time(), 0.008), 0.35)
        elif touches.size() >= 2:
            var ps: Array = touches.values()
            var p0: Vector2 = ps[0]
            var p1: Vector2 = ps[1]
            var d := p0.distance_to(p1)
            var a := (p1 - p0).angle()
            var mid := (p0 + p1) * 0.5
            if pinch_d > 0.0 and d > 0.0:
                dist *= pinch_d / d
            yaw -= wrapf(a - pinch_a, -PI, PI)
            # both fingers sliding together up or down tilt the view
            var spread := absf(d - pinch_d)
            var dy := mid.y - pinch_mid.y
            if spread < 6.0 and absf(dy) > 0.5:
                pitch += dy * 0.006
            pinch_d = d
            pinch_a = a
            pinch_mid = mid
        return
    # ---- mouse (a desktop); on a phone the browser copies touches into mouse events, which are ignored
    var mb := ev as InputEventMouseButton
    if mb != null:
        if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
            dist *= 0.9
        elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
            dist *= 1.1
        elif touch_mode:
            return
        elif mb.button_index == MOUSE_BUTTON_LEFT:
            if mb.pressed:
                dragging = true
                drag_moved = 0.0
                pan_vel = Vector2.ZERO
                _remember_press()
            else:
                if dragging and drag_moved < 8.0:
                    if mb.double_click and strategy.mode == "":
                        _double_tap(mb.position)
                    else:
                        _tap(mb.position)
                dragging = false
        elif mb.button_index == MOUSE_BUTTON_RIGHT:
            rotating = mb.pressed
        return
    var mm := ev as InputEventMouseMotion
    if mm != null:
        if touch_mode:
            return
        if rotating:
            yaw -= mm.relative.x * 0.005
            pitch += mm.relative.y * 0.004
        elif dragging:
            drag_moved += mm.relative.length()
            if drag_moved >= 8.0:
                _pan(mm.relative)
        return
    var mg := ev as InputEventMagnifyGesture
    if mg != null:
        dist /= maxf(0.2, mg.factor)
        return
    var pg := ev as InputEventPanGesture
    if pg != null:
        _pan(-pg.delta * 8.0)


func _pinch_reset() -> void:
    var ps: Array = touches.values()
    var p0: Vector2 = ps[0]
    var p1: Vector2 = ps[1]
    pinch_d = p0.distance_to(p1)
    pinch_a = (p1 - p0).angle()
    pinch_mid = (p0 + p1) * 0.5
    dragging = false


func _pan(rel: Vector2) -> void:
    # the ground follows your finger: how far a pixel goes depends on how far away and how tilted the view is
    var vh := maxf(get_viewport().get_visible_rect().size.y, 1.0)
    var per_px := cam_d * 2.0 * tan(deg_to_rad(cam.fov * 0.5)) / vh
    var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
    var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
    target -= (right * rel.x - fwd * rel.y / maxf(sin(cam_pitch), 0.35)) * per_px
    follow = false


func _double_tap(sp: Vector2) -> void:
    # zoom in on the spot, or back out if already close
    var p := _pick(sp)
    if p.x >= 0:
        target = Vector3(p.x, 0, p.z)
    dist = 14.0 if dist > 18.0 else 32.0
    follow = false


func _person_at_screen(sp: Vector2):
    # the person drawn nearest the finger: where they are on screen now, or where they were when the finger came down
    var best = null
    var bd := 62.0
    for pp in sim.people:
        if not pp.alive or pp.away > 0.0 or not people_nodes.has(pp.id):
            continue
        var n: Node3D = people_nodes[pp.id]
        if not n.visible:
            continue
        var spots: Array = [n.position + Vector3(0, 0.9 * n.scale.y, 0), n.position + Vector3(0, 0.3, 0)]
        if press_spots.has(pp.id):
            spots.append(press_spots[pp.id])
        for wp in spots:
            if cam.is_position_behind(wp):
                continue
            var d := cam.unproject_position(wp).distance_to(sp)
            if d < bd:
                bd = d
                best = pp
    return best


func _remember_press() -> void:
    # where everyone stood when the finger touched the screen
    press_spots.clear()
    for id in people_nodes.keys():
        var n: Node3D = people_nodes[id]
        if n.visible:
            press_spots[id] = n.position + Vector3(0, 0.9 * n.scale.y, 0)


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
    if strategy.tap(sp):
        return
    if tool == "goto" or tool == "rally":
        var pg := _pick(sp)
        if pg.x < 0.0:
            _show_banner("Tap the ground where you want them.")
            return
        if tool == "goto":
            _show_banner(sim.order(sim.person_by_id(selected_id), "goto", pg.x, pg.z))
        else:
            _show_banner(sim.order_all("goto", pg.x, pg.z))
        _ring_fx(Vector3(pg.x, sim.height_at(pg.x, pg.z), pg.z))
        _set_tool("select")
        return
    if tool == "war":
        # tap an enemy camp to send your warriors there
        var pw := _pick(sp)
        var tk := -1
        var bdw := 16.0
        for t in sim.tribes:
            var dw := Vector2(pw.x - float(t.cx), pw.z - float(t.cz)).length()
            if pw.x >= 0.0 and dw < bdw:
                bdw = dw
                tk = t.id
        if tk < 0:
            _show_banner("Tap the camp of the people you want to raid.")
            return
        _show_banner(sim.order_raid(tk))
        _set_tool("select")
        return
    var best = _person_at_screen(sp)
    if tool == "select" or tool == "inspire":
        if tool == "select":
            if best != null:
                _select(best.id)
                _haptic(10)
            elif not _point_order(sp):
                _select(-1)
            return
        if best != null:
            _show_banner(sim.power("inspire", best.x, best.z))
            _ring_fx(Vector3(best.x, sim.height_at(best.x, best.z), best.z))
            return
    var p := _pick(sp)
    if p.x < 0:
        return
    if tool == "select":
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
    if id >= 0:
        sim.hold(id, 3.0)
        var sp0 = sim.person_by_id(id)
        if sp0 != null and (sim.chosen < 0 or sp0.tribe == sim.chosen) and not point_hint_shown:
            point_hint_shown = true
            _show_banner("Now tap the ground to send %s there, or a tree, bush or rock to work it. Tap the sea to let go." % sp0.name)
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
    _layout()
    _update_ui()


# ---------------------------------------------------------------- ui
const C_PANEL := Color(0.04, 0.07, 0.11)
const C_GOLD := Color(1.0, 0.84, 0.45)
const C_TEXT := Color(0.9, 0.93, 0.96)
const C_MUTED := Color(0.62, 0.7, 0.77)
const TOOLS := [["Select", "select"], ["Berries", "food"], ["Forest", "forest"], ["Stone", "stone"], ["Rain", "rain"], ["Bolt", "lightning"], ["Inspire", "inspire"], ["Feast", "feast"], ["War", "war"]]
const TOOLS_SHORT := {"select": "Tap", "food": "Berry", "forest": "Tree", "stone": "Rock", "rain": "Rain", "lightning": "Bolt", "inspire": "Idea", "feast": "Feast", "war": "War"}

var ui_root: Control
var btn_plan: Button
var next_row: HBoxContainer
var next_lbl: Label
var next_bar: ProgressBar
var plan_panel: PanelContainer
var plan_list: VBoxContainer
var plan_focus: Array = []
var safe := Vector4.ZERO          # left, top, right, bottom margins in UI units
var top_row: HBoxContainer
var quest_row: HBoxContainer
var faith_bar: ProgressBar
var tribe_box: HBoxContainer
var tribe_scroll: ScrollContainer
var tribe_cards: Array = []       # per tribe: {btn, name, bar, hint, stock}
var toasts: VBoxContainer
var banner_panel: PanelContainer
var tools_panel: PanelContainer
var tool_row: HBoxContainer
var tab_life: Button
var ins_family: Label
var btn_star: Button
var point_hint_shown := false
var favs := {}               # person id -> true: the people you keep an eye on
var names_on := false
var people_panel: PanelContainer
var people_list: VBoxContainer
var people_all := false
var map_panel: PanelContainer
var map_view
var map_rows: VBoxContainer
var side_box: VBoxContainer
var arrows: Array = []
var btn_heir: Button
var tab_mind: Button
var life_box: VBoxContainer
var mind_box: VBoxContainer
var bt_panel: PanelContainer
var bt_kicker: Label
var bt_title: Label
var bt_sub: Label
var bt_desc: Label
var bt_age: Label
var bt_queue: Array = []
var bt_t := 0.0
var slow_t := 0.0
var omen_seen := -1.0
var unlocked_seen := {}


func _panel_style(alpha := 0.8, radius := 16, border := Color(1, 1, 1, 0.08)) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(C_PANEL.r, C_PANEL.g, C_PANEL.b, alpha)
    sb.set_corner_radius_all(radius)
    sb.content_margin_left = 12
    sb.content_margin_right = 12
    sb.content_margin_top = 8
    sb.content_margin_bottom = 8
    sb.border_color = border
    sb.set_border_width_all(1)
    sb.shadow_color = Color(0, 0, 0, 0.22)
    sb.shadow_size = 6
    sb.anti_aliasing = true
    return sb


func _flat(col: Color, radius := 12, bcol := Color(0, 0, 0, 0)) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = col
    sb.set_corner_radius_all(radius)
    sb.content_margin_left = 8
    sb.content_margin_right = 8
    sb.content_margin_top = 4
    sb.content_margin_bottom = 4
    if bcol.a > 0.0:
        sb.border_color = bcol
        sb.set_border_width_all(1)
    return sb


func _style_button(b: Button) -> void:
    b.add_theme_stylebox_override("normal", _flat(Color(1, 1, 1, 0.07)))
    b.add_theme_stylebox_override("hover", _flat(Color(1, 1, 1, 0.13)))
    b.add_theme_stylebox_override("pressed", _flat(Color(1.0, 0.82, 0.4, 0.3), 12, Color(1.0, 0.84, 0.45, 0.8)))
    b.add_theme_stylebox_override("hover_pressed", _flat(Color(1.0, 0.82, 0.4, 0.36), 12, Color(1.0, 0.84, 0.45, 0.9)))
    b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    b.add_theme_stylebox_override("disabled", _flat(Color(1, 1, 1, 0.03)))
    b.add_theme_color_override("font_color", C_TEXT)
    b.add_theme_color_override("font_pressed_color", Color(1.0, 0.93, 0.75))
    b.add_theme_color_override("font_hover_color", Color.WHITE)


func _button(text: String, cb: Callable, toggle := false) -> Button:
    var b := Button.new()
    b.text = text
    b.toggle_mode = toggle
    b.custom_minimum_size = Vector2(48, 40)
    b.focus_mode = Control.FOCUS_NONE
    _style_button(b)
    b.pressed.connect(func(): audio.play("click", -10.0))
    b.pressed.connect(cb)
    return b


func _label(text: String, size: int, col: Color) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", col)
    return l


func _haptic(ms: int) -> void:
    # a tap on the iPhone's Taptic Engine (vibration on phones that have it; nothing on a desktop)
    if OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android"):
        Input.vibrate_handheld(ms)


func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    ui_root = Control.new()
    ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
    ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var th := Theme.new()
    th.default_font_size = 15
    ui_root.theme = th
    layer.add_child(ui_root)
    var root := ui_root

    # ---- top bar: time, faith, the current quest, sound / pause / speed
    var top := PanelContainer.new()
    top.add_theme_stylebox_override("panel", _panel_style(0.78, 18))
    top.anchor_right = 1.0
    top.offset_left = 8
    top.offset_right = -8
    top.offset_top = 6
    root.add_child(top)
    top_panel = top
    var tv := VBoxContainer.new()
    tv.add_theme_constant_override("separation", 2)
    top.add_child(tv)
    top_row = HBoxContainer.new()
    top_row.add_theme_constant_override("separation", 10)
    tv.add_child(top_row)
    lbl_day = _label("", 15, C_TEXT)
    top_row.add_child(lbl_day)
    var fv := VBoxContainer.new()
    fv.add_theme_constant_override("separation", 1)
    fv.alignment = BoxContainer.ALIGNMENT_CENTER
    top_row.add_child(fv)
    lbl_faith = _label("", 14, C_GOLD)
    fv.add_child(lbl_faith)
    faith_bar = _thin_bar(C_GOLD, 64)
    faith_bar.max_value = Sim.FAITH_MAX
    fv.add_child(faith_bar)
    goal_btn = Button.new()
    goal_btn.flat = true
    goal_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
    goal_btn.focus_mode = Control.FOCUS_NONE
    goal_btn.add_theme_font_size_override("font_size", 13)
    goal_btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.65))
    goal_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    goal_btn.clip_text = true
    goal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    goal_btn.custom_minimum_size = Vector2(60, 30)
    goal_btn.pressed.connect(func(): goals_panel.visible = not goals_panel.visible)
    top_row.add_child(goal_btn)
    quest_row = HBoxContainer.new()
    tv.add_child(quest_row)
    btn_plan = _button("Plan", func(): _toggle_plan())
    btn_plan.add_theme_font_size_override("font_size", 14)
    btn_plan.add_theme_color_override("font_color", C_GOLD)
    top_row.add_child(btn_plan)
    next_row = HBoxContainer.new()
    next_row.add_theme_constant_override("separation", 8)
    tv.add_child(next_row)
    next_lbl = _label("", 13, Color(1.0, 0.92, 0.7))
    next_row.add_child(next_lbl)
    next_bar = _thin_bar(C_GOLD, 80)
    next_bar.max_value = 1.0
    next_bar.custom_minimum_size = Vector2(80, 8)
    next_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    next_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    next_row.add_child(next_bar)
    btn_sound = _button("Sound", func(): _toggle_sound(), true)
    btn_sound.button_pressed = true
    btn_sound.add_theme_font_size_override("font_size", 13)
    top_row.add_child(btn_sound)
    btn_pause = _button("II", func(): _set_speed(0.0 if speed > 0.0 else last_speed), true)
    btn_pause.custom_minimum_size = Vector2(42, 36)
    top_row.add_child(btn_pause)
    btn_speed = _button("1x", func(): _cycle_speed())
    btn_speed.custom_minimum_size = Vector2(46, 36)
    top_row.add_child(btn_speed)
    _set_speed(1.0)

    # ---- tribe cards: who they are, their age, how close the next breakthrough is (tap to fly there)
    # eight peoples: the cards slide sideways
    tribe_scroll = ScrollContainer.new()
    tribe_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    tribe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    root.add_child(tribe_scroll)
    tribe_box = HBoxContainer.new()
    tribe_box.add_theme_constant_override("separation", 6)
    tribe_scroll.add_child(tribe_box)
    for t in sim.tribes:
        var k: int = t.id
        var b := Button.new()
        b.focus_mode = Control.FOCUS_NONE
        var col: Color = t.color
        b.add_theme_stylebox_override("normal", _panel_style(0.72, 14, Color(col.r, col.g, col.b, 0.55)))
        b.add_theme_stylebox_override("hover", _panel_style(0.82, 14, Color(col.r, col.g, col.b, 0.8)))
        b.add_theme_stylebox_override("pressed", _panel_style(0.86, 14, col))
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        b.pressed.connect(func(): _fly_to_tribe(k))
        tribe_box.add_child(b)
        var v := VBoxContainer.new()
        v.add_theme_constant_override("separation", 2)
        v.mouse_filter = Control.MOUSE_FILTER_IGNORE
        v.set_anchors_preset(Control.PRESET_FULL_RECT)
        v.offset_left = 10
        v.offset_right = -10
        v.offset_top = 6
        v.offset_bottom = -6
        b.add_child(v)
        var nm := _label("", 13, col.lightened(0.3))
        nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
        v.add_child(nm)
        var bar := _thin_bar(C_GOLD, 40)
        bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
        bar.max_value = 1.0
        v.add_child(bar)
        var hint := _label("", 11, Color(1.0, 0.9, 0.7))
        hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
        hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        hint.clip_text = true
        v.add_child(hint)
        var stock := _label("", 11, C_MUTED)
        stock.mouse_filter = Control.MOUSE_FILTER_IGNORE
        stock.clip_text = true
        v.add_child(stock)
        tribe_cards.append({"btn": b, "name": nm, "bar": bar, "hint": hint, "stock": stock})
        tribe_lbls.append(nm)

    # ---- toasts: the latest happenings, each fades after a few seconds
    toasts = VBoxContainer.new()
    toasts.add_theme_constant_override("separation", 4)
    toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(toasts)
    feed = toasts

    # ---- banner: instructions and answers to what you do
    banner_panel = PanelContainer.new()
    banner_panel.add_theme_stylebox_override("panel", _panel_style(0.82, 22, Color(1.0, 0.84, 0.45, 0.35)))
    banner_panel.anchor_left = 0.5
    banner_panel.anchor_right = 0.5
    banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    banner_panel.modulate.a = 0.0
    root.add_child(banner_panel)
    banner = Label.new()
    banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    banner.custom_minimum_size = Vector2(300, 0)
    banner.add_theme_font_size_override("font_size", 15)
    banner.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
    banner_panel.add_child(banner)

    # ---- god tools
    tools_panel = PanelContainer.new()
    tools_panel.add_theme_stylebox_override("panel", _panel_style(0.8, 20))
    tools_panel.anchor_left = 0.5
    tools_panel.anchor_right = 0.5
    tools_panel.anchor_top = 1.0
    tools_panel.anchor_bottom = 1.0
    tools_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    tools_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
    tools_panel.offset_bottom = -8
    root.add_child(tools_panel)
    tool_row = HBoxContainer.new()
    tool_row.add_theme_constant_override("separation", 4)
    tools_panel.add_child(tool_row)
    for tl in TOOLS:
        var id: String = tl[1]
        var cost: float = Sim.COST.get(id, 0.0)
        var sub := ("%d" % int(cost)) if cost > 0.0 else ("raid" if id == "war" else "people")
        var b := _button(tl[0] + "\n" + sub, func(): _set_tool(id), true)
        b.custom_minimum_size = Vector2(52, 52)
        b.add_theme_font_size_override("font_size", 12)
        for st in ["normal", "hover", "pressed", "hover_pressed"]:
            var sbx := b.get_theme_stylebox(st).duplicate() as StyleBoxFlat
            sbx.content_margin_left = 3
            sbx.content_margin_right = 3
            b.add_theme_stylebox_override(st, sbx)
        b.set_meta("long", b.text)
        b.set_meta("short", "%s\n%s" % [TOOLS_SHORT[id], sub])
        tool_row.add_child(b)
        tool_btns[id] = b
        b.visible = sim.unlocked(id)
        unlocked_seen[id] = b.visible
    _set_tool("select")

    # ---- prayers: what the tribes ask for right now
    prayer_box = VBoxContainer.new()
    prayer_box.anchor_top = 1.0
    prayer_box.anchor_bottom = 1.0
    prayer_box.offset_left = 8
    prayer_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
    prayer_box.add_theme_constant_override("separation", 6)
    root.add_child(prayer_box)

    # ---- quests
    goals_panel = PanelContainer.new()
    goals_panel.add_theme_stylebox_override("panel", _panel_style(0.94, 20))
    goals_panel.anchor_left = 0.5
    goals_panel.anchor_right = 0.5
    goals_panel.anchor_top = 0.5
    goals_panel.anchor_bottom = 0.5
    goals_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    goals_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    goals_panel.custom_minimum_size = Vector2(340, 0)
    goals_panel.visible = false
    root.add_child(goals_panel)
    var gs := ScrollContainer.new()
    gs.custom_minimum_size = Vector2(320, 300)
    gs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    goals_panel.add_child(gs)
    var gv := VBoxContainer.new()
    gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    gs.add_child(gv)
    gv.add_child(_label("Quests", 22, C_GOLD))
    goals_list = VBoxContainer.new()
    gv.add_child(goals_list)
    var gh := _label("Each quest gives 10 faith, an answered prayer 15 and a breakthrough 12 (20 if it is the first on the island).", 12, C_MUTED)
    gh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    gh.custom_minimum_size = Vector2(300, 0)
    gv.add_child(gh)
    gv.add_child(_button("Close", func(): goals_panel.visible = false))

    # ---- the person panel: Life (who they are, teach them) and Mind (their live brain)
    inspector = PanelContainer.new()
    inspector.add_theme_stylebox_override("panel", _panel_style(0.9, 20))
    inspector.anchor_left = 1.0
    inspector.anchor_right = 1.0
    inspector.anchor_bottom = 1.0
    inspector.offset_left = -370
    inspector.offset_right = -8
    inspector.visible = false
    root.add_child(inspector)
    var outer := VBoxContainer.new()
    outer.add_theme_constant_override("separation", 6)
    inspector.add_child(outer)
    var head := HBoxContainer.new()
    outer.add_child(head)
    ins_name = _label("", 22, C_TEXT)
    ins_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    ins_name.clip_text = true
    head.add_child(ins_name)
    tab_life = _button("Life", func(): _tab(false), true)
    tab_mind = _button("Mind", func(): _tab(true), true)
    head.add_child(tab_life)
    head.add_child(tab_mind)
    var bx := _button("X", func(): _select(-1))
    bx.custom_minimum_size = Vector2(40, 40)
    head.add_child(bx)
    ins_sub = _label("", 12, C_MUTED)
    ins_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    outer.add_child(ins_sub)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    outer.add_child(scroll)
    var body := VBoxContainer.new()
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(body)
    life_box = VBoxContainer.new()
    life_box.add_theme_constant_override("separation", 6)
    body.add_child(life_box)
    mind_box = VBoxContainer.new()
    mind_box.add_theme_constant_override("separation", 6)
    mind_box.visible = false
    body.add_child(mind_box)
    # life
    var nav := HBoxContainer.new()
    life_box.add_child(nav)
    for spec0 in [["Prev", func(): _step_person(-1)], ["Star", func(): _toggle_fav()], ["Next", func(): _step_person(1)]]:
        var nb := _button(spec0[0], spec0[1])
        nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        nb.add_theme_font_size_override("font_size", 13)
        nav.add_child(nb)
        if spec0[0] == "Star":
            btn_star = nb
    life_box.add_child(_label("Ask them to", 13, C_GOLD))
    var orow := HFlowContainer.new()
    life_box.add_child(orow)
    for spec1 in [["Food", "food"], ["Wood", "wood"], ["Stone", "stone"], ["Rest", "rest"], ["Home", "home"], ["Come here", "goto"]]:
        var ok: String = spec1[1]
        var ob := _button(spec1[0], func(): _order(ok))
        ob.custom_minimum_size = Vector2(0, 38)
        ob.add_theme_font_size_override("font_size", 13)
        orow.add_child(ob)
    ins_hunger = _bar(life_box, "Hunger", Color(1.0, 0.55, 0.45))
    ins_energy = _bar(life_box, "Energy", Color(0.45, 0.9, 0.75))
    var row1 := HBoxContainer.new()
    life_box.add_child(row1)
    var specs := [["Praise", func(): _teach(1.0)], ["Scold", func(): _teach(-1.0)], ["Whisper", func(): _toggle_whisper()], ["Bless 5", func(): _bless()]]
    for spec in specs:
        var bb := _button(spec[0], spec[1])
        bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        bb.add_theme_font_size_override("font_size", 13)
        row1.add_child(bb)
    whisper_box = HFlowContainer.new()
    whisper_box.visible = false
    life_box.add_child(whisper_box)
    for k in Sim.INTENTS.size():
        var kk: int = k
        var wb := _button(Sim.INTENTS[k], func(): _whisper(kk))
        wb.custom_minimum_size = Vector2(0, 36)
        wb.add_theme_font_size_override("font_size", 12)
        whisper_box.add_child(wb)
    ins_life = _label("", 13, Color(0.85, 0.92, 1.0))
    ins_life.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    life_box.add_child(ins_life)
    var row2 := HBoxContainer.new()
    life_box.add_child(row2)
    btn_follow_life = _button("Follow life", func(): _follow_life())
    btn_follow_life.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row2.add_child(btn_follow_life)
    var bc := _button("Camera", func(): _toggle_follow())
    bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row2.add_child(bc)
    life_box.add_child(_label("Family", 15, C_GOLD))
    ins_family = _label("", 13, Color(0.9, 0.88, 1.0))
    ins_family.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    life_box.add_child(ins_family)
    btn_heir = _button("Name heir · 10 faith", func(): _name_heir())
    btn_heir.add_theme_color_override("font_color", C_GOLD)
    life_box.add_child(btn_heir)
    life_box.add_child(_label("Life story", 15, C_GOLD))
    ins_story = _label("", 13, Color(0.82, 0.86, 0.9))
    ins_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    life_box.add_child(ins_story)
    # mind
    ins_text = _label("", 13, C_TEXT)
    ins_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    mind_box.add_child(ins_text)
    var teach := _label("Praise or scold what they are doing right now and the gold lines change: they learn to do it more, or less, in moments like this.", 12, Color(1.0, 0.88, 0.6))
    teach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    mind_box.add_child(teach)
    brain_view = BrainView.new()
    brain_view.sim = sim
    mind_box.add_child(brain_view)
    ins_reader = _label("", 13, Color(0.78, 0.72, 1.0))
    ins_reader.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    mind_box.add_child(ins_reader)
    brain_view.neuron_read.connect(_on_neuron_read)
    ins_lessons = _label("", 12, C_MUTED)
    ins_lessons.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    mind_box.add_child(ins_lessons)
    var lab = preload("res://scripts/lesson_panel.gd").new()
    mind_box.add_child(lab)
    lab.build(self)
    _tab(false)

    # ---- a followed life ends: their epitaph, and a way to follow one of their children
    epitaph_panel = PanelContainer.new()
    epitaph_panel.add_theme_stylebox_override("panel", _panel_style(0.94, 20))
    epitaph_panel.anchor_left = 0.5
    epitaph_panel.anchor_right = 0.5
    epitaph_panel.anchor_top = 0.5
    epitaph_panel.anchor_bottom = 0.5
    epitaph_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    epitaph_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    epitaph_panel.custom_minimum_size = Vector2(320, 0)
    epitaph_panel.visible = false
    root.add_child(epitaph_panel)
    var ev := VBoxContainer.new()
    epitaph_panel.add_child(ev)
    ev.add_child(_label("A life has ended", 22, C_GOLD))
    epitaph_label = _label("", 15, C_TEXT)
    epitaph_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    epitaph_label.custom_minimum_size = Vector2(296, 0)
    ev.add_child(epitaph_label)
    var er := HBoxContainer.new()
    ev.add_child(er)
    er.add_child(_button("Follow a child", func(): _follow_child()))
    er.add_child(_button("Close", func(): _close_epitaph()))

    # ---- the breakthrough card
    bt_panel = PanelContainer.new()
    bt_panel.add_theme_stylebox_override("panel", _panel_style(0.9, 26, Color(1.0, 0.84, 0.45, 0.9)))
    bt_panel.anchor_left = 0.5
    bt_panel.anchor_right = 0.5
    bt_panel.anchor_top = 0.5
    bt_panel.anchor_bottom = 0.5
    bt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    bt_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    bt_panel.custom_minimum_size = Vector2(320, 0)
    bt_panel.visible = false
    bt_panel.gui_input.connect(_bt_input)
    root.add_child(bt_panel)
    var bv := VBoxContainer.new()
    bv.alignment = BoxContainer.ALIGNMENT_CENTER
    bv.add_theme_constant_override("separation", 4)
    bt_panel.add_child(bv)
    bt_kicker = _label("BREAKTHROUGH", 13, C_GOLD)
    bt_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bv.add_child(bt_kicker)
    bt_title = _label("", 36, Color(1.0, 0.95, 0.82))
    bt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bt_title.add_theme_color_override("font_outline_color", Color(0.6, 0.35, 0.05, 0.6))
    bt_title.add_theme_constant_override("outline_size", 6)
    bv.add_child(bt_title)
    bt_sub = _label("", 14, C_TEXT)
    bt_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bt_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    bv.add_child(bt_sub)
    bt_desc = _label("", 13, C_MUTED)
    bt_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bt_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    bt_desc.custom_minimum_size = Vector2(290, 0)
    bv.add_child(bt_desc)
    bt_age = _label("", 17, C_GOLD)
    bt_age.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bv.add_child(bt_age)
    _side_buttons()
    _layout()


func _toggle_plan() -> void:
    if sim.chosen < 0:
        _show_banner("Choose your people first.")
        return
    if plan_panel == null:
        plan_panel = PanelContainer.new()
        plan_panel.add_theme_stylebox_override("panel", _panel_style(0.95, 22, Color(1.0, 0.84, 0.45, 0.6)))
        plan_panel.anchor_left = 0.5
        plan_panel.anchor_right = 0.5
        plan_panel.anchor_top = 0.5
        plan_panel.anchor_bottom = 0.5
        plan_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
        plan_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
        plan_panel.visible = false
        ui_root.add_child(plan_panel)
        var v := VBoxContainer.new()
        v.add_theme_constant_override("separation", 6)
        plan_panel.add_child(v)
        var head := HBoxContainer.new()
        v.add_child(head)
        var ttl := _label("Plan", 24, C_GOLD)
        ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        head.add_child(ttl)
        head.add_child(_button("Archive",archive.open))
        head.add_child(_button("History", func(): _history_from_plan()))
        head.add_child(_button("Close", func(): plan_panel.visible = false))
        plan_info = _label("", 13, Color(0.9, 0.92, 1.0))
        plan_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        plan_info.custom_minimum_size = Vector2(300, 0)
        v.add_child(plan_info)
        var wl := _label("What should your people work at?", 13, C_MUTED)
        wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        wl.custom_minimum_size = Vector2(300, 0)
        v.add_child(wl)
        var fr := HBoxContainer.new()
        fr.add_theme_constant_override("separation", 4)
        v.add_child(fr)
        plan_focus.clear()
        for f in [-1, 0, 1, 2, 3]:
            var ff: int = f
            var fb := _button("Balanced" if f < 0 else Sim.FOCUS_NAMES[f], func(): _set_focus(ff), true)
            fb.custom_minimum_size = Vector2(58, 40)
            fb.add_theme_font_size_override("font_size", 12)
            fr.add_child(fb)
            plan_focus.append(fb)
        var il := _label("Which idea should they reach for? Tap one to make it the goal.", 13, C_MUTED)
        il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        il.custom_minimum_size = Vector2(300, 0)
        v.add_child(il)
        var sc := ScrollContainer.new()
        sc.custom_minimum_size = Vector2(300, 280)
        sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        v.add_child(sc)
        plan_list = VBoxContainer.new()
        plan_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        plan_list.add_theme_constant_override("separation", 4)
        sc.add_child(plan_list)
    plan_panel.visible = not plan_panel.visible
    if plan_panel.visible:
        plan_sig = ""
        _fill_plan()


var plan_sig := ""


var plan_info: Label
var hist_panel: PanelContainer
var hist_graph
var hist_slider: HSlider
var hist_list: VBoxContainer
var hist_stats: Label
var replaying := false
var replay_i := 0
var replay_t := 0.0
var replay_speed := 1.0
const KIND_COL := {"idea": Color(1.0, 0.85, 0.4), "invention": Color(1.0, 0.92, 0.55), "mind": Color(0.65, 0.85, 1.0), "belief": Color(1.0, 0.75, 0.95),
    "town": Color(0.85, 0.75, 0.6), "family": Color(1.0, 0.8, 0.5), "disaster": Color(1.0, 0.45, 0.35), "migration": Color(1.0, 0.6, 0.4),
    "war": Color(1.0, 0.35, 0.35), "language": Color(0.6, 1.0, 0.8), "bond": Color(0.6, 1.0, 0.8), "season": Color(0.85, 0.92, 1.0)}


class HistGraph extends Control:
    # people in each tribe over the island's history, with what happened marked underneath
    var sim = null
    var cursor := 1.0
    var kcol := {}
    func _draw() -> void:
        var w := size.x
        var h := size.y
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.09, 0.85))
        if sim == null or sim.snapshots.size() < 2:
            draw_string(ThemeDB.fallback_font, Vector2(10, h * 0.5), "History builds up as the days pass.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.72, 0.8))
            return
        var tmax: float = maxf(1.0, sim.time)
        var pmax := 4.0
        for sn in sim.snapshots:
            for v in sn.pop:
                pmax = maxf(pmax, float(v))
        var top := 18.0
        var bot := h - 26.0
        for g in 3:
            var y := lerpf(bot, top, float(g + 1) / 3.0)
            draw_line(Vector2(30, y), Vector2(w - 6, y), Color(1, 1, 1, 0.08), 1.0)
            draw_string(ThemeDB.fallback_font, Vector2(2, y + 4), str(int(pmax * float(g + 1) / 3.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.62, 0.7))
        draw_string(ThemeDB.fallback_font, Vector2(32, 13), "people", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.62, 0.7))
        for k in sim.tribes.size():
            var pts := PackedVector2Array()
            for sn in sim.snapshots:
                if k < sn.pop.size():
                    pts.append(Vector2(30.0 + (w - 36.0) * float(sn.t) / tmax, lerpf(bot, top, float(sn.pop[k]) / pmax)))
            if pts.size() >= 2:
                draw_polyline(pts, sim.tribes[k].color, 2.0, true)
        for e in sim.chronicle:
            var x := 30.0 + (w - 36.0) * float(e.t) / tmax
            draw_circle(Vector2(x, h - 16.0), 2.5, kcol.get(String(e.kind), Color(0.8, 0.8, 0.8)))
        var days := int(tmax / 60.0)
        var step := maxi(1, days / 6)
        for d in range(0, days + 1, step):
            var xd := 30.0 + (w - 36.0) * float(d) * 60.0 / tmax
            draw_string(ThemeDB.fallback_font, Vector2(xd - 4, h - 2), str(d + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.6, 0.62, 0.7))
        var cx := 30.0 + (w - 36.0) * cursor
        draw_line(Vector2(cx, 4), Vector2(cx, h - 22.0), Color(1.0, 0.85, 0.45, 0.9), 2.0)


func _history_from_plan() -> void:
    plan_panel.visible = false
    _toggle_history()


func _toggle_history() -> void:
    if hist_panel == null:
        hist_panel = PanelContainer.new()
        hist_panel.add_theme_stylebox_override("panel", _panel_style(0.95, 22, Color(1.0, 0.84, 0.45, 0.6)))
        hist_panel.anchor_left = 0.03
        hist_panel.anchor_right = 0.97
        hist_panel.anchor_top = 0.12
        hist_panel.anchor_bottom = 0.9
        hist_panel.visible = false
        ui_root.add_child(hist_panel)
        var v := VBoxContainer.new()
        v.add_theme_constant_override("separation", 6)
        hist_panel.add_child(v)
        var head := HBoxContainer.new()
        v.add_child(head)
        var ttl := _label("History", 24, C_GOLD)
        ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        head.add_child(ttl)
        head.add_child(_button("Replay", func(): _start_replay()))
        head.add_child(_button("Copy", func(): _copy_chronicle()))
        head.add_child(_button("Close", func(): hist_panel.visible = false))
        hist_graph = HistGraph.new()
        hist_graph.sim = sim
        hist_graph.kcol = KIND_COL
        hist_graph.custom_minimum_size = Vector2(300, 150)
        v.add_child(hist_graph)
        hist_slider = HSlider.new()
        hist_slider.min_value = 0.0
        hist_slider.max_value = 1.0
        hist_slider.step = 0.001
        hist_slider.value = 1.0
        hist_slider.custom_minimum_size = Vector2(0, 36)
        hist_slider.value_changed.connect(func(_v): _fill_history())
        v.add_child(hist_slider)
        hist_stats = _label("", 13, Color(0.9, 0.92, 1.0))
        hist_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        v.add_child(hist_stats)
        var sc := ScrollContainer.new()
        sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
        sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        v.add_child(sc)
        hist_list = VBoxContainer.new()
        hist_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        hist_list.add_theme_constant_override("separation", 4)
        sc.add_child(hist_list)
    hist_panel.visible = not hist_panel.visible
    if hist_panel.visible:
        hist_slider.value = 1.0
        _fill_history()


func _fill_history() -> void:
    var tcur: float = float(hist_slider.value) * sim.time
    hist_graph.cursor = float(hist_slider.value)
    hist_graph.queue_redraw()
    var near: Dictionary = {}
    for sn in sim.snapshots:
        if float(sn.t) <= tcur:
            near = sn
    var parts: Array = ["Day %d" % (int(tcur / Sim.DAY) + 1)]
    if not near.is_empty():
        for k in sim.tribes.size():
            if k < near.pop.size():
                parts.append("%s %d people, %d homes, brains of %.0f neurons" % [sim.short_name(k), int(near.pop[k]), int(near.huts[k]), float(near.nh[k])])
    hist_stats.text = " · ".join(parts)
    for c in hist_list.get_children():
        c.queue_free()
    var shown := 0
    for i in range(sim.chronicle.size() - 1, -1, -1):
        var e: Dictionary = sim.chronicle[i]
        if float(e.t) > tcur:
            continue
        var b := _button("Day %d  %s" % [int(e.day), String(e.text)], func(): _goto_event(e))
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        b.add_theme_font_size_override("font_size", 13)
        b.add_theme_color_override("font_color", KIND_COL.get(String(e.kind), C_TEXT))
        hist_list.add_child(b)
        shown += 1
        if shown >= 30:
            break
    if shown == 0:
        hist_list.add_child(_label("Nothing has happened yet at this point.", 13, C_MUTED))


func _goto_event(e: Dictionary) -> void:
    hist_panel.visible = false
    _show_banner("Day %d: %s" % [int(e.day), String(e.text)])
    if float(e.x) >= 0.0:
        intro = false
        follow = false
        target = Vector3(float(e.x), 0.0, float(e.z))
        dist = minf(dist, 30.0)


func _start_replay() -> void:
    # fly through everything that happened, one moment at a time
    if sim.chronicle.is_empty():
        _show_banner("Nothing has happened yet.")
        return
    hist_panel.visible = false
    replaying = true
    replay_i = 0
    replay_t = 0.0
    replay_speed = speed
    _set_speed(0.0)
    _show_banner("Replaying the history of the island. Touch the screen to stop.")


func _replay_step(dt: float) -> void:
    if not replaying:
        return
    replay_t -= dt
    if replay_t > 0.0:
        return
    if replay_i >= sim.chronicle.size():
        _stop_replay()
        _show_banner("That is the island's story so far.")
        return
    var e: Dictionary = sim.chronicle[replay_i]
    replay_i += 1
    _goto_event(e)
    replay_t = 2.8


func _stop_replay() -> void:
    if replaying:
        replaying = false
        _set_speed(replay_speed if replay_speed > 0.0 else 1.0)


func _copy_chronicle() -> void:
    var lines: Array = ["The history of the island, as of day %d" % sim.day()]
    for e in sim.chronicle:
        lines.append("Day %d: %s" % [int(e.day), String(e.text)])
    DisplayServer.clipboard_set("\n".join(lines))
    _show_banner("Copied the island's history: paste it anywhere to share.")


func _people_text(t: Dictionary) -> String:
    var b := float(t.belief)
    var trust := "devoted to you" if b > 0.6 else ("trust you" if b > 0.25 else ("unsure of you" if b > -0.25 else ("doubt you" if b > -0.55 else "have turned away from you")))
    var faith: String = String(t.faith_name) if String(t.faith_name) != "" else "no faith yet"
    if t.idol:
        faith = "worship a stone idol"
    var lines: Array = []
    lines.append("They %s · %s · %d shrines%s" % [trust, faith, int(t.shrines), (" · statues of " + ", ".join(t.statues.map(func(k): return Sim.POWER_GODS.get(k, k)))) if not t.statues.is_empty() else ""])
    lines.append("Their home is a %s: %d homes, %d other buildings · %s" % [sim.town_name(t), int(t.huts), t.plots.size(), sim.season_name()])
    lines.append("Their words: food '%s', danger '%s', home '%s', friend '%s'" % [t.lex["food"], t.lex["danger"], t.lex["home"], t.lex["friend"]])
    var und: Array = []
    for o in sim.tribes:
        if o.id != t.id:
            und.append("%s %d%%" % [sim.short_name(o.id), int(sim.understanding(t.id, o.id) * 100.0)])
    lines.append("They understand: " + ", ".join(und))
    var hs: Array = []
    for hn in sim.houses.keys():
        if int(sim.houses[hn].tribe) == t.id:
            hs.append("%s (%d)" % [hn, int(sim.houses[hn].deeds)])
    if not hs.is_empty():
        lines.append("Great families: " + ", ".join(hs.slice(0, 4)))
    return "\n".join(lines)


func _fill_plan() -> void:
    var t: Dictionary = sim.tribes[sim.chosen]
    if plan_info != null:
        plan_info.text = _people_text(t)
    var sig := "%s|%d|%d|%d|" % [t.goal, int(t.focus), t.tech.size(), t.get("inv", {}).size()]
    for tech in Sim.TECHS:
        sig += sim.idea_status(t, tech.id).substr(0, 5)
    if sig == plan_sig:
        return
    plan_sig = sig
    for i in plan_focus.size():
        (plan_focus[i] as Button).button_pressed = (i - 1) == int(t.focus)
    for c in plan_list.get_children():
        c.queue_free()
    for tech in Sim.TECHS:
        var id: String = tech.id
        var st: String = sim.idea_status(t, id)
        var is_goal: bool = String(t.goal) == id
        var b := Button.new()
        b.focus_mode = Control.FOCUS_NONE
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        b.custom_minimum_size = Vector2(310, 44)
        b.add_theme_font_size_override("font_size", 13)
        var col := C_TEXT
        if st == "known":
            b.text = "Known · %s" % tech.name
            col = Color(0.55, 0.85, 0.6)
            b.disabled = true
        elif st == "ready":
            b.text = "%s%s · within reach now" % ["GOAL · " if is_goal else "", tech.name]
            col = Color(1.0, 0.92, 0.6)
        else:
            b.text = "%s%s · %s" % ["GOAL · " if is_goal else "", tech.name, st]
            col = Color(0.78, 0.82, 0.88)
        _style_button(b)
        b.add_theme_color_override("font_color", col)
        b.add_theme_color_override("font_disabled_color", col)
        if is_goal:
            b.add_theme_stylebox_override("normal", _flat(Color(1.0, 0.82, 0.4, 0.22), 12, Color(1.0, 0.84, 0.45, 0.9)))
        b.pressed.connect(func(): _set_goal("" if String(sim.tribes[sim.chosen].goal) == id else id))
        plan_list.add_child(b)
    # what their own minds have worked out, and how many now do the same
    var inv: Dictionary = t.get("inv", {})
    if not inv.is_empty():
        plan_list.add_child(_label("Their own inventions", 16, C_GOLD))
        for key in inv.keys():
            var e: Dictionary = inv[key]
            var il := _label("%s: %s when %s · %d now do it" % [e.who, String(e.act).to_lower(), e.when, sim.adopters(t, key)], 13, Color(1.0, 0.9, 0.65))
            il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            il.custom_minimum_size = Vector2(300, 0)
            plan_list.add_child(il)


func _set_goal(id: String) -> void:
    _show_banner(sim.set_goal(sim.chosen, id))
    plan_sig = ""
    _fill_plan()
    _haptic(15)


func _set_focus(f: int) -> void:
    _show_banner(sim.set_focus(sim.chosen, f))
    plan_sig = ""
    _fill_plan()
    _haptic(15)


func _toggle_whisper() -> void:
    whisper_box.visible = not whisper_box.visible


func _toggle_follow() -> void:
    follow = not follow


func _close_epitaph() -> void:
    epitaph_panel.visible = false


func _on_neuron_read(txt: String) -> void:
    ins_reader.text = txt


func _bt_input(e: InputEvent) -> void:
    if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
        bt_t = minf(bt_t, 0.35)


func _thin_bar(col: Color, w: float) -> ProgressBar:
    var pb := ProgressBar.new()
    pb.show_percentage = false
    pb.step = 0.001
    pb.custom_minimum_size = Vector2(w, 5)
    var bg := StyleBoxFlat.new()
    bg.bg_color = Color(1, 1, 1, 0.12)
    bg.set_corner_radius_all(3)
    var fill := StyleBoxFlat.new()
    fill.bg_color = col
    fill.set_corner_radius_all(3)
    pb.add_theme_stylebox_override("background", bg)
    pb.add_theme_stylebox_override("fill", fill)
    return pb


func _bar(parent: Control, label: String, col: Color) -> ProgressBar:
    var hb := HBoxContainer.new()
    parent.add_child(hb)
    var l := _label(label, 13, C_MUTED)
    l.custom_minimum_size = Vector2(64, 0)
    hb.add_child(l)
    var pb := _thin_bar(col, 160)
    pb.max_value = 1.0
    pb.custom_minimum_size = Vector2(160, 8)
    pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    hb.add_child(pb)
    return pb


func _who(id) -> String:
    var e: Dictionary = sim.lineage.get(int(id), {})
    if e.is_empty():
        return "?"
    var tags: Array = ["%d neurons" % int(e.nh)]
    if not bool(e.alive):
        tags.append("died")
    if e.deeds.size() > 0:
        tags.append(String(e.deeds[e.deeds.size() - 1]))
    return "%s (%s)" % [e.name, ", ".join(tags)]


func _family_text(pp) -> String:
    var f: Dictionary = sim.family(pp)
    var lines: Array = []
    if pp.house != "":
        var h: Dictionary = sim.houses.get(pp.house, {})
        var who := "founder" if int(h.get("founder", -1)) == pp.id else "%s of %s" % [sim.relation_word(pp, int(h.get("founder", -1))), h.get("founder_name", "?")]
        lines.append("%s · %s · %d great deeds" % [pp.house, who, int(h.get("deeds", 0))])
    if pp.heir:
        lines.append("Chosen heir of the %s" % sim.short_name(pp.tribe))
    if not f.grand.is_empty():
        lines.append("Grandparents: " + ", ".join(f.grand.map(func(i): return _who(i))))
    if not f.parents.is_empty():
        lines.append("Parents: " + ", ".join(f.parents.map(func(i): return _who(i))))
    if not f.siblings.is_empty():
        lines.append("Brothers and sisters: %d" % f.siblings.size())
    if not f.kids.is_empty():
        lines.append("Children: " + ", ".join(f.kids.slice(0, 6).map(func(i): return _who(i))))
    if not f.grandkids.is_empty():
        lines.append("Grandchildren: " + ", ".join(f.grandkids.slice(0, 6).map(func(i): return String(sim.lineage[int(i)].name))))
    var d: Array = sim.lineage.get(pp.id, {}).get("deeds", [])
    if not d.is_empty():
        lines.append("Their deeds: " + ", ".join(d.slice(maxi(0, d.size() - 4))))
    if lines.is_empty():
        return "Founder of their line: no parents on the island."
    return "\n".join(lines)


func _name_heir() -> void:
    var pp = sim.person_by_id(selected_id)
    if pp == null:
        return
    _show_banner(sim.bless_heir(pp))


func _point_order(sp: Vector2) -> bool:
    # with one of your people chosen, tap where they should go or what they should work on
    var pp = sim.person_by_id(selected_id)
    if pp == null or not pp.alive or (sim.chosen >= 0 and pp.tribe != sim.chosen):
        return false
    var p := _pick(sp)
    if p.x < 0.0 or not sim.land(p.x, p.z):
        return false   # the sea: let go of them
    var t: Dictionary = sim.tribes[pp.tribe]
    var msg := ""
    var ni: int = sim.nearest([Sim.FOOD, Sim.WOOD, Sim.STONE], p.x, p.z, 1.8)
    if ni >= 0:
        var kind: String = {Sim.FOOD: "food", Sim.WOOD: "wood", Sim.STONE: "stone"}.get(int(sim.nodes[ni].t), "goto")
        msg = sim.order(pp, kind)
        if msg.contains(" will "):
            pp.order["node"] = ni
            pp.target = ni
    elif Vector2(p.x - float(t.cx), p.z - float(t.cz)).length() < 3.5:
        msg = sim.order(pp, "home")
    else:
        msg = sim.order(pp, "goto", p.x, p.z)
    _ring_fx(Vector3(p.x, sim.height_at(p.x, p.z), p.z))
    _haptic(8)
    _show_banner(msg)
    return true


func _order(kind: String) -> void:
    var pp = sim.person_by_id(selected_id)
    if pp == null:
        return
    if kind == "goto":
        tool = "goto"
        _show_banner("Tap the ground where %s should go." % pp.name)
        return
    _show_banner(sim.order(pp, kind))


func _my_people() -> Array:
    var out: Array = []
    for q in sim.people:
        if q.alive and (sim.chosen < 0 or q.tribe == sim.chosen or people_all):
            out.append(q)
    out.sort_custom(func(a, b): return (1 if favs.has(a.id) else 0) * 1000 + a.tribe * -100 + sim.stage(a) > (1 if favs.has(b.id) else 0) * 1000 + b.tribe * -100 + sim.stage(b))
    return out


func _step_person(dir: int) -> void:
    # through your people one by one
    var list: Array = []
    for q in sim.people:
        if q.alive and q.away <= 0.0 and (sim.chosen < 0 or q.tribe == sim.chosen):
            list.append(q)
    if list.is_empty():
        return
    var i := 0
    for k in list.size():
        if list[k].id == selected_id:
            i = k
    var q2 = list[(i + dir + list.size()) % list.size()]
    _go_to_person(q2)


func _go_to_person(q) -> void:
    _select(q.id)
    target = Vector3(q.x, 0, q.z)
    dist = minf(dist, 14.0)
    follow = true
    intro = false


func _toggle_fav() -> void:
    if selected_id < 0:
        return
    if favs.has(selected_id):
        favs.erase(selected_id)
    else:
        favs[selected_id] = true
        _show_banner("Starred: you will always see where they are.")


func _doing(q) -> String:
    if q.away > 0.0:
        return "at sea"
    if q.trip >= 0:
        return "exploring %s" % Sim.ISLANDS[sim.island_at(q.x, q.z)][3] if sim.island_at(q.x, q.z) >= 0 else "exploring"
    if q.war >= 0:
        return "at war"
    if not q.order.is_empty():
        return "doing as you asked: %s" % Sim.ORDER_WORDS.get(String(q.order.kind), "")
    if q.sick > 0.0:
        return "sick"
    return ["gathering food", "chopping wood", "mining stone", "going home", "eating", "resting", "exploring"][clampi(q.intent, 0, 6)]


func _toggle_people() -> void:
    if people_panel == null:
        people_panel = PanelContainer.new()
        people_panel.add_theme_stylebox_override("panel", _panel_style(0.94, 22, Color(0.6, 0.85, 1.0, 0.6)))
        people_panel.anchor_left = 0.03
        people_panel.anchor_right = 0.97
        people_panel.anchor_top = 0.12
        people_panel.anchor_bottom = 0.9
        people_panel.visible = false
        ui_root.add_child(people_panel)
        var v := VBoxContainer.new()
        v.add_theme_constant_override("separation", 6)
        people_panel.add_child(v)
        var head := HBoxContainer.new()
        v.add_child(head)
        var ttl := _label("People", 24, C_GOLD)
        ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        head.add_child(ttl)
        head.add_child(_button("Close", func(): people_panel.visible = false))
        var cmd := HFlowContainer.new()
        v.add_child(cmd)
        cmd.add_child(_button("Everyone home", func(): _show_banner(sim.order_all("home"))))
        cmd.add_child(_button("Everyone here", func(): _rally_tap()))
        cmd.add_child(_button("Names", func(): _toggle_names()))
        cmd.add_child(_button("Mine / all", func(): _toggle_all()))
        var sc := ScrollContainer.new()
        sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
        sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        v.add_child(sc)
        people_list = VBoxContainer.new()
        people_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        people_list.add_theme_constant_override("separation", 3)
        sc.add_child(people_list)
    people_panel.visible = not people_panel.visible
    if people_panel.visible:
        _fill_people()


func _fill_people() -> void:
    for c in people_list.get_children():
        c.queue_free()
    for q in _my_people():
        var where: String = Sim.ISLANDS[maxi(0, sim.island_at(q.x, q.z))][3] if q.away <= 0.0 else "the sea"
        var txt := "%s%s · %s · %s · %s" % ["* " if favs.has(q.id) else "", q.name, Sim.STAGES[sim.stage(q)], _doing(q), where]
        if people_all:
            txt = "%s · %s" % [sim.short_name(q.tribe), txt]
        var b := _button(txt, func(): _pick_from_list(q))
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        b.add_theme_font_size_override("font_size", 13)
        b.add_theme_color_override("font_color", C_GOLD if favs.has(q.id) else (sim.tribes[q.tribe].color as Color).lightened(0.35))
        people_list.add_child(b)


class MapView extends Control:
    # the whole archipelago: islands, camps, your people, the ones you starred
    var main = null
    var tex: ImageTexture
    func _gui_input(ev: InputEvent) -> void:
        if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
            var p: Vector2 = ev.position
            var s := minf(size.x, size.y)
            var o := (size - Vector2(s, s)) * 0.5
            var w := (p - o) / s * float(Sim.W)
            main._map_tap(w)
            accept_event()
    func _draw() -> void:
        var sim = main.sim
        var s := minf(size.x, size.y)
        var o := (size - Vector2(s, s)) * 0.5
        var k := s / float(Sim.W)
        if tex == null:
            var img := Image.create(Sim.W, Sim.W, false, Image.FORMAT_RGB8)
            for z in Sim.W:
                for x in Sim.W:
                    var h: float = sim.heights[z * Sim.W + x]
                    var c := Color(0.08, 0.22, 0.36) if h <= 0.0 else (Color(0.82, 0.76, 0.55) if h < 0.9 else Color(0.3, 0.5, 0.26).lerp(Color(0.55, 0.5, 0.45), clampf((h - 3.0) / 6.0, 0.0, 1.0)))
                    img.set_pixel(x, z, c)
            tex = ImageTexture.create_from_image(img)
        draw_texture_rect(tex, Rect2(o, Vector2(s, s)), false)
        for il in Sim.ISLANDS:
            draw_string(ThemeDB.fallback_font, o + Vector2(float(il[0]) - float(il[2]) * 0.8, float(il[1]) - float(il[2]) - 2.0) * k, String(il[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.85))
        for t in sim.tribes:
            if sim.alive_in(t.id).is_empty():
                continue
            var cp: Vector2 = o + Vector2(float(t.cx), float(t.cz)) * k
            draw_circle(cp, 6.0, t.color)
            draw_string(ThemeDB.fallback_font, cp + Vector2(8, 4), sim.short_name(t.id), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, t.color)
        for q in sim.people:
            if not q.alive or q.away > 0.0:
                continue
            var mine: bool = sim.chosen < 0 or q.tribe == sim.chosen
            var pp: Vector2 = o + Vector2(q.x, q.z) * k
            if main.favs.has(q.id):
                draw_circle(pp, 4.0, Color(1.0, 0.85, 0.3))
                draw_string(ThemeDB.fallback_font, pp + Vector2(5, -3), q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.85, 0.3))
            elif mine:
                draw_circle(pp, 1.8, Color(1, 1, 1, 0.9))
        for e in sim.expeditions:
            var f := clampf((sim.time - float(e.t0)) / maxf(1.0, float(e.dur)), 0.0, 1.0)
            var a := Vector2(float(e.sx), float(e.sz))
            var b := Vector2(float(e.get("dx", e.sx)), float(e.get("dz", e.sz)))
            var g: float = minf(1.0, f * 2.0) if f < 0.5 else maxf(0.0, 2.0 - f * 2.0)
            draw_circle(o + a.lerp(b, g) * k, 3.0, Color(0.9, 0.7, 0.4))
        var cam_p: Vector2 = o + Vector2(main.target.x, main.target.z) * k
        draw_arc(cam_p, 10.0, 0.0, TAU, 24, Color(1, 1, 1, 0.8), 1.5)


func _toggle_map() -> void:
    if map_panel == null:
        map_panel = PanelContainer.new()
        map_panel.add_theme_stylebox_override("panel", _panel_style(0.95, 22, Color(0.6, 0.85, 1.0, 0.6)))
        map_panel.anchor_left = 0.03
        map_panel.anchor_right = 0.97
        map_panel.anchor_top = 0.1
        map_panel.anchor_bottom = 0.92
        map_panel.visible = false
        ui_root.add_child(map_panel)
        var v := VBoxContainer.new()
        v.add_theme_constant_override("separation", 6)
        map_panel.add_child(v)
        var head := HBoxContainer.new()
        v.add_child(head)
        var ttl := _label("The islands", 22, C_GOLD)
        ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        head.add_child(ttl)
        head.add_child(_button("Close", func(): map_panel.visible = false))
        v.add_child(_label("Tap the map to fly there. Gold dots are the people you starred.", 12, C_MUTED))
        map_view = MapView.new()
        map_view.main = self
        map_view.custom_minimum_size = Vector2(300, 300)
        map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
        v.add_child(map_view)
        var sc := ScrollContainer.new()
        sc.custom_minimum_size = Vector2(0, 150)
        sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        v.add_child(sc)
        map_rows = VBoxContainer.new()
        map_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        sc.add_child(map_rows)
    map_panel.visible = not map_panel.visible
    if map_panel.visible:
        for c in map_rows.get_children():
            c.queue_free()
        for k in Sim.ISLANDS.size():
            var kk: int = k
            var il: Array = Sim.ISLANDS[k]
            var who: Array = []
            for t in sim.tribes:
                if int(t.get("isle_id", 0)) == k and not sim.alive_in(t.id).is_empty():
                    who.append(sim.short_name(t.id))
            var row := HBoxContainer.new()
            var l := _label("%s · %s" % [il[3], ", ".join(PackedStringArray(who)) if not who.is_empty() else "nobody"], 13, C_TEXT)
            l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            row.add_child(l)
            row.add_child(_button("Look", func(): _map_look(kk)))
            var mine_isle: bool = sim.chosen >= 0 and int(sim.tribes[sim.chosen].get("isle_id", 0)) == k
            if not mine_isle:
                row.add_child(_button("Voyage", func(): _map_voyage(kk)))
            map_rows.add_child(row)


func _rally_tap() -> void:
    people_panel.visible = false
    tool = "rally"
    _show_banner("Tap the ground where your people should gather.")


func _toggle_names() -> void:
    names_on = not names_on
    _show_banner("Names shown up close." if names_on else "Names hidden.")


func _toggle_all() -> void:
    people_all = not people_all
    _fill_people()


func _pick_from_list(q) -> void:
    people_panel.visible = false
    _go_to_person(q)


func _map_look(k: int) -> void:
    map_panel.visible = false
    var il: Array = Sim.ISLANDS[k]
    _look_at(Vector2(float(il[0]), float(il[1])))


func _map_voyage(k: int) -> void:
    map_panel.visible = false
    _show_banner(sim.order_voyage(k))


func _map_tap(w: Vector2) -> void:
    if w.x < 0.0 or w.y < 0.0 or w.x > Sim.W or w.y > Sim.W:
        return
    map_panel.visible = false
    _look_at(w)


func _look_at(w: Vector2) -> void:
    target = Vector3(w.x, 0, w.y)
    dist = clampf(dist, 25.0, 45.0)
    follow = false
    intro = false


func _side_buttons() -> void:
    # always at hand on the right: your people, the map
    side_box = VBoxContainer.new()
    side_box.add_theme_constant_override("separation", 8)
    side_box.anchor_left = 1.0
    side_box.anchor_right = 1.0
    side_box.anchor_top = 1.0
    side_box.anchor_bottom = 1.0
    side_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    side_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
    ui_root.add_child(side_box)
    for spec in [["People", func(): _toggle_people()], ["Map", func(): _toggle_map()]]:
        var b := _button(spec[0], spec[1])
        b.custom_minimum_size = Vector2(70, 46)
        b.add_theme_font_size_override("font_size", 14)
        b.add_theme_color_override("font_color", C_GOLD)
        side_box.add_child(b)
    for i in 6:
        var a := _button("", func(): pass)
        a.add_theme_font_size_override("font_size", 12)
        a.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
        a.visible = false
        ui_root.add_child(a)
        arrows.append(a)


func _track(_dt: float) -> void:
    # names over heads, and arrows at the edge of the screen pointing to starred people out of sight
    if side_box == null:
        return
    var vsz := get_viewport().get_visible_rect().size
    side_box.offset_right = -10.0
    var busy: bool = inspector.visible or (people_panel != null and people_panel.visible) or (map_panel != null and map_panel.visible) or (plan_panel != null and plan_panel.visible) or (hist_panel != null and hist_panel.visible)
    side_box.visible = not busy
    side_box.offset_bottom = -(84.0 + prayer_box.size.y + 14.0)
    var ai := 0
    for id in favs.keys():
        var q = sim.person_by_id(int(id))
        if q == null or not q.alive or not people_nodes.has(int(id)):
            favs.erase(id)
            continue
        var n: Node3D = people_nodes[int(id)]
        var wp := n.position + Vector3(0, 1.0, 0)
        var behind := cam.is_position_behind(wp)
        var sp := cam.unproject_position(wp)
        var inside := not behind and sp.x > 20.0 and sp.y > 120.0 and sp.x < vsz.x - 20.0 and sp.y < vsz.y - 120.0
        if inside or ai >= arrows.size() or q.away > 0.0:
            continue
        var c := vsz * 0.5
        var d := (sp - c) if not behind else (c - sp)
        if d.length() < 1.0:
            d = Vector2(0, 1)
        var e := c + d.normalized() * minf(vsz.x, vsz.y) * 2.0
        e.x = clampf(e.x, 10.0, vsz.x - 110.0)
        e.y = clampf(e.y, 130.0, vsz.y - 150.0)
        var a: Button = arrows[ai]
        ai += 1
        var dirc := ">" if d.x > absf(d.y) else ("<" if -d.x > absf(d.y) else ("v" if d.y > 0.0 else "^"))
        a.text = "%s %s" % [dirc, q.name] if dirc != ">" else "%s %s" % [q.name, dirc]
        a.position = e
        a.visible = true
        for cn in a.pressed.get_connections():
            a.pressed.disconnect(cn.callable)
        var qq = q
        a.pressed.connect(func(): _go_to_person(qq))
    for k in range(ai, arrows.size()):
        (arrows[k] as Button).visible = false


func _tab(mind: bool) -> void:
    life_box.visible = not mind
    mind_box.visible = mind
    tab_life.button_pressed = not mind
    tab_mind.button_pressed = mind


func _layout() -> void:
    # place everything for the screen we have: a phone held either way, a tablet or a desktop
    if ui_root == null:
        return
    ui_root.offset_left = safe.x
    ui_root.offset_top = safe.y
    ui_root.offset_right = -safe.z
    ui_root.offset_bottom = -safe.w
    var vsz := ui_root.size
    if vsz.x < 10.0:
        vsz = get_viewport().get_visible_rect().size
    var narrow := vsz.x < 640.0
    var short := vsz.y < 460.0
    # the quest sits in the top row when there is room, otherwise on a second row
    var want_parent: Control = quest_row if narrow else top_row
    if goal_btn.get_parent() != want_parent:
        goal_btn.get_parent().remove_child(goal_btn)
        want_parent.add_child(goal_btn)
        if want_parent == top_row:
            top_row.move_child(goal_btn, 2)
    quest_row.visible = narrow
    # Leave the date, faith, Plan and pause reachable on portrait phones.
    for control in [btn_sound,btn_speed]:
        if control.get_parent()!=want_parent:
            control.reparent(want_parent,false)
    btn_sound.visible = true
    var below := top_panel.get_rect().end.y
    if below < 20.0:
        below = 52.0
    var card_w := clampf((vsz.x - 16.0 - 12.0) / 3.2, 104.0, 170.0)
    for c in tribe_cards:
        (c.btn as Button).custom_minimum_size = Vector2(card_w, 70)
        (c.hint as Label).custom_minimum_size = Vector2(card_w - 20.0, 0)
    tribe_scroll.position = Vector2(8, below + 6)
    tribe_scroll.size = Vector2(vsz.x - 16.0, 76.0)
    tribe_scroll.custom_minimum_size = Vector2(vsz.x - 16.0, 76.0)
    var person_open := inspector.visible
    tribe_scroll.visible = not (person_open and (narrow or short))
    tribe_box.visible = tribe_scroll.visible
    var cards_end := below + (82.0 if tribe_box.visible else 0.0)
    toasts.position = Vector2(8, cards_end + 4)
    toasts.visible = not (person_open and narrow)
    banner_panel.offset_top = cards_end + 4
    banner_panel.visible = not bt_panel.visible
    banner.custom_minimum_size = Vector2(minf(420.0, vsz.x - 60.0), 0)
    var tool_h := 70.0
    var tiny := vsz.x < 520.0
    tool_row.add_theme_constant_override("separation", 2 if tiny else 4)
    for id in tool_btns.keys():
        var tbn: Button = tool_btns[id]
        tbn.custom_minimum_size = Vector2(minf(42.0, (vsz.x - 34.0) / float(tool_btns.size()) - 2.0) if tiny else 56.0, 50)
        tbn.add_theme_font_size_override("font_size", 11 if tiny else 12)
        tbn.text = String(tbn.get_meta("short" if tiny else "long"))
    prayer_box.offset_bottom = -(tool_h + 10.0)
    prayer_box.offset_right = minf(380.0, vsz.x - 16.0)
    prayer_box.visible = not ((person_open or goals_panel.visible) and narrow)
    var side_w := minf(380.0, vsz.x * 0.46)
    if narrow:
        # phone held upright: the person is a sheet over the lower half, so they stay visible above it
        inspector.anchor_left = 0.0
        inspector.offset_left = 8.0
        inspector.offset_top = maxf(below + 8.0, vsz.y * 0.46)
        inspector.offset_bottom = -(tool_h + 6.0)
    else:
        inspector.anchor_left = 1.0
        inspector.offset_left = -side_w
        inspector.offset_top = below + 6.0
        inspector.offset_bottom = -(tool_h + 6.0)
    toasts.custom_minimum_size = Vector2(minf(380.0, vsz.x - 16.0 - (side_w if person_open and not narrow else 0.0)), 0)


var last_speed := 1.0


func _set_speed(v: float) -> void:
    speed = v
    if v > 0.0:
        last_speed = v
    btn_pause.button_pressed = v <= 0.0
    btn_pause.text = ">" if v <= 0.0 else "II"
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
        divine.teach_feedback(pp, r > 0.0)
        _haptic(15)
        _update_ui()


func _whisper(k: int) -> void:
    var pp = sim.person_by_id(selected_id)
    if pp != null and pp.alive:
        var paid: bool = sim.can_afford("whisper")
        _show_banner(sim.whisper(pp, k))
        if paid and pp.tribe == sim.chosen:
            divine.record("mentor", str(pp.id))
        whisper_box.visible = false
        _update_ui()


func _fly_to_tribe(k: int) -> void:
    var t: Dictionary = sim.tribes[k]
    target = Vector3(t.cx, 0, t.cz)
    dist = minf(dist, 30.0)
    follow = false
    intro = false
    var nx: String = sim.next_idea(t)
    var line: String = sim.idea_hint(t)
    if nx != "":
        line = "Close to a breakthrough: %s (%d%%). Inspire one of them to speed it up." % [sim.tech_name(nx), int(sim.idea_progress(t) * 100.0)]
    _show_banner("%s · %s\n%s" % [t.name, sim.age_name(t), line])


func _go_to_prayer(pr: Dictionary) -> void:
    var t: Dictionary = sim.tribes[pr.tribe]
    target = Vector3(t.cx, 0, t.cz)
    dist = minf(dist, 34.0)
    intro = false
    follow = false
    var kind: String = pr.kind
    if kind == "food" or kind == "forest" or kind == "stone":
        _set_tool(kind)
        _show_banner("Tap near the %s's camp to answer." % sim.short_name(pr.tribe))
    elif kind == "rain":
        _show_banner("Press Rain to answer.")
    elif kind == "inspire":
        _set_tool("inspire")
        _show_banner("Tap one of the %s to inspire them." % sim.short_name(pr.tribe))
    elif kind == "bless":
        _set_tool("select")
        if String(pr.kind_name).begins_with("healing"):
            _show_banner("Tap the sick one, then press Bless.")
        else:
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
    elif id == "inspire":
        _show_banner("Tap a person to give them an idea (%d faith)" % int(Sim.COST["inspire"]))
    elif id == "feast":
        _show_banner("Tap a camp to throw a feast (%d faith)" % int(Sim.COST["feast"]))
    elif id != "select":
        _show_banner("Tap the island to use %s (%d faith)" % [String(tool_btns[id].text).split("\n")[0], int(Sim.COST.get(id, 0.0))])


func _bless() -> void:
    var pp = sim.person_by_id(selected_id)
    if pp != null and pp.alive:
        var rescue: bool = sim.can_afford("bless") and (pp.hp < 0.8 or pp.sick > 0.0 or pp.hunger > 0.8)
        _show_banner(sim.bless(pp))
        if rescue and pp.tribe == sim.chosen:
            divine.record("rescue", str(pp.id))
            _ring_pulse(Vector3(pp.x, sim.height_at(pp.x, pp.z), pp.z), Color(0.36, 0.82, 1.0))
        _haptic(20)


func _show_banner(text: String) -> void:
    if text == "":
        return
    banner.text = text
    banner_t = 3.5
    banner_panel.modulate.a = 1.0


func _toast(text: String, col: Color, gold := false) -> void:
    var pc := PanelContainer.new()
    pc.add_theme_stylebox_override("panel", _flat(Color(0.03, 0.06, 0.1, 0.66), 12, Color(1.0, 0.84, 0.45, 0.6) if gold else Color(col.r, col.g, col.b, 0.35)))
    pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var l := _label(text, 13, col)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var w := toasts.custom_minimum_size.x - 16.0
    l.custom_minimum_size = Vector2(minf(360.0, w) if w > 40.0 else 300.0, 0)
    pc.add_child(l)
    pc.set_meta("born", Time.get_ticks_msec() / 1000.0)
    toasts.add_child(pc)
    while toasts.get_child_count() > 3:
        var old := toasts.get_child(0)
        toasts.remove_child(old)
        old.queue_free()


func _fade_toasts() -> void:
    var now := Time.get_ticks_msec() / 1000.0
    for c in toasts.get_children():
        var age: float = now - float(c.get_meta("born", now))
        (c as Control).modulate.a = clampf(7.0 - age, 0.0, 1.0)
        if age > 7.0:
            c.queue_free()


func _clock() -> String:
    # the sun rises at six and sets at eight in the evening
    var ph := fmod(sim.time / Sim.DAY, 1.0)
    var d := ph - 0.03
    if d < 0.0:
        d += 1.0
    var hr := 0.0
    if d < 0.78:
        hr = 6.0 + d / 0.78 * 14.0
    else:
        hr = 20.0 + (d - 0.78) / 0.22 * 10.0
    hr = fmod(hr, 24.0)
    var mins := int(fmod(hr, 1.0) * 6.0) * 10
    return "%02d:%02d" % [int(hr), mins]


var next_inventor := {}   # tribe -> {person id: idea name} for whoever is about to invent


func _update_ui() -> void:
    next_inventor.clear()
    for t in sim.tribes:
        var nx: String = sim.next_idea(t)
        if nx == "" or sim.idea_progress(t) < 0.7:
            continue
        var best = null
        for q in sim.alive_in(t.id):
            if sim.stage(q) >= 2 and (best == null or q.insight + (10000.0 if q.inspired > 0.0 else 0.0) > best.insight + (10000.0 if best.inspired > 0.0 else 0.0)):
                best = q
        if best != null:
            next_inventor[t.id] = {best.id: sim.tech_name(nx)}
    _check_choice_and_end()
    lbl_day.text = "Day %d · %s · %s" % [sim.day(), sim.season_name(), _clock()]
    _layout()
    while not sim.life_feed.is_empty():
        var msg: String = sim.life_feed.pop_front()
        if msg.begins_with("EPITAPH:"):
            epitaph_label.text = msg.substr(8)
            epitaph_kids.clear()
            var dead = sim.person_by_id(sim.followed)
            for q in sim.people:
                if q.alive and dead != null and (q.mom == dead.id or q.dad == dead.id):
                    epitaph_kids.append(q.id)
            epitaph_panel.visible = true
            audio.play("prayer", -8.0)
        else:
            _toast(msg, Color(0.7, 0.88, 1.0))
    lbl_faith.text = "Faith %d" % int(sim.faith)
    next_row.visible = sim.chosen >= 0
    if sim.chosen >= 0:
        var mt: Dictionary = sim.tribes[sim.chosen]
        var nxi: String = sim.next_idea(mt)
        next_bar.value = sim.idea_progress(mt)
        if nxi != "":
            var eta: float = sim.idea_eta(mt)
            next_lbl.text = "Next breakthrough: %s %d%%%s" % [sim.tech_name(nxi), int(sim.idea_progress(mt) * 100.0), ("  ·  about %d s" % int(eta)) if eta < 600.0 else ""]
        else:
            next_lbl.text = String(sim.idea_hint(mt))
    if plan_panel != null and plan_panel.visible:
        _fill_plan()
    faith_bar.value = sim.faith
    var ng: String = sim.next_goal()
    if ng != "":
        goal_btn.text = "Quest %d/%d · %s" % [sim.goals.size() + 1, Sim.GOALS.size(), ng]
    else:
        goal_btn.text = "Every quest done (%d/%d)" % [sim.goals.size(), Sim.GOALS.size()]
    for k in tool_btns.keys():
        var tb: Button = tool_btns[k]
        var c: float = Sim.COST.get(k, 0.0)
        tb.modulate = Color(1, 1, 1, 1.0 if sim.faith >= c else 0.45)
        var un: bool = sim.unlocked(k)
        if un and not bool(unlocked_seen.get(k, false)):
            unlocked_seen[k] = true
            tb.visible = true
            _toast("New power: %s" % String(tb.text).split("\n")[0], C_GOLD, true)
            _haptic(30)
            tb.pivot_offset = tb.size * 0.5
            tb.scale = Vector2(1.5, 1.5)
            var tw := create_tween()
            tw.tween_property(tb, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
    _update_prayers()
    if goals_panel.visible:
        for c in goals_list.get_children():
            c.queue_free()
        var mine_t: Dictionary = sim.tribes[maxi(sim.chosen, 0)]
        var sh := _label("Secrets %d/%d" % [mine_t.secrets.size(), Sim.SECRETS.size()], 16, C_GOLD)
        goals_list.add_child(sh)
        for sct in Sim.SECRETS:
            var got: bool = mine_t.secrets.has(sct[0])
            var sl := _label(("Found: %s. %s" % [sct[1], sct[3]]) if got else ("?  %s" % sct[2]), 13, Color(1.0, 0.9, 0.6) if got else Color(0.75, 0.72, 0.85))
            sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            sl.custom_minimum_size = Vector2(300, 0)
            goals_list.add_child(sl)
        goals_list.add_child(_label("Quests", 16, C_GOLD))
        for g in Sim.GOALS:
            var done: bool = sim.goals.has(g.id)
            var gl := _label(("Done  " if done else "·  ") + String(g.text), 14, Color(0.6, 1.0, 0.6) if done else Color(0.78, 0.8, 0.84))
            gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            gl.custom_minimum_size = Vector2(300, 0)
            goals_list.add_child(gl)
    for k in sim.tribes.size():
        var t: Dictionary = sim.tribes[k]
        var card: Dictionary = tribe_cards[k]
        var pop: Array = sim.alive_in(k)
        var sick := 0
        for q in pop:
            if q.sick > 0.0:
                sick += 1
        var flags := ""
        if sim.time < float(t.drought_until):
            flags += " · drought"
        if sick > 0:
            flags += " · fever"
        (card.name as Label).text = "%s%s %d · %s%s" % ["You: " if k == sim.chosen else "", (String(t.own) if String(t.own) != "" else sim.short_name(k)), pop.size(), String(sim.age_name(t)).replace("Age of ", ""), flags]
        (card.bar as ProgressBar).value = sim.idea_progress(t)
        (card.hint as Label).text = sim.idea_hint(t)
        var wide: bool = (card.btn as Button).size.x > 150.0
        (card.stock as Label).text = ("food %d · wood %d · stone %d" % [int(t.stock[0]), int(t.stock[1]), int(t.stock[2])]) if wide else ("food %d · wood %d" % [int(t.stock[0]), int(t.stock[1])])
    # new happenings as toasts (prayers have their own pills, breakthroughs their own card)
    if sim.event_total != last_event_count:
        var fresh_n: int = mini(sim.event_total - last_event_count, sim.events.size())
        last_event_count = sim.event_total
        for e in sim.events.slice(sim.events.size() - fresh_n):
            var tx: String = e.text
            if " pray for " in tx or tx.begins_with("Breakthrough!") or tx.begins_with("New power"):
                continue
            var tk: int = e.tribe
            var gold := tx.begins_with("Goal reached") or " enter the Age" in tx or tx.begins_with("Spark!")
            if tx.begins_with("Goal reached"):
                tx = tx.replace("Goal reached:", "Quest done:")
            var tcol := C_TEXT
            if gold:
                tcol = C_GOLD
            elif tk >= 0:
                tcol = (sim.tribes[tk].color as Color).lightened(0.4)
            _toast(tx, tcol, gold)
    if selected_id < 0:
        return
    var pp = sim.person_by_id(selected_id)
    if pp == null or not pp.alive:
        _select(-1)
        return
    var tr: Dictionary = sim.tribes[pp.tribe]
    ins_name.text = pp.name
    ins_name.add_theme_color_override("font_color", (tr.color as Color).lightened(0.3))
    var tag := ""
    if pp.sick > 0.0:
        tag = "  (fever)"
    elif pp.inspired > 0.0:
        tag = "  (inspired)"
    var br0 = pp.brain
    var plan_txt := ""
    if br0.plan.size() > 0:
        var steps: Array = []
        for a in br0.plan:
            steps.append(Sim.INTENTS[int(a)])
        plan_txt = "\nPlan: " + " then ".join(steps)
    sel_label.text = pp.name + tag + plan_txt
    ins_sub.text = "%s · %s · age %.1f of about %d · generation %d" % [tr.name, sim.stage_name(pp), pp.age, int(pp.life), pp.gen]
    var fam: Array = []
    var pa = sim.person_by_id(pp.partner)
    if pa != null:
        fam.append("partner %s" % pa.name)
    if pp.kids > 0:
        fam.append("%d %s" % [pp.kids, "child" if pp.kids == 1 else "children"])
    if pp.grandkids > 0:
        fam.append("%d grandchildren" % pp.grandkids)
    var bf = sim.best_friend(pp)
    if bf != null:
        fam.append("best friend %s" % bf.name)
    var mood_word := "happy" if pp.mood > 0.25 else ("sad" if pp.mood < -0.2 else "content")
    if pp.sick > 0.0:
        mood_word = "feverish"
    elif pp.grief > 0.3:
        mood_word = "grieving"
    elif pp.lonely > 0.6:
        mood_word = "lonely"
    var role = sim.person_by_id(pp.role)
    var fam_txt := _cap1(", ".join(fam)) if not fam.is_empty() else "No family yet"
    var role_txt := ""
    if role != null and sim.stage(pp) <= 2:
        role_txt = "\nLearns by copying %s" % role.name
    ins_life.text = "Doing: %s · feels %s\n%s\n%s%s" % [Sim.INTENTS[pp.intent], mood_word, _cap1(sim.traits_text(pp)), fam_txt, role_txt]
    btn_follow_life.text = "Following" if sim.followed == pp.id else "Follow life"
    if btn_star != null:
        btn_star.text = "Starred" if favs.has(pp.id) else "Star"
    ins_family.text = _family_text(pp)
    btn_heir.visible = (sim.chosen < 0 or pp.tribe == sim.chosen) and sim.stage(pp) >= 2
    btn_heir.disabled = pp.heir
    btn_heir.text = "Heir of the %s" % sim.short_name(pp.tribe) if pp.heir else "Name heir · 10 faith"
    var lines: Array = []
    var st0 := maxi(0, pp.story.size() - 12)
    for i in range(pp.story.size() - 1, st0 - 1, -1):
        var m: Dictionary = pp.story[i]
        lines.append("day %.1f  %s" % [float(m.age), String(m.text)])
    ins_story.text = "\n".join(lines)
    ins_hunger.value = pp.hunger
    ins_energy.value = pp.energy
    var br = pp.brain
    var know := ", ".join(pp.discoveries) if pp.discoveries.size() > 0 else "nothing yet"
    var depth_words := ["acts on instinct and habit", "thinks one step ahead", "plans two steps ahead"]
    know += "\nBrain: %d neurons (born with %d, grew %d) · prediction score %d%% · %s" % [br.nh, br.nh_born, br.grown, int(br.accuracy() * 100.0), depth_words[br.depth()]]
    if br.plan.size() > 0:
        var steps2: Array = []
        for a in br.plan:
            steps2.append(Sim.INTENTS[int(a)])
        know += "\nPlan in mind: %s" % " then ".join(steps2)
    var ways: Array = []
    for m in Sim.MINDS:
        if pp.minds.has(m[0]):
            ways.append(m[1])
    if not ways.is_empty():
        know += "\nWays of thinking: " + ", ".join(ways)
    var carry_txt := ""
    if pp.carry_a > 0.0:
        carry_txt = " (carrying %.1f %s)" % [pp.carry_a, Sim.RES_NAMES[pp.carry_t]]
    ins_text.text = "Doing: %s%s\nSkills: forage %d%% · wood %d%% · stone %d%% · fishing %d%%\n%d memory neurons · curiosity %d%% · learning rate %.2f · culture %d%%\nDiscovered: %s" % [
        Sim.INTENTS[pp.intent], carry_txt,
        int(pp.skills[0] * 100), int(pp.skills[1] * 100), int(pp.skills[2] * 100), int(pp.skills[3] * 100),
        br.memory_count(), int(br.cur * 100), br.lr, int(br.culture * 100), know]
    brain_view.person = pp
    ins_lessons.text = "Learned by doing %.1f · copying %.1f · stories %.1f · from you %.1f\nKept by sleep %.1f · still to sleep on %.1f" % [br.learned_total, br.copied_total, br.told_total, br.taught_total, br.slept_total, br.short_term()]


func _cap1(t: String) -> String:
    return t.substr(0, 1).to_upper() + t.substr(1)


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
        var col: Color = t.color
        var b := Button.new()
        b.focus_mode = Control.FOCUS_NONE
        b.text = "The %s pray for %s  ·  %ds" % [sim.short_name(pr.tribe), pr.kind_name, maxi(0, int(pr.until - sim.time))]
        b.clip_text = true
        b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.add_theme_font_size_override("font_size", 13)
        b.add_theme_color_override("font_color", col.lightened(0.45))
        var sb := _flat(Color(0.03, 0.06, 0.1, 0.8), 16, Color(col.r, col.g, col.b, 0.7))
        sb.content_margin_left = 14
        b.add_theme_stylebox_override("normal", sb)
        b.add_theme_stylebox_override("hover", sb)
        b.add_theme_stylebox_override("pressed", sb)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        b.custom_minimum_size = Vector2(0, 40)
        b.pressed.connect(func(): _go_to_prayer(prd))
        prayer_box.add_child(b)


func _follow_life() -> void:
    var pp = sim.person_by_id(selected_id)
    if pp == null or not pp.alive:
        return
    if sim.followed == pp.id:
        sim.follow(null)
        _show_banner("You stop following %s." % pp.name)
        return
    _show_banner(sim.follow(pp))
    follow = true


func _follow_child() -> void:
    epitaph_panel.visible = false
    for id in epitaph_kids:
        var c = sim.person_by_id(id)
        if c != null and c.alive:
            sim.follow(c)
            _select(c.id)
            _show_banner("You follow %s, child of the one who died." % c.name)
            return
    _show_banner("No child of theirs is alive. Tap someone to follow a new life.")


var choice_panel: PanelContainer
var end_panel: PanelContainer
var end_label: Label
var end_title: Label
var end_shown := false


func _check_choice_and_end() -> void:
    if sim.chosen < 0 and choice_panel == null and OS.has_feature("web") and String(JavaScriptBridge.eval("new URLSearchParams(location.search).get('days') || ''", true)) != "":
        _choose(0)
    if sim.chosen < 0 and choice_panel == null:
        _build_choice()
    if sim.ended and not end_shown and bt_queue.is_empty() and bt_t <= 0.0:
        end_shown = true
        _show_end()


func _build_choice() -> void:
    choice_panel = PanelContainer.new()
    choice_panel.add_theme_stylebox_override("panel", _panel_style(0.92, 24, Color(1.0, 0.84, 0.45, 0.6)))
    choice_panel.anchor_left = 0.5
    choice_panel.anchor_right = 0.5
    choice_panel.anchor_top = 0.5
    choice_panel.anchor_bottom = 0.5
    choice_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    choice_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    ui_root.add_child(choice_panel)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 8)
    choice_panel.add_child(v)
    var t1 := _label("Choose your people", 26, C_GOLD)
    t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(t1)
    var t2 := _label("Three tribes race to the Age of Legends. Lead one: teach their minds, spark their ideas, answer their prayers. The others have no god.", 13, C_MUTED)
    t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    t2.custom_minimum_size = Vector2(300, 0)
    t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(t2)
    v.add_child(_button("Load saved island",archive.confirm_load))
    var about := ["Fish and sand. Quick to fishing spears and boats.", "Deep forest. Wood for homes, baskets and tools.", "Hills of stone. Tools, granaries and metal."]
    for k in sim.tribes.size():
        var kk: int = k
        var t: Dictionary = sim.tribes[k]
        var b := _button("%s\n%s" % [t.name, about[k % 3]], func(): _choose(kk))
        b.custom_minimum_size = Vector2(300, 58)
        b.add_theme_font_size_override("font_size", 14)
        b.add_theme_color_override("font_color", (t.color as Color).lightened(0.35))
        v.add_child(b)


func _choose(k: int) -> void:
    _show_banner(sim.choose(k))
    if choice_panel != null:
        choice_panel.queue_free()
    choice_panel = PanelContainer.new()
    choice_panel.visible = false
    ui_root.add_child(choice_panel)
    _fly_to_tribe(k)
    _haptic(30)


func _show_end() -> void:
    var won: bool = sim.winner == sim.chosen
    end_panel = PanelContainer.new()
    end_panel.add_theme_stylebox_override("panel", _panel_style(0.94, 26, Color(1.0, 0.84, 0.45, 0.9)))
    end_panel.anchor_left = 0.5
    end_panel.anchor_right = 0.5
    end_panel.anchor_top = 0.5
    end_panel.anchor_bottom = 0.5
    end_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    ui_root.add_child(end_panel)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 8)
    end_panel.add_child(v)
    end_title = _label("Victory" if won else "The race is lost", 32, C_GOLD if won else Color(0.95, 0.7, 0.6))
    end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(end_title)
    var mine: Dictionary = sim.tribes[maxi(sim.chosen, 0)]
    var inventors: Array = []
    for q in sim.people:
        if q.tribe == mine.id and q.discoveries.size() > 0:
            inventors.append("%s (%s)" % [q.name, ", ".join(q.discoveries)])
    end_label = _label("%s\n\nDay %d · %d ideas · %d sparks on the island · %d people alive\nYour inventors: %s" % [
        ("Your people reached the Age of Legends first." if won else "The %s reached the Age of Legends first. Your people know %d of %d ideas." % [sim.tribes[sim.winner].name, mine.tech.size(), Sim.TECHS.size()]),
        sim.day(), mine.tech.size(), sim.sparks_total, sim.alive_in(mine.id).size(), ", ".join(inventors.slice(0, 6)) if not inventors.is_empty() else "none yet"], 14, C_TEXT)
    end_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    end_label.custom_minimum_size = Vector2(310, 0)
    v.add_child(end_label)
    var row := HBoxContainer.new()
    v.add_child(row)
    var b1 := _button("New island", func(): get_tree().reload_current_scene())
    b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(b1)
    var b2 := _button("Keep playing", func(): end_panel.visible = false)
    b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(b2)
    audio.play("cheer" if won else "deny", -2.0)
    _haptic(80 if won else 40)


# ---------------------------------------------------------------- breakthroughs and omens
func _celebrate(dt: float) -> void:
    # one breakthrough at a time: the world slows, the camera flies to the inventor, a pillar of light and a card
    for nb in sim.breakthroughs:
        bt_queue.append(nb)
    sim.breakthroughs.clear()
    if bt_t > 0.0:
        bt_t -= dt
        if bt_t <= 0.0:
            bt_panel.visible = false
    elif not bt_queue.is_empty():
        var b: Dictionary = bt_queue.pop_front()
        divine.discovery(b)
        var tk: int = int(b.tribe)
        var col: Color = sim.tribes[tk].color
        var rival: bool = sim.chosen >= 0 and tk != sim.chosen
        var kind: String = b.get("kind", "idea")
        var kick := {"war": "WAR", "voyage": "ACROSS THE SEA", "belief": "WHAT THEY BELIEVE", "town": "THEIR HOME GROWS", "family": "A GREAT FAMILY", "disaster": "DISASTER", "migration": "MIGRATION", "invention": "THEIR OWN INVENTION", "mind": "MIND BREAKTHROUGH", "culture": "CULTURE", "explore": "DISCOVERY", "bond": "BETWEEN TRIBES", "secret": "SECRET DISCOVERED"}
        bt_kicker.text = ("RIVAL BREAKTHROUGH" if rival else (kick[kind] if kick.has(kind) else ("FIRST ON THE ISLAND" if b.first else "BREAKTHROUGH")))
        bt_kicker.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45) if rival else C_GOLD)
        bt_title.text = String(b.name)
        bt_sub.text = ("%s of the %s" % [b.who, sim.short_name(tk)]) if String(b.who) != "" else "The %s" % sim.display_name(tk)
        bt_sub.add_theme_color_override("font_color", col.lightened(0.35))
        bt_desc.text = String(b.desc)
        if kind != "idea":
            bt_age.text = "+8 faith"
        elif b.age_up:
            bt_age.text = "The %s enter the %s" % [sim.short_name(tk), b.age_name]
        elif rival:
            var mine: Dictionary = sim.tribes[sim.chosen]
            bt_age.text = "Your people know %d ideas, they know %d" % [mine.tech.size(), sim.tribes[tk].tech.size()]
        else:
            bt_age.text = "+%d faith" % (20 if b.first else 12)
        bt_panel.visible = true
        bt_panel.pivot_offset = bt_panel.size * 0.5
        bt_panel.scale = Vector2(0.6, 0.6)
        bt_panel.modulate.a = 0.0
        var tw := create_tween().set_parallel(true)
        tw.tween_property(bt_panel, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        tw.tween_property(bt_panel, "modulate:a", 1.0, 0.3)
        bt_t = 3.2 if rival else 5.5
        slow_t = 0.0 if rival else 2.6
        var pos := Vector3(float(b.x), sim.height_at(float(b.x), float(b.z)), float(b.z))
        if rival:
            # a rival's breakthrough is news, not a celebration: no camera flight, a warning tone
            audio.play("deny", -6.0, 0.8)
            _haptic(20)
            return
        target = Vector3(pos.x, 0, pos.z)
        dist = 18.0
        pitch = 0.5
        follow = false
        intro = false
        _pillar_fx(pos, Color(1.0, 0.82, 0.4))
        for i in 4:
            _sparkle(pos + Vector3(randf_range(-2, 2), 0.5 * i, randf_range(-2, 2)), Color(1.0, 0.85, 0.45).lerp(col, 0.3))
        _cheer_near(pos, 4.0)
        audio.play("discover", 0.0)
        audio.play("prayer", -5.0, 1.1)
        audio.play("cheer", -6.0)
        _haptic(40)
        var tw2 := create_tween()
        tw2.tween_interval(0.18)
        tw2.tween_callback(_haptic.bind(90))
    if bt_panel.visible and bt_t < 0.4:
        bt_panel.modulate.a = clampf(bt_t / 0.4, 0.0, 1.0)
    # omens: a banner and a little drama
    if not sim.omen.is_empty() and float(sim.omen.until) != omen_seen:
        omen_seen = float(sim.omen.until)
        _show_banner(String(sim.omen.text))
        banner_t = 6.0
        _haptic(30)
        if String(sim.omen.kind) == "comet":
            _comet_fx()


func _pillar_fx(p: Vector3, col: Color) -> void:
    var mi := MeshInstance3D.new()
    var cyl := CylinderMesh.new()
    cyl.top_radius = 1.5
    cyl.bottom_radius = 0.5
    cyl.height = 70.0
    cyl.radial_segments = 16
    cyl.cap_top = false
    cyl.cap_bottom = false
    mi.mesh = cyl
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.albedo_color = Color(col.r, col.g, col.b, 0.32)
    mi.material_override = m
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mi.position = p + Vector3(0, 35.0, 0)
    mi.scale = Vector3(0.2, 1, 0.2)
    add_child(mi)
    var light := OmniLight3D.new()
    light.light_color = col
    light.omni_range = 14.0
    light.light_energy = 4.0
    light.position = p + Vector3(0, 2.0, 0)
    add_child(light)
    var tw := create_tween().set_parallel(true)
    tw.tween_property(mi, "scale", Vector3(1, 1, 1), 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
    tw.tween_property(m, "albedo_color:a", 0.0, 4.5).set_delay(0.8)
    tw.tween_property(light, "light_energy", 0.0, 4.0).set_delay(0.8)
    var tw3 := create_tween()
    tw3.tween_interval(5.6)
    tw3.tween_callback(mi.queue_free)
    tw3.tween_callback(light.queue_free)


func _comet_fx() -> void:
    var c := MeshInstance3D.new()
    var bx := BoxMesh.new()
    bx.size = Vector3(0.6, 0.6, 26.0)
    c.mesh = bx
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    m.albedo_color = Color(0.75, 0.9, 1.0, 0.9)
    c.material_override = m
    c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var a := Vector3(-80, 110, 10)
    var b := Vector3(180, 80, 110)
    add_child(c)
    c.look_at_from_position(a, b, Vector3.UP)
    var tw := create_tween()
    tw.tween_property(c, "position", b, 5.0)
    tw.parallel().tween_property(m, "albedo_color:a", 0.0, 5.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tw.tween_callback(c.queue_free)
