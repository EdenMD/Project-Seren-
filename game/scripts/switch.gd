extends Control
## Toggle switch (pill + sliding knob).   signal toggled(on)

signal toggled(on: bool)
var on := false
var _knob := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(112, 58)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_knob = 1.0 if on else 0.0


func set_on(v: bool, emit: bool = false) -> void:
	on = v
	var tw := create_tween()
	tw.tween_method(_set_knob, _knob, 1.0 if on else 0.0, 0.14)
	if emit:
		toggled.emit(on)


func _set_knob(v: float) -> void:
	_knob = v
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Audio.play("ui_click")
		set_on(not on, true)
		accept_event()


func _draw() -> void:
	var h := size.y
	var track := StyleBoxFlat.new()
	track.set_corner_radius_all(int(h / 2.0))
	track.bg_color = Color(0.1, 0.17, 0.28, 0.95).lerp(Color(0.12, 0.72, 0.88, 0.95), _knob)
	track.border_color = Color(0.22, 0.91, 1.0, 0.35 + 0.55 * _knob)
	track.set_border_width_all(2)
	track.shadow_color = Color(0.22, 0.91, 1.0, 0.35 * _knob)
	track.shadow_size = 8
	draw_style_box(track, Rect2(Vector2.ZERO, size))
	var kx := lerpf(h / 2.0, size.x - h / 2.0, _knob)
	draw_circle(Vector2(kx, h / 2.0), h / 2.0 - 7.0, Color(0.92, 0.98, 1.0))
