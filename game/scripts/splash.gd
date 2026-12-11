extends "res://scripts/screen.gd"
## Splash: studio logo -> game logo -> loading bar -> main menu. Tap to skip (after a moment).

var _skip := false
var _studio: TextureRect
var _game: TextureRect
var _bar_fill: ColorRect
var _age := 0.0


func _init() -> void:
	screen_name = "splash"
	bg_path = "bg/bg_splash.webp"
	bg_dim = 0.0


func build() -> void:
	_studio = _logo("logo/logo_studio.webp", 0.34, 620.0)
	_game = _logo("logo/logo_game.webp", 0.52, 900.0)
	_studio.modulate.a = 0.0
	_game.modulate.a = 0.0
	# thin loading bar
	var vp := get_viewport_rect().size
	var bw := minf(vp.x * 0.3, 440.0)
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.12)
	track.anchor_left = 0.5
	track.anchor_right = 0.5
	track.anchor_top = 0.9
	track.anchor_bottom = 0.9
	track.offset_left = -bw / 2.0
	track.offset_right = bw / 2.0
	track.offset_top = -3
	track.offset_bottom = 3
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(track)
	_bar_fill = ColorRect.new()
	_bar_fill.color = UI.CYAN
	_bar_fill.size = Vector2(0, 6)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_bar_fill)
	track.modulate.a = 0.0
	set_meta("track", track)
	set_meta("bw", bw)
	ResourceLoader.load_threaded_request("res://scenes/menu.tscn")
	_run()


func _logo(path: String, width_frac: float, max_w: float) -> TextureRect:
	var t := UI.tex(path)
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := get_viewport_rect().size
	var w := minf(vp.x * width_frac, max_w)
	var h := w * 0.5
	if t != null:
		h = w * float(t.get_height()) / float(t.get_width())
	r.anchor_left = 0.5
	r.anchor_right = 0.5
	r.anchor_top = 0.47
	r.anchor_bottom = 0.47
	r.offset_left = -w / 2.0
	r.offset_right = w / 2.0
	r.offset_top = -h / 2.0
	r.offset_bottom = h / 2.0
	r.pivot_offset = Vector2(w / 2.0, h / 2.0)
	add_child(r)
	return r


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec and not _skip:
		await get_tree().process_frame
		t += get_process_delta_time()


func _run() -> void:
	await _wait(0.35)
	var tw := create_tween()
	tw.tween_property(_studio, "modulate:a", 1.0, 0.7)
	await _wait(1.9)
	var tw2 := create_tween()
	tw2.tween_property(_studio, "modulate:a", 0.0, 0.45)
	await _wait(0.5)
	_skip = false
	Audio.play("splash_hit")
	_game.scale = Vector2(0.93, 0.93)
	var tw3 := create_tween().set_parallel(true)
	tw3.tween_property(_game, "modulate:a", 1.0, 0.9)
	tw3.tween_property(_game, "scale", Vector2.ONE, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var track: ColorRect = get_meta("track")
	var bw: float = get_meta("bw")
	var tw4 := create_tween()
	tw4.tween_property(track, "modulate:a", 1.0, 0.4)
	var fill := create_tween()
	fill.tween_property(_bar_fill, "size:x", bw, 2.2)
	await _wait(2.4)
	Nav.go_root("res://scenes/menu.tscn")


func _input(event: InputEvent) -> void:
	_age += 0.0
	if event is InputEventScreenTouch and event.pressed:
		_skip = true
	elif event is InputEventMouseButton and event.pressed:
		_skip = true


func on_back() -> bool:
	return true
