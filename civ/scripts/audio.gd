extends Node
## All of Genesis Tribes' sound, synthesised in code at startup (no sound files):
## ambience (sea, wind, rain, crickets, fires), work sounds, miracles, events and a gentle generative score.
## Sounds are built a few per frame so the game starts at once.

const RATE := 22050
# recorded sounds (made with ElevenLabs) replace the synthesised ones when they are in the project
const FILES := {"ocean": "ocean", "wind": "wind", "rain": "rain", "crickets": "night", "fire": "fire", "birds": "birds",
    "chop": "chop", "mine": "mine", "rustle": "rustle", "splash": "splash", "thunder": "thunder", "bloom": "bloom",
    "grove": "bloom", "rumble": "rumble", "hut": "hut", "prayer": "choir", "cheer": "cheer", "music_day": "music_day"}
const LOOPS := ["ocean", "wind", "rain", "crickets", "fire", "birds", "music_day", "pad_day", "pad_night"]
var use_files := true
const PENTA := [261.63, 293.66, 329.63, 392.0, 440.0, 523.25, 587.33, 659.25, 783.99, 880.0]

var lib := {}                 # name -> AudioStreamWAV
var jobs: Array = []          # names still to synthesise
var rng := RandomNumberGenerator.new()
var pool2d: Array = []
var pool3d: Array = []
var amb := {}                 # loop name -> AudioStreamPlayer
var fire_players: Array = []
var muted := false
var music_on := true
var dayk := 1.0
var raining := false
var cam_dist := 60.0
var focus := Vector3.ZERO
var _beat := 0.0
var _note := 4
var _bar := 0
var _bird_t := 2.0
var _p2 := 0
var _p3 := 0


func _ready() -> void:
    rng.seed = 9091
    for i in 8:
        var p := AudioStreamPlayer.new()
        add_child(p)
        pool2d.append(p)
    for i in 12:
        var p3 := AudioStreamPlayer3D.new()
        p3.unit_size = 14.0
        p3.max_distance = 110.0
        p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
        add_child(p3)
        pool3d.append(p3)
    for n in ["ocean", "wind", "rain", "crickets", "birds", "music_day", "pad_day", "pad_night"]:
        var a := AudioStreamPlayer.new()
        a.volume_db = -80.0
        add_child(a)
        amb[n] = a
    # the order matters: what you hear first is built first
    jobs = ["ocean", "pad_day", "click", "chop", "mine", "rustle", "splash", "bird0", "bird1", "bird2",
        "p0", "p1", "p2", "p3", "p4", "p5", "p6", "p7", "p8", "p9",
        "wind", "pad_night", "fire", "crickets", "rain", "prayer", "answered", "praise", "scold", "whisper",
        "born", "death", "discover", "goal", "hut", "bloom", "grove", "rumble", "thunder", "deny", "bless",
        "birds", "cheer", "music_day"]


func add_fire(pos: Vector3) -> void:
    var f := AudioStreamPlayer3D.new()
    f.unit_size = 4.0
    f.max_distance = 40.0
    f.volume_db = -80.0
    f.position = pos
    add_child(f)
    fire_players.append(f)


func set_muted(m: bool) -> void:
    muted = m
    AudioServer.set_bus_mute(0, m)


# ---------------------------------------------------------------- playback
func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
    if not lib.has(name):
        return
    var p: AudioStreamPlayer = pool2d[_p2]
    _p2 = (_p2 + 1) % pool2d.size()
    p.stream = lib[name]
    p.volume_db = vol_db
    p.pitch_scale = pitch
    p.play()


func play_at(name: String, pos: Vector3, vol_db := 0.0, pitch := 1.0) -> void:
    if not lib.has(name):
        return
    var p: AudioStreamPlayer3D = pool3d[_p3]
    _p3 = (_p3 + 1) % pool3d.size()
    p.stream = lib[name]
    p.position = pos
    p.volume_db = vol_db
    p.pitch_scale = pitch
    p.play()


func _loop(name: String, vol_db: float) -> void:
    var a: AudioStreamPlayer = amb[name]
    if not lib.has(name):
        return
    if a.stream == null:
        a.stream = lib[name]
    if vol_db < -60.0:
        if a.playing:
            a.stop()
        return
    a.volume_db = lerpf(a.volume_db if a.playing else -40.0, vol_db, 0.05)
    if not a.playing:
        a.play()


func _process(dt: float) -> void:
    # build one or two sounds per frame until the library is complete
    var budget := 1
    while budget > 0 and not jobs.is_empty():
        var n: String = jobs.pop_front()
        var made: AudioStream = _make(n)
        if made != null:
            lib[n] = made
        budget -= 1
    # ambience follows the time of day, the weather and how close the camera is
    var near := clampf(1.0 - (cam_dist - 15.0) / 120.0, 0.0, 1.0)
    var rec := recorded("ocean")
    _loop("ocean", lerpf(-22.0, -12.0, near) if rec else lerpf(-20.0, -11.0, near))
    _loop("wind", lerpf(-32.0, -16.0, 1.0 - near) + (5.0 if raining else 0.0))
    _loop("rain", -8.0 if raining else -80.0)
    _loop("crickets", lerpf(-14.0, -80.0, clampf(dayk * 2.0, 0.0, 1.0)))
    _loop("birds", lerpf(-80.0, -18.0, clampf(dayk * 1.5 - 0.5, 0.0, 1.0)) - (30.0 if raining else 0.0) - 10.0 * (1.0 - near))
    var mv := 0.0 if music_on else -80.0
    var day_track := lib.has("music_day")
    _loop("music_day", lerpf(-80.0, -13.0, clampf(dayk * 1.6 - 0.3, 0.0, 1.0)) + mv)
    _loop("pad_day", (-80.0 if day_track else lerpf(-80.0, -21.0, dayk)) + mv)
    _loop("pad_night", lerpf(-21.0, -80.0, dayk) + mv)
    # birds in daylight, somewhere near what you are looking at
    _bird_t -= dt
    if _bird_t <= 0.0:
        _bird_t = rng.randf_range(1.5, 5.0)
        if dayk > 0.5 and not raining and not lib.has("birds"):
            var off := Vector3(rng.randf_range(-12, 12), 3.0, rng.randf_range(-12, 12))
            play_at("bird%d" % rng.randi_range(0, 2), focus + off, -14.0, rng.randf_range(0.85, 1.25))
    # generative music: a kalimba wandering a pentatonic scale, slower and lower at night
    if music_on and not (lib.has("music_day") and dayk > 0.45):
        _beat -= dt
        if _beat <= 0.0:
            _beat = lerpf(0.75, 0.45, dayk)
            _music_step()


func set_fires(levels: Array) -> void:
    # levels: per camp 0 (no fire yet) .. 1
    for i in fire_players.size():
        var fp: AudioStreamPlayer3D = fire_players[i]
        if not lib.has("fire"):
            return
        if fp.stream == null:
            fp.stream = lib["fire"]
        var lv: float = levels[i] if i < levels.size() else 0.0
        if lv <= 0.0:
            if fp.playing:
                fp.stop()
            continue
        fp.volume_db = lerpf(-14.0, -3.0, lv)
        if not fp.playing:
            fp.play()


func _music_step() -> void:
    _bar += 1
    var rest := 0.42 if dayk > 0.5 else 0.6
    if rng.randf() < rest:
        return
    _note = clampi(_note + [-2, -1, -1, 0, 1, 1, 2][rng.randi() % 7], 0, 9)
    var low := dayk < 0.5
    var idx := clampi(_note - (3 if low else 0), 0, 9)
    var vol := -17.0 if not low else -19.0
    play("p%d" % idx, vol, 0.5 if low and rng.randf() < 0.5 else 1.0)
    if rng.randf() < 0.18:
        play("p%d" % clampi(idx + 2, 0, 9), vol - 5.0)


# ---------------------------------------------------------------- synthesis
func _wav(buf: PackedFloat32Array, loop := false) -> AudioStreamWAV:
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = RATE
    w.stereo = false
    var bytes := PackedByteArray()
    bytes.resize(buf.size() * 2)
    for i in buf.size():
        bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 30000.0))
    w.data = bytes
    if loop:
        w.loop_mode = AudioStreamWAV.LOOP_FORWARD
        w.loop_begin = 0
        w.loop_end = buf.size()
    return w


func _buf(sec: float) -> PackedFloat32Array:
    var b := PackedFloat32Array()
    b.resize(int(sec * RATE))
    return b


func _seamless(b: PackedFloat32Array, fade_sec: float) -> PackedFloat32Array:
    # crossfade the tail into the head so the loop has no click
    var m := int(fade_sec * RATE)
    var n := b.size() - m
    var out := PackedFloat32Array()
    out.resize(n)
    for i in n:
        out[i] = b[i]
    for i in m:
        var k := float(i) / float(m)
        out[i] = b[i] * k + b[n + i] * (1.0 - k)
    return out


func _noise() -> float:
    return rng.randf() * 2.0 - 1.0


func _bell(b: PackedFloat32Array, f: float, start: float, amp: float, decay: float) -> void:
    var s0 := int(start * RATE)
    for i in range(s0, b.size()):
        var t := float(i - s0) / RATE
        var e := exp(-t * decay)
        if e < 0.001:
            break
        b[i] += amp * e * (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.76 * t) * exp(-t * decay * 2.0) + 0.15 * sin(TAU * f * 5.4 * t) * exp(-t * decay * 4.0))


func _pluck(f: float, sec: float) -> PackedFloat32Array:
    # Karplus-Strong: a burst of noise in a short delay line that loses its brightness as it rings
    var b := _buf(sec)
    var n := maxi(2, int(RATE / f))
    var line := PackedFloat32Array()
    line.resize(n)
    for i in n:
        line[i] = _noise() * 0.6
    var idx := 0
    for i in b.size():
        var nxt := (idx + 1) % n
        var v := 0.5 * (line[idx] + line[nxt]) * 0.996
        b[i] = line[idx]
        line[idx] = v
        idx = nxt
    # a soft attack and a body tone make it closer to a kalimba
    for i in b.size():
        var t := float(i) / RATE
        b[i] = b[i] * 0.7 + 0.3 * sin(TAU * f * t) * exp(-t * 3.0)
    return b


func recorded(name: String) -> bool:
    return lib.has(name) and not (lib[name] is AudioStreamWAV)


func _make(name: String) -> AudioStream:
    if use_files and FILES.has(name):
        var path := "res://assets/sound/%s.mp3" % FILES[name]
        if ResourceLoader.exists(path):
            var st: AudioStream = load(path)
            if st is AudioStreamMP3:
                if LOOPS.has(name):
                    var lp := (st as AudioStreamMP3).duplicate() as AudioStreamMP3
                    lp.loop = true
                    return lp
                return st
    if name == "birds" or name == "cheer" or name == "music_day":
        return null
    var b: PackedFloat32Array
    if name.begins_with("p") and name.length() == 2:
        return _wav(_pluck(PENTA[int(name.substr(1))], 1.6))
    if name.begins_with("bird"):
        b = _buf(0.5)
        var v := int(name.substr(4))
        var chirps := 2 + v
        for c in chirps:
            var s0 := 0.03 + c * (0.11 + 0.03 * v)
            var f0 := 2400.0 + 500.0 * v + rng.randf() * 400.0
            var ph := 0.0
            for i in range(int(s0 * RATE), mini(b.size(), int((s0 + 0.08) * RATE))):
                var t := float(i) / RATE - s0
                var f := f0 + 1800.0 * t / 0.08 * (1.0 if c % 2 == 0 else -0.5)
                ph += TAU * f / RATE
                b[i] += 0.4 * sin(ph) * sin(PI * t / 0.08)
        return _wav(b)
    match name:
        "ocean":
            b = _buf(6.5)
            var br := 0.0
            var lp := 0.0
            for i in b.size():
                var t := float(i) / RATE
                br = (br + 0.02 * _noise()) / 1.02
                lp += 0.08 * (_noise() - lp)
                var wave := 0.3 + 0.7 * pow(sin(PI * t / 3.0), 2.0)
                b[i] = (br * 3.5 + lp * 0.5) * wave * 0.7
            return _wav(_seamless(b, 0.5), true)
        "wind":
            b = _buf(5.5)
            var lp := 0.0
            for i in b.size():
                var t := float(i) / RATE
                var a := 0.01 + 0.03 * pow(sin(PI * t / 5.0), 2.0)
                lp += a * (_noise() - lp)
                b[i] = lp * 2.2
            return _wav(_seamless(b, 0.5), true)
        "rain":
            b = _buf(3.3)
            var lp := 0.0
            for i in b.size():
                var w := _noise()
                lp += 0.3 * (w - lp)
                b[i] = (w - lp) * 0.28
                if rng.randf() < 0.004:
                    b[i] += _noise() * 0.5
            return _wav(_seamless(b, 0.3), true)
        "crickets":
            b = _buf(2.0)
            for i in b.size():
                var t := float(i) / RATE
                var cyc := fmod(t, 0.5)
                var gate := 1.0 if cyc < 0.12 and fmod(cyc, 0.04) < 0.022 else 0.0
                b[i] = 0.12 * gate * sin(TAU * 4200.0 * t) + 0.05 * gate * sin(TAU * 4600.0 * t)
            return _wav(b, true)
        "fire":
            b = _buf(2.6)
            var br := 0.0
            for i in b.size():
                br = (br + 0.03 * _noise()) / 1.03
                b[i] = br * 1.8
            for k in 60:
                var s0 := rng.randi_range(0, b.size() - 600)
                var amp := rng.randf_range(0.1, 0.5)
                for j in 400:
                    b[s0 + j] += amp * _noise() * exp(-float(j) / 60.0)
            return _wav(_seamless(b, 0.3), true)
        "pad_day", "pad_night":
            b = _buf(4.0)
            var fs: Array = [130.75, 164.75, 196.0, 293.75] if name == "pad_day" else [110.0, 130.75, 164.75, 247.0]
            for i in b.size():
                var t := float(i) / RATE
                var v := 0.0
                for k in fs.size():
                    var f: float = fs[k]
                    var trem := 0.6 + 0.4 * sin(TAU * t / 4.0 * float(k + 1) + k)
                    v += trem * (sin(TAU * f * t) + 0.25 * sin(TAU * f * 2.0 * t))
                b[i] = v * 0.085
            return _wav(b, true)
        "click":
            b = _buf(0.05)
            for i in b.size():
                var t := float(i) / RATE
                b[i] = 0.5 * sin(TAU * 1800.0 * t) * exp(-t * 120.0)
            return _wav(b)
        "chop":
            b = _buf(0.3)
            var ph := 0.0
            for i in b.size():
                var t := float(i) / RATE
                var f := 90.0 + 80.0 * exp(-t * 30.0)
                ph += TAU * f / RATE
                b[i] = 0.8 * sin(ph) * exp(-t * 18.0) + 0.5 * _noise() * exp(-t * 160.0) + 0.25 * sin(TAU * 620.0 * t) * exp(-t * 40.0)
            return _wav(b)
        "mine":
            b = _buf(0.45)
            for i in b.size():
                var t := float(i) / RATE
                b[i] = 0.5 * _noise() * exp(-t * 200.0)
            _bell(b, 1800.0, 0.0, 0.25, 14.0)
            _bell(b, 2650.0, 0.0, 0.12, 18.0)
            return _wav(b)
        "rustle":
            b = _buf(0.35)
            var lp := 0.0
            for i in b.size():
                var t := float(i) / RATE
                var w := _noise()
                lp += 0.25 * (w - lp)
                b[i] = (w - lp) * 0.6 * sin(PI * t / 0.35) * (0.5 + 0.5 * sin(TAU * 18.0 * t))
            return _wav(b)
        "splash":
            b = _buf(0.5)
            var lp := 0.0
            for i in b.size():
                var t := float(i) / RATE
                lp += (0.5 * exp(-t * 6.0) + 0.02) * (_noise() - lp)
                b[i] = lp * 1.4 * exp(-t * 7.0)
            return _wav(b)
        "rumble":
            b = _buf(1.4)
            var br := 0.0
            for i in b.size():
                var t := float(i) / RATE
                br = (br + 0.03 * _noise()) / 1.03
                b[i] = (br * 5.0 + 0.4 * sin(TAU * 48.0 * t)) * sin(PI * t / 1.4)
            return _wav(b)
        "thunder":
            b = _buf(3.2)
            var br := 0.0
            for i in b.size():
                var t := float(i) / RATE
                br = (br + 0.04 * _noise()) / 1.04
                var crack := _noise() * exp(-t * 25.0) * 0.9
                var roll := br * 6.0 * exp(-t * 1.1) * (0.6 + 0.4 * sin(TAU * 2.3 * t + sin(TAU * 0.7 * t) * 3.0))
                b[i] = crack + roll
            return _wav(b)
        "bloom":
            b = _buf(1.4)
            for k in 4:
                _bell(b, [523.25, 659.25, 783.99, 1046.5][k], 0.09 * k, 0.22, 4.0)
            return _wav(b)
        "grove":
            b = _buf(1.6)
            var lp := 0.0
            for i in b.size():
                var t := float(i) / RATE
                lp += 0.06 * (_noise() - lp)
                b[i] = lp * 1.5 * sin(PI * minf(t / 1.2, 1.0))
            _bell(b, 392.0, 0.2, 0.18, 3.0)
            _bell(b, 587.33, 0.35, 0.14, 3.0)
            return _wav(b)
        "prayer":
            b = _buf(2.6)
            for i in b.size():
                var t := float(i) / RATE
                var env := minf(t / 0.8, 1.0) * minf((2.6 - t) / 0.8, 1.0)
                var v := 0.0
                for f in [220.0, 277.18, 329.63]:
                    var vib := 1.0 + 0.004 * sin(TAU * 5.0 * t)
                    for hmn in 4:
                        v += sin(TAU * f * vib * (hmn + 1) * t) / float((hmn + 1) * (hmn + 1))
                b[i] = v * env * 0.09
            return _wav(b)
        "answered":
            b = _buf(2.0)
            for k in 4:
                _bell(b, [523.25, 659.25, 783.99, 1046.5][k], 0.06 * k, 0.2, 2.5)
            _bell(b, 1318.5, 0.35, 0.12, 2.5)
            return _wav(b)
        "praise":
            b = _buf(0.9)
            for k in 3:
                _bell(b, [880.0, 1108.7, 1318.5][k], 0.07 * k, 0.22, 5.0)
            return _wav(b)
        "scold":
            b = _buf(0.5)
            var ph := 0.0
            for i in b.size():
                var t := float(i) / RATE
                var f := 220.0 - 110.0 * t / 0.5
                ph += TAU * f / RATE
                b[i] = 0.45 * (sin(ph) + 0.4 * sin(2.0 * ph) + 0.2 * sin(3.0 * ph)) * exp(-t * 5.0)
            return _wav(b)
        "whisper":
            b = _buf(1.0)
            var lp := 0.0
            for i in b.size():
                var t := float(i) / RATE
                var w := _noise()
                lp += 0.4 * (w - lp)
                b[i] = (w - lp) * 0.25 * sin(PI * t)
            _bell(b, 1567.98, 0.3, 0.08, 4.0)
            return _wav(b)
        "bless":
            b = _buf(1.4)
            _bell(b, 659.25, 0.0, 0.2, 3.0)
            _bell(b, 987.77, 0.1, 0.16, 3.0)
            _bell(b, 1318.5, 0.2, 0.12, 3.0)
            return _wav(b)
        "born":
            b = _buf(1.2)
            _bell(b, 659.25, 0.0, 0.25, 4.0)
            _bell(b, 880.0, 0.16, 0.25, 4.0)
            return _wav(b)
        "death":
            b = _buf(1.6)
            for i in b.size():
                var t := float(i) / RATE
                b[i] = 0.3 * sin(TAU * (196.0 - 20.0 * t) * t) * exp(-t * 2.2) * minf(t / 0.05, 1.0)
            return _wav(b)
        "discover":
            b = _buf(1.8)
            for k in 4:
                _bell(b, [523.25, 659.25, 783.99, 1046.5][k], 0.13 * k, 0.24, 3.0)
            return _wav(b)
        "goal":
            b = _buf(2.4)
            for k in 3:
                _bell(b, [523.25, 659.25, 783.99][k], 0.0, 0.18, 2.0)
            for k in 3:
                _bell(b, [1046.5, 1318.5, 1567.98][k], 0.4 + 0.08 * k, 0.16, 2.0)
            return _wav(b)
        "hut":
            b = _buf(0.7)
            for k in 3:
                var s0 := int((0.18 * k) * RATE)
                for i in range(s0, mini(b.size(), s0 + int(0.12 * RATE))):
                    var t := float(i - s0) / RATE
                    b[i] += 0.5 * sin(TAU * (150.0 + 60.0 * exp(-t * 30.0)) * t) * exp(-t * 25.0) + 0.2 * _noise() * exp(-t * 200.0)
            return _wav(b)
        "deny":
            b = _buf(0.3)
            for i in b.size():
                var t := float(i) / RATE
                b[i] = 0.3 * (sin(TAU * 160.0 * t) + 0.5 * sin(TAU * 240.0 * t)) * exp(-t * 9.0)
            return _wav(b)
    b = _buf(0.05)
    return _wav(b)
