class_name MovePad
extends Control
## Circuit joystick. Idle: converging circuit bundles. Touch: ring locks + web ignites.
## Drag: lines stretch toward the drag vector and converge behind the finger.
## Feed it touches with begin()/drag()/end() (GameHUD does this). Emits moved(Vector2, y up).

signal moved(vec: Vector2)

const R := 330.0
const MAXD := 120.0
const SP := 11.0

var s := 1.0               ## world units -> pixels (set by GameHUD.layout)
var down := false
var t := 0.0
var m := 0.0
var f := Vector2.ZERO
var target := Vector2.ZERO
var rip := 1.0

var _dash := 0.0
var _time := 0.0
var _traces: Array = []
var _nodes: Array = []


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    CFx.additive(self)
    _build()


func _build() -> void:
    var END := {0: 288.0, 1: 236.0, 2: 262.0, 3: 204.0, -1: 208.0, -2: 246.0, -3: 228.0}
    for k in 8:
        var ang := k * PI / 4.0
        var diag := k % 2
        var u := Vector2.from_angle(ang)
        var p := Vector2(-u.y, u.x)
        var lanes := 2 if diag == 1 else 3
        for o in range(-lanes, lanes + 1):
            var sg := signi(o)
            var ao := absi(o)
            var a_s := 60.0 + ao * 9.0 + (6.0 if diag == 1 else 0.0)
            var jog := a_s + 26.0 + ao * 7.0
            var jog2 := jog + 40.0
            var ae: float = float(END.get(o, 288.0)) - (18.0 if diag == 1 else 0.0)
            var lat := o * SP
            var pts: Array = [u * a_s + p * lat]
            var l := lat
            if o != 0:
                pts.append(u * jog + p * l)
                l += sg * SP
                pts.append(u * (jog + SP) + p * l)
                if ao >= 2:
                    pts.append(u * jog2 + p * l)
                    l += sg * SP
                    pts.append(u * (jog2 + SP) + p * l)
            var e := u * ae + p * l
            pts.append(e)
            var d := CFx.dens(pts, 6.0)
            var idx := _traces.size()
            _traces.append({"a": ang, "pts": d, "cum": CFx.cum_len(d), "hot": (k * 3 + o + 12) % 6 == 0, "ph": fposmod((k * 7 + o + 12) * 0.13, 1.0)})
            _nodes.append({"p": e, "ring": (o + k + 12) % 3 != 0, "tr": idx, "small": false})
            if o != 0 and (k + o + 12) % 2 == 0:
                _nodes.append({"p": pts[2], "ring": false, "small": true, "tr": idx})


func begin(global_pos: Vector2) -> void:
    down = true
    rip = 0.0
    _set_target(global_pos)


func drag(global_pos: Vector2) -> void:
    _set_target(global_pos)


func end() -> void:
    down = false


func _set_target(gp: Vector2) -> void:
    var w := (gp - (global_position + size * 0.5)) / s
    if w.length() > MAXD:
        w = w.normalized() * MAXD
    target = w


func _process(delta: float) -> void:
    _time += delta
    t += ((1.0 if down else 0.0) - t) * CFx.ease_k(0.12, delta)
    var g := target if down else Vector2.ZERO
    f += (g - f) * CFx.ease_k(0.2, delta)
    var mag := minf(1.0, f.length() / MAXD)
    m += (mag - m) * CFx.ease_k(0.2, delta)
    _dash += (55.0 - 135.0 * m) * delta
    rip = minf(1.0, rip + delta * 1.6)
    moved.emit(Vector2(f.x / MAXD, -f.y / MAXD))
    queue_redraw()


func _warp(p: Vector2) -> Vector2:
    var r2 := p.length_squared()
    var q := p.rotated(t * 0.2 * exp(-r2 / 22500.0))
    q += f * 0.62 * exp(-r2 / 57600.0)
    if m > 0.02:
        var u := f / maxf(f.length(), 0.001)
        var al := q.dot(u)
        var pe := -q.x * u.y + q.y * u.x
        var ah := clampf(al / 110.0, 0.0, 1.0)
        var bh := clampf(-al / 160.0, 0.0, 1.0)
        var push := m * 120.0 * ah * exp(-(pe * pe) / 12100.0)
        var pe2 := pe * (1.0 - 0.5 * m * bh)
        q = Vector2(u.x * (al + push) - u.y * pe2, u.y * (al + push) + u.x * pe2)
    var d := f - q
    return q + d * (t * 0.3 * exp(-d.length_squared() / 12100.0))


func _draw() -> void:
    draw_set_transform(size * 0.5, 0.0, Vector2(s, s))
    var drag_a := atan2(f.y, f.x)
    var idle := t < 0.003 and f.length() < 0.05
    CFx.disc(self, f * 0.6, 270.0, CFx.a(CFx.amix(t * 0.4), 0.16 + 0.14 * t))

    var ia := (1.0 - t) * 0.55
    if ia > 0.02:
        for k in 8:
            var ang := k * PI / 4.0 + PI / 8.0
            var r := 232.0 - 6.0 * sin(_time * 2.0 + k)
            CFx.chevron(self, Vector2.from_angle(ang) * r, ang + PI, 11.0, CFx.ACC, ia * 1.3)

    for tr in _traces:
        var pts: PackedVector2Array = tr["pts"]
        var w := pts
        if not idle:
            w = PackedVector2Array()
            w.resize(pts.size())
            for i in pts.size():
                w[i] = _warp(pts[i])
        var mm := _heat(tr)
        var c := CFx.amix(mm)
        draw_polyline(w, CFx.a(c, 0.09), 6.0, true)
        draw_polyline(w, CFx.a(c, 0.5 + 0.3 * t), 1.3, true)
        CFx.pulses(self, w, tr["cum"], _dash + float(tr["ph"]) * 124.0, 124.0, 14.0, CFx.amix(minf(1.0, mm + 0.2)), 2.4, 0.95)

    for n in _nodes:
        var np: Vector2 = n["p"]
        if not idle:
            np = _warp(np)
        var tr: Dictionary = _traces[n["tr"]]
        var c := CFx.amix(_heat(tr))
        var pl := 0.75 + 0.25 * sin(_time * 2.4 + float(n["tr"]))
        if n["ring"]:
            CFx.glow_circle(self, np, 4.2, c, 1.4, 0.9 * pl)
        else:
            CFx.dot(self, np, 2.0 if n["small"] else 3.0, c, 0.9 * pl)

    var aa := clampf((m - 0.1) * 3.0, 0.0, 1.0)
    if aa > 0.01:
        var l0 := maxf(f.length(), 0.001)
        var u := f / l0
        var ln := maxf(110.0, minf(240.0 + 110.0 * m, 410.0 - l0))
        CFx.chevron(self, f + u * ln, drag_a, 13.0, CFx.ACC_ICE, aa * 0.4)

    if t > 0.02:
        var bt := t * (1.0 - m * 0.45)
        for i in 56:
            var a := float(i) / 56.0 * TAU
            var ln := (14.0 + float((i * 37) % 11) * 7.0) * (0.6 + 0.4 * sin(_time * 3.0 + i))
            var r0 := 74.0 + (i % 3) * 5.0
            var e := f + Vector2.from_angle(a) * (r0 + ln * bt)
            draw_line(f + Vector2.from_angle(a) * r0, e, CFx.a(CFx.ACC, 0.55 * bt), 1.1, true)
            if i % 4 == 0:
                CFx.dot(self, e, 1.6, CFx.ACC_ICE, 0.9 * bt)
        var rr := 58.0 * (0.8 + 0.2 * t) + (6.0 * sin(rip * PI) if rip < 1.0 else 0.0)
        draw_arc(f, rr, 0.0, TAU, 72, CFx.a(CFx.ACC, 0.25 * t), 16.0, true)
        draw_arc(f, rr, 0.0, TAU, 72, CFx.a(CFx.ACC, 0.55 * t), 7.0, true)
        draw_arc(f, rr, 0.0, TAU, 72, CFx.a(Color(0.92, 0.988, 1.0), minf(1.0, t * 1.1)), 3.0, true)
        CFx.glow_circle(self, f, rr - 12.0, Color(0.647, 0.953, 1.0), 1.4, 0.8 * t)
        CFx.dashed_arc(self, f, rr + 16.0, _time * 0.9, [46.0, 14.0, 6.0, 14.0], CFx.ACC, 1.6, 0.8 * t)
        CFx.dashed_arc(self, f, rr + 34.0, -_time * 0.5, [2.0, 8.0], CFx.ACC, 1.2, 0.55 * t)
    if rip < 1.0:
        CFx.glow_circle(self, f, 60.0 + rip * 150.0, CFx.ACC, 2.0, (1.0 - rip) * 0.8)
    _draw_core()


func _heat(tr: Dictionary) -> float:
    var al := maxf(0.0, cos(float(tr["a"]) - atan2(f.y, f.x)))
    return minf(1.0, (t if tr["hot"] else 0.0) + maxf(0.0, al - 0.55) * 2.2 * m)


func _draw_core() -> void:
    var sp := 0.35 + 1.8 * t
    var c := CFx.amix(t * 0.8)
    CFx.seg_arcs(self, f, 44.0, 4, 0.5, _time * sp, 2.0, c, 0.95)
    CFx.seg_arcs(self, f, 34.0, 6, 0.35, -_time * sp * 1.4 + 1.0, 1.6, CFx.amix(t * 0.56), 0.8)
    CFx.dashed_arc(self, f, 23.0, _time * sp * 2.0, [3.0, 5.0], c, 1.4, 0.7)
    for i in 8:
        var d := Vector2.from_angle(i * PI / 4.0)
        draw_line(f + d * 44.0, f + d * 56.0, CFx.a(c, 0.9), 1.5, true)
    CFx.dot(self, f, 4.5 + 2.0 * t, CFx.amix(t * 0.4), 1.0)
