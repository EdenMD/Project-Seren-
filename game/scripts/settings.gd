extends "res://scripts/screen.gd"
## Settings: audio sliders, look sensitivity, subtitles, graphics quality, language, reset.

func _init() -> void:
	screen_name = "settings"
	bg_path = "bg/bg_settings.webp"
	bg_dim = 0.3


func build() -> void:
	make_top_bar("SETTINGS", true, false)
	var vp := get_viewport_rect().size
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var p := UI.panel()
	center.add_child(p)
	fade_in(p, 0.05)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(minf(vp.x * 0.62, 940.0), 0)
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)

	v.add_child(UI.label("AUDIO", 22, UI.AMBER, true))
	_slider_row(v, "icon_music", "Music", "music", 0.0, 1.0)
	_slider_row(v, "icon_sound", "Effects", "sfx", 0.0, 1.0)
	_slider_row(v, "icon_headphones", "Voice", "voice", 0.0, 1.0)

	v.add_child(UI.label("GAMEPLAY", 22, UI.AMBER, true))
	_slider_row(v, "icon_joystick", "Look speed", "look", 0.4, 2.0)
	var sub_row := _row(v, "icon_chat", "Subtitles")
	var sub := UI.button("ON" if bool(Game.settings["subtitles"]) else "OFF", "seg", 26, 58)
	sub.toggle_mode = true
	sub.button_pressed = bool(Game.settings["subtitles"])
	sub.custom_minimum_size = Vector2(150, 58)
	sub.toggled.connect(_on_subtitles.bind(sub))
	sub_row.add_child(sub)
	UI.target(sub, "toggle_subtitles")

	v.add_child(UI.label("GRAPHICS", 22, UI.AMBER, true))
	var q_row := _row(v, "icon_dashboard", "Quality")
	var group := ButtonGroup.new()
	var names := ["LOW", "MEDIUM", "HIGH"]
	for i in 3:
		var b := UI.button(names[i], "seg", 24, 58)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(130, 58)
		b.button_pressed = int(Game.settings["quality"]) == i
		b.pressed.connect(_on_quality.bind(i))
		q_row.add_child(b)
		UI.target(b, "quality_%d" % i)

	v.add_child(UI.label("LANGUAGE", 22, UI.AMBER, true))
	var l_row := _row(v, "icon_language", "Language")
	var en := UI.button("ENGLISH", "seg", 24, 58)
	en.toggle_mode = true
	en.button_pressed = true
	en.custom_minimum_size = Vector2(150, 58)
	l_row.add_child(en)
	l_row.add_child(UI.label("more languages soon", 20, UI.DIM, false))

	var reset := UI.button("RESET PROGRESS", "danger", 26, 62)
	reset.pressed.connect(_on_reset)
	v.add_child(reset)
	UI.target(reset, "btn_reset")
	var ver := UI.label("The Last Genesis  v%s   -   Edentech" % Game.VERSION, 20, UI.DIM, false)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ver)


func _row(parent: Control, icon: String, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.custom_minimum_size = Vector2(0, 58)
	h.add_child(UI.icon_rect(icon, 50))
	var l := UI.label(text, 28, UI.TEXT, true)
	l.custom_minimum_size = Vector2(190, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	parent.add_child(h)
	return h


func _slider_row(parent: Control, icon: String, text: String, key: String, lo: float, hi: float) -> void:
	var h := _row(parent, icon, text)
	var s := UI.slider(lo, hi, float(Game.settings[key]), 0.05)
	s.value_changed.connect(_on_slider.bind(key, s, hi))
	s.drag_ended.connect(_on_drag_end)
	h.add_child(s)
	var pct := UI.label("%d%%" % int(round(float(Game.settings[key]) * 100.0 / hi)), 24, UI.CYAN, true)
	pct.custom_minimum_size = Vector2(70, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(pct)
	s.set_meta("pct", pct)
	s.set_meta("hi", hi)
	UI.target(s, "slider_%s" % key)


func _on_slider(value: float, key: String, s: HSlider, hi: float) -> void:
	Game.settings[key] = value
	var pct: Label = s.get_meta("pct")
	pct.text = "%d%%" % int(round(value * 100.0 / hi))
	print("SEREN: setting %s %s" % [key, str(snappedf(value, 0.01))])


func _on_drag_end(_changed: bool) -> void:
	Game.save_settings()
	Audio.play("ui_click")


func _on_subtitles(on: bool, b: Button) -> void:
	b.text = "ON" if on else "OFF"
	Game.set_setting("subtitles", on)


func _on_quality(i: int) -> void:
	Game.set_setting("quality", i)


func _on_reset() -> void:
	UI.confirm(self, "RESET PROGRESS?", "All chapter progress will be erased. Settings stay as they are.", "RESET", _do_reset, true)


func _do_reset() -> void:
	Game.reset_progress()
	UI.toast(self, "Progress erased", "icon_info")
