extends RefCounted
## Player-facing layer. Only the host owns simulation and rendering.
const Sim = preload("res://scripts/sim.gd")
const PATH = "user://genesis-divine-v1.cfg"
const GOLD = Color(1.0, 0.79, 0.36)
const GREEN = Color(0.46, 0.95, 0.65)
const BLUE = Color(0.36, 0.82, 1.0)
const QUESTS = [
    ["mentor", "The first teacher", "Guide or praise three different people", 3, 100, "Teacher's Seal"],
    ["prayer", "Answer the call", "Fulfil three prayers in one island", 3, 100, "Merciful Hand"],
    ["discover", "Dawn of knowledge", "Witness three breakthroughs of your own people", 3, 150, "Spark of Wisdom"],
    ["family", "A living legacy", "Reach a third-generation living descendant", 1, 150, "Crown of Continuity"],
    ["master", "A legendary mind", "Find a person with 60% skill and 12 active neurons", 1, 200, "Star of Genius"],
    ["rescue", "Guardian of life", "Heal three different wounded, sick or starving people", 3, 150, "Heart of Life"],
    ["voyage", "Beyond the horizon", "Witness an overseas voyage of your people", 1, 150, "Compass of Horizons"],
    ["trial", "Three calls", "Complete the timed prayer trial", 1, 200, "Hourglass of Mercy"],
]
const POWERS = [
    ["lesson", "Mindweaver", "Trace a lesson for a selected learner. Costs 2 faith."],
    ["grove", "Life brush", "Draw a trail of up to three berry groves. Each costs 8 faith."],
    ["rain", "Stormcaller", "Draw to summon rain. Costs 15 faith."],
    ["heal", "Guardian circle", "Trace toward up to three nearby people to bless them. 5 faith each."],
    ["stone", "Earth artist", "Draw a trail of up to three stone deposits. 10 faith each."],
]
const WORLDS = [
    ["Eden", 4217, 0, 1.0, "A fresh archipelago"],
    ["Solara", 8231, 300, 0.45, "Scarce starting food and slower regrowth"],
    ["Glacius", 9173, 600, 0.65, "Reduced starting supplies"],
    ["Nexus", 15791, 900, 0.3, "Severe scarcity"],
]
var host
var data: Dictionary = {"xp":0, "claimed":{}, "skills":{"lesson":true}, "seen":{}, "worlds":{}, "champions":{}}
var panel: PanelContainer
var open_btn: Button
var status: Label
var progress: ProgressBar
var body: VBoxContainer
var notice: Label
var trail: Line2D
var mode := ""
var lesson_action := 0
var learner := -1
var pointer := -2
var points: Array[Vector2] = []
var cooldown := 0.0
var ui_due := 0.0
var active_tab := "quests"
var dirty := true
var save_ok := true
var last_quest_sig := ""
var mission: Dictionary = {}

static func rank(xp: int) -> int:
    return 1 + floori(float(maxi(0, xp)) / 100.0)

static func available(p: Dictionary) -> int:
    return maxi(0, rank(int(p.xp)) - int(p.skills.size()))

static func reward(p: Dictionary, key: String, xp: int) -> bool:
    if p.claimed.has(key):
        return false
    p.claimed[key] = true
    p.xp += xp
    return true

static func unlock(p: Dictionary, key: String) -> bool:
    if p.skills.has(key) or available(p) < 1:
        return false
    for power in POWERS:
        if power[0] == key:
            p.skills[key] = true
            return true
    return false

func historical() -> bool:
    return host.get_tree().has_meta("present")

func load_profile() -> void:
    var cf := ConfigFile.new()
    if cf.load(PATH) != OK:
        return
    var v = cf.get_value("divine", "profile", {})
    if not v is Dictionary:
        return
    for k in data:
        if v.has(k) and typeof(v[k]) == typeof(data[k]):
            data[k] = v[k]
    data.xp = maxi(0, int(data.xp))
    data.skills["lesson"] = true

func save_profile() -> void:
    var cf := ConfigFile.new()
    cf.set_value("divine", "profile", data)
    save_ok = cf.save(PATH) == OK

func setup(h) -> void:
    host = h
    load_profile()
    open_btn = host._button("✦ Ascend", toggle)
    open_btn.custom_minimum_size = Vector2(70, 32)
    host.next_row.add_child(open_btn)
    trail = Line2D.new()
    trail.width = 4.0
    trail.default_color = GOLD
    trail.antialiased = true
    trail.z_index = 10
    host.ui_root.add_child(trail)
    panel = PanelContainer.new()
    panel.add_theme_stylebox_override("panel", host._panel_style(0.96, 18, GOLD))
    host.ui_root.add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.offset_left = 12
    panel.offset_right = -12
    panel.offset_top = 12
    panel.offset_bottom = -12
    var wrap := VBoxContainer.new()
    wrap.add_theme_constant_override("separation", 8)
    panel.add_child(wrap)
    var header := HBoxContainer.new()
    wrap.add_child(header)
    var title: Label = host._label("✦ DIVINE SANCTUM", 20, GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    header.add_child(host._button("Close", toggle))
    status = host._label("", 15, Color.WHITE)
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    wrap.add_child(status)
    progress = ProgressBar.new()
    progress.max_value = 100
    progress.show_percentage = false
    progress.custom_minimum_size.y = 9
    wrap.add_child(progress)
    var tabs := HFlowContainer.new()
    wrap.add_child(tabs)
    for item in [["quests","Quests"],["powers","Powers"],["relics","Relics"],["worlds","Worlds"],["mind","Mind"]]:
        tabs.add_child(host._button(item[1], tab.bind(item[0])))
    var sc := ScrollContainer.new()
    sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    wrap.add_child(sc)
    body = VBoxContainer.new()
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 9)
    sc.add_child(body)
    notice = host._label("", 13, GOLD)
    notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    wrap.add_child(notice)
    panel.hide()

func tab(which: String) -> void:
    active_tab = which
    rebuild()

func toggle() -> void:
    cancel()
    panel.visible = not panel.visible
    if panel.visible:
        host.ui_root.move_child(panel, -1)
        rebuild()

func line(text: String, col := Color.WHITE, size := 14) -> Label:
    var l: Label = host._label(text, size, col)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    body.add_child(l)
    return l

func button(text: String, cb: Callable, enabled := true) -> void:
    var b: Button = host._button(text, cb)
    b.disabled = not enabled
    body.add_child(b)

func separator() -> void:
    body.add_child(HSeparator.new())

func count(kind: String) -> int:
    var n := 0
    for key in data.seen:
        if String(key).begins_with(kind + ":"):
            n += 1
    return n

func value(key: String) -> int:
    match key:
        "mentor", "rescue", "discover", "voyage":
            return count(key)
        "prayer":
            return host.sim.answered
        "trial":
            return 1 if data.seen.has("trial:won") else 0
        "family":
            for p in host.sim.people:
                if p.alive and p.tribe == host.sim.chosen:
                    var record: Dictionary = host.sim.lineage.get(p.id, {})
                    if int(record.get("gen", 0)) >= 3:
                        return 1
        "master":
            for p in host.sim.people:
                if p.alive and p.tribe == host.sim.chosen and p.brain.nh >= 12:
                    for sk in p.skills:
                        if sk >= 0.6:
                            return 1
    return 0

func refresh_header() -> void:
    var r := rank(int(data.xp))
    var titles := ["Creator","Architect","Mindweaver","Guardian","Transcendent"]
    var name: String = titles[mini(titles.size()-1, floori(float(r-1)/3.0))]
    open_btn.text = "✦ Lv.%d" % r
    if mode != "":
        open_btn.text = "Cancel ✦"
    status.text = "%s  ·  Level %d  ·  %d XP  ·  %d points" % [name, r, data.xp, available(data)]
    progress.value = int(data.xp) % 100
    notice.text = "Historical visit: progress is read-only." if historical() else ("Local profile saved on this device." if save_ok else "Local profile save failed.")

func rebuild() -> void:
    refresh_header()
    for c in body.get_children():
        body.remove_child(c)
        c.queue_free()
    match active_tab:
        "quests":
            line("Your deeds shape your divine powers. Complete a quest once to keep its relic forever.", GOLD)
            if not data.claimed.has("trial"):
                if mission.is_empty():
                    button("Start timed trial · answer 3 prayers in 2 days", start_trial, host.sim.chosen>=0 and not historical())
                else:
                    line("TRIAL ACTIVE · %d/3 prayers · %.0fs left" % [host.sim.answered-int(mission.start), maxf(0.0,float(mission.until)-host.sim.time)], BLUE)
                    button("Return to island",toggle)
            for q in QUESTS:
                var done: bool = data.claimed.has(q[0])
                line(("✓  " if done else "◇  ") + q[1], GOLD, 17)
                line("%s  ·  %d/%d  ·  +%d XP" % [q[2], mini(value(q[0]), q[3]), q[3], q[4]])
                var bar := ProgressBar.new()
                bar.max_value = q[3]
                bar.value = q[3] if done else value(q[0])
                bar.show_percentage = false
                body.add_child(bar)
                separator()
        "powers":
            line("Earn one skill point per level. Draw directly across the island.", GOLD)
            for p in POWERS:
                line(p[1], GOLD, 17)
                line(p[2])
                if data.skills.has(p[0]):
                    button("Use " + p[1], arm.bind(p[0], 0), not historical())
                else:
                    button("Unlock · 1 point", buy.bind(p[0]), available(data)>0 and not historical())
                separator()
        "relics":
            line("YOUR PERMANENT LEGACY", GOLD, 17)
            for q in QUESTS:
                line(("✦ " if data.claimed.has(q[0]) else "◇ ") + q[5], GOLD if data.claimed.has(q[0]) else Color.GRAY)
                line(q[1])
            if not data.champions.is_empty():
                separator()
                line("Hall of exceptional minds", GOLD, 17)
                for k in data.champions:
                    line(String(data.champions[k]), BLUE)
        "worlds":
            line("Explore fresh archipelagos with increasingly scarce resources. Your profile travels with you.", GOLD)
            for w in WORLDS:
                line(w[0] + "  ·  " + w[4], GOLD, 17)
                button("Travel" if data.xp >= w[2] else "Requires %d XP" % w[2], travel.bind(w), data.xp>=w[2] and not historical())
                separator()
        "mind":
            var p = host.sim.person_by_id(host.selected_id)
            if p == null or not p.alive:
                line("Close the Sanctum and select a living person first.", GOLD)
                return
            line(p.name + "  ·  " + host.sim.stage_name(p), GOLD, 21)
            line("%d active neurons  ·  %d%% hunger  ·  %d%% energy" % [p.brain.nh, int(p.hunger*100), int(p.energy*100)], BLUE)
            line("Choose an intention, then draw a light trail in the world. The person attempts that action and learns from its outcome. No guaranteed mastery.")
            for k in range(Sim.INTENTS.size()):
                button("Trace: " + Sim.INTENTS[k], arm.bind("lesson", k), not historical())
    dirty = false

func buy(key: String) -> void:
    if historical() or not unlock(data, key):
        return
    save_profile()
    host.audio.play("discover", -5.0)
    host._haptic(40)
    rebuild()

func record(kind: String, id: String) -> void:
    if historical() or host.sim.chosen < 0:
        return
    var key := kind + ":" + str(host.sim.seed_value) + ":" + id
    if data.seen.has(key) or count(kind) >= 12:
        return
    data.seen[key] = true
    save_profile()
    dirty = true

func teach_feedback(p, positive: bool) -> void:
    var pos := Vector3(float(p.x), host.sim.height_at(p.x,p.z), float(p.z))
    var col := GOLD if positive else Color(0.7,0.45,0.9)
    host._ring_pulse(pos, col)
    host._burst(pos + Vector3.UP, col, 14, 1.5, 65.0)
    host._float_text(pos + Vector3.UP * 2.0, "Lesson reinforced" if positive else "Lesson corrected", col, 28, 1.8)
    if positive and p.tribe == host.sim.chosen:
        record("mentor", str(p.id))

func discovery(b: Dictionary) -> void:
    if int(b.tribe) != host.sim.chosen:
        return
    var kind := String(b.get("kind", "idea"))
    if kind in ["idea","mind","invention","secret","culture"]:
        record("discover", kind + ":" + String(b.name))
    if kind == "voyage":
        record("voyage", String(b.name))

func start_trial() -> void:
    if historical() or host.sim.chosen < 0 or not mission.is_empty() or data.claimed.has("trial"):
        return
    mission = {"start":host.sim.answered, "until":host.sim.time + Sim.DAY*2.0}
    panel.hide()
    host._show_banner("TRIAL: answer three prayers before two days pass.")
    host.audio.play("prayer",-3.0)
    host._haptic(45)

func tick(dt: float) -> void:
    cooldown = maxf(0.0, cooldown-dt)
    ui_due -= dt
    if ui_due > 0:
        return
    ui_due = 0.5
    if host.sim.chosen >= 0 and not historical():
        if not mission.is_empty():
            if host.sim.time <= float(mission.until) and host.sim.answered-int(mission.start)>=3:
                data.seen["trial:won"]=true
                mission.clear()
                dirty=true
            elif host.sim.time>float(mission.until):
                mission.clear()
                host._toast("Trial expired. You can try again.", BLUE)
                dirty=true
        for q in QUESTS:
            if not data.claimed.has(q[0]) and value(q[0]) >= q[3] and reward(data,q[0],q[4]):
                save_profile()
                host._toast("✦ " + q[5] + "  ·  +" + str(q[4]) + " XP", GOLD, true)
                host.audio.play("discover", -6.0)
                host._haptic(65)
                dirty = true
        for p in host.sim.people:
            if p.alive and p.tribe == host.sim.chosen and p.brain.nh >= 12:
                var key := str(host.sim.seed_value) + ":" + str(p.id)
                if data.champions.has(key) or data.champions.size() >= 64:
                    continue
                for sk in p.skills:
                    if sk >= 0.6:
                        data.champions[key] = p.name + " · " + str(p.brain.nh) + " neurons · " + str(int(sk*100)) + "% skill"
                        save_profile()
                        host._toast("✦ Legendary mind: " + p.name, GOLD, true)
                        dirty = true
                        break
    refresh_header()
    if panel.visible and active_tab=="quests":
        var sig := str(host.sim.answered)+":"+str(value("family"))+":"+str(value("master"))+":"+str(int(host.sim.time) if not mission.is_empty() else 0)
        if sig != last_quest_sig:
            last_quest_sig=sig
            dirty=true
    if panel.visible and dirty:
        rebuild()

func travel(w: Array) -> void:
    if historical() or data.xp < int(w[2]):
        return
    var d := ConfirmationDialog.new()
    d.dialog_text = "Travel to " + w[0] + "? This replaces the active island. Save it in Plan → Archive first if you want to return."
    host.add_child(d)
    d.confirmed.connect(func():
        var next = Sim.new()
        next.generate(int(w[1]))
        next.time = Sim.DAY * 0.1
        for nd in next.nodes:
            if int(nd.t) == Sim.FOOD:
                nd.amt *= float(w[3])
                nd.rg *= float(w[3])
        for t in next.tribes:
            t.stock[0] *= float(w[3])
        data.worlds[w[0]] = true
        save_profile()
        host.archive.switch_to(next,false))
    d.visibility_changed.connect(func():
        if not d.visible:
            d.queue_free())
    d.popup_centered()

func arm(which: String, k: int) -> void:
    if historical() or not data.skills.has(which):
        return
    if which == "lesson" and active_tab != "mind":
        tab("mind")
        return
    if which == "lesson":
        var p = host.sim.person_by_id(host.selected_id)
        if p == null or not p.alive or host.sim.stage(p)<1:
            notice.text = "Select a living child or adult first."
            return
        learner = p.id
        lesson_action = k
    mode = which
    panel.hide()
    host.inspector.hide()
    host._set_tool("select")
    host._show_banner("Draw a trail and release to cast. Open Ascend to cancel.")
    host._haptic(10)

func cancel() -> void:
    mode = ""
    pointer = -2
    points.clear()
    if is_instance_valid(trail):
        trail.clear_points()

func append_point(p: Vector2) -> void:
    if points.size() >= 128:
        return
    if not points.is_empty() and points.back().distance_to(p)<6.0:
        return
    points.append(p)
    trail.add_point(host.ui_root.get_global_transform().affine_inverse() * p)

func input(ev: InputEvent) -> bool:
    if mode == "":
        return false
    if host.tool != "select":
        cancel()
        return false
    if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
        cancel()
        return true
    if ev is InputEventScreenTouch:
        if ev.pressed:
            if pointer != -2:
                cancel()
                return true
            pointer = ev.index
            host.touch_mode = true
            host.intro = false
            append_point(ev.position)
        elif pointer == ev.index:
            append_point(ev.position)
            finish()
        return true
    if ev is InputEventScreenDrag:
        if pointer == ev.index:
            append_point(ev.position)
        return true
    if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
        if host.touch_mode:
            return true
        if ev.pressed:
            pointer = -1
            host.intro = false
            append_point(ev.position)
        elif pointer == -1:
            append_point(ev.position)
            finish()
        return true
    if ev is InputEventMouseMotion and pointer == -1:
        append_point(ev.position)
        return true
    return false

func finish() -> void:
    var cast := mode
    var path := points.duplicate()
    cancel()
    if path.size()<3 or historical() or cooldown>0 or host.sim.chosen<0:
        host._show_banner("Draw a longer trail in an active island.")
        return
    cooldown = 0.7
    var sim = host.sim
    if cast == "lesson":
        var p = sim.person_by_id(learner)
        if p != null and p.alive and sim.can_afford("whisper"):
            host._show_banner(sim.whisper(p,lesson_action))
            var pos := Vector3(float(p.x), sim.height_at(p.x,p.z), float(p.z))
            host._ring_pulse(pos, GOLD)
            host._burst(pos + Vector3.UP, GOLD, 20, 2.0, 60.0)
            host._float_text(pos+Vector3.UP*2, "Lesson: " + Sim.INTENTS[lesson_action], GOLD, 30, 2.0)
            if p.tribe == sim.chosen:
                record("mentor", str(p.id))
            host._haptic(30)
        else:
            host._show_banner("Learner unavailable or not enough faith.")
        return
    if cast == "rain":
        if sim.can_afford("rain"):
            host._show_banner(sim.power("rain",0,0))
            host._haptic(55)
        else:
            host._show_banner("Rain needs 15 faith.")
        return
    var used: Array = []
    var kind := "food" if cast=="grove" else "stone"
    for i in [0, floori(float(path.size())/2.0), path.size()-1]:
        var pos: Vector3 = host._pick(path[int(i)])
        if pos.x < 0.0 or not sim.land(pos.x,pos.z):
            continue
        if cast=="heal":
            var p = sim.nearest_person(pos.x,pos.z,5.0)
            if p == null or p.id in used or not sim.can_afford("bless"):
                continue
            var sick: bool = p.hp<0.8 or p.sick>0.0 or p.hunger>0.8
            host._show_banner(sim.bless(p))
            used.append(p.id)
            if sick and p.tribe==sim.chosen:
                record("rescue",str(p.id))
            host._ring_pulse(pos,BLUE)
            host._burst(pos+Vector3.UP,BLUE,14,1.5,70.0)
        else:
            if not sim.can_afford(kind):
                break
            var too_near := false
            for prev in used:
                if pos.distance_to(prev)<4.0:
                    too_near=true
            if too_near:
                continue
            host._show_banner(sim.power(kind,pos.x,pos.z))
            used.append(pos)
            host._ring_pulse(pos,GREEN)
            host._burst(pos+Vector3.UP,GREEN,12,1.5,70.0)
    if used.is_empty():
        host._show_banner("No valid target or not enough faith.")
    else:
        host._haptic(45)
        host.audio.play("prayer",-8.0)
