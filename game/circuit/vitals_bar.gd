class_name VitalsBar
extends Control
## Health (slanted cells) + armor (thin cells) linked by circuit connectors.
## Damage: armor absorbs first, cells shatter, white ghost drains, floating numbers.
## Heal: sweep of light. Armor: waits A_DELAY seconds after a hit, then recharges.

signal damaged(amount: float, hp: float, armor: float)
signal healed(amount: float, hp: float)

const A_DELAY := 3.0
const A_RATE := 14.0

var hp_max := 100.0
var hp := 100.0
var armor_max := 100.0
var armor := 100.0
var bar_width := 300.0:
    set(v):
        bar_width = v
        _geo()

var _hp_show := 100.0
var _hp_num := 100.0
var _ghost := 100.0
var _ghost_t := 0.0
var _ar_show := 100.0
var _ar_ghost := 100.0
var _ar_gt := 0.0
var _ar_delay := 0.0
var _hit := 0.0
var _heal := 0.0
var _heal_p := 1.0
var _ar_hit := 0.0
var _link := -1.0
var _shake := 0.0
var _parts: Array = []
var _floats: Array = []
var _time := 0.0
var _font: Font = ThemeDB.fallback_font
var _scrim: Control
var _g := {}


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    CFx.additive(self)
    _scrim = Control.new()
    _scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _scrim.show_behind_parent = true
    add_child(_scrim)
    _scrim.draw.connect(_draw_scrim)
    _geo()


func _geo() -> void:
    var hx := 34.0
    var hw := bar_width - 34.0
    var ax := 48.0
    var aw := bar_width - 48.0
    _g = {
        "hx": hx, "hy": 0.0, "hw": hw, "hh": 26.0, "ax": ax, "ay": 38.0, "aw": aw, "ah": 16.0,
        "H": {"n": 25, "x": hx + 4.0, "y": 4.0, "w": hw - 8.0, "h": 18.0, "gap": 2.0, "sk": 5.0},
        "A": {"n": 20, "x": ax + 4.0, "y": 41.0, "w": aw - 8.0, "h": 10.0, "gap": 2.0, "sk": -4.0},
    }


# ---- gameplay API ----------------------------------------------------------
func damage(n: float) -> void:
    var a := minf(armor, n)
    var h := n - a
    if a > 0.0:
        _burst(_g["A"], armor_max, armor, armor - a, CFx.ARM)
        armor -= a
        _ar_hit = 1.0
        _ar_gt = 0.45
        _floats.append({"k": "ar", "t": "-%d" % roundi(a), "age": 0.0})
    if h > 0.0:
        var after := maxf(0.0, hp - h)
        _burst(_g["H"], hp_max, hp, after, CFx.DNG if after < hp_max * 0.25 else CFx.CY)
        hp = after
        _hit = 1.0
        _shake = 1.0
        _ghost_t = 0.45
        _floats.append({"k": "hp", "t": "-%d" % roundi(h), "age": 0.0})
    _ar_delay = A_DELAY
    _link = 0.0
    damaged.emit(n, hp, armor)


func heal(n: float) -> void:
    var b := hp
    hp = minf(hp_max, hp + n)
    if hp > b:
        _heal = 1.0
        _heal_p = 0.0
        _link = 0.0
        _floats.append({"k": "heal", "t": "+%d" % roundi(hp - b), "age": 0.0})
        healed.emit(hp - b, hp)


func _burst(o: Dictionary, mx: float, from: float, to: float, c: Color) -> void:
    var n: int = o["n"]
    var cw: float = (float(o["w"]) - float(o["gap"]) * (n - 1) - absf(float(o["sk"]))) / n
    for i in range(int(floor(to / mx * n)), int(ceil(from / mx * n))):
        var x: float = float(o["x"]) + i * (cw + float(o["gap"])) + cw * 0.5
        var y: float = float(o["y"]) + float(o["h"]) * 0.5
        for k in 4:
            _parts.append({"x": x, "y": y, "vx": 20.0 + randf() * 90.0, "vy": (randf() - 0.5) * 110.0, "age": 0.0, "life": 0.5 + randf() * 0.4, "c": c})


# ---- update ----------------------------------------------------------------
func _process(delta: float) -> void:
    _time += delta
    _hp_show += (hp - _hp_show) * minf(1.0, delta * (14.0 if hp < _hp_show else 5.0))
    _hp_num += clampf(hp - _hp_num, -90.0 * delta, 90.0 * delta)
    _ghost_t -= delta
    if _ghost_t <= 0.0 and _ghost > _hp_show:
        _ghost += (_hp_show - _ghost) * minf(1.0, delta * 2.2)
    _ghost = maxf(_ghost, _hp_show)
    _ar_delay = maxf(0.0, _ar_delay - delta)
    if _ar_delay == 0.0 and armor < armor_max:
        armor = minf(armor_max, armor + A_RATE * delta)
    _ar_show += (armor - _ar_show) * minf(1.0, delta * (14.0 if armor < _ar_show else 6.0))
    _ar_gt -= delta
    if _ar_gt <= 0.0 and _ar_ghost > _ar_show:
        _ar_ghost += (_ar_show - _ar_ghost) * minf(1.0, delta * 2.2)
    _ar_ghost = maxf(_ar_ghost, _ar_show)
    _hit = maxf(0.0, _hit - delta * 3.5)
    _ar_hit = maxf(0.0, _ar_hit - delta * 3.5)
    _heal = maxf(0.0, _heal - delta * 1.2)
    _heal_p = minf(1.0, _heal_p + delta * 1.8)
    _shake = maxf(0.0, _shake - delta * 5.0)
    if _link >= 0.0:
        _link += delta * 1.6
        if _link > 1.0:
            _link = -1.0
    for p in _parts:
        p["age"] += delta
        p["x"] += float(p["vx"]) * delta
        p["y"] += float(p["vy"]) * delta
        p["vy"] += 140.0 * delta
    _parts = _parts.filter(func(p): return p["age"] < p["life"])
    for f in _floats:
        f["age"] += delta
    _floats = _floats.filter(func(f): return f["age"] < 1.0)
    queue_redraw()
    _scrim.queue_redraw()


# ---- drawing ---------------------------------------------------------------
func _draw_scrim() -> void:
    _scrim.draw_set_transform(Vector2(_shake * (randf() - 0.5) * 5.0, 0.0))
    var c := Color(0.016, 0.055, 0.118, 0.55)
    _scrim.draw_colored_polygon(CFx.frame_poly(_g["hx"], _g["hy"], _g["hw"], _g["hh"], 8.0), c)
    _scrim.draw_colored_polygon(CFx.frame_poly(_g["ax"], _g["ay"], _g["aw"], _g["ah"], 6.0), c)


func _cells(o: Dictionary, val: float, mx: float, ghost: float, c: Color, dp: float, hit: float, band: float, heal_v: float) -> void:
    var n: int = o["n"]
    var x: float = o["x"]
    var y: float = o["y"]
    var h: float = o["h"]
    var gap: float = o["gap"]
    var sk: float = o["sk"]
    var cw := (float(o["w"]) - gap * (n - 1) - absf(sk)) / n
    var tw := cw + absf(sk)
    for i in n:
        var cx := x + i * (cw + gap)
        var fr := clampf(val / mx * n - i, 0.0, 1.0)
        var gr := clampf(ghost / mx * n - i, 0.0, 1.0)
        var poly := CFx.skew_poly(cx, y, cw, h, sk)
        draw_polyline(CFx.closed(poly), CFx.a(CFx.CY, 0.2), 1.0, true)
        if gr > fr:
            var gp := CFx.clip_x(poly, cx - 1.0 + tw * gr + 1.0)
            if gp.size() >= 3 and Geometry2D.triangulate_polygon(gp).size() > 0:
                draw_colored_polygon(gp, CFx.a(CFx.HI, 0.8))
        if fr > 0.0:
            var fp := CFx.clip_x(poly, cx - 1.0 + tw * fr + 1.0)
            if fp.size() >= 3 and Geometry2D.triangulate_polygon(fp).size() > 0:
                var cols := PackedColorArray()
                for v in fp:
                    var u := clampf((v.y - y) / h, 0.0, 1.0)
                    var cc := CFx.HI.lerp(c, u / 0.45) if u < 0.45 else c.lerp(Color(c.r, c.g, c.b, 0.55), (u - 0.45) / 0.55)
                    cols.append(CFx.a(cc, 0.95 * dp if u < 0.45 else 0.9 * dp * (1.0 - 0.45 * (u - 0.45) / 0.55)))
                draw_polygon(fp, cols)
                var fa := hit * 0.7
                if heal_v > 0.0:
                    fa += heal_v * maxf(0.0, 1.0 - absf(cx - band) / 70.0) * 0.9
                if fa > 0.01:
                    draw_colored_polygon(fp, CFx.a(Color.WHITE, fa))


func _draw() -> void:
    var hf := _hp_show / hp_max
    var danger := hf < 0.25 and hp > 0.0
    var dp := 0.65 + 0.35 * sin(_time * 8.0) if danger else 1.0
    var hc: Color = CFx.DNG if danger else CFx.CY
    var ac := CFx.ARM
    draw_set_transform(Vector2(_shake * (randf() - 0.5) * 5.0, 0.0))
    var hx: float = _g["hx"]
    var hy: float = _g["hy"]
    var hw: float = _g["hw"]
    var hh: float = _g["hh"]
    var ax: float = _g["ax"]
    var ay: float = _g["ay"]
    var aw: float = _g["aw"]
    var ah: float = _g["ah"]

    CFx.glow_poly(self, CFx.frame_poly(hx, hy, hw, hh, 8.0), hc, 1.3, 0.8 + 0.2 * _hit)
    if _hit > 0.02:
        draw_polyline(CFx.frame_poly(hx, hy, hw, hh, 8.0), CFx.a(Color.WHITE, _hit), 2.0, true)
    CFx.glow_poly(self, CFx.frame_poly(ax, ay, aw, ah, 6.0), ac, 1.2, 0.75 + 0.25 * _ar_hit)
    if _ar_hit > 0.02:
        draw_polyline(CFx.frame_poly(ax, ay, aw, ah, 6.0), CFx.a(Color.WHITE, _ar_hit), 2.0, true)
    _cells(_g["H"], _hp_show, hp_max, _ghost, hc, dp, _hit, hx + _heal_p * hw, _heal)
    _cells(_g["A"], _ar_show, armor_max, _ar_ghost, ac, 1.0, _ar_hit, 0.0, 0.0)

    var mode := "full"
    var label := "FULL"
    if armor < armor_max - 0.01:
        if _ar_delay > 0.0:
            mode = "wait"
            label = ("BROKEN " if armor < 0.5 else "WAIT ") + "%.1fs" % _ar_delay
        else:
            mode = "charge"
            label = "RECHARGING"
    if mode == "wait":
        var p := 1.0 - _ar_delay / A_DELAY
        CFx.glow_line(self, Vector2(ax + 6.0, ay + ah + 3.0), Vector2(ax + 6.0 + (aw - 12.0) * p, ay + ah + 3.0), ac, 1.0, 0.7)
    elif mode == "charge":
        var ao: Dictionary = _g["A"]
        var ex: float = float(ao["x"]) + (_ar_show / armor_max) * (float(ao["w"]) - 4.0)
        var pu := 0.6 + 0.4 * sin(_time * 10.0)
        CFx.glow_line(self, Vector2(ex, ay - 1.0), Vector2(ex, ay + ah + 1.0), Color.WHITE, 1.6, pu)
        for k in 3:
            var px := ex + 4.0 + fposmod(_time * 70.0 + k * 28.0, 84.0)
            if px < ax + aw - 4.0:
                CFx.chevron(self, Vector2(px, ay + ah * 0.5), 0.0, 4.0, ac, 0.7 * (1.0 - (px - ex) / 90.0))
        var dl := fposmod(_time * 30.0, 7.0)
        var xx := ax + 6.0 - 7.0 + dl
        while xx < ax + aw - 6.0:
            draw_line(Vector2(maxf(xx, ax + 6.0), ay + ah + 3.0), Vector2(minf(xx + 2.0, ax + aw - 6.0), ay + ah + 3.0), CFx.a(ac, 0.8), 1.0, true)
            xx += 7.0

    for cx in [ax + 16.0, hx + hw - 20.0]:
        var y0 := hy + hh
        CFx.glow_poly(self, PackedVector2Array([Vector2(cx, y0), Vector2(cx, y0 + 3), Vector2(cx + 6, y0 + 9), Vector2(cx + 6, ay)]), CFx.CY, 1.0, 0.7)
        if _link >= 0.0:
            CFx.dot(self, Vector2(cx + 6.0, ay - (ay - y0) * _link), 2.4, CFx.HI, 1.0)

    var hc2 := Vector2(16.0, hy + 13.0)
    CFx.glow_poly(self, _hex(hc2, 14.0), hc, 1.4, (0.85 + _hit * 0.15) * dp)
    CFx.glow_line(self, hc2 + Vector2(0, -6), hc2 + Vector2(0, 6), hc, 2.0, dp)
    CFx.glow_line(self, hc2 + Vector2(-6, 0), hc2 + Vector2(6, 0), hc, 2.0, dp)
    var sc := Vector2(26.0, ay + 8.0)
    CFx.glow_poly(self, _hex(sc, 11.0), ac, 1.3, 0.85 + _ar_hit * 0.15)
    CFx.glow_poly(self, PackedVector2Array([sc + Vector2(0, -6), sc + Vector2(5, -4), sc + Vector2(5, 1), sc + Vector2(0, 6), sc + Vector2(-5, 1), sc + Vector2(-5, -4), sc + Vector2(0, -6)]), ac, 1.3, 0.9)

    var vt := str(roundi(_hp_num))
    var tx := hx + hw + 9.0
    CFx.text(self, _font, vt, Vector2(tx, hy + hh * 0.5), 20, CFx.DNG if danger else CFx.HI, 0.95)
    var tw := _font.get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
    CFx.text(self, _font, "HP", Vector2(tx + tw + 4.0, hy + hh * 0.5 + 4.0), 10, hc, 0.8)
    CFx.text(self, _font, "AR %d" % roundi(_ar_show), Vector2(ax + aw + 9.0, ay + 5.0), 12, Color(0.86, 0.96, 1.0), 0.95)
    CFx.text(self, _font, label, Vector2(ax + aw + 9.0, ay + 17.0), 9, Color.WHITE if mode == "charge" else ac, 0.5 if mode == "full" else (0.6 + 0.4 * sin(_time * 8.0) if mode == "charge" else 0.85))

    for p in _parts:
        var a := 1.0 - float(p["age"]) / float(p["life"])
        var v := Vector2(p["vx"], p["vy"])
        draw_line(Vector2(p["x"], p["y"]), Vector2(p["x"], p["y"]) - v * 0.035, CFx.a(p["c"], a), 1.6, true)
    for f in _floats:
        var a := 1.0 - float(f["age"])
        if f["k"] == "ar":
            CFx.text(self, _font, f["t"], Vector2(float(_g["A"]["x"]) + (_ar_show / armor_max) * (aw - 8.0), ay + ah + 12.0 + float(f["age"]) * 16.0), 13, Color(0.78, 0.94, 1.0), a, HORIZONTAL_ALIGNMENT_CENTER)
        else:
            var fc := Color(0.67, 1.0, 0.9) if f["k"] == "heal" else (CFx.DNG if danger else CFx.HI)
            CFx.text(self, _font, f["t"], Vector2(hx + 4.0 + (_hp_show / hp_max) * (hw - 8.0), hy - 4.0 - float(f["age"]) * 22.0), 15, fc, a, HORIZONTAL_ALIGNMENT_CENTER)


func _hex(c: Vector2, r: float) -> PackedVector2Array:
    var p := PackedVector2Array()
    for i in 7:
        var a := (i % 6) * PI / 3.0 + PI / 6.0
        p.append(c + Vector2(cos(a), sin(a)) * r)
    return p
