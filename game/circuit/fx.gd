class_name CFx
extends RefCounted
## Shared drawing helpers for the circuit HUD style (glow lines, arcs, dots, text).
## Every drawing Control uses ADD blending (CFx.additive) so glows stack like the HTML version.

const CY := Color(0.31, 0.847, 1.0)
const ICE := Color(0.745, 0.941, 1.0)
const HI := Color(0.92, 0.988, 1.0)
const ARM := Color(0.745, 0.92, 1.0)
const DNG := Color(1.0, 0.376, 0.44)

## Accent colours of the CONTROLS (move pad + buttons): the player can recolour them (Settings > Interface).
## Health / armor / weapon panel keep CY / ICE / HI above - their colours will come from rank + owned assets.
static var ACC := CY
static var ACC_ICE := ICE
static var ACC_HI := HI

static var _tex: GradientTexture2D


static func glow_tex() -> GradientTexture2D:
    if _tex == null:
        var g := Gradient.new()
        g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
        g.offsets = PackedFloat32Array([0.0, 1.0])
        _tex = GradientTexture2D.new()
        _tex.gradient = g
        _tex.fill = GradientTexture2D.FILL_RADIAL
        _tex.fill_from = Vector2(0.5, 0.5)
        _tex.fill_to = Vector2(1.0, 0.5)
        _tex.width = 128
        _tex.height = 128
    return _tex


static func ease_k(rate: float, delta: float) -> float:
    return 1.0 - pow(1.0 - rate, delta * 60.0)


static func set_accent(c: Color) -> void:
    ACC = c
    ACC_ICE = c.lerp(Color.WHITE, 0.62)
    ACC_HI = c.lerp(Color.WHITE, 0.9)


static func amix(m: float) -> Color:
    return ACC.lerp(ACC_ICE, clampf(m, 0.0, 1.0))


static func mix(m: float) -> Color:
    return CY.lerp(ICE, clampf(m, 0.0, 1.0))


static func a(c: Color, al: float) -> Color:
    return Color(c.r, c.g, c.b, clampf(al, 0.0, 1.0))


static func additive(n: CanvasItem) -> void:
    var m := CanvasItemMaterial.new()
    m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
    n.material = m


static func disc(ci: CanvasItem, p: Vector2, r: float, c: Color) -> void:
    ci.draw_texture_rect(glow_tex(), Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, c)


static func glow_poly(ci: CanvasItem, pts: PackedVector2Array, c: Color, w: float, al: float) -> void:
    if pts.size() < 2:
        return
    ci.draw_polyline(pts, a(c, al * 0.16), w * 3.6, true)
    ci.draw_polyline(pts, a(c, al), w, true)


static func glow_line(ci: CanvasItem, p0: Vector2, p1: Vector2, c: Color, w: float, al: float) -> void:
    ci.draw_line(p0, p1, a(c, al * 0.16), w * 3.6, true)
    ci.draw_line(p0, p1, a(c, al), w, true)


static func glow_arc(ci: CanvasItem, ctr: Vector2, r: float, a0: float, a1: float, c: Color, w: float, al: float) -> void:
    var n := maxi(6, int(absf(a1 - a0) * r / 3.0))
    ci.draw_arc(ctr, r, a0, a1, n, a(c, al * 0.16), w * 3.6, true)
    ci.draw_arc(ctr, r, a0, a1, n, a(c, al), w, true)


static func glow_circle(ci: CanvasItem, ctr: Vector2, r: float, c: Color, w: float, al: float) -> void:
    glow_arc(ci, ctr, r, 0.0, TAU, c, w, al)


static func dot(ci: CanvasItem, p: Vector2, r: float, c: Color, al: float) -> void:
    disc(ci, p, r * 4.0, a(c, al * 0.55))
    ci.draw_circle(p, r, a(c, al))


static func chevron(ci: CanvasItem, p: Vector2, ang: float, sz: float, c: Color, al: float) -> void:
    var pts := PackedVector2Array([Vector2(-sz, -sz * 0.8), Vector2.ZERO, Vector2(-sz, sz * 0.8)])
    for i in pts.size():
        pts[i] = p + pts[i].rotated(ang)
    glow_poly(ci, pts, c, 2.0, al)


static func seg_arcs(ci: CanvasItem, ctr: Vector2, r: float, n: int, gap: float, off: float, w: float, c: Color, al: float) -> void:
    var seg := TAU / n
    for i in n:
        glow_arc(ci, ctr, r, off + i * seg + gap * 0.5, off + (i + 1) * seg - gap * 0.5, c, w, al)


static func dashed_arc(ci: CanvasItem, ctr: Vector2, r: float, rot: float, pattern: Array, c: Color, w: float, al: float) -> void:
    var total := TAU * r
    var pos := 0.0
    var i := 0
    while pos < total:
        var ln: float = pattern[i % pattern.size()]
        if i % 2 == 0:
            glow_arc(ci, ctr, r, rot + pos / r, rot + minf(pos + ln, total) / r, c, w, al)
        pos += ln
        i += 1


static func dens(p: Array, step: float) -> PackedVector2Array:
    var o := PackedVector2Array([p[0]])
    for i in range(1, p.size()):
        var pa: Vector2 = p[i - 1]
        var pb: Vector2 = p[i]
        var n := maxi(1, ceili(pa.distance_to(pb) / step))
        for k in range(1, n + 1):
            o.append(pa.lerp(pb, float(k) / n))
    return o


static func cum_len(pts: PackedVector2Array) -> PackedFloat32Array:
    var c := PackedFloat32Array()
    c.resize(pts.size())
    var s := 0.0
    for i in pts.size():
        if i > 0:
            s += pts[i].distance_to(pts[i - 1])
        c[i] = s
    return c


static func sub_poly(pts: PackedVector2Array, cum: PackedFloat32Array, s0: float, s1: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    var total: float = cum[cum.size() - 1]
    if s1 <= 0.0 or s0 >= total:
        return out
    s0 = maxf(s0, 0.0)
    s1 = minf(s1, total)
    for i in range(1, pts.size()):
        if cum[i] < s0:
            continue
        if cum[i - 1] > s1:
            break
        var seg: float = cum[i] - cum[i - 1]
        if seg <= 0.0001:
            continue
        var pa := pts[i - 1].lerp(pts[i], clampf((s0 - cum[i - 1]) / seg, 0.0, 1.0))
        var pb := pts[i - 1].lerp(pts[i], clampf((s1 - cum[i - 1]) / seg, 0.0, 1.0))
        if out.is_empty():
            out.append(pa)
        out.append(pb)
    return out


## Bright pulses travelling along a polyline (replaces canvas setLineDash animation).
static func pulses(ci: CanvasItem, pts: PackedVector2Array, cum: PackedFloat32Array, offset: float, period: float, plen: float, c: Color, w: float, al: float) -> void:
    var total: float = cum[cum.size() - 1]
    var s := fposmod(-offset, period)
    while s < total:
        var seg := sub_poly(pts, cum, s, s + plen)
        if seg.size() >= 2:
            ci.draw_polyline(seg, a(c, al), w, true)
        s += period


static func text(ci: CanvasItem, font: Font, s: String, pos: Vector2, size: int, c: Color, al: float, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    var wdt := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
    var p := pos + Vector2(0.0, size * 0.36)
    if align == HORIZONTAL_ALIGNMENT_CENTER:
        p.x -= wdt * 0.5
    elif align == HORIZONTAL_ALIGNMENT_RIGHT:
        p.x -= wdt
    ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, a(c, al * 0.28))
    ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, a(c, al))


static func frame_poly(x: float, y: float, w: float, h: float, cut: float) -> PackedVector2Array:
    return PackedVector2Array([
        Vector2(x + cut, y), Vector2(x + w, y), Vector2(x + w, y + h - cut),
        Vector2(x + w - cut, y + h), Vector2(x, y + h), Vector2(x, y + cut), Vector2(x + cut, y)])


static func skew_poly(x: float, y: float, w: float, h: float, sk: float) -> PackedVector2Array:
    if sk >= 0.0:
        return PackedVector2Array([Vector2(x + sk, y), Vector2(x + w + sk, y), Vector2(x + w, y + h), Vector2(x, y + h)])
    return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w - sk, y + h), Vector2(x - sk, y + h)])


static func clip_x(poly: PackedVector2Array, xmax: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    for i in poly.size():
        var pa := poly[i]
        var pb := poly[(i + 1) % poly.size()]
        var ain := pa.x <= xmax
        var bin := pb.x <= xmax
        if ain:
            out.append(pa)
        if ain != bin:
            out.append(pa.lerp(pb, (xmax - pa.x) / (pb.x - pa.x)))
    return out


static func closed(poly: PackedVector2Array) -> PackedVector2Array:
    var o := poly.duplicate()
    o.append(poly[0])
    return o
