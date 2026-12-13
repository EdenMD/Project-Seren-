extends "res://scripts/screen.gd"
## Loading screen between the briefing and gameplay: random background, a tip, a progress bar.

const TIPS := [
	"Dr. Venn guides you over the radio. Listen for your next objective.",
	"Your progress is saved automatically when an event is completed.",
	"Drag on the right side of the screen to look around.",
	"Open the pause menu at any time to save or take a break.",
	"Every choice you make shapes how the chapter unfolds.",
]
var TARGET := "res://main.tscn"

var _fill: ColorRect
var _bar_w := 600.0


func _init() -> void:
	screen_name = "loading"
	bg_path = "bg/bg_loading_0%d.webp" % (1 + randi() % 3)
	bg_dim = 0.18


func build() -> void:
	if Orchestrator.active():
		TARGET = Orchestrator.next_scene
	var vp := get_viewport_rect().size
	var shade := TextureRect.new()
	shade.texture = UI.gradient_v(0.0, 0.88)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_top = 0.5
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	move_child(shade, margin.get_index())

	column.add_child(UI.spacer(false, true))
	var title := UI.label("LOADING", 40, UI.CYAN, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_bar_w = minf(vp.x * 0.5, 720.0)
	var holder := CenterContainer.new()
	column.add_child(holder)
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.14)
	track.custom_minimum_size = Vector2(_bar_w, 8)
	holder.add_child(track)
	_fill = ColorRect.new()
	_fill.color = UI.CYAN
	_fill.size = Vector2(0, 8)
	track.add_child(_fill)
	var tip := UI.label("TIP:  " + str(TIPS[randi() % TIPS.size()]), 26, UI.TEXT, false)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(minf(vp.x * 0.7, 1000.0), 0)
	tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(tip)
	column.add_child(UI.spacer(false, false))
	_run()


func _run() -> void:
	ResourceLoader.load_threaded_request(TARGET)
	var t := 0.0
	while t < 1.8 or ResourceLoader.load_threaded_get_status(TARGET) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		t += get_process_delta_time()
		_fill.size.x = _bar_w * minf(t / 1.8, 0.97)
	_fill.size.x = _bar_w
	Nav.replace(TARGET)


func on_back() -> bool:
	return true
