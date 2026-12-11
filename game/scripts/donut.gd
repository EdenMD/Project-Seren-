extends Control
## Futuristic donut progress ring. Call set_value(0..1). Drawn in code (neon glow + tip dot).

var value := 0.0
var shown := 0.0
var thickness := 0.10
var show_text := true
var text_override := ""
var _font: Font = null
var _bar: TextureProgressBar = null
var _use_tex := false


func _ready() -> void:
	var path := "res://assets/fonts/Rajdhani-Bold.ttf"
	if ResourceLoader.exists(path):
		_font = load(path) as Font
	var under := "res://art/ui/ui_donut_track.webp"
	var over := "res://art/ui/ui_donut_fill.webp"
	if ResourceLoader.exists(under) and ResourceLoader.exists(over):
		_use_tex = true
		_bar = TextureProgressBar.new()
		_bar.texture_under = load(under) as Texture2D
		_bar.texture_progress = load(over) as Texture2D
		_bar.fill_mode = TextureProgressBar.FILL_CLOCKWISE
		_bar.min_value = 0.0
		_bar.max_value = 1.0
		_bar.step = 0.0001
		_bar.value = shown
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_bar)
		resized.connect(_layout_bar)
		_layout_bar()


func _layout_bar() -> void:
	if _bar == null:
		return
	var s := minf(size.x, size.y)
	var k := s / 512.0
	_bar.scale = Vector2(k, k)
	_bar.position = (size - Vector2(s, s)) / 2.0


func set_value(v: float, animate: bool = true) -> void:
	value = clampf(v, 0.0, 1.0)
	if animate and is_inside_tree():
		var tw := create_tween()
		tw.tween_method(_set_shown, shown, value, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_set_shown(value)


func _set_shown(v: float) -> void:
	shown = v
	if _bar != null:
		_bar.value = v
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 4.0:
		return
	var c := size / 2.0
	var th := s * thickness
	var r := s / 2.0 - th * 1.2
	draw_circle(c, s * 0.36, Color(0.03, 0.07, 0.14, 0.72))
	if not _use_tex:
		draw_arc(c, r, 0.0, TAU, 96, Color(0.22, 0.91, 1.0, 0.16), th, true)
	if shown > 0.002 and not _use_tex:
		var a0 := -PI / 2.0
		var a1 := a0 + TAU * shown
		var pts := maxi(8, int(96.0 * shown))
		draw_arc(c, r, a0, a1, pts, Color(0.23, 0.48, 1.0, 0.30), th * 2.1, true)
		draw_arc(c, r, a0, a1, pts, Color(0.23, 0.55, 1.0, 0.95), th * 1.15, true)
		draw_arc(c, r, a0, a1, pts, Color(0.22, 0.91, 1.0, 1.0), th * 0.7, true)
		var tip := c + Vector2(cos(a1), sin(a1)) * r
		draw_circle(tip, th * 0.75, Color(0.22, 0.91, 1.0, 0.35))
		draw_circle(tip, th * 0.45, Color(0.93, 0.99, 1.0, 1.0))
	if show_text:
		var f: Font = _font if _font != null else ThemeDB.fallback_font
		var txt := text_override if text_override != "" else "%d%%" % int(round(shown * 100.0))
		var fs := int(s * 0.27)
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(f, Vector2(c.x - w.x / 2.0, c.y + fs * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.92, 0.98, 1.0))
