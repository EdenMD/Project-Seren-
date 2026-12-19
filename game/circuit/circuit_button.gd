class_name CircuitButton
extends Control
## Bare-icon circuit button (no background). Use fx_* methods to trigger visuals.
## GameHUD wires gameplay; this node only draws + animates.

enum Kind { SHOOT, JUMP, RELOAD, GRENADE, SWAP, UTIL }

const BU := 60.0
static var _stubs: Array = []

var kind: int = Kind.SHOOT
var radius := 40.0
var mini := false
var icon_scale := 1.0
var down := false
var active := false     ## locked-on look (e.g. menu open)
var busy := false       ## reload running
var prog := 0.0         ## reload progress 0..1
var need := false       ## pulse (reload when magazine is empty)
var dim := false
var count := -1         ## badge number, -1 hides badge

var t := 0.0
var flash := 0.0
var spike := 0.0
var streak := 0.0
var deny := 0.0
var badge := 0.0
var throw_t := -1.0
var rot := 0.0
var rips: Array = []
var dash := 0.0

var _time := 0.0
var _font: Font = ThemeDB.fallback_font


func setup(k: int, r: float, center: Vector2, is_mini := false, iscale := 1.0) -> void:
    kind = k
    radius = r
    mini = is_mini
    icon_scale = iscale
    size = Vector2(r * 2.0, r * 2.0)
    position = center - size * 0.5


func center() -> Vector2:
    return global_position + size * 0.5


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    CFx.additive(self)
    _build_stubs()


static func _build_stubs() -> void:
    if not _stubs.is_empty():
        return
    for k in 8:
        var ang := k * PI / 4.0
        var u := Vector2.from_angle(ang)
        var p := Vector2(-u.y, u.x)
        var card := k % 2 == 0
        var lanes: Array = [-1, 0, 1] if card else [0]
        for o in lanes:
            var lat: float = o * 6.0
            var sg := signi(o)
            var a1 := 70.0 + (k % 3) * 2.0
            var a2 := 84.0
            if o == 0:
                a2 = 90.0 if card else 84.0
            var pts: Array = [u * 67.0 + p * lat, u * a1 + p * lat]
            var l := lat
            if o != 0:
                l += sg * 6.0
                pts.append(u * (a1 + 6.0) + p * l)
            var e := u * a2 + p * l
            pts.append(e)
            var d := CFx.dens(pts, 5.0)
            _stubs.append({"k": k, "pts": d, "cum": CFx.cum_len(d), "end": e, "ring": (k + o + 9) % 2 == 0})


# ---- effects -------------------------------------------------------------
func fx_ripple() -> void: rips.append(0.0)
func fx_fire() -> void:
    flash = 1.0
    spike = 1.0
    fx_ripple()
func fx_jump() -> void:
    flash = 1.0
    streak = 1.0
    fx_ripple()
func fx_flash(v := 1.0) -> void:
    flash = v
    fx_ripple()
func fx_deny() -> void: deny = 1.0
func fx_throw() -> void:
    flash = 1.0
    throw_t = 0.0
    badge = 1.0
    fx_ripple()
func fx_badge() -> void: badge = 1.0


func _process(delta: float) -> void:
    _time += delta
    if busy:
        rot += delta * 7.0
    if throw_t >= 0.0:
        throw_t += delta * 1.3
        if throw_t > 1.15:
            throw_t = -1.0
    t += (((1.0 if (down or busy or active) else 0.0)) - t) * CFx.ease_k(0.2, delta)
    flash = maxf(0.0, flash - delta * 3.5)
    spike = maxf(0.0, spike - delta * 5.0)
    streak = maxf(0.0, streak - delta * 2.2)
    deny = maxf(0.0, deny - delta * 3.2)
    badge = maxf(0.0, badge - delta * 3.0)
    dash += (30.0 - 100.0 * t) * delta
    for i in range(rips.size() - 1, -1, -1):
        rips[i] += delta * 1.8
        if rips[i] >= 1.0:
            rips.remove_at(i)
    queue_redraw()


# ---- drawing -------------------------------------------------------------
func _draw() -> void:
    var k := radius / BU
    var lm := minf(2.1, pow(1.0 / k, 0.6))
    var sc := 1.0 - 0.07 * t + 0.1 * flash
    var sh := Vector2(sin(_time * 70.0) * 4.0 * deny, 0.0) * k
    var c0 := size * 0.5 + sh
    var pl := 0.75 + 0.25 * sin(_time * 2.0 + global_position.x * 0.01)
    var nd := (0.5 + 0.5 * sin(_time * 6.0)) if need else 0.0
    var hot := CFx.amix(t * 0.7 + flash * 0.5 + nd * 0.8)
    if deny > 0.02:
        hot = hot.lerp(CFx.DNG, minf(1.0, deny * 1.3))
    if dim and not down:
        hot = hot.lerp(Color(0.47, 0.59, 0.69), 0.5)

    draw_set_transform(c0, 0.0, Vector2(k * sc, k * sc))
    if not mini:
        CFx.disc(self, Vector2.ZERO, 110.0, CFx.a(hot, 0.1 + 0.22 * t + 0.2 * flash))
        var ss := 1.0 + 0.14 * t + 0.2 * flash
        draw_set_transform(c0, 0.0, Vector2(k * sc * ss, k * sc * ss))
        for st in _stubs:
            var pts: PackedVector2Array = st["pts"]
            draw_polyline(pts, CFx.a(hot, (0.4 + 0.3 * t + 0.25 * flash) * pl), 1.3 * lm, true)
            CFx.pulses(self, pts, st["cum"], dash + float(st["k"]) * 9.0, 43.0, 5.0, Color(0.78, 0.97, 1.0), 2.2 * lm, 0.9 * (0.4 + 0.6 * t))
            var e: Vector2 = st["end"]
            if st["ring"]:
                CFx.glow_circle(self, e, 2.8, hot, 1.1 * lm, 0.85 * pl)
            else:
                draw_circle(e, 1.8, CFx.a(hot, 0.95 * pl))
        draw_set_transform(c0, 0.0, Vector2(k * sc, k * sc))
    else:
        CFx.disc(self, Vector2.ZERO, 80.0, CFx.a(hot, 0.08 + 0.25 * t + 0.25 * flash))

    CFx.seg_arcs(self, Vector2.ZERO, BU, 8, 0.3, _time * 0.25 * (1.0 + 3.0 * t), 1.8 * lm, hot, (0.55 + 0.3 * t) * pl)
    CFx.dashed_arc(self, Vector2.ZERO, BU - 12.0, -_time * 0.4, [2.0, 6.0], hot, 1.0 * lm, 0.4 + 0.3 * t)
    var lock := maxf(t, nd * 0.7)
    if lock > 0.02:
        var rr := BU * (0.9 + 0.1 * lock)
        draw_arc(Vector2.ZERO, rr, 0.0, TAU, 72, CFx.a(hot, 0.22 * lock), 14.0 * lm, true)
        draw_arc(Vector2.ZERO, rr, 0.0, TAU, 72, CFx.a(hot, 0.5 * lock), 6.0 * lm, true)
        var wc := Color(0.92, 0.988, 1.0).lerp(CFx.DNG, minf(1.0, deny))
        draw_arc(Vector2.ZERO, rr, 0.0, TAU, 72, CFx.a(wc, minf(1.0, lock * 1.1)), 2.6 * lm, true)
    if flash > 0.01:
        CFx.disc(self, Vector2.ZERO, 72.0, CFx.a(Color.WHITE, flash * 0.35))
        draw_arc(Vector2.ZERO, BU + 4.0, 0.0, TAU, 72, CFx.a(Color.WHITE, flash * 0.9), 3.5 * lm, true)
    for r in rips:
        CFx.glow_circle(self, Vector2.ZERO, BU + float(r) * 85.0, CFx.ACC, 2.0 * lm, (1.0 - float(r)) * 0.8)

    if kind == Kind.SHOOT and spike > 0.01:
        for i in 28:
            var a := float(i) / 28.0 * TAU
            var ln := (14.0 + float((i * 37) % 7) * 6.0) * spike * 1.3
            var d := Vector2.from_angle(a)
            draw_line(d * (BU + 8.0), d * (BU + 8.0 + ln), CFx.a(Color(0.82, 0.98, 1.0), 0.8 * spike), 1.3 * lm, true)
    if kind == Kind.JUMP and streak > 0.01:
        for i in 11:
            var x := (i - 5) * 9.0
            var ln := (40.0 + float((i * 37) % 5) * 20.0) * (1.1 - streak * 0.4)
            var ys := -BU * 0.6 - (1.0 - streak) * 60.0
            var w := (2.2 if i % 4 == 0 else 1.2) * lm
            for sgm in 6:
                var f0 := float(sgm) / 6.0
                var f1 := float(sgm + 1) / 6.0
                draw_line(Vector2(x, ys - ln * f0), Vector2(x, ys - ln * f1), CFx.a(Color(0.92, 0.988, 1.0), streak * (1.0 - f0)), w, true)
    if kind == Kind.RELOAD and busy:
        var e := -PI / 2.0 + TAU * prog
        CFx.glow_arc(self, Vector2.ZERO, BU + 9.0, -PI / 2.0, e, CFx.ACC_HI, 3.0 * lm, 1.0)
        CFx.dot(self, Vector2.from_angle(e) * (BU + 9.0), 3.0, Color.WHITE, 1.0)
    if kind == Kind.GRENADE and throw_t >= 0.0:
        var u1 := minf(1.0, throw_t)
        var u0 := maxf(0.0, u1 - 0.4)
        var tr := PackedVector2Array()
        for i in 15:
            tr.append(_throw_pt(u0 + (u1 - u0) * i / 14.0))
        CFx.glow_poly(self, tr, CFx.ACC_HI, 2.2 * lm, minf(1.0, (1.15 - throw_t) * 3.0))
        CFx.dot(self, _throw_pt(u1), 4.0, Color.WHITE, minf(1.0, (1.15 - throw_t) * 4.0))

    _draw_icon(c0, k * sc, lm)
    if kind == Kind.GRENADE and count >= 0:
        var bs := 1.0 + 0.4 * badge
        draw_set_transform(c0 + Vector2(BU * 0.8, BU * 0.8) * k * sc, 0.0, Vector2(k * sc * bs, k * sc * bs))
        var empty := count == 0
        CFx.glow_circle(self, Vector2.ZERO, 15.0, CFx.DNG if empty else hot, 1.6 * lm, 0.95)
        if badge > 0.02:
            draw_circle(Vector2.ZERO, 14.0, CFx.a(Color.WHITE, badge * 0.5))
        CFx.text(self, _font, str(count), Vector2.ZERO, 18, CFx.DNG if empty else Color(0.92, 0.988, 1.0), 1.0, HORIZONTAL_ALIGNMENT_CENTER)


func _throw_pt(u: float) -> Vector2:
    var m := 1.0 - u
    return Vector2(2.0 * m * u * -70.0 + u * u * -230.0, m * m * -24.0 + 2.0 * m * u * -230.0 + u * u * -150.0)


func _draw_icon(c0: Vector2, base: float, lm: float) -> void:
    var c := CFx.amix(0.2 + t * 0.7 + flash * 0.5)
    var a := 0.95
    draw_set_transform(c0, 0.0, Vector2(base * icon_scale, base * icon_scale))
    match kind:
        Kind.SHOOT:
            CFx.glow_circle(self, Vector2.ZERO, 11.0, c, 2.0 * lm, a)
            var in0 := 17.0 - 4.0 * flash
            for i in 4:
                var d := Vector2.from_angle(i * PI / 2.0)
                CFx.glow_line(self, d * in0, d * 27.0, c, 2.2 * lm, a)
            CFx.dot(self, Vector2.ZERO, 2.6 + flash * 2.0, c, 1.0)
        Kind.JUMP:
            var y := -7.0 * flash + 6.0
            for i in 2:
                CFx.glow_poly(self, PackedVector2Array([Vector2(-15, 8 - i * 13 + y), Vector2(0, -6 - i * 13 + y), Vector2(15, 8 - i * 13 + y)]), c, 2.6 * lm, a * (1.0 - i * 0.2))
        Kind.RELOAD:
            var e := rot + PI * 1.45
            CFx.glow_arc(self, Vector2.ZERO, 15.0, rot - PI * 0.15, e, c, 2.6 * lm, a)
            CFx.chevron(self, Vector2.from_angle(e) * 15.0, e + PI / 2.0, 8.0, c, a)
            CFx.dot(self, Vector2.ZERO, 2.0, c, 0.8)
        Kind.GRENADE:
            var o := Vector2(0, 2)
            CFx.glow_circle(self, o + Vector2(0, 5), 12.0, c, 2.0 * lm, a)
            CFx.glow_poly(self, PackedVector2Array([o + Vector2(-5, -6), o + Vector2(-5, -11), o + Vector2(5, -11), o + Vector2(5, -6)]), c, 2.0 * lm, a)
            var lev := PackedVector2Array()
            for i in 9:
                var u := i / 8.0
                var mm := 1.0 - u
                lev.append(o + mm * mm * Vector2(5, -10) + 2.0 * mm * u * Vector2(15, -12) + u * u * Vector2(14, -2))
            CFx.glow_poly(self, lev, c, 1.8 * lm, a)
            CFx.glow_circle(self, o + Vector2(-9, -13), 3.5, c, 1.4 * lm, a)
            CFx.glow_line(self, o + Vector2(-9, 3), o + Vector2(9, 3), c, 1.1 * lm, a * 0.7)
            CFx.glow_line(self, o + Vector2(-8, 8), o + Vector2(8, 8), c, 1.1 * lm, a * 0.7)
        Kind.SWAP:
            var o := flash * 3.0
            CFx.glow_line(self, Vector2(-9 - o, -5), Vector2(8 + o, -5), c, 1.8 * lm, a)
            CFx.chevron(self, Vector2(9 + o, -5), 0.0, 4.0, c, a)
            CFx.glow_line(self, Vector2(9 + o, 5), Vector2(-8 - o, 5), c, 1.8 * lm, a)
            CFx.chevron(self, Vector2(-9 - o, 5), PI, 4.0, c, a)
        Kind.UTIL:
            for p in [Vector2(-13, -13), Vector2(2, -13), Vector2(-13, 2)]:
                CFx.glow_poly(self, CFx.closed(PackedVector2Array([p, p + Vector2(11, 0), p + Vector2(11, 11), p + Vector2(0, 11)])), c, 1.8 * lm, a)
            CFx.glow_line(self, Vector2(7.5, 3), Vector2(7.5, 12), c, 1.8 * lm, a)
            CFx.glow_line(self, Vector2(3, 7.5), Vector2(12, 7.5), c, 1.8 * lm, a)
