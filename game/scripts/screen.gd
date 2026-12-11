extends Control
## Base class for menu screens: background (cover-scaled), safe-area margins, a vertical column.
## A screen script:   extends "res://scripts/screen.gd"   sets screen_name / bg_path in _init(), and fills build().

const UI = preload("res://scripts/ui.gd")
const Donut = preload("res://scripts/donut.gd")

var screen_name := "screen"
var bg_path := ""
var bg_dim := 0.4
var margin: MarginContainer
var column: VBoxContainer
var _bg: TextureRect


func _ready() -> void:
	Nav.register(scene_file_path)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	_apply_margins()
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	get_viewport().size_changed.connect(_apply_margins)
	build()
	print("SEREN: screen %s" % screen_name)


func build() -> void:
	pass


func _apply_margins() -> void:
	var m := UI.safe_margins(get_viewport())
	margin.add_theme_constant_override("margin_left", m.x)
	margin.add_theme_constant_override("margin_top", m.y)
	margin.add_theme_constant_override("margin_right", m.z)
	margin.add_theme_constant_override("margin_bottom", m.w)


func _build_background() -> void:
	var base := ColorRect.new()
	base.color = UI.NAVY
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	var t: Texture2D = null
	if bg_path != "":
		t = UI.tex(bg_path)
	if t != null:
		_bg = TextureRect.new()
		_bg.texture = t
		_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_bg)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.10, bg_dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)


func make_top_bar(title: String, show_back: bool = true, show_chips: bool = true) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 16)
	bar.custom_minimum_size = Vector2(0, 88)
	if show_back:
		var back := UI.icon_button("icon_back", 84)
		UI.wire(back, "ui_back")
		back.pressed.connect(Nav.back)
		UI.target(back, "btn_back")
		bar.add_child(back)
	var t := UI.label(title, 48, UI.TEXT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(t)
	if show_chips:
		bar.add_child(UI.chip("icon_currency_credits", Game.credits))
		bar.add_child(UI.chip("icon_currency_shards", Game.shards))
	column.add_child(bar)
	return bar


func fade_in(node: Control, delay: float = 0.0) -> void:
	node.modulate.a = 0.0
	var tw := node.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(node, "modulate:a", 1.0, 0.35)
