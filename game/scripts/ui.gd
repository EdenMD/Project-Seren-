extends RefCounted
## Shared UI helpers (all static).  Use:   const UI = preload("res://scripts/ui.gd")
## Where a designed image exists (res://art/ui/...) it is used, otherwise a code-drawn placeholder.

const NAVY := Color("0B1220")
const PANEL := Color("101B33")
const CYAN := Color("38E8FF")
const BLUE := Color("3A7BFF")
const AMBER := Color("FFB454")
const RED := Color("FF3B5C")
const GREEN := Color("5CFFA0")
const TEXT := Color("EAF6FF")
const DIM := Color(0.62, 0.72, 0.82, 1.0)

const ART := "res://art/"
const FONT_BOLD := "res://assets/fonts/Rajdhani-Bold.ttf"
const FONT_SEMI := "res://assets/fonts/Rajdhani-SemiBold.ttf"

static var _fonts: Dictionary = {}

# Rounds the corners of a TextureRect (mask computed from the rect's own size).
const ROUND_SHADER := """shader_type canvas_item;
uniform float radius = 22.0;
uniform vec2 rect_size = vec2(100.0, 100.0);
varying vec2 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	vec2 p = local - rect_size * 0.5;
	vec2 b = rect_size * 0.5 - vec2(radius);
	vec2 d = abs(p) - b;
	float dist = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;
	COLOR.a *= 1.0 - smoothstep(-1.5, 0.5, dist);
}
"""


# ---------------------------------------------------------------- resources
static func font(path: String) -> Font:
	if _fonts.has(path):
		return _fonts[path]
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path) as Font
	_fonts[path] = f
	return f


static func tex(rel: String) -> Texture2D:
	var p: String = rel
	if not rel.begins_with("res://"):
		p = ART + rel
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


static func gradient_h(alpha_left: float, alpha_right: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.05, 0.10, alpha_left))
	g.set_color(1, Color(0.03, 0.05, 0.10, alpha_right))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 4
	t.fill_from = Vector2(0, 0.5)
	t.fill_to = Vector2(1, 0.5)
	return t


static func gradient_v(alpha_top: float, alpha_bottom: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.05, 0.10, alpha_top))
	g.set_color(1, Color(0.03, 0.05, 0.10, alpha_bottom))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 4
	t.height = 256
	t.fill_from = Vector2(0.5, 0)
	t.fill_to = Vector2(0.5, 1)
	return t


static func dot(radius: int, color: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	g.add_point(0.82, color)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = radius * 2
	t.height = radius * 2
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


# ------------------------------------------------------------------ styles
static func flat(bg: Color, border: Color, radius: int = 16, border_w: int = 2, glow: float = 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	if glow > 0.0:
		s.shadow_color = Color(border.r, border.g, border.b, glow)
		s.shadow_size = 14
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func nine(tex_rel: String, mx: int, my: int, cx: int, cy: int) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = tex(tex_rel)
	st.texture_margin_left = mx
	st.texture_margin_right = mx
	st.texture_margin_top = my
	st.texture_margin_bottom = my
	st.content_margin_left = cx
	st.content_margin_right = cx
	st.content_margin_top = cy
	st.content_margin_bottom = cy
	return st


static func glass() -> StyleBox:
	if tex("ui/ui_panel.webp") != null:
		return nine("ui/ui_panel.webp", 56, 56, 44, 36)
	var s := flat(Color(PANEL.r, PANEL.g, PANEL.b, 0.84), Color(CYAN.r, CYAN.g, CYAN.b, 0.45), 20, 2, 0.16)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 18
	s.content_margin_bottom = 18
	return s


static var _btn_tex: Dictionary = {}


## The button art scaled to `h` pixels tall (cached per art + height).
static func _button_tex(art: String, h: int) -> Texture2D:
	var key := "%s@%d" % [art, h]
	if _btn_tex.has(key):
		return _btn_tex[key]
	var src := tex(art)
	var out: Texture2D = src
	if src != null:
		var img := src.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var k := float(h) / float(img.get_height())
			img.resize(maxi(16, int(round(float(img.get_width()) * k))), h, Image.INTERPOLATE_LANCZOS)
			out = ImageTexture.create_from_image(img)
	_btn_tex[key] = out
	return out


static func _button_style(kind: String, state: String, height: int = 76) -> StyleBox:
	var art := "ui/ui_button_secondary.webp"
	if kind == "primary" or (kind == "seg" and state == "pressed"):
		art = "ui/ui_button_primary.webp"
	if state == "disabled":
		art = "ui/ui_button_disabled.webp"
	if kind != "ghost" and tex(art) != null:
		# The button art (512x128) has inner border lines at ~27% and ~74% of its height. Stretching it as a
		# nine-patch to a shorter button squashed those lines into the middle, right through the label.
		# So the art is scaled once to the button's exact height (cached) and only stretched sideways.
		var st := StyleBoxTexture.new()
		st.texture = _button_tex(art, height)
		var k := float(height) / 128.0
		var mx := maxi(int(round(70.0 * k)), 16)
		st.texture_margin_left = mx
		st.texture_margin_right = mx
		st.texture_margin_top = 0
		st.texture_margin_bottom = 0
		st.content_margin_left = maxi(int(round(58.0 * k)), 20)
		st.content_margin_right = st.content_margin_left
		st.content_margin_top = 4
		st.content_margin_bottom = 4
		if kind == "danger" and state != "disabled":
			st.modulate_color = Color(1.0, 0.45, 0.5)
		if state == "hover":
			st.modulate_color = Color(1.12, 1.12, 1.12)
		elif state == "pressed" and not (kind == "seg"):
			st.modulate_color = Color(0.78, 0.78, 0.78)
		return st
	# ---- code-drawn fallback
	var base := CYAN
	var bg := Color(0.06, 0.12, 0.22, 0.88)
	var glow := 0.0
	match kind:
		"primary":
			bg = Color(0.04, 0.34, 0.50, 0.96)
			glow = 0.45
		"danger":
			base = RED
			bg = Color(0.30, 0.06, 0.12, 0.92)
			glow = 0.35
		"ghost":
			bg = Color(0, 0, 0, 0.0)
			base = Color(CYAN.r, CYAN.g, CYAN.b, 0.0)
		_:
			base = Color(CYAN.r, CYAN.g, CYAN.b, 0.5)
	match state:
		"hover":
			bg = bg.lightened(0.12)
			glow *= 1.4
		"pressed":
			bg = bg.darkened(0.2)
			if kind == "seg":
				bg = Color(0.04, 0.36, 0.52, 0.98)
				base = CYAN
				glow = 0.4
		"disabled":
			bg = Color(0.08, 0.1, 0.14, 0.7)
			base = Color(0.4, 0.45, 0.5, 0.4)
			glow = 0.0
	return flat(bg, base, 16, 2, glow)


static func button(text: String, kind: String = "secondary", font_size: int = 28, height: int = 68) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_font_size_override("font_size", font_size)
	var f := font(FONT_BOLD)
	if f != null:
		b.add_theme_font_override("font", f)
	var dark := Color(0.02, 0.10, 0.18)
	var bright_primary := tex("ui/ui_button_primary.webp") != null
	if kind == "primary" and bright_primary:
		b.add_theme_color_override("font_color", dark)
		b.add_theme_color_override("font_hover_color", dark)
		b.add_theme_color_override("font_pressed_color", dark)
	else:
		b.add_theme_color_override("font_color", TEXT)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_pressed_color", dark if (kind == "seg" and bright_primary) else Color.WHITE)
		b.add_theme_color_override("font_hover_pressed_color", dark if (kind == "seg" and bright_primary) else Color.WHITE)
		if kind != "seg":
			b.add_theme_constant_override("outline_size", 5)
			b.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.14, 0.95))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.56, 0.62))
	b.add_theme_stylebox_override("normal", _button_style(kind, "normal", height))
	b.add_theme_stylebox_override("hover", _button_style(kind, "hover", height))
	b.add_theme_stylebox_override("pressed", _button_style(kind, "pressed", height))
	b.add_theme_stylebox_override("hover_pressed", _button_style(kind, "pressed", height))
	b.add_theme_stylebox_override("disabled", _button_style(kind, "disabled", height))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	wire(b)
	return b


static func _press_down(b: BaseButton) -> void:
	b.pivot_offset = b.size / 2.0
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.95, 0.95), 0.06)


static func _press_up(b: BaseButton) -> void:
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE, 0.10)


static func _play(b: BaseButton) -> void:
	Audio.play(str(b.get_meta("sfx", "ui_click")))


## Hooks up the click sound and the press animation. Safe to call twice on the same button
## (the second call only changes the sound) - connecting the same signals again is an engine error.
static func wire(b: BaseButton, sfx: String = "ui_click") -> void:
	b.set_meta("sfx", sfx)
	if b.has_meta("wired"):
		return
	b.set_meta("wired", true)
	b.pressed.connect(_play.bind(b))
	b.button_down.connect(_press_down.bind(b))
	b.button_up.connect(_press_up.bind(b))


# ------------------------------------------------------------------- widgets
static func label(text: String, size: int = 24, color: Color = TEXT, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var f := font(FONT_BOLD if bold else FONT_SEMI)
	if f != null:
		l.add_theme_font_override("font", f)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func icon_rect(icon: String, px: int = 48) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex("icon/%s.webp" % icon)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func icon_button(icon: String, px: int = 84) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = tex("icon/%s.webp" % icon)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(px, px)
	b.focus_mode = Control.FOCUS_NONE
	wire(b)
	return b


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", glass())
	return p


static func chip(icon: String, amount: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := flat(Color(PANEL.r, PANEL.g, PANEL.b, 0.88), Color(CYAN.r, CYAN.g, CYAN.b, 0.4), 28, 2, 0.0)
	s.content_margin_left = 10
	s.content_margin_right = 22
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(icon_rect(icon, 44))
	var l := label(str(amount), 28, TEXT, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	p.add_child(h)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func spacer(expand_h: bool = true, expand_v: bool = false) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand_h:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expand_v:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func slider(min_v: float, max_v: float, value: float, step: float = 0.01) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(0, 56)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track := flat(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 6, 0, 0.0)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := flat(Color(CYAN.r, CYAN.g, CYAN.b, 0.9), Color(0, 0, 0, 0), 6, 0, 0.0)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := dot(22, Color(0.9, 0.98, 1.0, 1.0))
	s.add_theme_icon_override("grabber", knob)
	s.add_theme_icon_override("grabber_highlight", knob)
	s.add_theme_icon_override("grabber_disabled", knob)
	return s


## Returns a copy of the texture with mipmaps, so big pictures shrunk onto small tiles stay sharp.
static func mip(t: Texture2D) -> Texture2D:
	if t == null:
		return null
	var img := t.get_image()
	if img == null:
		return t
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func crisp(r: TextureRect, t: Texture2D) -> void:
	r.texture = mip(t)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func round_image(r: TextureRect, radius: float = 22.0) -> void:
	var sh := Shader.new()
	sh.code = ROUND_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("radius", radius)
	r.material = m
	r.resized.connect(_update_round.bind(r))
	_update_round(r)


static func _update_round(r: TextureRect) -> void:
	if r.material is ShaderMaterial:
		(r.material as ShaderMaterial).set_shader_parameter("rect_size", r.size)


# --------------------------------------------------------------- safe area
static func safe_margins(vp: Viewport) -> Vector4i:
	var res := Vector4i(32, 20, 32, 20)           # left, top, right, bottom (viewport units)
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var vis := vp.get_visible_rect().size
	if win.x <= 0 or win.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return res
	var sx := vis.x / float(win.x)
	var sy := vis.y / float(win.y)
	var l := int(float(safe.position.x) * sx)
	var t := int(float(safe.position.y) * sy)
	var r := int(float(win.x - safe.end.x) * sx)
	var b := int(float(win.y - safe.end.y) * sy)
	return Vector4i(maxi(res.x, l + 16), maxi(res.y, t + 8), maxi(res.z, r + 16), maxi(res.w, b + 8))


# ------------------------------------------------------------- test hooks
static func target(c: Control, tname: String) -> void:
	if c.is_inside_tree():
		_report_target(c, tname)
	else:
		c.tree_entered.connect(_report_target.bind(c, tname), CONNECT_ONE_SHOT)


static func _report_target(c: Control, tname: String) -> void:
	# The node can leave the tree while we wait (the player navigated away) - re-check after every await.
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	var tree := c.get_tree()
	await tree.process_frame
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	await tree.process_frame
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	await tree.create_timer(0.7).timeout       # let intro animations finish
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	var vp := c.get_viewport().get_visible_rect().size
	var ctr := c.get_global_rect().get_center()
	print("SEREN: target %s %.4f %.4f" % [tname, ctr.x / vp.x, ctr.y / vp.y])


# ----------------------------------------------------------- toast / dialogs
static func toast(parent: Node, text: String, icon: String = "icon_saved") -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)
	var p := PanelContainer.new()
	if tex("ui/ui_toast.webp") != null:
		p.add_theme_stylebox_override("panel", nine("ui/ui_toast.webp", 64, 34, 52, 10))
	else:
		var s := flat(Color(PANEL.r, PANEL.g, PANEL.b, 0.95), Color(CYAN.r, CYAN.g, CYAN.b, 0.7), 30, 2, 0.35)
		s.content_margin_left = 16
		s.content_margin_right = 30
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(icon_rect(icon, 52))
	var l := label(text, 28, TEXT, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	p.add_child(h)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.0
	p.anchor_bottom = 0.0
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 22
	p.modulate.a = 0.0
	layer.add_child(p)
	Audio.play("toast_save")
	print("SEREN: toast %s" % text)
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(1.7)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(layer.queue_free)


static func confirm(parent: Node, title: String, text: String, yes_text: String, on_yes: Callable, danger: bool = false) -> void:
	var layer := CanvasLayer.new()
	layer.name = "ConfirmLayer"
	layer.layer = 95
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var p := panel()
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	v.custom_minimum_size = Vector2(620, 0)
	p.add_child(v)
	v.add_child(label(title, 38, AMBER if not danger else RED, true))
	var msg := label(text, 26, TEXT, false)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(580, 0)
	v.add_child(msg)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var no := button("CANCEL", "secondary", 28, 66)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var yes := button(yes_text, "danger" if danger else "primary", 28, 66)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(no)
	row.add_child(yes)
	v.add_child(row)
	no.pressed.connect(layer.queue_free)
	yes.pressed.connect(func():
		layer.queue_free()
		on_yes.call())
	target(yes, "confirm_yes")
	target(no, "confirm_no")
	Audio.play("ui_confirm", -6.0)
