extends "res://scripts/screen.gd"
## "Event complete" screen: the donut animates to the new chapter progress.

func _init() -> void:
	screen_name = "event_complete"
	bg_path = "bg/bg_chapters.webp"
	bg_dim = 0.6


func build() -> void:
	column.add_child(UI.spacer(false, true))
	var p := UI.panel()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(580, 0)
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var t := UI.label("EVENT COMPLETE", 52, UI.AMBER, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := UI.label(Orchestrator.last_event_name.to_upper(), 28, UI.TEXT, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var d := Donut.new()
	d.custom_minimum_size = Vector2(240, 240)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(d)
	d.set_value(Orchestrator.last_before, false)
	d.set_value(Orchestrator.last_after, true)
	var gain := int(round((Orchestrator.last_after - Orchestrator.last_before) * 100.0))
	var l := UI.label(("CHAPTER ONE  +%d%%" % gain) if gain > 0 else "CHAPTER ONE", 26, UI.CYAN, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var btn := UI.button("CONTINUE", "primary", 32, 78)
	btn.pressed.connect(func(): Nav.go_root("res://scenes/menu.tscn"))
	v.add_child(btn)
	var pad := Control.new()          # the panel art's bottom frame is taller than its content margin
	pad.custom_minimum_size = Vector2(0, 22)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pad)
	UI.target(btn, "btn_event_continue")
	column.add_child(UI.spacer(false, true))
	Audio.play("objective")
