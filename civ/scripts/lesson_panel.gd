extends VBoxContainer

var portrait=preload("res://scripts/portrait.gd").new()
var world
var entry := LineEdit.new()
var action := OptionButton.new()
var report := Label.new()
var detail := Label.new()
var chart := Control.new()
var slider := HSlider.new()
var baseline := PackedFloat32Array()
var subject := -1
var stamp := 0.0
var orbit := false
var playback := false
var cursor_time := -1.0

func build(host):
    world = host
    portrait.world=host
    add_child(portrait)
    entry.placeholder_text = "Teach a word, e.g. casa"
    entry.max_length = 128
    add_child(entry)
    for label in world.sim.INTENTS:
        action.add_item(label)
    add_child(action)
    var row := HFlowContainer.new()
    add_child(row)
    for pair in [["Teach",teach],["Test",probe],["Say",speak],["Mark brain",mark],["Orbit on/off",cinema]]:
        row.add_child(world._button(pair[0],pair[1]))
    for label in [report,detail]:
        label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        add_child(label)
    report.text = "Teach links a word to an action. Test checks recall. Combine familiar words in a new order. Say costs 2 faith per action."
    add_child(world._button("Play / pause island history",toggle_play))
    chart.custom_minimum_size.y = 164
    chart.draw.connect(draw_map)
    add_child(chart)
    slider.min_value = 0
    slider.max_value = 0
    slider.step = 1
    slider.value_changed.connect(seek)
    add_child(slider)

func pupil():
    return world.sim.person_by_id(world.selected_id)

func teach():
    var p = pupil()
    if p == null or entry.text.strip_edges().is_empty():
        report.text = "Select a person and enter a word."
        return
    if entry.text.strip_edges().length()>32:
        report.text="Teach chunks up to 32 characters, then combine them."
        return
    world.sim.word_lab.teach(p,entry.text,action.selected,world.sim.time)
    report.text = "Linked the word to " + world.sim.INTENTS[action.selected] + " to " + p.name

func probe():
    var p = pupil()
    if p == null:
        return -1
    var actions=world.sim.word_lab.interpret(p,entry.text,world.sim.time)
    var names=[]
    for k in actions:
        names.append(world.sim.INTENTS[k])
    report.text="No clear association." if actions.is_empty() else p.name+" recalls "+" → ".join(names)
    return -1 if actions.is_empty() else actions[0]

func speak():
    var k = probe()
    if k >= 0:
        report.text = world.sim.word_lab.say(world.sim,pupil(),entry.text)

func mark():
    var p = pupil()
    if p != null:
        baseline = p.brain.p.duplicate()
        subject = p.id
        report.text = "Tracking changes in action probabilities in percentage points."

func cinema():
    orbit = not orbit
    if orbit:
        world.follow = true
        world.dist = 14.0

func toggle_play():
    playback = not playback
    if playback and slider.value >= slider.max_value:
        slider.value = 0

func seek(v):
    var frames = world.sim.word_lab.frames
    if int(v) < frames.size():
        cursor_time = frames[int(v)].at
    chart.queue_redraw()

func _process(dt):
    if not is_visible_in_tree():
        return
    if orbit and world.follow:
        world.yaw += dt * 0.14
    stamp += dt
    if stamp < 0.35:
        return
    stamp = 0
    portrait.queue_redraw()
    var p = pupil()
    if p == null:
        return
    var sim = world.sim
    detail.text = "Generation %d · inherited memory half-life %.0fs\n" % [p.gen,p.retention]
    for tribe in p.translations:
        detail.text+="Heard from "+sim.short_name(tribe)+": "+str(p.translations[tribe])+"\n"
    for w in p.words:
        var k = sim.word_lab.recall(p,w,sim.time)
        detail.text += "%s → %s · from %s\n" % [w,sim.INTENTS[k] if k >= 0 else "uncertain",p.words[w].source]
    var j = world.brain_view.selected
    if j >= 0 and j < p.brain.nh:
        var b = p.brain
        detail.text += "Neuron %d · direct action contributions before planning\n" % (j+1)
        for k in sim.INTENTS.size():
            var n = j*sim.INTENTS.size()+k
            var innate = b.h[j]*b.w2[n]
            var learned = b.h[j]*(b.pl[n]+b.st[n])
            detail.text += "%s   base %+.2f   plastic %+.2f\n" % [sim.INTENTS[k],innate,learned]
    if subject == p.id:
        for i in baseline.size():
            detail.text += "%s %+.1f   " % [sim.INTENTS[i],100*(p.brain.p[i]-baseline[i])]
    var frames = sim.word_lab.frames
    if frames.is_empty():
        return
    slider.max_value = frames.size()-1
    var idx = frames.size()-1
    if cursor_time >= 0:
        idx = 0
        while idx+1 < frames.size() and frames[idx+1].at <= cursor_time:
            idx += 1
    if playback:
        idx = mini(idx+1,frames.size()-1)
        playback = idx < frames.size()-1
        cursor_time = frames[idx].at
    slider.set_value_no_signal(idx)
    chart.queue_redraw()

func draw_map():
    var frames = world.sim.word_lab.frames
    if frames.is_empty():
        return
    var f = frames[mini(int(slider.value),frames.size()-1)]
    chart.draw_rect(Rect2(Vector2.ZERO,chart.size),Color("#102537"))
    var origin := Vector2(chart.size.x/2-66,26)
    for h in f.homes:
        chart.draw_rect(Rect2(origin+h*1.36,Vector2(4,4)),Color.WHITE)
    for d in f.dots:
        chart.draw_circle(origin+Vector2(d.x,d.y)*1.36,2.4,[Color.AQUAMARINE,Color.GOLD,Color.CORAL][int(d.z)%3])
    chart.draw_string(ThemeDB.fallback_font,Vector2(8,18),"%.0fs · %d people · white squares are homes" % [f.at,f.dots.size()],0,-1,12)
