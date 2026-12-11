extends Node
## Autoload "Nav": scene switching with a fade, a back stack, and the Android Back button.
## A screen can define  func on_back() -> bool  and return true if it handled Back itself.

var stack: Array[String] = []
var current := ""
var _layer: CanvasLayer
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.04, 0.08, 1.0)
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)


func register(path: String) -> void:
	current = path


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		print("SEREN: nav back-request")
		back()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		back()


func go(path: String) -> void:
	if _busy:
		return
	_busy = true
	if current != "":
		stack.append(current)
	await _change(path)
	_busy = false


func go_root(path: String) -> void:
	if _busy:
		return
	_busy = true
	stack.clear()
	await _change(path)
	_busy = false


func replace(path: String) -> void:
	if _busy:
		return
	_busy = true
	await _change(path)
	_busy = false


func back() -> void:
	if _busy:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("on_back"):
		if scene.on_back():
			return
	if stack.is_empty():
		return
	_busy = true
	var prev: String = stack.pop_back()
	await _change(prev)
	_busy = false


func _change(path: String) -> void:
	get_tree().paused = false
	Audio.play("whoosh", -8.0)
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.16)
	await tw.finished
	current = path
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade, "modulate:a", 0.0, 0.22)
	await tw2.finished
