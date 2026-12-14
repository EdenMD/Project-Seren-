extends "res://scripts/screen.gd"
## Chapter briefing: banner, story, the doctor's message, event list and the donut.

func _init() -> void:
	screen_name = "briefing"
	bg_path = "bg/bg_chapters.webp"
	bg_dim = 0.62


func build() -> void:
	var ch: Dictionary = Game.CH.get_chapter(Game.selected_chapter)
	make_top_bar("CHAPTER %d" % int(ch.get("number", 1)))
	var vp := get_viewport_rect().size

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	# ------------------------------------------------------------ left column
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	body.add_child(left)

	var banner_box := Control.new()
	banner_box.custom_minimum_size = Vector2(0, 190)
	var banner := TextureRect.new()
	UI.crisp(banner, UI.tex(str(ch.get("banner", ""))))
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.round_image(banner, 20.0)
	banner_box.add_child(banner)
	var edge := Panel.new()
	edge.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.6), 20, 2, 0.2))
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.add_child(edge)
	left.add_child(banner_box)
	fade_in(banner_box, 0.05)

	left.add_child(UI.label(str(ch.get("title", "")), 54, UI.TEXT, true))
	var syn := UI.label(str(ch.get("synopsis", "")), 26, Color(0.82, 0.9, 0.96), false)
	syn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	syn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	syn.custom_minimum_size = Vector2(100, 0)
	left.add_child(syn)
	left.add_child(UI.spacer(false, true))

	# the Orchestrator speaks
	var quote := UI.panel()
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 18)
	qrow.add_child(UI.icon_rect("icon_avatar_elias", 92))
	var qv := VBoxContainer.new()
	qv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qv.add_child(UI.label("DR. ELIAS VENN", 20, UI.AMBER, true))
	var qt := UI.label("\"Seren, stay close to the radio. I will guide you through this, one step at a time.\"", 25, UI.TEXT, false)
	qt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qt.custom_minimum_size = Vector2(100, 0)
	qt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qv.add_child(qt)
	qrow.add_child(qv)
	quote.add_child(qrow)
	left.add_child(quote)
	fade_in(quote, 0.3)

	# ----------------------------------------------------------- right column
	var rw := clampf(vp.x * 0.27, 360.0, 440.0)
	var right := UI.panel()
	right.custom_minimum_size = Vector2(rw, 0)
	body.add_child(right)
	fade_in(right, 0.15)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	right.add_child(rv)

	var done_pct := Game.chapter_progress(str(ch["id"]))
	var d := Donut.new()
	d.custom_minimum_size = Vector2(190, 190)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rv.add_child(d)
	d.set_value(done_pct, true)
	var cap := UI.label("CHAPTER PROGRESS", 20, UI.DIM, true)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(cap)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	var current := Game.next_event(str(ch["id"]))
	for e in ch.get("events", []):
		list.add_child(_event_row(e, current))

	var label := "PLAY"
	if done_pct >= 0.999:
		label = "REPLAY"
	elif Game.has_progress():
		label = "CONTINUE"
	var play := UI.button(label, "primary", 34, 78)
	play.pressed.connect(_on_play)
	rv.add_child(play)
	UI.target(play, "btn_play")


func _on_play() -> void:
	if Orchestrator.begin(Game.selected_chapter):
		Nav.go("res://scenes/loading.tscn")
	else:
		Audio.play("ui_error")
		UI.toast(self, "The next event is still being built", "icon_info")


func _event_row(e: Dictionary, current: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(0, 40)
	var done := Game.completed.has(e["id"])
	var is_now: bool = (not current.is_empty()) and current["id"] == e["id"]
	var icon := "icon_lock"
	var txt := "Classified"
	var col := UI.DIM
	if done:
		icon = "icon_check"
		txt = str(e["name"])
		col = UI.TEXT
	elif is_now:
		icon = "icon_nav_arrow"
		txt = str(e["name"])
		col = UI.AMBER
	var ic := UI.icon_rect(icon, 34)
	if not done and not is_now:
		ic.modulate = Color(1, 1, 1, 0.55)
	row.add_child(ic)
	var l := UI.label(txt, 24, col, is_now)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row
