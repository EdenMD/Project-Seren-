extends "res://scripts/screen.gd"
## Main menu: buttons in a right-hand column, live events (or the big logo) on the left.

const MAX_TILES := 12
const CarouselScript = preload("res://scripts/event_carousel.gd")

var _left: Control
var _events: Array = []
var _cd_labels: Array = []      # [{label, ev}]
var _timer: Timer


func _init() -> void:
	screen_name = "menu"
	bg_path = "menu/bg_menu_v2.webp"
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
	_cd_labels.clear()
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

	var small := _logo(minf(vp.x * 0.19, 320.0))
	_left.add_child(small)
	fade_in(small, 0.1)

	var right_w := clampf(vp.x * 0.26, 340.0, 420.0)
	# real safe-area margins (notches / gesture bars) so the cards never run under the button column
	var m := UI.safe_margins(get_viewport())
	var avail_w := vp.x - float(m.x + m.z) - right_w - 28.0 - 10.0 - 8.0
	var top := small.size.y + 14.0
	var avail_h := vp.y - float(m.y + m.w) - top - 8.0
	# centre card: about 45% of the free height; the two neighbours peek in above and below it
	var th := clampf(avail_h * 0.45, 150.0, 290.0)
	var tw := minf(avail_w * 0.97, th * 2.7)
	var tiles: Array = []
	for i in mini(_events.size(), MAX_TILES):
		tiles.append(_make_tile(_events[i], tw, th, i, false))
	var car: Control = CarouselScript.new()
	car.anchor_right = 1.0
	car.anchor_bottom = 1.0
	car.offset_top = top
	car.offset_right = -10.0
	_left.add_child(car)
	car.setup(tiles, tw, th, 12.0)
	car.activated.connect(func(i: int): _open_event(str(_events[i]["id"])))
	car.focused.connect(func(_i: int): Audio.play("ui_click", -8.0))
	fade_in(car, 0.15)

	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.autostart = true
	_timer.timeout.connect(_tick)
	_left.add_child(_timer)


func _make_tile(ev: Dictionary, w: float, h: float, idx: int, own_button := true) -> Control:
	var radius := 22.0
	var tile := Control.new()
	tile.custom_minimum_size = Vector2(w, h)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.round_image(img, radius)
	tile.add_child(img)
	_set_image(img, str(ev.get("image", "")))

	var shade := TextureRect.new()
	shade.texture = UI.gradient_v(0.0, 0.92)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.round_image(shade, radius)
	tile.add_child(shade)

	var border := Panel.new()
	border.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.75), int(radius), 3, 0.3))
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(border)

	var tag := PanelContainer.new()
	var ts := UI.flat(Color(UI.RED.r, UI.RED.g, UI.RED.b, 0.92), Color(0, 0, 0, 0), 9, 0, 0.0)
	ts.content_margin_left = 12
	ts.content_margin_right = 12
	ts.content_margin_top = 3
	ts.content_margin_bottom = 3
	tag.add_theme_stylebox_override("panel", ts)
	tag.position = Vector2(16, 14)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(UI.label("LIVE", 18, Color.WHITE, true))
	tile.add_child(tag)

	var tsize := int(clampf(h * 0.13, 22.0, 40.0))
	var info := VBoxContainer.new()
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.anchor_right = 1.0
	info.offset_left = 18
	info.offset_right = -18
	info.offset_top = -(h * 0.40)
	info.offset_bottom = -14
	info.add_theme_constant_override("separation", 0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(info)
	info.add_child(UI.spacer(false, true))
	var title := UI.label(str(ev.get("title", "")), tsize, UI.TEXT, true)
	title.clip_text = true
	info.add_child(title)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cd := UI.label(Content.remaining_text(ev), int(clampf(h * 0.09, 17.0, 24.0)), UI.CYAN, true)
	cd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(cd)
	foot.add_child(UI.spacer())
	var isz := int(clampf(h * 0.13, 24.0, 34.0))
	foot.add_child(UI.icon_rect("icon_currency_credits", isz))
	foot.add_child(UI.label("+%d" % int(ev.get("reward_credits", 0)), int(isz * 0.7), UI.AMBER, true))
	foot.add_child(UI.icon_rect("icon_currency_shards", isz))
	foot.add_child(UI.label("+%d" % int(ev.get("reward_shards", 0)), int(isz * 0.7), UI.AMBER, true))
	info.add_child(foot)
	_cd_labels.append({"label": cd, "ev": ev})

	if not own_button:
		UI.target(tile, "event_card" if idx == 0 else "event_card_%d" % idx)
		return tile      # the carousel handles taps and swipes itself
	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for st in ["normal", "hover", "pressed", "focus"]:
		hit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	hit.pressed.connect(_open_event.bind(str(ev["id"])))
	hit.button_down.connect(_tile_down.bind(tile))
	hit.button_up.connect(_tile_up.bind(tile))
	tile.add_child(hit)
	UI.target(tile, "event_card" if idx == 0 else "event_card_%d" % idx)
	return tile


func _tile_down(tile: Control) -> void:
	tile.pivot_offset = tile.size / 2.0
	tile.create_tween().tween_property(tile, "scale", Vector2(0.97, 0.97), 0.06)


func _tile_up(tile: Control) -> void:
	tile.create_tween().tween_property(tile, "scale", Vector2.ONE, 0.1)


func _set_image(img: TextureRect, src: String) -> void:
	var t: Texture2D = await Content.load_image(src)
	if is_instance_valid(img) and t != null:
		UI.crisp(img, t)


func _tick() -> void:
	for e in _cd_labels:
		if is_instance_valid(e["label"]):
			e["label"].text = Content.remaining_text(e["ev"])


func _open_event(id: String) -> void:
	Audio.play("ui_confirm")
	Game.selected_event = id
	Nav.go("res://scenes/event.tscn")


func _on_content_changed() -> void:
	var fresh := Content.active_events()
	if fresh.size() != _events.size():
		_events = fresh
		_build_left(get_viewport_rect().size)


# ----------------------------------------------------------------- buttons
func _on_primary() -> void:
	if Game.has_progress():
		if Orchestrator.begin(Game.selected_chapter):
			Nav.go("res://scenes/loading.tscn")
		else:
			UI.toast(self, "The next event is still being built", "icon_info")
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
