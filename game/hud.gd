extends Control
## On-screen floating joystick (left side) and JUMP button (right side).

const STICK_RADIUS := 110.0
const JUMP_RADIUS := 90.0

var move := Vector2.ZERO
var jump_held := false

var _stick_id := -1
var _stick_center := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _jump_id := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(queue_redraw)


# Our own size is 0x0 when parented to a CanvasLayer, so always use the viewport.
func _vp() -> Vector2:
	return get_viewport_rect().size


func _jump_center() -> Vector2:
	var v := _vp()
	return Vector2(v.x - 170.0, v.y - 170.0)


func _stick_home() -> Vector2:
	return Vector2(200.0, _vp().y - 190.0)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _jump_id == -1 and event.position.distance_to(_jump_center()) < JUMP_RADIUS + 30.0:
				_jump_id = event.index
				jump_held = true
			elif _stick_id == -1 and event.position.x < _vp().x * 0.6:
				_stick_id = event.index
				_stick_center = event.position
				_stick_pos = event.position
				move = Vector2.ZERO
		else:
			if event.index == _jump_id:
				_jump_id = -1
				jump_held = false
			elif event.index == _stick_id:
				_stick_id = -1
				move = Vector2.ZERO
		queue_redraw()
	elif event is InputEventScreenDrag and event.index == _stick_id:
		var off: Vector2 = (event.position - _stick_center).limit_length(STICK_RADIUS)
		_stick_pos = _stick_center + off
		move = off / STICK_RADIUS
		queue_redraw()


func _draw() -> void:
	var c := _stick_center if _stick_id != -1 else _stick_home()
	var k := _stick_pos if _stick_id != -1 else c
	draw_circle(c, STICK_RADIUS, Color(0, 0, 0, 0.10))
	draw_arc(c, STICK_RADIUS, 0.0, TAU, 48, Color(0, 0, 0, 0.35), 3.0)
	draw_circle(k, 46.0, Color(0, 0, 0, 0.35))

	var j := _jump_center()
	draw_circle(j, JUMP_RADIUS, Color(0.2, 0.4, 0.9, 0.65 if jump_held else 0.35))
	draw_arc(j, JUMP_RADIUS, 0.0, TAU, 48, Color(0.1, 0.2, 0.6, 0.6), 3.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(j.x - 90.0, j.y + 10.0), "JUMP",
		HORIZONTAL_ALIGNMENT_CENTER, 180.0, 30, Color.BLACK)
