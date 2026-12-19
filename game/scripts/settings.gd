extends "res://scripts/screen.gd"
## Settings: sidebar with Audio / Controls / Graphics / Data / About. One compact page at a time.

const Switch = preload("res://scripts/switch.gd")
const HudTheme = preload("res://scripts/hud_theme.gd")
const PAGES := [
	{"key": "audio", "name": "AUDIO", "icon": "icon_sound"},
	{"key": "controls", "name": "CONTROLS", "icon": "icon_joystick"},
	{"key": "ui", "name": "INTERFACE", "icon": "icon_radar"},
	{"key": "graphics", "name": "GRAPHICS", "icon": "icon_dashboard"},
	{"key": "data", "name": "DATA", "icon": "icon_save"},
	{"key": "about", "name": "ABOUT", "icon": "icon_info"},
]

var _pane: VBoxContainer
var _tabs := {}


func _init() -> void:
	screen_name = "settings"
	bg_path = "bg/bg_settings.webp"
	bg_dim = 0.3


func build() -> void:
	make_top_bar("SETTINGS", true, false)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(290, 0)
	side.add_theme_constant_override("separation", 10)
	body.add_child(side)
	var group := ButtonGroup.new()
	for p in PAGES:
		var b := UI.button("  " + str(p["name"]), "seg", 27, 74)
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = UI.tex("icon/%s.webp" % str(p["icon"]))
		b.add_theme_constant_override("icon_max_width", 44)
		b.pressed.connect(_show_page.bind(str(p["key"])))
		side.add_child(b)
		_tabs[str(p["key"])] = b
		UI.target(b, "tab_%s" % str(p["key"]))
	side.add_child(UI.spacer(false, true))
	side.add_child(UI.label("Changes are saved\nautomatically.", 20, UI.DIM, false))

	var panel := UI.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(panel)
	fade_in(panel, 0.05)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_pane = VBoxContainer.new()
	_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pane.add_theme_constant_override("separation", 12)
	scroll.add_child(_pane)
	_tabs["audio"].button_pressed = true
	_show_page("audio")


func _show_page(key: String) -> void:
	for c in _pane.get_children():
		c.queue_free()
	var title := ""
	for p in PAGES:
		if str(p["key"]) == key:
			title = str(p["name"])
	_pane.add_child(UI.label(title, 36, UI.AMBER, true))
	var sep := ColorRect.new()
	sep.color = Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.25)
	sep.custom_minimum_size = Vector2(0, 2)
	_pane.add_child(sep)
	match key:
		"audio":
			_slider_row("icon_music", "Music", "music", 0.0, 1.0)
			_slider_row("icon_sound", "Effects", "sfx", 0.0, 1.0)
			_slider_row("icon_headphones", "Voice", "voice", 0.0, 1.0)
			_switch_row("icon_chat", "Subtitles", "subtitles", "toggle_subtitles")
		"controls":
			_slider_row("icon_joystick", "Look speed", "look", 0.4, 2.0)
			_switch_row("icon_refresh", "Invert vertical look", "invert_y", "toggle_invert")
			_switch_row("icon_lightning_blue", "Vibration", "vibration", "toggle_vibration")
		"ui":
			var hint := UI.label("Make the game yours: move and resize every HUD control, pick their color, and set how big the event cards are.", 20, UI.DIM, false)
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint.custom_minimum_size = Vector2(100, 0)
			_pane.add_child(hint)
			var edit := UI.button("CUSTOMIZE HUD LAYOUT", "primary", 28, 70)
			edit.pressed.connect(func(): Nav.go("res://scenes/hud_editor.tscn"))
			_pane.add_child(edit)
			UI.target(edit, "btn_hud_edit")
			var rst := UI.button("RESET HUD LAYOUT", "secondary", 24, 58)
			rst.pressed.connect(_on_reset_hud)
			_pane.add_child(rst)
			UI.target(rst, "btn_hud_reset")
			_pane.add_child(UI.label("HUD BUTTON COLOR", 24, UI.AMBER, true))
			_pane.add_child(HudTheme.swatch_row())
			_pct_row("icon_joystick", "Look speed", "look", 0.4, 2.0)
			_pct_row("icon_radar", "Event card size", "card_size", 0.6, 1.5)
		"graphics":
			var r := _row("icon_dashboard", "Quality")
			_seg(r, ["LOW", "MEDIUM", "HIGH"], int(Game.settings["quality"]), _on_quality, "quality_%d")
			var f := _row("icon_hourglass", "Frame rate")
			var cur := 1 if int(Game.settings["fps_cap"]) >= 60 else 0
			_seg(f, ["30 FPS", "60 FPS"], cur, _on_fps_cap, "fpscap_%d")
			_switch_row("icon_radar", "Show FPS counter", "fps_counter", "toggle_fps")
			var tip := UI.label("Low quality turns off shadows and lowers resolution - use it if the game feels slow.", 20, UI.DIM, false)
			tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tip.custom_minimum_size = Vector2(100, 0)
			_pane.add_child(tip)
		"data":
			var mb := float(Content.storage_bytes()) / 1048576.0
			var s := _row("icon_folder", "Downloaded chapters")
			s.add_child(UI.spacer())
			s.add_child(UI.label("%.1f MB" % mb, 26, UI.CYAN, true))
			var l := _row("icon_language", "Language")
			l.add_child(UI.spacer())
			var en := UI.button("ENGLISH", "seg", 24, 56)
			en.toggle_mode = true
			en.button_pressed = true
			en.custom_minimum_size = Vector2(160, 56)
			l.add_child(en)
			var del := UI.button("DELETE DOWNLOADS", "secondary", 26, 62)
			del.pressed.connect(_on_delete_downloads)
			_pane.add_child(del)
			var reset := UI.button("RESET PROGRESS", "danger", 26, 62)
			reset.pressed.connect(_on_reset)
			_pane.add_child(reset)
			UI.target(reset, "btn_reset")
		"about":
			_pane.add_child(UI.label("THE LAST GENESIS", 34, UI.TEXT, true))
			_pane.add_child(UI.label("Version %s   -   Edentech" % Game.VERSION, 24, UI.CYAN, false))
			var credits := UI.label("World assets: Poly Haven, Kenney, Quaternius (CC0).\nSentry robot: Godot TPS demo, J. Linietsky & F. Calabro (CC-BY 3.0).\nUI font: Rajdhani (SIL Open Font License).\nArt created by Edentech with AI image tools.\nSound effects synthesised in-house.", 22, Color(0.82, 0.9, 0.96), false)
			credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			credits.custom_minimum_size = Vector2(100, 0)
			_pane.add_child(credits)
			# level test: walk the new Lab Kit / Military Base Kit rooms (free roam, no objectives)
			_pane.add_child(UI.label("LEVEL TEST", 24, UI.AMBER, true))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 14)
			grid.add_theme_constant_override("v_separation", 10)
			_pane.add_child(grid)
			for lv in [["lab_genesis", "LAB: GENESIS"], ["lab_awakening", "LAB: AWAKENING"], ["lab_combat", "LAB: COMBAT"], ["military_base", "MILITARY BASE"]]:
				var tb := UI.button(str(lv[1]), "secondary", 22, 56)
				tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				tb.pressed.connect(_on_level_test.bind(str(lv[0])))
				grid.add_child(tb)
				UI.target(tb, "btn_level_" + str(lv[0]))
	print("SEREN: settings page %s" % key)


# ------------------------------------------------------------------- widgets
func _row(icon: String, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.custom_minimum_size = Vector2(0, 62)
	h.add_child(UI.icon_rect(icon, 46))
	var l := UI.label(text, 28, UI.TEXT, true)
	l.custom_minimum_size = Vector2(250, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	_pane.add_child(h)
	return h


func _slider_row(icon: String, text: String, key: String, lo: float, hi: float) -> void:
	var h := _row(icon, text)
	var s := UI.slider(lo, hi, float(Game.settings[key]), 0.05)
	var pct := UI.label("%d%%" % int(round(float(Game.settings[key]) * 100.0 / hi)), 24, UI.CYAN, true)
	pct.custom_minimum_size = Vector2(76, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(_on_slider.bind(key, pct, hi))
	s.drag_ended.connect(_on_drag_end)
	h.add_child(s)
	h.add_child(pct)
	UI.target(s, "slider_%s" % key)


func _pct_row(icon: String, text: String, key: String, lo: float, hi: float) -> void:
	var h := _row(icon, text)
	var s := UI.slider(lo, hi, float(Game.settings[key]), 0.05)
	var pct := UI.label("%d%%" % int(round(float(Game.settings[key]) * 100.0)), 24, UI.CYAN, true)
	pct.custom_minimum_size = Vector2(76, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(_on_slider.bind(key, pct, 1.0))
	s.drag_ended.connect(_on_drag_end)
	h.add_child(s)
	h.add_child(pct)
	UI.target(s, "slider_%s" % key)


func _switch_row(icon: String, text: String, key: String, target_name: String) -> void:
	var h := _row(icon, text)
	h.add_child(UI.spacer())
	var sw := Switch.new()
	sw.on = bool(Game.settings[key])
	sw.toggled.connect(_on_switch.bind(key))
	h.add_child(sw)
	UI.target(sw, target_name)


func _seg(row: HBoxContainer, names: Array, current: int, handler: Callable, target_fmt: String) -> void:
	row.add_child(UI.spacer())
	var group := ButtonGroup.new()
	for i in names.size():
		var b := UI.button(str(names[i]), "seg", 24, 58)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(124, 58)
		b.button_pressed = (i == current)
		b.pressed.connect(handler.bind(i))
		row.add_child(b)
		UI.target(b, target_fmt % i)


# ------------------------------------------------------------------ handlers
func _on_slider(value: float, key: String, pct: Label, hi: float) -> void:
	Game.settings[key] = value
	pct.text = "%d%%" % int(round(value * 100.0 / hi))
	print("SEREN: setting %s %s" % [key, str(snappedf(value, 0.01))])


func _on_drag_end(_changed: bool) -> void:
	Game.save_settings()
	Audio.play("ui_click")


func _on_switch(on: bool, key: String) -> void:
	Game.set_setting(key, on)


func _on_quality(i: int) -> void:
	Game.set_setting("quality", i)


func _on_fps_cap(i: int) -> void:
	Game.set_setting("fps_cap", 30 if i == 0 else 60)


func _on_reset_hud() -> void:
	var l: Variant = Game.settings.get("hud_layout", {})
	if typeof(l) == TYPE_DICTIONARY:
		l.clear()
	Game.save_settings()
	UI.toast(self, "HUD layout reset", "icon_info")


func _on_delete_downloads() -> void:
	Content.delete_downloads()
	UI.toast(self, "Downloads deleted", "icon_info")
	_show_page("data")


func _on_level_test(level_name: String) -> void:
	Game.dev_level = level_name
	print("SEREN: level test %s" % level_name)
	Nav.go("res://main.tscn")


func _on_reset() -> void:
	UI.confirm(self, "RESET PROGRESS?", "All chapter progress will be erased. Settings stay as they are.", "RESET", _do_reset, true)


func _do_reset() -> void:
	Game.reset_progress()
	UI.toast(self, "Progress erased", "icon_info")
