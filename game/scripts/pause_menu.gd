extends CanvasLayer
## Pause overlay used by the gameplay scene.

const UI = preload("res://scripts/ui.gd")
signal resumed


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.08, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var p := UI.panel()
	center.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(440, 0)
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var t := UI.label("PAUSED", 54, UI.TEXT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var resume := UI.button("RESUME", "primary", 32, 80)
	resume.pressed.connect(func(): resumed.emit())
	v.add_child(resume)
	var save := UI.button("SAVE PROGRESS", "secondary", 28, 68)
	save.pressed.connect(_on_save)
	v.add_child(save)
	var quit := UI.button("QUIT TO MENU", "danger", 28, 68)
	quit.pressed.connect(_on_quit)
	v.add_child(quit)
	UI.target(resume, "btn_resume")
	UI.target(save, "btn_save")
	UI.target(quit, "btn_quit")
	print("SEREN: paused")


func _on_save() -> void:
	Game.save_game()
	UI.toast(self, "Progress saved", "icon_saved")


func _on_quit() -> void:
	UI.confirm(self, "QUIT TO MENU?", "Progress is saved when an event is completed. The current event restarts.", "QUIT", _do_quit, true)


func _do_quit() -> void:
	Nav.go_root("res://scenes/menu.tscn")
