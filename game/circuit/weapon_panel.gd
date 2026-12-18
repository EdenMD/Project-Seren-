class_name WeaponPanel
extends Control
## Weapon status: gun silhouette, name (decode glitch on swap), rolling ammo, magazine pips.
## GameHUD owns the data; this node only displays it.

const GUNS_RAW := {
    "rifle": [-40, -2, -30, -6, -14, -6, -14, -10, 4, -10, 4, -6, 26, -6, 26, -4, 40, -4, 40, 0, 26, 0, 26, 2, 8, 2, 6, 12, 0, 12, 0, 2, -8, 2, -10, 8, -16, 8, -18, 2, -30, 4, -40, 4],
    "smg": [-30, -4, -18, -6, 8, -6, 8, -4, 26, -4, 26, 0, 8, 0, 8, 2, -2, 2, -3, 16, -9, 16, -10, 2, -16, 2, -18, 8, -24, 8, -24, 2, -30, 2],
    "sg": [-42, 0, -30, -5, -8, -4, 40, -4, 42, -2, 42, 0, 40, 1, 10, 1, 10, 4, -4, 4, -4, 1, -10, 2, -14, 8, -20, 8, -22, 2, -34, 4, -42, 4],
    "pistol": [-18, -8, 14, -8, 14, -2, 2, -2, 2, 0, -2, 0, -6, 14, -14, 14, -12, 0, -18, 0],
}
const SCR := "ABCDEF0123456789#/<>"

var weapons: Array = []
var index := 0
var prev := 0
var anim := 1.0
var reloading := false
var reload_prog := 0.0
var ammo_flash := 0.0
var last_shot := 0

var _guns := {}
var _time := 0.0
var _font: Font = ThemeDB.fallback_font
var _scrim: Control


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    CFx.additive(self)
    for k in GUNS_RAW:
        var raw: Array = GUNS_RAW[k]
        var pts := PackedVector2Array()
        for i in range(0, raw.size(), 2):
            pts.append(Vector2(raw[i], raw[i + 1]))
        _guns[k] = pts
    _scrim = Control.new()
    _scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _scrim.show_behind_parent = true
    add_child(_scrim)
    _scrim.draw.connect(func(): _scrim.draw_colored_polygon(CFx.frame_poly(0, 0, size.x, size.y, 12.0), Color(0.016, 0.055, 0.118, 0.55)))
    resized.connect(func(): _scrim.queue_redraw())


func swap_anim(new_index: int) -> void:
    prev = index
    index = new_index
    anim = 0.0


func shot_flash(idx: int) -> void:
    last_shot = idx
    ammo_flash = 1.0


func _process(delta: float) -> void:
    _time += delta
    anim = minf(1.0, anim + delta * 2.6)
    ammo_flash = maxf(0.0, ammo_flash - delta * 6.0)
    queue_redraw()


func _gun(k: String, p: Vector2, sc: float, c: Color, al: float) -> void:
    var src: PackedVector2Array = _guns[k]
    var pts := PackedVector2Array()
    for v in src:
        pts.append(p + v * sc)
    var cl := CFx.closed(pts)
    if al > 0.02 and Geometry2D.triangulate_polygon(pts).size() > 0:
        draw_colored_polygon(pts, CFx.a(c, al * 0.12))
    CFx.glow_poly(self, cl, c, 1.7, al)


func _draw() -> void:
    if weapons.is_empty():
        return
    var w: Dictionary = weapons[index]
    var pw: Dictionary = weapons[prev]
    var p := anim
    var e := 1.0 - pow(1.0 - p, 3.0)
    var hot := CFx.CY.lerp(CFx.HI, 1.0 - p)
    var sw := size.x
    var sh := size.y
    CFx.glow_poly(self, CFx.frame_poly(0, 0, sw, sh, 12.0), hot, 1.3, 0.85)
    CFx.glow_line(self, Vector2(8, sh - 4), Vector2(sw - 26, sh - 4), CFx.CY, 0.8, 0.3)

    var swapping := prev != index
    if p < 0.4 and swapping:
        _gun(pw["k"], Vector2(50.0 - (p / 0.4) * 40.0, 33.0), 0.85, CFx.CY, 1.0 - p / 0.4)
    else:
        _gun(w["k"], Vector2(50.0 + (1.0 - e) * 40.0 * (1.0 if swapping else 0.0), 33.0), 0.85, hot, minf(1.0, (p - 0.3) / 0.4 + 0.001))

    var nm := ""
    var name_s: String = w["n"]
    var rv := int(floor(clampf(p * 1.7, 0.0, 1.0) * name_s.length()))
    for i in name_s.length():
        var ch := name_s[i]
        nm += ch if (i < rv or ch == " " or ch == "-") else SCR[(i * 7 + int(_time * 25.0) * 3) % SCR.length()]
    CFx.text(self, _font, nm, Vector2(100, 14), 11, Color(0.78, 0.94, 1.0), 0.95)

    var mag: int = w["mag"]
    var cur: int = w["cur"]
    var res: int = w["res"]
    var empty := cur == 0 and not reloading
    var shown := cur + (int(floor(reload_prog * minf(mag - cur, res))) if reloading else 0)
    var low := shown <= mag * 0.25
    var ac := CFx.DNG.lerp(Color.WHITE, 0.5 + 0.5 * sin(_time * 7.0)) if empty else (CFx.DNG if low else Color(0.92, 0.988, 1.0))
    CFx.text(self, _font, str(shown), Vector2(100, 37), 24, ac, 1.0)
    var aw := _font.get_string_size(str(shown), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
    CFx.text(self, _font, "/ %d" % res, Vector2(100.0 + aw + 6.0, 41), 12, CFx.CY, 0.85)
    if empty:
        CFx.text(self, _font, "EMPTY", Vector2(100.0 + aw + 52.0, 27), 9, CFx.DNG, 0.5 + 0.5 * sin(_time * 7.0))

    var avail := sw - 100.0 - 56.0
    var step := avail / mag
    var pwid := maxf(2.0, step - 1.6)
    var py := sh - 12.0
    for i in mag:
        var x := 100.0 + i * step
        var poly := CFx.skew_poly(x, py, pwid, 5.0, 1.5)
        if i < shown:
            draw_colored_polygon(poly, CFx.a(CFx.DNG if low else CFx.CY, 0.9))
        else:
            draw_polyline(CFx.closed(poly), CFx.a(CFx.CY, 0.25), 0.8, true)
            if i == last_shot and ammo_flash > 0.02:
                draw_colored_polygon(poly, CFx.a(Color.WHITE, ammo_flash))
