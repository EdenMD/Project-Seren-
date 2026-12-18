class_name UtilityMenu
extends Control
## Modal shop: buy grenades / health packs, use a health pack.
## GameHUD feeds numbers via refresh() and listens to the signals.

signal buy_grenade
signal buy_pack
signal use_pack
signal closed

const PW := 400.0
const PH := 232.0
const COST_G := 50
const COST_P := 80

var _open := false
var _dim: ColorRect
var _panel: Control
var _rows: Array = []
var _credits: Label
var _o_g: Label
var _o_p: Label
var _b_g: Button
var _b_p: Button
var _u_p: Button
var _sweep := 0.0
var _flash := {}


func is_open() -> bool:
    return _open


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    visible = false
    mouse_filter = Control.MOUSE_FILTER_STOP
    _dim = ColorRect.new()
    _dim.color = Color(0.008, 0.03, 0.07, 0.6)
    _dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _dim.gui_input.connect(_on_dim_input)
    add_child(_dim)
    _panel = Control.new()
    _panel.size = Vector2(PW, PH)
    _panel.pivot_offset = _panel.size * 0.5
    add_child(_panel)
    _panel.draw.connect(_draw_panel)
    resized.connect(_center)

    var title := _label("UTILITY", 16, CFx.CY)
    title.position = Vector2(16, 14)
    _panel.add_child(title)
    _credits = _label("CR 300", 15, Color(0.92, 0.988, 1.0))
    _credits.position = Vector2(PW - 130, 14)
    _credits.size = Vector2(84, 20)
    _credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _panel.add_child(_credits)
    var x := _button("X", Vector2(PW - 40, 10), Vector2(28, 28))
    x.pressed.connect(close)
    _panel.add_child(x)

    _rows.append(_make_row(52.0, "GRENADE", "grenade"))
    _rows.append(_make_row(52.0 + 82.0, "HEALTH PACK", "pack"))
    _center()


func set_ui_scale(k: float) -> void:
    if _panel:
        _panel.scale = Vector2(k, k)


func _center() -> void:
    if _panel:
        _panel.position = (size - _panel.size) * 0.5


func _label(txt: String, sz: int, col: Color) -> Label:
    var l := Label.new()
    l.text = txt
    l.add_theme_font_size_override("font_size", sz)
    l.add_theme_color_override("font_color", col)
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l


func _style(bg: Color, border: Color) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = border
    s.set_border_width_all(1)
    s.set_corner_radius_all(0)
    s.content_margin_left = 10
    s.content_margin_right = 10
    return s


func _button(txt: String, pos: Vector2, sz: Vector2) -> Button:
    var b := Button.new()
    b.text = txt
    b.position = pos
    b.size = sz
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 13)
    b.add_theme_color_override("font_color", Color(0.86, 0.97, 1.0))
    b.add_theme_color_override("font_disabled_color", Color(0.5, 0.65, 0.75, 0.5))
    b.add_theme_stylebox_override("normal", _style(Color(0.02, 0.09, 0.18, 0.7), Color(0.31, 0.85, 1.0, 0.7)))
    b.add_theme_stylebox_override("hover", _style(Color(0.04, 0.16, 0.3, 0.9), Color(0.6, 0.95, 1.0, 0.95)))
    b.add_theme_stylebox_override("pressed", _style(Color(0.2, 0.55, 0.7, 0.8), Color.WHITE))
    b.add_theme_stylebox_override("disabled", _style(Color(0.02, 0.06, 0.1, 0.5), Color(0.31, 0.85, 1.0, 0.2)))
    return b


func _make_row(y: float, title: String, kind: String) -> Control:
    var row := Control.new()
    row.position = Vector2(14, y)
    row.size = Vector2(PW - 28, 70)
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _panel.add_child(row)
    row.draw.connect(_draw_row.bind(row, kind))
    var nm := _label(title, 14, Color(0.92, 0.988, 1.0))
    nm.position = Vector2(52, 10)
    row.add_child(nm)
    var sub := _label("", 11, Color(0.5, 0.7, 0.85))
    sub.position = Vector2(52, 32)
    row.add_child(sub)
    if kind == "grenade":
        _o_g = sub
        _b_g = _button("BUY %d" % COST_G, Vector2(row.size.x - 92, 18), Vector2(92, 34))
        _b_g.pressed.connect(func(): buy_grenade.emit(); _flash_row(row))
        row.add_child(_b_g)
    else:
        _o_p = sub
        _b_p = _button("BUY %d" % COST_P, Vector2(row.size.x - 184, 18), Vector2(86, 34))
        _b_p.pressed.connect(func(): buy_pack.emit(); _flash_row(row))
        row.add_child(_b_p)
        _u_p = _button("USE", Vector2(row.size.x - 92, 18), Vector2(92, 34))
        _u_p.pressed.connect(func(): use_pack.emit(); _flash_row(row))
        row.add_child(_u_p)
    return row


func _flash_row(row: Control) -> void:
    _flash[row] = 1.0


func refresh(credits: int, grenades: int, packs: int, hp_full: bool) -> void:
    if _credits == null:
        return
    _credits.text = "CR %d" % credits
    _o_g.text = "Owned %d" % grenades
    _o_p.text = "Owned %d  /  heals 40" % packs
    _b_g.disabled = credits < COST_G
    _b_p.disabled = credits < COST_P
    _u_p.disabled = packs < 1 or hp_full


func _on_dim_input(e: InputEvent) -> void:
    if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
        close()


func open() -> void:
    if _open:
        return
    _open = true
    visible = true
    _panel.scale = Vector2(0.92, 0.92)
    _panel.modulate.a = 0.0
    _dim.modulate.a = 0.0
    _sweep = 0.0
    var tw := create_tween().set_parallel(true)
    tw.tween_property(_dim, "modulate:a", 1.0, 0.25)
    tw.tween_property(_panel, "modulate:a", 1.0, 0.22)
    tw.tween_property(_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tw.tween_property(self, "_sweep", 1.0, 0.9).set_delay(0.1)
    for i in _rows.size():
        var r: Control = _rows[i]
        r.modulate.a = 0.0
        r.position.x = 32.0
        tw.tween_property(r, "modulate:a", 1.0, 0.3).set_delay(0.15 + i * 0.08)
        tw.tween_property(r, "position:x", 14.0, 0.3).set_delay(0.15 + i * 0.08)


func close() -> void:
    if not _open:
        return
    _open = false
    var tw := create_tween().set_parallel(true)
    tw.tween_property(_dim, "modulate:a", 0.0, 0.18)
    tw.tween_property(_panel, "modulate:a", 0.0, 0.18)
    tw.chain().tween_callback(func(): visible = _open)
    closed.emit()


func toggle() -> void:
    if _open:
        close()
    else:
        open()


func _process(delta: float) -> void:
    if not visible:
        return
    for r in _flash.keys():
        _flash[r] = maxf(0.0, float(_flash[r]) - delta * 2.2)
        r.queue_redraw()
    _panel.queue_redraw()


func _draw_panel() -> void:
    var poly := CFx.frame_poly(0, 0, PW, PH, 16.0)
    _panel.draw_colored_polygon(poly.slice(0, poly.size() - 1), Color(0.03, 0.1, 0.19, 0.96))
    if _sweep > 0.0 and _sweep < 1.0:
        var y := _sweep * PH
        _panel.draw_rect(Rect2(2, y - 12, PW - 4, 24), Color(0.47, 0.9, 1.0, 0.18 * (1.0 - _sweep)))
    for k in 3:
        _panel.draw_polyline(poly, Color(0.31, 0.85, 1.0, [0.07, 0.16, 0.9][k]), [9.0, 4.0, 1.2][k], true)
    _panel.draw_dashed_line(Vector2(14, 46), Vector2(PW - 14, 46), Color(0.31, 0.85, 1.0, 0.4), 1.0, 4.0)


func _draw_row(row: Control, kind: String) -> void:
    var f: float = float(_flash.get(row, 0.0))
    if f > 0.01:
        row.draw_rect(Rect2(Vector2.ZERO, row.size), Color(0.67, 0.98, 1.0, 0.3 * f))
    row.draw_line(Vector2(0, row.size.y), Vector2(row.size.x, row.size.y), Color(0.31, 0.85, 1.0, 0.15), 1.0)
    var c := Color(0.31, 0.85, 1.0)
    var o := Vector2(24, 35)
    if kind == "grenade":
        row.draw_arc(o + Vector2(0, 5), 11.0, 0, TAU, 32, c, 2.0, true)
        row.draw_polyline(PackedVector2Array([o + Vector2(-5, -6), o + Vector2(-5, -10), o + Vector2(5, -10), o + Vector2(5, -6)]), c, 2.0, true)
        row.draw_arc(o + Vector2(-9, -12), 3.0, 0, TAU, 16, c, 1.5, true)
    else:
        var r := Rect2(o + Vector2(-14, -9), Vector2(28, 20))
        row.draw_polyline(CFx.closed(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)])), c, 2.0, true)
        row.draw_polyline(PackedVector2Array([o + Vector2(-5, -9), o + Vector2(-5, -13), o + Vector2(5, -13), o + Vector2(5, -9)]), c, 2.0, true)
        row.draw_line(o + Vector2(0, -5), o + Vector2(0, 7), c, 2.0, true)
        row.draw_line(o + Vector2(-6, 1), o + Vector2(6, 1), c, 2.0, true)
