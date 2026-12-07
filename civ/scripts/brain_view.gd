extends Control
## Draws a person's brain live: 16 senses -> 8 neurons (dashed ring = memory) -> 7 intents.
## Mint lines are positive, coral negative; gold lines are what this person learned in life.
## Tap a neuron to read what it responds to (correlation with each sense over the last few minutes).

const Brain := preload("res://scripts/brain.gd")

var sim = null
var person = null
var selected := -1
var reading := ""
signal neuron_read(text: String)


func _ready() -> void:
    custom_minimum_size = Vector2(320, 250)
    mouse_filter = Control.MOUSE_FILTER_STOP


func _pos_in(i: int) -> Vector2:
    return Vector2(92, 14 + i * (size.y - 28) / (Brain.NI - 1))


func _pos_h(j: int) -> Vector2:
    return Vector2(size.x * 0.52, 26 + j * (size.y - 52) / maxf(1.0, float(_nh() - 1)))


func _nh() -> int:
    return int(person.brain.nh) if person != null else 8


func _pos_o(k: int) -> Vector2:
    return Vector2(size.x - 86, 22 + k * (size.y - 44) / (Brain.NO - 1))


func _gui_input(ev: InputEvent) -> void:
    var mb := ev as InputEventMouseButton
    if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
        var best := -1
        var bd := 18.0
        for j in _nh():
            var d := _pos_h(j).distance_to(mb.position)
            if d < bd:
                bd = d
                best = j
        selected = best
        _read()
        accept_event()


func _read() -> void:
    if selected < 0 or sim == null or person == null:
        reading = ""
        neuron_read.emit(reading)
        return
    var X: Array = sim.watch_x
    var Hh: Array = sim.watch_h
    var n := X.size()
    var b = person.brain
    var tau: float = b.tau[selected]
    var head := "Neuron %d%s" % [selected + 1, (" · memory τ %.1f" % tau) if tau > 1.5 else ""]
    if n < 20:
        reading = head + ": listening… keep this person selected."
        neuron_read.emit(reading)
        return
    var my := 0.0
    var yy := 0.0
    for r in n:
        var y: float = Hh[r][selected]
        my += y
        yy += y * y
    my /= n
    var sy := sqrt(maxf(1e-9, yy / n - my * my))
    if sy < 0.02:
        reading = head + ": almost silent in this life."
        neuron_read.emit(reading)
        return
    var found: Array = []
    for i in Brain.NI:
        var mx := 0.0
        var xx := 0.0
        var xy := 0.0
        for r in n:
            var x: float = X[r][i]
            var y: float = Hh[r][selected]
            mx += x
            xx += x * x
            xy += x * y
        mx /= n
        var sx := sqrt(maxf(1e-9, xx / n - mx * mx))
        if sx < 0.03:
            continue
        var c := (xy / n - mx * my) / (sx * sy)
        if absf(c) >= 0.3:
            found.append([absf(c), i, c])
    found.sort_custom(func(a, b2): return a[0] > b2[0])
    if found.is_empty():
        reading = head + ": no single cause, it mixes many senses."
    else:
        var parts: Array = []
        for f in found.slice(0, 3):
            parts.append("%s %s (r %+.2f)" % ["high" if f[2] > 0 else "low", Brain.IN_NAMES[f[1]].to_lower(), f[2]])
        reading = head + " fires with " + ", ".join(PackedStringArray(parts))
    neuron_read.emit(reading)


func _process(_d: float) -> void:
    if visible and person != null:
        queue_redraw()


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.07, 0.11, 0.85), true)
    if person == null:
        return
    var b = person.brain
    var font := get_theme_default_font()
    # connections input -> hidden (only strong ones)
    custom_minimum_size.y = maxf(250.0, 60.0 + 17.0 * float(_nh()))
    for j in _nh():
        for i in Brain.NI:
            var w: float = b.w1[i * Brain.NH + j]
            if absf(w) < 0.6:
                continue
            var act := absf(b.x[i])
            var col := Color(0.44, 0.89, 0.78, 0.08 + 0.5 * act) if w > 0 else Color(1.0, 0.54, 0.54, 0.08 + 0.5 * act)
            draw_line(_pos_in(i), _pos_h(j), col, minf(2.5, absf(w) * 0.8))
    # hidden -> intents, with learned experience in gold
    for k in Brain.NO:
        for j in _nh():
            var w: float = b.w2[j * Brain.NO + k]
            var l: float = b.pl[j * Brain.NO + k] + b.st[j * Brain.NO + k]
            if absf(w) > 0.4:
                var act := absf(b.h[j])
                var col := Color(0.44, 0.89, 0.78, 0.1 + 0.5 * act) if w > 0 else Color(1.0, 0.54, 0.54, 0.1 + 0.5 * act)
                draw_line(_pos_h(j), _pos_o(k), col, minf(2.5, absf(w) * 0.9))
            if absf(l) > 0.15:
                draw_line(_pos_h(j) + Vector2(0, 2), _pos_o(k) + Vector2(0, 2), Color(1.0, 0.81, 0.44, minf(0.9, 0.25 + absf(l) * 0.4)), 1.2)
    for i in Brain.NI:
        var v: float = b.x[i]
        var p := _pos_in(i)
        draw_circle(p, 4.5, Color(0.2 + 0.6 * v, 0.6 + 0.3 * v, 0.7, 1.0))
        draw_string(font, p + Vector2(-88, 4), Brain.IN_NAMES[i], HORIZONTAL_ALIGNMENT_RIGHT, 80, 10, Color(0.7, 0.8, 0.85))
    for j in _nh():
        var v: float = b.h[j]
        var p := _pos_h(j)
        var col := Color(0.44, 0.89, 0.78) if v >= 0 else Color(1.0, 0.54, 0.54)
        draw_circle(p, 7.0, Color(col.r, col.g, col.b, 0.15 + 0.6 * absf(v)))
        draw_arc(p, 6.0, 0, TAU, 20, col, 1.5)
        if j >= int(b.nh_born):
            # grown during this life
            draw_arc(p, 8.5, 0, TAU, 20, Color(1.0, 0.82, 0.4), 1.6)
        if b.tau[j] > 1.5:
            for s in 8:
                var a0 := s * TAU / 8.0
                draw_arc(p, 11.5, a0, a0 + TAU / 16.0, 4, Color(0.73, 0.64, 1.0), 1.4)
        if j == selected:
            draw_arc(p, 15.0, 0, TAU, 28, Color.WHITE, 2.0)
    for k in Brain.NO:
        var pv: float = b.p[k]
        var p := _pos_o(k)
        var on: bool = k == person.intent
        draw_circle(p, 6.0 + 6.0 * pv, Color(1.0, 0.81, 0.44, 0.25 + 0.7 * pv) if on else Color(0.6, 0.75, 0.85, 0.2 + 0.6 * pv))
        draw_string(font, p + Vector2(14, 4), "%s %d%%" % [Brain.OUT_NAMES[k], int(pv * 100)], HORIZONTAL_ALIGNMENT_LEFT, 80, 10, Color(1, 0.9, 0.7) if on else Color(0.75, 0.85, 0.9))
