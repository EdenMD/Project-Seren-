extends Control
## Vertical snap-scroll carousel ("coverflow"), built for landscape screens.
## Three items are visible: the focused one in the centre is full size and fully opaque, the one above and the
## one below are smaller and faded. Swipe up/down (or flick) and the items glide and always snap so ONE item is
## exactly centred; while an item moves toward the centre it grows smoothly, moving away it shrinks.
##
## Usage:  var c = preload("res://scripts/event_carousel.gd").new()
##         c.setup(tile_controls, tile_w, tile_h)        # tiles must NOT take mouse input themselves
##         c.activated.connect(func(i): ...)             # tap on the centred item
##         c.focused.connect(func(i): ...)               # a new item snapped into the centre

signal activated(index: int)
signal focused(index: int)

const SIDE_SCALE := 0.74       # size of the neighbours relative to the centre item
const SIDE_ALPHA := 0.55       # opacity of the neighbours
const DRAG_DEADZONE := 12.0    # px before a press becomes a drag (so a tap never scrolls by accident)
const FLING := 0.10            # how far a flick carries (items per item/second of release speed)

var tw := 480.0
var th := 200.0
var gap := 12.0
var tiles: Array = []
var pos := 0.0:                # fractional index of the item in the centre (0.0 = first item centred)
	set(v):
		pos = v
		_apply()

var _down := false
var _dragging := false
var _down_pos := Vector2.ZERO
var _start_pos := 0.0
var _vel := 0.0                # items per second
var _last_ms := 0
var _tween: Tween = null
var _index := 0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	resized.connect(_apply)


func setup(items: Array, tile_w: float, tile_h: float, gap_px := 12.0) -> void:
	tw = tile_w
	th = tile_h
	gap = gap_px
	tiles = items
	for t in tiles:
		var c: Control = t
		c.size = Vector2(tw, th)
		c.custom_minimum_size = Vector2(tw, th)
		c.pivot_offset = c.size / 2.0
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	pos = 0.0


func count() -> int:
	return tiles.size()


func current() -> int:
	return _index


func _step() -> float:
	return th * (1.0 + SIDE_SCALE) * 0.5 + gap      # distance between the centres of two neighbouring items


func _offset(d: float) -> float:
	var a := absf(d)
	var y := _step() * a if a <= 1.0 else _step() + (a - 1.0) * (th * SIDE_SCALE + gap)
	return y * signf(d)


func _apply() -> void:
	var n := tiles.size()
	for i in n:
		var t: Control = tiles[i]
		var d := float(i) - pos
		var a := absf(d)
		var s := lerpf(1.0, SIDE_SCALE, clampf(a, 0.0, 1.0))
		if a > 1.0:
			s = SIDE_SCALE * lerpf(1.0, 0.85, clampf(a - 1.0, 0.0, 1.0))
		var al := lerpf(1.0, SIDE_ALPHA, clampf(a, 0.0, 1.0))
		if a > 1.0:
			al = lerpf(SIDE_ALPHA, 0.0, clampf(a - 1.0, 0.0, 1.0))
		t.scale = Vector2(s, s)
		t.modulate.a = al
		t.visible = al > 0.01
		t.z_index = 20 - int(minf(a, 5.0) * 4.0)
		t.position = Vector2(size.x * 0.5, size.y * 0.5 + _offset(d)) - t.size * 0.5
	queue_redraw()


func _draw() -> void:
	var n := tiles.size()
	if n < 2:
		return
	var x := size.x - 10.0
	var y0 := size.y * 0.5 - float(n - 1) * 10.0
	for i in n:
		var near := clampf(1.0 - absf(float(i) - pos), 0.0, 1.0)
		var col := Color(0.22, 0.91, 1.0, 0.25 + 0.75 * near)
		draw_circle(Vector2(x, y0 + float(i) * 20.0), 4.0 + 3.0 * near, col)


# ---------------------------------------------------------------- scrolling
func scroll_to(i: int, secs := 0.28) -> void:
	i = clampi(i, 0, maxi(0, tiles.size() - 1))
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "pos", float(i), secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if i != _index:
		_index = i
		focused.emit(i)


func _rubber(v: float) -> float:
	var hi := float(maxi(0, tiles.size() - 1))
	if v < 0.0:
		return v * 0.35
	if v > hi:
		return hi + (v - hi) * 0.35
	return v


func _gui_input(event: InputEvent) -> void:
	if tiles.is_empty():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_down = true
				_dragging = false
				_down_pos = mb.position
				_start_pos = pos
				_vel = 0.0
				_last_ms = Time.get_ticks_msec()
				if _tween != null:
					_tween.kill()
			elif _down:
				_down = false
				if _dragging:
					_dragging = false
					var hi := float(tiles.size() - 1)
					scroll_to(roundi(clampf(pos + clampf(_vel * FLING, -1.5, 1.5), 0.0, hi)))
				else:
					_tap(mb.position)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll_to(_index - 1)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll_to(_index + 1)
			accept_event()
	elif event is InputEventMouseMotion and _down:
		var mm: InputEventMouseMotion = event
		var dy := mm.position.y - _down_pos.y
		if not _dragging and absf(dy) > DRAG_DEADZONE:
			_dragging = true
		if _dragging:
			var now := Time.get_ticks_msec()
			var dt := maxf(0.001, float(now - _last_ms) / 1000.0)
			_last_ms = now
			_vel = lerpf(_vel, -mm.relative.y / _step() / dt, 0.4)
			pos = _rubber(_start_pos - dy / _step())
		accept_event()


func _tap(p: Vector2) -> void:
	var best := -1
	var best_z := -999
	for i in tiles.size():
		var t: Control = tiles[i]
		if not t.visible:
			continue
		var c := t.position + t.size * 0.5
		var half := t.size * 0.5 * t.scale
		if absf(p.x - c.x) <= half.x and absf(p.y - c.y) <= half.y and t.z_index > best_z:
			best = i
			best_z = t.z_index
	if best == -1:
		return
	if best == _index:
		activated.emit(best)
	else:
		scroll_to(best)      # tapping a neighbour brings it to the centre
