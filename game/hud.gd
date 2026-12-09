extends Control
## Touch HUD for first person: left = move stick, right = look drag,
## JUMP + FIRE buttons on the right edge, crosshair in the middle.

const STICK_RADIUS := 110.0
const JUMP_RADIUS := 80.0
const FIRE_RADIUS := 80.0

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


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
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


func _draw() -> void:
	var c := _stick_center if _stick_id != -1 else _stick_home()
	var k := _stick_pos if _stick_id != -1 else c
	draw_circle(c, STICK_RADIUS, Color(0, 0, 0, 0.12))
	draw_arc(c, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 3.0)
	draw_circle(k, 46.0, Color(1, 1, 1, 0.45))

	var font := ThemeDB.fallback_font
	var j := _jump_center()
	draw_circle(j, JUMP_RADIUS, Color(0.2, 0.4, 0.9, 0.6 if jump_held else 0.35))
	draw_arc(j, JUMP_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.6), 3.0)
	draw_string(font, Vector2(j.x - 80.0, j.y + 10.0), "JUMP", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 28, Color.WHITE)

	var f := _fire_center()
	draw_circle(f, FIRE_RADIUS, Color(0.9, 0.2, 0.2, 0.65 if fire_held else 0.35))
	draw_arc(f, FIRE_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.6), 3.0)
	draw_string(font, Vector2(f.x - 80.0, f.y + 10.0), "FIRE", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 28, Color.WHITE)

	# Crosshair
	var m := _vp() / 2.0
	draw_line(m + Vector2(-14, 0), m + Vector2(-5, 0), Color(1, 1, 1, 0.9), 2.0)
	draw_line(m + Vector2(5, 0), m + Vector2(14, 0), Color(1, 1, 1, 0.9), 2.0)
	draw_line(m + Vector2(0, -14), m + Vector2(0, -5), Color(1, 1, 1, 0.9), 2.0)
	draw_line(m + Vector2(0, 5), m + Vector2(0, 14), Color(1, 1, 1, 0.9), 2.0)
	draw_circle(m, 1.5, Color(1, 0.3, 0.3, 0.9))
