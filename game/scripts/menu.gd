extends "res://scripts/screen.gd"
## Main menu.

func _init() -> void:
	screen_name = "menu"
	bg_path = "bg/bg_menu.webp"
	bg_dim = 0.06


func build() -> void:
	var vp := get_viewport_rect().size
	# readability gradient over the left side (where the buttons are)
	var grad := TextureRect.new()
	grad.texture = UI.gradient_h(0.9, 0.0)
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.anchor_right = 0.6
	grad.anchor_bottom = 1.0
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)
	move_child(grad, margin.get_index())

	# top row: game logo + currency
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	var lt := UI.tex("logo/logo_game.webp")
	var lw := minf(vp.x * 0.27, 440.0)
	var logo := TextureRect.new()
	logo.texture = lt
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var lh := lw * 0.44
	if lt != null:
		lh = lw * float(lt.get_height()) / float(lt.get_width())
	logo.custom_minimum_size = Vector2(lw, lh)
	top.add_child(logo)
	top.add_child(UI.spacer())
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 12)
	chips.add_child(UI.chip("icon_currency_credits", Game.credits))
	chips.add_child(UI.chip("icon_currency_shards", Game.shards))
	top.add_child(chips)
	column.add_child(top)
	fade_in(logo, 0.1)
	fade_in(chips, 0.3)

	column.add_child(UI.spacer(false, true))

	# button stack
	var bw := clampf(vp.x * 0.27, 340.0, 440.0)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	stack.custom_minimum_size = Vector2(bw, 0)
	var has := Game.has_progress()
	var primary := UI.button("CONTINUE" if has else "START", "primary", 38, 88)
	stack.add_child(primary)
	primary.pressed.connect(_on_primary)
	UI.target(primary, "btn_primary")
	var sub := UI.label("", 22, UI.CYAN, false)
	var pct := int(round(Game.chapter_progress(Game.selected_chapter) * 100.0))
	sub.text = ("Chapter 1  -  %d%% complete" % pct) if has else "Chapter 1  -  The First War"
	stack.add_child(sub)
	var b_ch := UI.button("CHAPTERS", "secondary", 30, 66)
	var b_st := UI.button("STORE", "secondary", 30, 66)
	var b_se := UI.button("SETTINGS", "secondary", 30, 66)
	stack.add_child(b_ch)
	stack.add_child(b_st)
	stack.add_child(b_se)
	b_ch.pressed.connect(func(): Nav.go("res://scenes/chapters.tscn"))
	b_st.pressed.connect(func(): Nav.go("res://scenes/store.tscn"))
	b_se.pressed.connect(func(): Nav.go("res://scenes/settings.tscn"))
	UI.target(b_ch, "btn_chapters")
	UI.target(b_st, "btn_store")
	UI.target(b_se, "btn_settings")
	column.add_child(stack)
	var i := 0
	for n in [primary, sub, b_ch, b_st, b_se]:
		fade_in(n, 0.25 + 0.08 * i)
		i += 1

	# bottom row
	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size = Vector2(0, 56)
	var newg := UI.button("NEW GAME", "ghost", 24, 52)
	newg.custom_minimum_size = Vector2(190, 52)
	newg.pressed.connect(_on_new_game)
	UI.target(newg, "btn_newgame")
	bottom.add_child(newg)
	bottom.add_child(UI.spacer())
	var ver := UI.label("v%s" % Game.VERSION, 22, UI.DIM, false)
	ver.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(ver)
	column.add_child(bottom)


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
	UI.confirm(self, "QUIT?", "Leave The Last Genesis?", "QUIT", func(): get_tree().quit(), false)
	return true
