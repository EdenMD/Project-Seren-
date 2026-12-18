extends Control
## Radio banner (top centre): portrait badge + speaker + typed text. Messages are queued.
## Radio.say("elias", "Seren, can you hear me?")

const UI = preload("res://scripts/ui.gd")
const AVATARS := {"elias": "icon_avatar_elias", "seren": "icon_avatar_seren", "eidolon": "icon_avatar_hologram"}
const NAMES := {"elias": "DR. ELIAS VENN", "seren": "SEREN", "eidolon": "EIDOLON"}

var _queue: Array = []
var _busy := false
var _panel: PanelContainer
var _avatar: TextureRect
var _name: Label
var _text: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := get_viewport_rect().size
	var w := minf(vp.x * 0.40, 760.0)
	_panel = PanelContainer.new()
	if UI.tex("ui/ui_radio_frame.webp") != null:
		_panel.add_theme_stylebox_override("panel", UI.nine("ui/ui_radio_frame.webp", 70, 50, 54, 22))
	else:
		_panel.add_theme_stylebox_override("panel", UI.glass())
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.offset_top = 10
	_panel.custom_minimum_size = Vector2(w, 0)
	_panel.modulate.a = 0.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	_avatar = UI.icon_rect("icon_avatar_elias", 96)
	h.add_child(_avatar)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	_name = UI.label("", 20, UI.AMBER, true)
	_text = UI.label("", 25, UI.TEXT, false)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.custom_minimum_size = Vector2(100, 0)
	v.add_child(_name)
	v.add_child(_text)
	h.add_child(v)
	_panel.add_child(h)


func say(who: String, text: String, hold: float = 2.6) -> void:
	_queue.append({"who": who, "text": text, "hold": hold})
	if not _busy:
		_run()


func _run() -> void:
	_busy = true
	while not _queue.is_empty():
		var m: Dictionary = _queue.pop_front()
		var who: String = m["who"]
		var msg: String = m["text"]
		_avatar.texture = UI.tex("icon/%s.webp" % str(AVATARS.get(who, "icon_avatar_elias")))
		_name.text = str(NAMES.get(who, who.to_upper()))
		_text.text = msg
		_text.visible_ratio = 0.0
		Audio.play("radio_beep")
		print("SEREN: radio %s %s" % [who, msg.substr(0, 28)])
		var tw := create_tween()
		tw.tween_property(_panel, "modulate:a", 1.0, 0.2)
		await tw.finished
		var tt := create_tween()
		tt.tween_property(_text, "visible_ratio", 1.0, maxf(0.4, float(msg.length()) * 0.022))
		await tt.finished
		await get_tree().create_timer(float(m["hold"])).timeout
		var tw2 := create_tween()
		tw2.tween_property(_panel, "modulate:a", 0.0, 0.25)
		await tw2.finished
	_busy = false
