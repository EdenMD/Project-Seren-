extends Control
## Touch HUD for first person: left = move stick, right = look drag,
## JUMP + FIRE buttons on the right edge, crosshair in the middle.

const STICK_RADIUS := 110.0
const JUMP_RADIUS := 80.0
const FIRE_RADIUS := 80.0
const ART := "res://art/hud/"

var _tex := {}
var _hit_a := 0.0
var _hit_tex: Texture2D = null
var _dmg_a := 0.0

var move := Vector2.ZERO
var look_delta := Vector2.ZERO
var jump_held := false
var fire_held := false
var jump_tapped := false   # set on press, cleared by the game (never missed, even at low fps)
var fire_tapped := false

var _stick_id := -1
var _stick_center := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _jump_id := -1
var _fire_id := -1
var _look_id := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(queue_redraw)


# Our own size is 0x0 under a CanvasLayer, so always use the viewport.
func _vp() -> Vector2:
	return get_viewport_rect().size


func _jump_center() -> Vector2:
	var v := _vp()
	return Vector2(v.x - 170.0, v.y - 170.0)


func _fire_center() -> Vector2:
	var v := _vp()
	return Vector2(v.x - 170.0, v.y - 380.0)


func _stick_home() -> Vector2:
	return Vector2(200.0, _vp().y - 190.0)


func _t(n: String) -> Texture2D:
	if not _tex.has(n):
		var p := ART + n + ".webp"
		_tex[n] = load(p) if ResourceLoader.exists(p) else null
	return _tex[n]


func show_hitmarker() -> void:
	var n := randi() % 4
	_hit_tex = _t("hud_hitmarker" if n == 0 else "hud_hitmarker_%02d" % (n + 1))
	_hit_a = 1.0
	create_tween().tween_method(_set_hit, 1.0, 0.0, 0.25)


func _set_hit(v: float) -> void:
	_hit_a = v
	queue_redraw()


func damage_flash() -> void:
	_dmg_a = 0.85
	create_tween().tween_method(_set_dmg, 0.85, 0.0, 0.7)


func _set_dmg(v: float) -> void:
	_dmg_a = v
	queue_redraw()


func _in_pause_zone(pos: Vector2) -> bool:
	return pos.x > _vp().x - 130.0 and pos.y < 120.0


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed and _in_pause_zone(pos):
			return
		if event.pressed:
			if _jump_id == -1 and pos.distance_to(_jump_center()) < JUMP_RADIUS + 25.0:
				_jump_id = event.index
				jump_held = true
				jump_tapped = true
			elif _fire_id == -1 and pos.distance_to(_fire_center()) < FIRE_RADIUS + 25.0:
				_fire_id = event.index
				fire_held = true
				fire_tapped = true
			elif _stick_id == -1 and pos.x < _vp().x * 0.4:
				_stick_id = event.index
				_stick_center = pos
				_stick_pos = pos
				move = Vector2.ZERO
			elif _look_id == -1 and pos.x >= _vp().x * 0.4:
				_look_id = event.index
		else:
			if event.index == _jump_id:
				_jump_id = -1
				jump_held = false
			elif event.index == _fire_id:
				_fire_id = -1
				fire_held = false
			elif event.index == _stick_id:
				_stick_id = -1
				move = Vector2.ZERO
			elif event.index == _look_id:
				_look_id = -1
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _stick_id:
			var off: Vector2 = (event.position - _stick_center).limit_length(STICK_RADIUS)
			_stick_pos = _stick_center + off
			move = off / STICK_RADIUS
			queue_redraw()
		elif event.index == _look_id:
			look_delta += event.relative


func _img(n: String, center: Vector2, diameter: float, tint: Color = Color.WHITE) -> bool:
	var t := _t(n)
	if t == null:
		return false
	draw_texture_rect(t, Rect2(center - Vector2(diameter, diameter) / 2.0, Vector2(diameter, diameter)), false, tint)
	return true


func _draw() -> void:
	if _dmg_a > 0.01:
		var vt := _t("hud_damage_vignette")
		if vt != null:
			draw_texture_rect(vt, Rect2(Vector2.ZERO, _vp()), false, Color(1, 1, 1, _dmg_a))
	var c := _stick_center if _stick_id != -1 else _stick_home()
	var k := _stick_pos if _stick_id != -1 else c
	if not _img("hud_stick_base", c, STICK_RADIUS * 2.2, Color(1, 1, 1, 0.8)):
		draw_circle(c, STICK_RADIUS, Color(0, 0, 0, 0.12))
		draw_arc(c, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 3.0)
	if not _img("hud_stick_knob", k, 108.0, Color(1, 1, 1, 0.95)):
		draw_circle(k, 46.0, Color(1, 1, 1, 0.45))

	var j := _jump_center()
	var jd := JUMP_RADIUS * 2.0 * (0.92 if jump_held else 1.0)
	if not _img("hud_btn_jump", j, jd, Color(1, 1, 1, 1.0 if jump_held else 0.9)):
		draw_circle(j, JUMP_RADIUS, Color(0.2, 0.4, 0.9, 0.5))
		draw_string(ThemeDB.fallback_font, Vector2(j.x - 80.0, j.y + 10.0), "JUMP", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 28, Color.WHITE)

	var f := _fire_center()
	var fd := FIRE_RADIUS * 2.0 * (0.92 if fire_held else 1.0)
	if not _img("hud_btn_fire", f, fd, Color(1, 1, 1, 1.0 if fire_held else 0.9)):
		draw_circle(f, FIRE_RADIUS, Color(0.9, 0.2, 0.2, 0.5))
		draw_string(ThemeDB.fallback_font, Vector2(f.x - 80.0, f.y + 10.0), "FIRE", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 28, Color.WHITE)

	var m := _vp() / 2.0
	if not _img("hud_crosshair", m, 64.0, Color(1, 1, 1, 0.9)):
		draw_line(m + Vector2(-14, 0), m + Vector2(-5, 0), Color(1, 1, 1, 0.9), 2.0)
		draw_line(m + Vector2(5, 0), m + Vector2(14, 0), Color(1, 1, 1, 0.9), 2.0)
		draw_line(m + Vector2(0, -14), m + Vector2(0, -5), Color(1, 1, 1, 0.9), 2.0)
		draw_line(m + Vector2(0, 5), m + Vector2(0, 14), Color(1, 1, 1, 0.9), 2.0)
	if _hit_a > 0.01 and _hit_tex != null:
		draw_texture_rect(_hit_tex, Rect2(m - Vector2(44, 44), Vector2(88, 88)), false, Color(1, 1, 1, _hit_a))
