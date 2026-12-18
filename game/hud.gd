extends GameHUD
## The game HUD = the circuit HUD (circuit/game_hud.gd: move pad, shoot / jump / reload / grenade / swap,
## health + armor, weapon panel, utility shop) plus what the game itself needs on top:
## look-drag, pause button, crosshair, hit marker and the red damage vignette.
## main.gd reads: move, look_delta, jump_held, jump_tapped and calls show_hitmarker() / damage_flash().

signal pause_requested

const ART := "res://art/hud/"

var move := Vector2.ZERO            # x = right, y = DOWN (-1 = forward), same convention as before
var look_delta := Vector2.ZERO
var jump_tapped := false            # set on press, cleared by the game (never missed, even at low fps)
var jump_held: bool:
	get:
		return b_jump != null and b_jump.down

var pause_btn: TextureButton
var stack: Array = []               # labels placed under the health bar (objective, FPS)

var _last_pad := Vector2.ZERO
var _tex := {}
var _hit_a := 0.0
var _hit_tex: Texture2D = null
var _dmg_a := 0.0


func _ready() -> void:
	super._ready()
	set_anchors_preset(Control.PRESET_TOP_LEFT)    # under a CanvasLayer the parent has no size: we size ourselves
	move_changed.connect(_on_pad_move)
	jumped.connect(func(): jump_tapped = true)
	looked.connect(func(r: Vector2): look_delta += r)
	pause_btn = UI.icon_button("icon_pause", 52)
	pause_btn.pressed.connect(func(): pause_requested.emit())
	add_child(pause_btn)
	add_blocker(pause_btn)
	UI.target(pause_btn, "btn_pause")
	get_viewport().size_changed.connect(_fit)
	_fit()
	layout()      # the base class laid out before the pause button existed


func _on_pad_move(v: Vector2) -> void:
	# The pad reports every frame; only write `move` when the pad value really changes, so code that sets
	# hud.move itself (the test bots) is not overwritten by an idle pad.
	if v != _last_pad:
		_last_pad = v
		move = Vector2(v.x, -v.y)


func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	queue_redraw()


func layout() -> void:
	super.layout()
	if pause_btn == null or size.x < 50.0:
		return
	var ps := maxf(40.0, b_util.radius * 2.0)
	pause_btn.custom_minimum_size = Vector2(ps, ps)
	pause_btn.size = Vector2(ps, ps)
	var c := b_util.center() + Vector2(0.0, b_util.radius + ps * 0.5 + 12.0)
	pause_btn.position = c - pause_btn.size * 0.5


func _process(delta: float) -> void:
	super._process(delta)
	var y := vitals.position.y + vitals.size.y * vitals.scale.y + 6.0
	for c in stack:
		if is_instance_valid(c):
			c.position = Vector2(vitals.position.x + 4.0, y)
			y += c.get_combined_minimum_size().y + 2.0


func _t(n: String) -> Texture2D:
	if not _tex.has(n):
		var p := ART + n + ".webp"
		_tex[n] = load(p) if ResourceLoader.exists(p) else null
	return _tex[n]


func show_hitmarker() -> void:
	var n := randi() % 4
	_hit_tex = _t("hud_hitmarker" if n == 0 else "hud_hitmarker_%02d" % (n + 1))
	_hit_a = 1.0
	create_tween().tween_method(_set_hit, 1.0, 0.0, 0.25)


func _set_hit(v: float) -> void:
	_hit_a = v
	queue_redraw()


func damage_flash() -> void:
	_dmg_a = 0.85
	create_tween().tween_method(_set_dmg, 0.85, 0.0, 0.7)


func _set_dmg(v: float) -> void:
	_dmg_a = v
	queue_redraw()


func _draw() -> void:
	var vp := size
	if _dmg_a > 0.01:
		var vt := _t("hud_damage_vignette")
		if vt != null:
			draw_texture_rect(vt, Rect2(Vector2.ZERO, vp), false, Color(1, 1, 1, _dmg_a))
	var m := vp / 2.0
	var ct := _t("hud_crosshair")
	if ct != null:
		draw_texture_rect(ct, Rect2(m - Vector2(28, 28), Vector2(56, 56)), false, Color(1, 1, 1, 0.9))
	else:
		var c := Color(1, 1, 1, 0.9)
		draw_line(m + Vector2(-14, 0), m + Vector2(-5, 0), c, 2.0)
		draw_line(m + Vector2(5, 0), m + Vector2(14, 0), c, 2.0)
		draw_line(m + Vector2(0, -14), m + Vector2(0, -5), c, 2.0)
		draw_line(m + Vector2(0, 5), m + Vector2(0, 14), c, 2.0)
	if _hit_a > 0.01 and _hit_tex != null:
		draw_texture_rect(_hit_tex, Rect2(m - Vector2(40, 40), Vector2(80, 80)), false, Color(1, 1, 1, _hit_a))
