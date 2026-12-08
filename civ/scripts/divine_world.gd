extends RefCounted
## Bounded world edits and visible manifestations; no dependency on the scene script.
const Sim = preload("res://scripts/sim.gd")
const GOLD = Color(1.0,0.76,0.32)
const BLUE = Color(0.18,0.78,1.0)
const VIOLET = Color(0.68,0.42,1.0)
const WORLD_COLORS = {"Eden":Color.WHITE,"Solara":Color(1.20,0.91,0.62),"Glacius":Color(0.66,0.86,1.14),"Nexus":Color(0.82,0.61,1.22),"Aether":Color(0.63,1.12,1.08)}
var host
var avatar: Node3D
var avatar_rings: Array[Node3D] = []
var monuments: Node3D
var last_relic_count := -1
var elapsed := 0.0

static func world_name(sim) -> String:
    return String(sim.get_meta("divine_world","Eden"))

static func world_color(sim) -> Color:
    return WORLD_COLORS.get(world_name(sim), Color.WHITE)

static func configure_world(sim, name: String, factor: float) -> void:
    sim.set_meta("divine_world", name)
    for nd in sim.nodes:
        if int(nd.t)==Sim.FOOD:
            nd.amt *= factor
            nd.max *= factor
            nd.rg *= factor
        elif name=="Glacius" and int(nd.t)==Sim.WOOD:
            nd.rg *= 0.65
        elif name=="Nexus" and int(nd.t)==Sim.ORE:
            nd.amt *= 1.7
            nd.max *= 1.7
    for t in sim.tribes:
        t.stock[0] *= factor
        if name=="Glacius":
            t.stock[1] *= 0.5
        elif name=="Aether":
            t.stock[2] *= 0.5

# Edit existing dry ground only. No shoreline/connectivity changes; avoid extreme slopes.
# A short stroke can change a maximum of 3 centers. One cell is edited once per cast.
static func sculpt(sim, centers: Array, delta: float) -> int:
    var edits := {}
    for p in centers.slice(0,3):
        if not sim.land(p.x,p.z):
            continue
        var ix := floori(p.x)
        var iz := floori(p.z)
        for z in range(maxi(1,iz-3),mini(Sim.W-1,iz+4)):
            for x in range(maxi(1,ix-3),mini(Sim.W-1,ix+4)):
                var d := Vector2(x+0.5-p.x,z+0.5-p.z).length()
                var i := z*Sim.W+x
                if d>3.5 or sim.heights[i]<0.08:
                    continue
                var weight := 1.0-d/3.5
                edits[i]=maxf(float(edits.get(i,0.0)),weight)
    var changed := 0
    for i in edits:
        var old: float = sim.heights[i]
        var h := clampf(old+clampf(delta,-0.12,0.12)*float(edits[i]),0.08,0.9)
        if absf(h-old)>0.0001:
            sim.heights[i]=h
            sim.biomes[i]=sim._biome(h,sim.moist[i])
            changed+=1
    return changed

# A surface irrigation route: wet soil and permanent capped berry-regrowth bonus.
# This is not a fluid solver. Routes do not create navigable water.
static func irrigate(sim, path: Array) -> int:
    if path.size()<2:
        return 0
    var routes: Array = sim.get_meta("divine_channels",[])
    if routes.size()>=12:
        return 0
    var clean := []
    for p in path.slice(0,32):
        if sim.land(p.x,p.z):
            if clean.is_empty() or Vector2(p.x,p.z).distance_to(clean.back())>=0.75:
                clean.append(Vector2(p.x,p.z))
        else:
            return 0
    if clean.size()<2:
        return 0
    for i in range(1,clean.size()):
        if clean[i].distance_to(clean[i-1])>4.5:
            return 0
        for j in range(1,5):
            var mid: Vector2 = clean[i-1].lerp(clean[i],float(j)/5.0)
            if not sim.land(mid.x,mid.y):
                return 0
    routes.append(clean)
    sim.set_meta("divine_channels",routes)
    var improved := 0
    var wet: Dictionary = sim.get_meta("divine_irrigated",{})
    for i in sim.nodes.size():
        var nd: Dictionary = sim.nodes[i]
        if nd.t!=Sim.FOOD or wet.has(i):
            continue
        for p in clean:
            if Vector2(nd.x,nd.z).distance_to(p)<4.0:
                nd.rg *= 1.6
                wet[i]=true
                improved+=1
                break
    sim.set_meta("divine_irrigated",wet)
    for p in clean:
        var cell: int = sim.cell(p.x,p.y)
        sim.moist[cell]=minf(1.0,sim.moist[cell]+0.25)
    return improved+1

static func beat_score(offset: float) -> int:
    var e := absf(offset)
    return 2 if e<=0.12 else (1 if e<=0.24 else 0)

func setup(h) -> void:
    host=h
    avatar=Node3D.new()
    host.add_child(avatar)
    avatar.hide()
    var orb := SphereMesh.new()
    orb.radius=0.27
    orb.height=0.54
    mesh(avatar,orb,GOLD,Vector3.ZERO)
    for i in 3:
        var pivot := Node3D.new()
        avatar.add_child(pivot)
        var ring := TorusMesh.new()
        ring.inner_radius=0.51+float(i)*0.19
        ring.outer_radius=ring.inner_radius+0.035
        var m := mesh(pivot,ring,[GOLD,BLUE,VIOLET][i],Vector3.ZERO)
        m.rotation.x=0.7+float(i)*0.8
        avatar_rings.append(pivot)
    monuments=Node3D.new()
    host.add_child(monuments)
    draw_channels()

func mesh(parent: Node3D, shape: Mesh, col: Color, pos: Vector3) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    m.mesh=shape
    var mat := StandardMaterial3D.new()
    mat.albedo_color=col
    mat.emission_enabled=true
    mat.emission=col
    mat.emission_energy_multiplier=0.5
    mat.metallic=0.4
    mat.roughness=0.28
    m.material_override=mat
    m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(m)
    m.position=pos
    return m

func draw_channels() -> void:
    for path in host.sim.get_meta("divine_channels",[]):
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        for i in range(1,path.size()):
            var a: Vector2=path[i-1]
            var b: Vector2=path[i]
            var normal := (b-a).normalized().orthogonal()*0.36
            var sections := maxi(1,ceili(a.distance_to(b)*2.0))
            for j in sections:
                var aa := a.lerp(b,float(j)/sections)
                var bb := a.lerp(b,float(j+1)/sections)
                for q in [aa-normal,aa+normal,bb+normal,aa-normal,bb+normal,bb-normal]:
                    st.set_normal(Vector3.UP)
                    st.add_vertex(Vector3(q.x,host.sim.height_at(q.x,q.y)+0.08,q.y))
        var m := mesh(monuments,st.commit(),BLUE,Vector3.ZERO)
        var mat: StandardMaterial3D=m.material_override
        mat.cull_mode=BaseMaterial3D.CULL_DISABLED

func rebuild_monuments(profile: Dictionary) -> void:
    if host.sim.chosen<0:
        return
    for n in monuments.get_children():
        if n.has_meta("relic"):
            n.queue_free()
    var camp: Dictionary=host.sim.tribes[host.sim.chosen]
    var keys: Array=profile.claimed.keys()
    for i in mini(keys.size(),12):
        var angle := float(i)*TAU/12.0
        var x := float(camp.cx)+cos(angle)*5.5
        var z := float(camp.cz)+sin(angle)*5.5
        if not host.sim.land(x,z):
            continue
        var root := Node3D.new()
        root.set_meta("relic",true)
        monuments.add_child(root)
        root.position=Vector3(x,host.sim.height_at(x,z),z)
        var base := CylinderMesh.new()
        base.top_radius=0.42
        base.bottom_radius=0.55
        base.height=0.45
        mesh(root,base,Color(0.3,0.26,0.18),Vector3.UP*0.225)
        var gem := PrismMesh.new()
        gem.size=Vector3(0.6,0.9,0.55)
        mesh(root,gem,[GOLD,BLUE,VIOLET][i%3],Vector3.UP*1.1)
        var label := Label3D.new()
        label.text=String(keys[i]).capitalize()
        label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
        label.font_size=24
        label.pixel_size=0.008
        label.modulate=GOLD
        root.add_child(label)
        label.position=Vector3.UP*1.8

func tick(dt: float, profile: Dictionary, rank: int, casting: bool) -> void:
    if not is_instance_valid(avatar):
        return
    elapsed+=dt
    var p=host.sim.person_by_id(host.selected_id)
    avatar.visible=casting and host.sim.chosen>=0
    if avatar.visible:
        var x: float=host.target.x if p==null or not p.alive else p.x
        var z: float=host.target.z if p==null or not p.alive else p.z
        avatar.position=Vector3(x,host.sim.height_at(x,z)+3.0+sin(elapsed*2.0)*0.25,z)
        avatar.scale=Vector3.ONE*(0.8+minf(float(rank),12.0)*0.06)
        for i in avatar_rings.size():
            avatar_rings[i].visible=rank>=i*3+1
            avatar_rings[i].rotation.y=elapsed*(0.4+0.2*i)
    if host.sim.chosen>=0 and last_relic_count!=profile.claimed.size():
        last_relic_count=profile.claimed.size()
        rebuild_monuments(profile)
