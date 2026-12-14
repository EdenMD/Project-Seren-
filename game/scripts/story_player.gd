extends Control
## Story player: full-screen stills with slow motion, a dialogue box, tap to continue, Skip and Auto.

const UI = preload("res://scripts/ui.gd")
const Story = preload("res://scripts/story_data.gd")
const NAMES := {"elias": "DR. ELIAS VENN", "seren": "SEREN", "administrator": "ADMINISTRATOR", "eidolon": "EIDOLON",
	"system": "CITY ALERT", "lyra": "COMMANDER LYRA", "cross": "GENERAL CROSS", "technician": "TECHNICIAN", "officer": "OFFICER"}
const ICONS := {"elias": "icon_avatar_elias", "seren": "icon_avatar_seren", "eidolon": "icon_avatar_hologram"}

var _beats: Array = []
var _i := -1
var _typing := false
var _auto := false
var _token := 0
var _cur_still := ""
var _stage: Control
var _holder: Control = null
var _box: PanelContainer
var _avatar: TextureRect
var _name: Label
var _text: Label
var _type_tween: Tween = null
var _auto_btn: Button
var _flash: ColorRect
var _black: ColorRect


func _ready() -> void:
	Nav.register(scene_file_path)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := get_viewport_rect().size
	var base := ColorRect.new()
	base.color = Color.BLACK
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	var shade := TextureRect.new()
	shade.texture = UI.gradient_v(0.0, 0.85)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_top = 0.55
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)

	# invisible full-screen tap area (under the buttons)
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for st in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	tap.pressed.connect(_on_tap)
	add_child(tap)
	UI.target(tap, "story_tap")

	# dialogue box
	var w := minf(vp.x * 0.84, 1500.0)
	_box = PanelContainer.new()
	if UI.tex("ui/ui_dialog_box.webp") != null:
		_box.add_theme_stylebox_override("panel", UI.nine("ui/ui_dialog_box.webp", 70, 56, 62, 26))
	else:
		_box.add_theme_stylebox_override("panel", UI.glass())
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_bottom = -22
	_box.custom_minimum_size = Vector2(w, 150)
	add_child(_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(h)
	_avatar = TextureRect.new()
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_avatar.custom_minimum_size = Vector2(104, 104)
	_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_avatar)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	_name = UI.label("", 24, UI.AMBER, true)
	v.add_child(_name)
	_text = UI.label("", 29, UI.TEXT, false)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.custom_minimum_size = Vector2(100, 70)
	v.add_child(_text)

	# top buttons
	var top := HBoxContainer.new()
	top.anchor_left = 1.0
	top.anchor_right = 1.0
	top.offset_left = -330
	top.offset_right = -24
	top.offset_top = 18
	top.offset_bottom = 82
	top.add_theme_constant_override("separation", 10)
	add_child(top)
	_auto_btn = UI.button("AUTO", "seg", 22, 56)
	_auto_btn.toggle_mode = true
	_auto_btn.custom_minimum_size = Vector2(140, 56)
	_auto_btn.toggled.connect(_on_auto)
	top.add_child(_auto_btn)
	var skip := UI.button("SKIP", "secondary", 22, 56)
	skip.custom_minimum_size = Vector2(140, 56)
	skip.pressed.connect(_ask_skip)
	top.add_child(skip)
	UI.target(skip, "btn_skip")
	UI.target(_auto_btn, "btn_auto")

	_beats = Story.get_story(Orchestrator.story_key)
	print("SEREN: screen story %s beats=%d" % [Orchestrator.story_key, _beats.size()])
	_next()


# --------------------------------------------------------------- the stills
func _make_still(name: String) -> Control:
	var path := "still/%s.webp" % name
	var t := UI.tex(path)
	if t != null:
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return r
	# placeholder until the real image is added
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hue := float(name.hash() % 1000) / 1000.0
	var bg := ColorRect.new()
	bg.color = Color.from_hsv(hue, 0.35, 0.22)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var l := UI.label("%s\n(image not added yet)" % name, 40, Color(1, 1, 1, 0.55), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(l)
	return c


func _show_still(name: String) -> void:
	_cur_still = name
	var old := _holder
	var holder := _make_still(name)
	holder.modulate.a = 0.0
	_stage.add_child(holder)
	_holder = holder
	var tw := create_tween().set_parallel(true)
	tw.tween_property(holder, "modulate:a", 1.0, 0.7)
	if old != null and is_instance_valid(old):
		tw.tween_callback(old.queue_free).set_delay(0.75)
	_slow_zoom(holder)


func _slow_zoom(node: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(node):
		return
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2.ONE
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector2(1.08, 1.08), 16.0)


# ----------------------------------------------------------------- the beats
func _next() -> void:
	_i += 1
	_token += 1
	if _i >= _beats.size():
		_finish()
		return
	var b: Dictionary = _beats[_i]
	var still := str(b.get("still", ""))
	if still != "" and still != _cur_still:
		_show_still(still)
	_apply_fx(str(b.get("fx", "")))
	var who := str(b.get("who", ""))
	_name.text = str(NAMES.get(who, who.to_upper())) if who != "" else ""
	_name.visible = who != ""
	_set_avatar(who, str(b.get("emo", "neutral")))
	_text.text = str(b["text"])
	_text.add_theme_color_override("font_color", UI.TEXT if who != "" else Color(0.85, 0.92, 1.0))
	_text.visible_ratio = 0.0
	_typing = true
	if _type_tween != null:
		_type_tween.kill()
	_type_tween = create_tween()
	_type_tween.tween_property(_text, "visible_ratio", 1.0, maxf(0.5, float(_text.text.length()) * 0.022))
	_type_tween.finished.connect(_on_typed.bind(_token))
	print("SEREN: beat %d" % _i)


func _set_avatar(who: String, emo: String) -> void:
	_avatar.texture = null
	_avatar.visible = false
	if who == "":
		return
	var t: Texture2D = null
	if ICONS.has(who):
		t = UI.tex("icon/%s.webp" % str(ICONS[who]))
		_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	else:
		var p := UI.tex("portrait/portrait_%s_%s.webp" % [who, emo])
		if p == null:
			p = UI.tex("portrait/portrait_%s_neutral.webp" % who)
		if p == null:
			p = UI.tex("portrait/portrait_%s.webp" % who)
		if p != null:
			var at := AtlasTexture.new()
			at.atlas = p
			at.region = Rect2(0, 0, p.get_width(), p.get_width())
			t = at
			_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if t != null:
		_avatar.texture = t
		_avatar.visible = true


func _apply_fx(fx: String) -> void:
	match fx:
		"shake":
			Audio.play("shoot", -10.0)
			var tw := create_tween()
			for k in 6:
				tw.tween_property(_stage, "position", Vector2(randf_range(-14, 14), randf_range(-10, 10)), 0.05)
			tw.tween_property(_stage, "position", Vector2.ZERO, 0.06)
		"flash":
			_flash.color.a = 0.9
			create_tween().tween_property(_flash, "color:a", 0.0, 0.6)
		"black":
			create_tween().tween_property(_black, "color:a", 1.0, 1.4)


func _on_typed(tok: int) -> void:
	_typing = false
	if _auto and tok == _token:
		_auto_advance(tok)


func _auto_advance(tok: int) -> void:
	await get_tree().create_timer(1.3 + float(_text.text.length()) * 0.025).timeout
	if _auto and tok == _token and not _typing:
		_next()


func _on_tap() -> void:
	if _typing:
		if _type_tween != null:
			_type_tween.kill()
		_text.visible_ratio = 1.0
		_typing = false
		if _auto:
			_auto_advance(_token)
	else:
		Audio.play("ui_click", -6.0)
		_next()


func _on_auto(on: bool) -> void:
	_auto = on
	print("SEREN: story auto %s" % str(on))
	if on and not _typing:
		_auto_advance(_token)


func _ask_skip() -> void:
	if get_node_or_null("ConfirmLayer") != null:
		return
	UI.confirm(self, "SKIP SCENE?", "You can read it again later from the chapter menu.", "SKIP", _finish, false)


func _finish() -> void:
	print("SEREN: story done %s" % Orchestrator.story_key)
	Orchestrator.advance()


func on_back() -> bool:
	var open := get_node_or_null("ConfirmLayer")
	if open != null:
		open.queue_free()
	else:
		_ask_skip()
	return true
