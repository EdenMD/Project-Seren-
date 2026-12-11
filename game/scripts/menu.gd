extends "res://scripts/screen.gd"
## Main menu: buttons in a right-hand column, live events (or the big logo) on the left.

var _left: Control
var _events: Array = []
var _ev_index := 0
var _card_holder: Control
var _dots: HBoxContainer
var _countdown: Label
var _timer: Timer


func _init() -> void:
	screen_name = "menu"
	bg_path = "bg/bg_menu.webp"
	bg_dim = 0.06


func build() -> void:
	var vp := get_viewport_rect().size
	var right_w := clampf(vp.x * 0.26, 340.0, 420.0)

	# readability gradient behind the button column
	var grad := TextureRect.new()
	grad.texture = UI.gradient_h(0.0, 0.93)
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.anchor_left = 0.58
	grad.anchor_right = 1.0
	grad.anchor_bottom = 1.0
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)
	move_child(grad, margin.get_index())

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)

	_left = Control.new()
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_left)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(right_w, 0)
	right.add_theme_constant_override("separation", 12)
	row.add_child(right)

	# currency chips (top right)
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.add_theme_constant_override("separation", 10)
	chips.add_child(UI.chip("icon_currency_credits", Game.credits))
	chips.add_child(UI.chip("icon_currency_shards", Game.shards))
	right.add_child(chips)
	right.add_child(UI.spacer(false, true))

	# buttons
	var has := Game.has_progress()
	var primary := UI.button("CONTINUE" if has else "START", "primary", 36, 86)
	primary.pressed.connect(_on_primary)
	right.add_child(primary)
	UI.target(primary, "btn_primary")
	var sub := UI.label("", 21, UI.CYAN, false)
	var pct := int(round(Game.chapter_progress(Game.selected_chapter) * 100.0))
	sub.text = ("Chapter 1  -  %d%% complete" % pct) if has else "Chapter 1  -  The First War"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(sub)
	var b_ch := UI.button("CHAPTERS", "secondary", 30, 66)
	var b_st := UI.button("STORE", "secondary", 30, 66)
	var b_se := UI.button("SETTINGS", "secondary", 30, 66)
	right.add_child(b_ch)
	right.add_child(b_st)
	right.add_child(b_se)
	b_ch.pressed.connect(func(): Nav.go("res://scenes/chapters.tscn"))
	b_st.pressed.connect(func(): Nav.go("res://scenes/store.tscn"))
	b_se.pressed.connect(func(): Nav.go("res://scenes/settings.tscn"))
	UI.target(b_ch, "btn_chapters")
	UI.target(b_st, "btn_store")
	UI.target(b_se, "btn_settings")
	var i := 0
	for n in [primary, sub, b_ch, b_st, b_se]:
		fade_in(n, 0.2 + 0.07 * i)
		i += 1

	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size = Vector2(0, 52)
	var newg := UI.button("NEW GAME", "ghost", 22, 48)
	newg.custom_minimum_size = Vector2(170, 48)
	newg.pressed.connect(_on_new_game)
	UI.target(newg, "btn_newgame")
	bottom.add_child(newg)
	bottom.add_child(UI.spacer())
	var ver := UI.label("v%s" % Game.VERSION, 20, UI.DIM, false)
	ver.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(ver)
	right.add_child(bottom)

	_events = Content.active_events()
	_build_left(vp)
	Content.manifest_changed.connect(_on_content_changed)


# ------------------------------------------------------------------ left side
func _logo(width: float) -> TextureRect:
	var lt := UI.tex("logo/logo_game.webp")
	var r := TextureRect.new()
	r.texture = lt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := width * 0.44
	if lt != null:
		h = width * float(lt.get_height()) / float(lt.get_width())
	r.custom_minimum_size = Vector2(width, h)
	r.size = Vector2(width, h)
	return r


func _build_left(vp: Vector2) -> void:
	for c in _left.get_children():
		c.queue_free()
	if _timer != null:
		_timer.queue_free()
		_timer = null
	if _events.is_empty():
		# no live event: the logo grows to fill the space
		var w := minf(vp.x * 0.5, 780.0)
		var logo := _logo(w)
		logo.anchor_left = 0.5
		logo.anchor_right = 0.5
		logo.anchor_top = 0.5
		logo.anchor_bottom = 0.5
		logo.offset_left = -w / 2.0
		logo.offset_right = w / 2.0
		logo.offset_top = -logo.size.y / 2.0
		logo.offset_bottom = logo.size.y / 2.0
		_left.add_child(logo)
		fade_in(logo, 0.1)
		return
	var small := _logo(minf(vp.x * 0.2, 330.0))
	small.position = Vector2(0, 0)
	_left.add_child(small)
	fade_in(small, 0.1)

	_card_holder = Control.new()
	_card_holder.anchor_right = 1.0
	_card_holder.anchor_top = 0.27
	_card_holder.anchor_bottom = 0.93
	_card_holder.offset_right = -10
	_left.add_child(_card_holder)

	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 10)
	_dots.anchor_right = 1.0
	_dots.anchor_top = 0.94
	_dots.anchor_bottom = 1.0
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_child(_dots)

	_ev_index = 0
	_show_event(0)
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.autostart = true
	_timer.timeout.connect(_tick)
	_left.add_child(_timer)


func _show_event(i: int) -> void:
	if _events.is_empty():
		return
	_ev_index = i % _events.size()
	for c in _card_holder.get_children():
		c.queue_free()
	var ev: Dictionary = _events[_ev_index]
	var card := Panel.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.clip_contents = true
	card.add_theme_stylebox_override("panel", UI.flat(Color(0.05, 0.09, 0.17, 1.0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.8), 18, 3, 0.3))
	_card_holder.add_child(card)

	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.offset_left = 4
	img.offset_top = 4
	img.offset_right = -4
	img.offset_bottom = -4
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(img)
	_set_image(img, str(ev.get("image", "")))

	var shade := TextureRect.new()
	shade.texture = UI.gradient_v(0.0, 0.94)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_top = 0.3
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_left = 4
	shade.offset_right = -4
	shade.offset_bottom = -4
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(shade)

	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", UI.flat(Color(UI.RED.r, UI.RED.g, UI.RED.b, 0.9), Color(0, 0, 0, 0), 8, 0, 0.0))
	tag.position = Vector2(22, 20)
	var tl := UI.label("LIVE EVENT", 20, Color.WHITE, true)
	tag.add_child(tl)
	card.add_child(tag)

	var info := VBoxContainer.new()
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.anchor_right = 1.0
	info.offset_left = 26
	info.offset_right = -26
	info.offset_top = -176
	info.offset_bottom = -20
	info.add_theme_constant_override("separation", 2)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(info)
	info.add_child(UI.label(str(ev.get("title", "")), 44, UI.TEXT, true))
	info.add_child(UI.label(str(ev.get("subtitle", "")), 24, Color(0.82, 0.9, 0.96), false))
	info.add_child(UI.spacer(false, true))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown = UI.label(Content.remaining_text(ev), 24, UI.CYAN, true)
	_countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(_countdown)
	foot.add_child(UI.spacer())
	foot.add_child(UI.icon_rect("icon_currency_credits", 34))
	foot.add_child(UI.label("+%d" % int(ev.get("reward_credits", 0)), 24, UI.AMBER, true))
	foot.add_child(UI.icon_rect("icon_currency_shards", 34))
	foot.add_child(UI.label("+%d" % int(ev.get("reward_shards", 0)), 24, UI.AMBER, true))
	var go := UI.button("VIEW", "primary", 26, 54)
	go.custom_minimum_size = Vector2(150, 54)
	go.pressed.connect(_open_event)
	foot.add_child(go)
	info.add_child(foot)

	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for st in ["normal", "hover", "pressed", "focus"]:
		hit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	hit.pressed.connect(_open_event)
	card.add_child(hit)
	# the VIEW button sits above the invisible full-card button, so keep it clickable
	card.move_child(hit, 0)
	card.move_child(hit, card.get_child_count() - 2)
	UI.target(card, "event_card")
	card.modulate.a = 0.0
	card.create_tween().tween_property(card, "modulate:a", 1.0, 0.35)

	# page dots
	for c in _dots.get_children():
		c.queue_free()
	if _events.size() > 1:
		for k in _events.size():
			var d := TextureRect.new()
			d.texture = UI.dot(8, UI.CYAN if k == _ev_index else Color(1, 1, 1, 0.35))
			d.custom_minimum_size = Vector2(16, 16)
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_dots.add_child(d)


func _set_image(img: TextureRect, src: String) -> void:
	var t: Texture2D = await Content.load_image(src)
	if is_instance_valid(img) and t != null:
		img.texture = t


var _since_rotate := 0


func _tick() -> void:
	if _events.is_empty() or _countdown == null or not is_instance_valid(_countdown):
		return
	_countdown.text = Content.remaining_text(_events[_ev_index])
	_since_rotate += 1
	if _events.size() > 1 and _since_rotate >= 7:
		_since_rotate = 0
		_show_event(_ev_index + 1)


func _open_event() -> void:
	if _events.is_empty():
		return
	Audio.play("ui_confirm")
	Game.selected_event = str(_events[_ev_index]["id"])
	Nav.go("res://scenes/event.tscn")


func _on_content_changed() -> void:
	var fresh := Content.active_events()
	if fresh.size() != _events.size():
		_events = fresh
		_build_left(get_viewport_rect().size)


# ----------------------------------------------------------------- buttons
func _on_primary() -> void:
	if Game.has_progress():
		Nav.go("res://scenes/loading.tscn")
	else:
		Game.selected_chapter = "ch1"
		Nav.go("res://scenes/briefing.tscn")


func _on_new_game() -> void:
	if Game.has_progress():
		UI.confirm(self, "START OVER?", "Your progress in Chapter 1 will be erased. This cannot be undone.", "ERASE", _do_new_game, true)
	else:
		_do_new_game()


func _do_new_game() -> void:
	Game.reset_progress()
	Game.selected_chapter = "ch1"
	Nav.go("res://scenes/briefing.tscn")


func on_back() -> bool:
	var open := get_node_or_null("ConfirmLayer")
	if open != null:
		open.queue_free()
		return true
	UI.confirm(self, "QUIT?", "Leave The Last Genesis?", "QUIT", func(): get_tree().quit(), false)
	return true
