extends "res://scripts/screen.gd"
## Main menu: live events as a 3D-tilted vertical carousel on the left, a glass panel with START / CHAPTERS /
## STORE / SETTINGS on the right, currency pills top-right, cinematic cyborg artwork behind it all.

const MAX_TILES := 12
const TAGLINE := "TACTICAL RPG"
const CARD_SCALE := 1.35      # event card size factor (1.0 = the first 0.0.26 draft)
const CarouselScript = preload("res://scripts/event_carousel.gd")
const EventCardScript = preload("res://scripts/event_card.gd")

var _left: Control
var _events: Array = []


func _init() -> void:
	screen_name = "menu"
	bg_path = "menu/bg_menu_v3.webp"
	bg_dim = 0.04


func build() -> void:
	var vp := get_viewport_rect().size
	var right_w := clampf(vp.x * 0.25, 330.0, 400.0)

	# readability gradients: darker toward both screen edges, the artwork stays clear in the middle
	for g in [[0.0, 0.5, 0.64, 0.0], [0.62, 1.0, 0.0, 0.62]]:
		var grad := TextureRect.new()
		grad.texture = UI.gradient_h(g[2], g[3])
		grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		grad.stretch_mode = TextureRect.STRETCH_SCALE
		grad.anchor_left = g[0]
		grad.anchor_right = g[1]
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

	# currency pills (top right) with "+" shortcuts to the store
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.add_theme_constant_override("separation", 10)
	chips.add_child(_chip("icon_currency_credits", Game.credits))
	chips.add_child(_chip("icon_currency_shards", Game.shards))
	right.add_child(chips)

	# glass panel
	var panel := PanelContainer.new()
	var ps := UI.flat(Color(0.04, 0.09, 0.14, 0.58), Color(0.78, 0.92, 1.0, 0.24), 22, 2, 0.0)
	ps.content_margin_left = 16
	ps.content_margin_right = 16
	ps.content_margin_top = 16
	ps.content_margin_bottom = 12
	ps.shadow_color = Color(0, 0, 0, 0.35)
	ps.shadow_size = 18
	panel.add_theme_stylebox_override("panel", ps)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	var has := Game.has_progress()
	var primary := UI.button("CONTINUE" if has else "START", "primary", 38, 82)
	primary.pressed.connect(_on_primary)
	col.add_child(primary)
	UI.target(primary, "btn_primary")

	# chapter card: title, progress bar, hint
	var info := PanelContainer.new()
	var inf := UI.flat(Color(0.02, 0.06, 0.1, 0.55), Color(0.78, 0.92, 1.0, 0.14), 14, 1, 0.0)
	inf.content_margin_left = 14
	inf.content_margin_right = 14
	inf.content_margin_top = 10
	inf.content_margin_bottom = 8
	info.add_theme_stylebox_override("panel", inf)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 6)
	info.add_child(iv)
	var ctitle := UI.label("CHAPTER 1: THE FIRST WAR", 19, UI.TEXT, true)
	ctitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	iv.add_child(ctitle)
	var pct := int(round(Game.chapter_progress(Game.selected_chapter) * 100.0)) if has else 0
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = float(pct)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", UI.flat(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 5, 0, 0.0))
	bar.add_theme_stylebox_override("fill", UI.flat(UI.CYAN, Color(0, 0, 0, 0), 5, 0, 0.35))
	prow.add_child(bar)
	prow.add_child(UI.label("%d%% COMPLETE" % pct, 15, UI.CYAN, true))
	iv.add_child(prow)
	var hint := UI.label("CONTINUE FROM LAST SAVE" if has else "BEGIN YOUR STORY", 14, UI.DIM, false)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	iv.add_child(hint)
	col.add_child(info)

	var b_ch := _nav_button("CHAPTERS", "icon_network_neon", "res://scenes/chapters.tscn", "btn_chapters")
	var b_st := _nav_button("STORE", "icon_store_neon", "res://scenes/store.tscn", "btn_store")
	var b_se := _nav_button("SETTINGS", "icon_cog_neon", "res://scenes/settings.tscn", "btn_settings")
	col.add_child(b_ch)
	col.add_child(b_st)
	col.add_child(b_se)
	col.add_child(UI.spacer(false, true))

	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size = Vector2(0, 46)
	var newg := UI.button("", "ghost", 18, 44)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		newg.add_theme_stylebox_override(st, UI.flat(Color(1, 1, 1, 0.06), Color(0.78, 0.92, 1.0, 0.38), 12, 2, 0.0))
	newg.custom_minimum_size = Vector2(156, 44)
	var nrow := HBoxContainer.new()
	nrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nrow.alignment = BoxContainer.ALIGNMENT_CENTER
	nrow.add_theme_constant_override("separation", 8)
	nrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nrow.add_child(UI.icon_rect("icon_refresh_neon", 22))
	var nlbl := UI.label("NEW GAME", 18, UI.TEXT, true)
	nlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nrow.add_child(nlbl)
	newg.add_child(nrow)
	newg.pressed.connect(_on_new_game)
	UI.target(newg, "btn_newgame")
	bottom.add_child(newg)
	bottom.add_child(UI.spacer())
	var ver := UI.label("v%s" % Game.VERSION, 18, UI.DIM, false)
	ver.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(ver)
	col.add_child(bottom)

	var i := 0
	for n in [chips, panel]:
		fade_in(n, 0.1 + 0.1 * i)
		i += 1

	_events = Content.active_events()
	_build_left(vp)
	Content.manifest_changed.connect(_on_content_changed)


func _chip(icon: String, amount: int) -> Control:
	var c := UI.chip(icon, amount)
	(c.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 8
	var plus := Button.new()
	plus.text = "+"
	plus.focus_mode = Control.FOCUS_NONE
	plus.custom_minimum_size = Vector2(36, 36)
	plus.add_theme_font_size_override("font_size", 26)
	plus.add_theme_color_override("font_color", UI.AMBER)
	plus.add_theme_color_override("font_hover_color", Color.WHITE)
	var f := UI.font(UI.FONT_BOLD)
	if f != null:
		plus.add_theme_font_override("font", f)
	for st in ["normal", "hover", "pressed", "focus"]:
		plus.add_theme_stylebox_override(st, UI.flat(Color(UI.AMBER.r, UI.AMBER.g, UI.AMBER.b, 0.18), Color(UI.AMBER.r, UI.AMBER.g, UI.AMBER.b, 0.85), 9, 2, 0.0))
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.wire(plus)
	plus.pressed.connect(func(): Nav.go("res://scenes/store.tscn"))
	c.get_child(0).add_child(plus)
	return c


func _nav_button(text: String, icon: String, scene: String, tname: String) -> Button:
	var b := UI.button(text, "secondary", 27, 62)
	b.icon = UI.tex("icon/%s.webp" % icon)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width", 30)
	b.add_theme_constant_override("h_separation", 18)
	b.pressed.connect(func(): Nav.go(scene))
	UI.target(b, tname)
	return b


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

	var small := _logo(minf(vp.x * 0.19, 310.0))
	_left.add_child(small)
	fade_in(small, 0.1)
	var tag := UI.label(" ".join(TAGLINE.split("")), 15, UI.CYAN, false)
	tag.position = Vector2(small.size.x * 0.42, small.size.y - 2.0)
	_left.add_child(tag)
	fade_in(tag, 0.2)

	var m := UI.safe_margins(get_viewport())
	var top := small.size.y + 22.0
	var avail_h := vp.y - float(m.y + m.w) - top - 4.0
	# centre card ~40% of the free height; the tilted neighbours fill in above and below it
	var th := clampf(avail_h * 0.40 * CARD_SCALE * clampf(float(Game.settings.get("card_size", 1.0)), 0.6, 1.5), 110.0, 400.0)
	var tw := th * 1.8
	var cards: Array = []
	for i in mini(_events.size(), MAX_TILES):
		var c: Control = EventCardScript.new()
		c.setup(_events[i], tw, th)
		UI.target(c, "event_card" if i == 0 else "event_card_%d" % i)
		cards.append(c)
	var car: Control = CarouselScript.new()
	car.anchor_bottom = 1.0
	car.offset_top = top
	car.offset_right = tw + 44.0
	_left.add_child(car)
	car.setup(cards, tw, th, 12.0)
	car.activated.connect(func(i: int): _open_event(str(_events[i]["id"])))
	car.focused.connect(func(_i: int): Audio.play("ui_click", -8.0))
	fade_in(car, 0.15)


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
