extends "res://scripts/screen.gd"
## Event page: banner, description, rewards, countdown and the world leaderboard.

func _init() -> void:
	screen_name = "event"
	bg_path = "bg/bg_chapters.webp"
	bg_dim = 0.62


func build() -> void:
	var ev := Content.get_event(Game.selected_event)
	make_top_bar("EVENT")
	if ev.is_empty():
		column.add_child(UI.label("This event is no longer available.", 30, UI.DIM, false))
		return
	var vp := get_viewport_rect().size
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	# ---- left: banner, text, rewards, play
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	# The banner is the flexible part: it takes whatever height the text and buttons leave over,
	# so PLAY MISSION always stays on screen (it used to be pushed off the bottom on 20:9 phones).
	var box := Control.new()
	box.custom_minimum_size = Vector2(0, 110)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.round_image(img, 20.0)
	box.add_child(img)
	var edge := Panel.new()
	edge.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.7), 20, 2, 0.2))
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(edge)
	left.add_child(box)
	_set_image(img, str(ev.get("image", "")))
	fade_in(box, 0.05)

	left.add_child(UI.label(str(ev.get("title", "")), 44, UI.TEXT, true))
	left.add_child(UI.label(str(ev.get("subtitle", "")), 26, UI.AMBER, true))
	var cd := UI.label(Content.remaining_text(ev), 26, UI.CYAN, true)
	left.add_child(cd)
	var desc := UI.label(str(ev.get("description", "")), 25, Color(0.82, 0.9, 0.96), false)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(100, 0)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(desc)

	var rewards := HBoxContainer.new()
	rewards.add_theme_constant_override("separation", 12)
	rewards.add_child(UI.label("REWARDS", 22, UI.DIM, true))
	rewards.add_child(UI.chip("icon_currency_credits", int(ev.get("reward_credits", 0))))
	rewards.add_child(UI.chip("icon_currency_shards", int(ev.get("reward_shards", 0))))
	left.add_child(rewards)
	var play := UI.button("PLAY MISSION", "primary", 32, 72)
	play.pressed.connect(func(): UI.toast(self, "The mission opens with the next update", "icon_info"))
	left.add_child(play)
	UI.target(play, "btn_event_play")

	# ---- right: leaderboard
	var rw := clampf(vp.x * 0.3, 400.0, 480.0)
	var right := UI.panel()
	right.custom_minimum_size = Vector2(rw, 0)
	body.add_child(right)
	fade_in(right, 0.15)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(UI.icon_rect("icon_trophy", 46))
	head.add_child(UI.label("WORLD RANKING", 30, UI.TEXT, true))
	rv.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	_fill_board(ev, list)


func _set_image(img: TextureRect, src: String) -> void:
	var t: Texture2D = await Content.load_image(src)
	if is_instance_valid(img) and t != null:
		UI.crisp(img, t)


func _fill_board(ev: Dictionary, list: VBoxContainer) -> void:
	var rows: Array = await Content.fetch_leaderboard(ev)
	if not is_instance_valid(list):
		return
	rows = rows.duplicate()
	rows.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	var rank := 1
	for r in rows:
		list.add_child(_board_row(rank, str(r["name"]), int(r["score"]), false))
		rank += 1
	var mine := int(Game.event_best.get(str(ev["id"]), 0))
	var sep := UI.label("- - - - - - - - - -", 18, UI.DIM, false)
	sep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(sep)
	list.add_child(_board_row(0, "YOU", mine, true))
	print("SEREN: leaderboard rows=%d" % rows.size())


func _board_row(rank: int, pname: String, score: int, me: bool) -> Control:
	var p := PanelContainer.new()
	var bg := Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.16) if me else Color(1, 1, 1, 0.04 if rank % 2 == 0 else 0.0)
	var s := UI.flat(bg, Color(0, 0, 0, 0), 10, 0, 0.0)
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var badge: Control
	if rank == 1:
		badge = UI.icon_rect("icon_trophy", 38)
	elif rank == 2:
		badge = UI.icon_rect("icon_rank_star", 38)
	elif rank == 3:
		badge = UI.icon_rect("icon_rank_chevrons", 38)
	else:
		var n := UI.label("-" if me else str(rank), 24, UI.DIM, true)
		n.custom_minimum_size = Vector2(38, 38)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge = n
	h.add_child(badge)
	var nm := UI.label(pname, 26, UI.AMBER if me else UI.TEXT, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(nm)
	var sc := UI.label("%d" % score if (score > 0 or not me) else "no score yet", 24, UI.CYAN, true)
	sc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(sc)
	return p
