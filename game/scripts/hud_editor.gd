extends "res://scripts/screen.gd"
## HUD editor: the real game HUD in edit mode. Drag a control to move it, pick it and use the slider to resize it,
## choose the button color. Everything is saved with the settings (Game.settings["hud_layout"] / "hud_color").

const GameHUDScript = preload("res://circuit/game_hud.gd")
const HudTheme = preload("res://scripts/hud_theme.gd")

var hud
var _name_lbl: Label
var _slider: HSlider
var _pct: Label
var _updating := false


func _init() -> void:
	screen_name = "hud_editor"
	bg_path = "bg/bg_settings.webp"
	bg_dim = 0.5


func build() -> void:
	hud = GameHUDScript.new()
	hud.edit_mode = true
	add_child(hud)
	hud.edit_selected.connect(_on_selected)

	var panel := UI.panel()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -300.0
	panel.offset_right = 300.0
	panel.offset_top = 14.0
	add_child(panel)
	hud.add_blocker(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_child(UI.label("EDIT HUD", 30, UI.AMBER, true))
	head.add_child(UI.spacer())
	var done := UI.button("DONE", "primary", 26, 56)
	done.custom_minimum_size = Vector2(150, 56)
	done.pressed.connect(func(): Nav.back())
	head.add_child(done)
	UI.target(done, "btn_hud_done")
	v.add_child(head)

	var hint := UI.label("Drag a control to move it. Tap one, then use the slider to resize it.", 19, UI.DIM, false)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(100, 0)
	v.add_child(hint)

	var sz := HBoxContainer.new()
	sz.add_theme_constant_override("separation", 12)
	_name_lbl = UI.label("-", 24, UI.CYAN, true)
	_name_lbl.custom_minimum_size = Vector2(130, 0)
	sz.add_child(_name_lbl)
	_slider = UI.slider(GameHUDScript.SIZE_MIN, GameHUDScript.SIZE_MAX, 1.0, 0.05)
	_slider.custom_minimum_size = Vector2(0, 44)
	_slider.value_changed.connect(_on_size)
	sz.add_child(_slider)
	_pct = UI.label("100%", 22, UI.CYAN, true)
	_pct.custom_minimum_size = Vector2(70, 0)
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sz.add_child(_pct)
	v.add_child(sz)
	UI.target(_slider, "slider_hud_size")

	v.add_child(UI.label("BUTTON COLOR", 20, UI.AMBER, true))
	v.add_child(HudTheme.swatch_row())

	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 12)
	var r1 := UI.button("RESET THIS", "secondary", 22, 52)
	r1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.pressed.connect(func():
		if hud.edit_sel != "":
			hud.edit_reset(hud.edit_sel)
			_on_selected(hud.edit_sel))
	rr.add_child(r1)
	var r2 := UI.button("RESET ALL", "secondary", 22, 52)
	r2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.pressed.connect(func():
		hud.edit_reset()
		if hud.edit_sel != "":
			_on_selected(hud.edit_sel))
	rr.add_child(r2)
	UI.target(r2, "btn_hud_reset_all")
	v.add_child(rr)

	await get_tree().process_frame
	await get_tree().process_frame
	hud.edit_select("shoot")


func _on_selected(id: String) -> void:
	_name_lbl.text = str(GameHUDScript.EDIT_NAMES[id])
	_updating = true
	_slider.value = hud.size_factor(id)
	_updating = false
	_pct.text = "%d%%" % int(round(hud.size_factor(id) * 100.0))


func _on_size(v: float) -> void:
	if _updating or hud.edit_sel == "":
		return
	hud.edit_set_size(hud.edit_sel, v)
	_pct.text = "%d%%" % int(round(v * 100.0))


func on_back() -> bool:
	Game.save_settings()
	return false
