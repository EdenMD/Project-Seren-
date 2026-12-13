extends "res://scripts/screen.gd"
## Chapter select: swipeable cards with a donut progress ring.

func _init() -> void:
	screen_name = "chapters"
	bg_path = "bg/bg_chapters.webp"
	bg_dim = 0.45


var _dl_buttons := {}


func build() -> void:
	make_top_bar("CHAPTERS")
	Content.download_progress.connect(_on_dl_progress)
	Content.download_finished.connect(_on_dl_finished)
	var vp := get_viewport_rect().size
	var card_h := minf(vp.y * 0.64, 500.0)
	var card_w := card_h * 0.8

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 40)
	pad.add_theme_constant_override("margin_right", 60)
	pad.add_theme_constant_override("margin_top", 34)
	pad.add_theme_constant_override("margin_bottom", 34)
	scroll.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 56)
	pad.add_child(row)

	var i := 0
	for ch in Game.CH.CHAPTERS:
		var card := _make_card(ch, card_w, card_h)
		row.add_child(card)
		fade_in(card, 0.1 + 0.1 * i)
		i += 1


func _make_card(ch: Dictionary, w: float, h: float) -> Control:
	var cid := str(ch["id"])
	var status := Content.chapter_status(cid) if bool(ch["locked"]) else "ready"
	var locked: bool = (status != "ready")
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(w, h)

	var art := TextureRect.new()
	UI.crisp(art, UI.tex(ch["card"]))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.clip_contents = true
	holder.add_child(art)

	var shade := TextureRect.new()
	shade.texture = UI.gradient_v(0.0, 0.92)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_top = 0.55
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shade)

	if UI.tex("ui/ui_card_frame.webp") != null:
		# the designed frame is 704x864 around a 640x800 card: 32 px larger on every side
		var fr := TextureRect.new()
		fr.texture = UI.tex("ui/ui_card_frame.webp")
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode = TextureRect.STRETCH_SCALE
		fr.anchor_right = 1.0
		fr.anchor_bottom = 1.0
		fr.offset_left = -w * 0.05
		fr.offset_right = w * 0.05
		fr.offset_top = -h * 0.04
		fr.offset_bottom = h * 0.04
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fr.modulate = Color(1, 1, 1, 0.45 if locked else 1.0)
		holder.add_child(fr)
	else:
		var frame := Panel.new()
		var fs := UI.flat(Color(0, 0, 0, 0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.35 if locked else 0.85), 14, 3, 0.25)
		frame.add_theme_stylebox_override("panel", fs)
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(frame)

	var info := VBoxContainer.new()
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.anchor_right = 1.0
	info.offset_left = 20
	info.offset_right = -20
	info.offset_top = -118
	info.offset_bottom = -16
	info.add_theme_constant_override("separation", 0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(UI.label("CHAPTER %d" % int(ch["number"]), 22, UI.AMBER, true))
	var title := UI.label(str(ch["title"]), 36, UI.TEXT, true)
	info.add_child(title)
	if locked:
		var note := "COMING SOON"
		if status == "download":
			note = "%d MB download" % int(Content.chapter_entry(cid).get("size_mb", 0))
		elif status == "downloading":
			note = "Downloading..."
		info.add_child(UI.label(note, 22, UI.DIM, false))
	else:
		var pct := int(round(Game.chapter_progress(str(ch["id"])) * 100.0))
		info.add_child(UI.label("%d%% complete" % pct, 22, UI.CYAN, false))
	holder.add_child(info)

	if not locked:
		var d := Donut.new()
		var ds := h * 0.22
		d.custom_minimum_size = Vector2(ds, ds)
		d.anchor_left = 1.0
		d.anchor_right = 1.0
		d.offset_left = -ds - 12
		d.offset_right = -12
		d.offset_top = 12
		d.offset_bottom = 12 + ds
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(d)
		d.set_value(Game.chapter_progress(str(ch["id"])), true)
	else:
		var lk := UI.icon_rect("icon_lock", 56)
		lk.anchor_left = 1.0
		lk.anchor_right = 1.0
		lk.offset_left = -70
		lk.offset_right = -14
		lk.offset_top = 14
		lk.offset_bottom = 70
		holder.add_child(lk)

	if status == "download" or status == "downloading":
		var dl := UI.button("DOWNLOAD" if status == "download" else "...", "primary", 24, 56)
		dl.icon = UI.tex("icon/icon_download.webp")
		dl.add_theme_constant_override("icon_max_width", 34)
		dl.anchor_left = 0.5
		dl.anchor_right = 0.5
		dl.anchor_top = 0.5
		dl.anchor_bottom = 0.5
		dl.offset_left = -110
		dl.offset_right = 110
		dl.offset_top = -28
		dl.offset_bottom = 28
		dl.pressed.connect(_start_download.bind(cid, dl))
		holder.add_child(dl)
		_dl_buttons[cid] = dl
		UI.target(dl, "btn_download_%s" % cid)

	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	hit.pressed.connect(_open.bind(ch))
	holder.add_child(hit)
	UI.target(holder, "card_%s" % str(ch["id"]))
	return holder


func _start_download(cid: String, btn: Button) -> void:
	btn.text = "0%"
	Content.download_chapter(cid)


func _on_dl_progress(cid: String, f: float) -> void:
	if _dl_buttons.has(cid) and is_instance_valid(_dl_buttons[cid]):
		_dl_buttons[cid].text = "%d%%" % int(f * 100.0)


func _on_dl_finished(cid: String, ok: bool) -> void:
	if ok:
		UI.toast(self, "Chapter downloaded", "icon_saved")
		get_tree().create_timer(1.2).timeout.connect(func(): get_tree().reload_current_scene())
	else:
		UI.toast(self, "Download failed - check your connection", "icon_warning")


func _open(ch: Dictionary) -> void:
	var st := Content.chapter_status(str(ch["id"])) if bool(ch["locked"]) else "ready"
	if st != "ready":
		if st == "download" or st == "downloading":
			return
	if st != "ready":
		Audio.play("ui_error")
		UI.toast(self, "Classified - coming in a future update", "icon_lock")
		return
	Audio.play("ui_confirm")
	Game.selected_chapter = str(ch["id"])
	Nav.go("res://scenes/briefing.tscn")
