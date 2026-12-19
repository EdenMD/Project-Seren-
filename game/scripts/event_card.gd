extends Control
## One live-event card for the vertical carousel, drawn with a 3D perspective tilt.
## The card UI lives in a SubViewport (crisp at the real screen resolution); a TextureRect shows it through a
## perspective shader: the further a card is from the centre, the more it tilts away (its right edge recedes
## toward a horizon line through the centre of the carousel), exactly like the design mock-up.
## The carousel calls set_pose() every frame while scrolling.

const UI = preload("res://scripts/ui.gd")
const TILT := 0.36             # perspective strength for a card one step away from the centre
const MARGIN := 18.0          # room around the card inside the viewport for the glow
const PAD_Y := 0.34            # the quad is this much taller than the card (x height, each side): a tilted card leaves its box

const SHADER := """
shader_type canvas_item;
uniform vec2 rect_size;
uniform vec2 tile_size;
uniform float pad_y;
uniform float a = 0.0;
uniform float hz = 0.0;
void fragment() {
	vec2 p = UV * rect_size - vec2(0.0, pad_y);
	float xo = p.x / tile_size.x;
	float den = 1.0 - a * xo;
	vec4 c = vec4(0.0);
	if (den > 0.001) {
		float u = xo / den;
		float z = 1.0 + a * u;
		float v = (hz + (p.y - hz) * z) / tile_size.y;
		float edge = min(min(u, 1.0 - u) * tile_size.x, min(v, 1.0 - v) * tile_size.y);
		if (edge > -1.0) {
			c = texture(TEXTURE, vec2(clamp(u, 0.0, 1.0), clamp(v, 0.0, 1.0)));
			c.a *= clamp(edge + 1.0, 0.0, 1.0);
		}
	}
	COLOR = c;
}
"""

var ev: Dictionary = {}
var tw := 400.0
var th := 220.0
var _sv: SubViewport
var _face: TextureRect
var _mat: ShaderMaterial
var _glow: Panel
var _timer_lbl: Label
var _pad := 0.0


func setup(event: Dictionary, w: float, h: float) -> void:
	ev = event
	tw = w
	th = h
	_pad = th * PAD_Y
	size = Vector2(tw, th)
	custom_minimum_size = size
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# card UI -> SubViewport at the real screen resolution
	var k := clampf(float(DisplayServer.window_get_size().y) / maxf(1.0, get_viewport_rect().size.y), 1.0, 2.5)
	_sv = SubViewport.new()
	_sv.transparent_bg = true
	_sv.disable_3d = true
	var vw := tw + 2.0 * MARGIN
	var vh := th + 2.0 * MARGIN
	_sv.size = Vector2i(int(vw * k), int(vh * k))
	_sv.size_2d_override = Vector2i(int(vw), int(vh))
	_sv.size_2d_override_stretch = true
	_sv.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	add_child(_sv)
	var vroot := Control.new()
	vroot.size = Vector2(vw, vh)
	vroot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sv.add_child(vroot)
	# glow border of the focused card: inside the viewport, so it tilts together with the card
	_glow = Panel.new()
	_glow.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 1.0), 22, 3, 0.9))
	_glow.position = Vector2(MARGIN, MARGIN)
	_glow.size = Vector2(tw, th)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vroot.add_child(_glow)
	var content := _build_content()
	content.position = Vector2(MARGIN, MARGIN)
	vroot.add_child(content)

	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("rect_size", Vector2(vw, vh + 2.0 * _pad))
	_mat.set_shader_parameter("tile_size", Vector2(vw, vh))
	_mat.set_shader_parameter("pad_y", _pad)
	_face = TextureRect.new()
	_face.texture = _sv.get_texture()
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_SCALE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_face.material = _mat
	_face.position = Vector2(-MARGIN, -MARGIN - _pad)
	_face.size = Vector2(vw, vh + 2.0 * _pad)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face)
	set_pose(0.0, th * 0.5)

	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(refresh_timer)
	add_child(t)


## d = signed distance from the centre in cards (0 = focused), hz = horizon line in card pixels from its top.
func set_pose(d: float, hz: float) -> void:
	var ad := clampf(absf(d), 0.0, 1.0)
	_mat.set_shader_parameter("a", TILT * ad)
	_mat.set_shader_parameter("hz", hz + MARGIN)
	_glow.modulate.a = 1.0 - ad


func refresh_timer() -> void:
	if _timer_lbl != null:
		_timer_lbl.text = Content.remaining_hms(ev)


func _pill(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var s := UI.flat(bg, border, 9, 1, 0.0)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build_content() -> Control:
	var radius := 22.0
	var root := Control.new()
	root.size = Vector2(tw, th)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.round_image(img, radius)
	root.add_child(img)
	_set_image(img, str(ev.get("image", "")))

	var shade := TextureRect.new()
	shade.texture = UI.gradient_v(0.18, 0.93)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.round_image(shade, radius)
	root.add_child(shade)

	var border := Panel.new()
	border.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), Color(0.8, 0.93, 1.0, 0.38), int(radius), 2, 0.0))
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(border)

	var fs := clampf(th * 0.075, 12.0, 17.0)
	# top row: LIVE EVENT + countdown
	var top := HBoxContainer.new()
	top.position = Vector2(14, 12)
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var live := _pill(Color(UI.RED.r, UI.RED.g, UI.RED.b, 0.92), Color(0, 0, 0, 0))
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 6)
	lrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := ColorRect.new()
	dot.color = Color.WHITE
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lrow.add_child(dot)
	lrow.add_child(UI.label("LIVE EVENT", int(fs), Color.WHITE, true))
	live.add_child(lrow)
	top.add_child(live)
	var tp := _pill(Color(0.03, 0.12, 0.2, 0.78), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.55))
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	trow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trow.add_child(UI.icon_rect("icon_timer_neon", int(fs * 1.15)))
	_timer_lbl = UI.label(Content.remaining_hms(ev), int(fs), UI.CYAN, true)
	trow.add_child(_timer_lbl)
	tp.add_child(trow)
	top.add_child(tp)
	root.add_child(top)

	# bottom block: title, subtitle, rewards + ENTER EVENT
	var info := VBoxContainer.new()
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.anchor_right = 1.0
	info.offset_left = 16
	info.offset_right = -16
	info.offset_top = -(th * 0.52)
	info.offset_bottom = -12
	info.add_theme_constant_override("separation", 0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info)
	info.add_child(UI.spacer(false, true))
	var title := UI.label(str(ev.get("title", "")), int(clampf(th * 0.115, 16.0, 32.0)), UI.TEXT, true)
	title.clip_text = true
	info.add_child(title)
	var sub := UI.label(str(ev.get("subtitle", "")).to_upper(), int(clampf(th * 0.06, 11.0, 15.0)), UI.DIM, false)
	sub.clip_text = true
	info.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, th * 0.035)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(gap)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 5)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var isz := int(clampf(th * 0.115, 20.0, 30.0))
	for r in [["icon_currency_credits", "reward_credits", "CREDITS"], ["icon_currency_shards", "reward_shards", "SHARDS"]]:
		foot.add_child(UI.icon_rect(r[0], isz))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -3)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(UI.label("+%d" % int(ev.get(r[1], 0)), int(isz * 0.72), UI.AMBER, true))
		col.add_child(UI.label(r[2], int(clampf(th * 0.045, 9.0, 12.0)), UI.DIM, false))
		foot.add_child(col)
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(4, 0)
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foot.add_child(sp)
	foot.add_child(UI.spacer())
	var enter := _pill(Color(0.88, 0.95, 1.0, 0.94), Color(1, 1, 1, 0.9))
	var ers := (enter.get_theme_stylebox("panel") as StyleBoxFlat)
	ers.set_corner_radius_all(14)
	ers.content_margin_left = 12
	ers.content_margin_right = 9
	ers.content_margin_top = 5
	ers.content_margin_bottom = 5
	var erow := HBoxContainer.new()
	erow.add_theme_constant_override("separation", 6)
	erow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var et := UI.label("ENTER EVENT", int(clampf(th * 0.06, 11.0, 15.0)), Color(0.03, 0.1, 0.18), true)
	erow.add_child(et)
	var ea := UI.icon_rect("icon_next_neon", int(clampf(th * 0.06, 11.0, 15.0)))
	ea.modulate = Color(0.03, 0.2, 0.3)
	erow.add_child(ea)
	enter.add_child(erow)
	enter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(enter)
	info.add_child(foot)
	return root


func _set_image(img: TextureRect, src: String) -> void:
	var t: Texture2D = await Content.load_image(src)
	if is_instance_valid(img) and t != null:
		UI.crisp(img, t)
