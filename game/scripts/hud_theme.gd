extends RefCounted
## HUD colour chosen by the player (Settings > Interface, or the HUD editor).
## Only the CONTROLS (move pad + buttons) are recoloured; health / armor colours stay separate on purpose.

const UI = preload("res://scripts/ui.gd")
const DEFAULT := "4fd8ff"
const PRESETS := [
	["CYAN", "4fd8ff"], ["BLUE", "5a8dff"], ["GREEN", "4dffa0"], ["AMBER", "ffb84d"],
	["RED", "ff5a6e"], ["PINK", "ff5ce1"], ["VIOLET", "a77bff"], ["WHITE", "e8f6ff"],
]


static func hex() -> String:
	var h := str(Game.settings.get("hud_color", DEFAULT)).trim_prefix("#").to_lower()
	return h if Color.html_is_valid(h) else DEFAULT


static func current() -> Color:
	return Color.html(hex())


static func apply() -> void:
	CFx.set_accent(current())


## Colour picker row: preset swatches + a free hue slider. Changes apply live and are saved.
static func swatch_row(on_change: Callable = Callable()) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var btns: Array = []
	for p in PRESETS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(52, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("hex", str(p[1]))
		row.add_child(b)
		btns.append(b)
	var hue := UI.slider(0.0, 1.0, current().h, 0.01)
	hue.custom_minimum_size = Vector2(0, 44)
	var paint := func() -> void:
		var cur := hex()
		for b in btns:
			var col := Color.html(str(b.get_meta("hex")))
			var sel: bool = (str(b.get_meta("hex")) == cur)
			for st in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, UI.flat(col, Color(1, 1, 1, 0.95) if sel else Color(0, 0, 0, 0.4), 26, 4 if sel else 2, 0.0))
	paint.call()
	for b in btns:
		b.pressed.connect(func() -> void:
			Game.set_setting("hud_color", str(b.get_meta("hex")))
			apply()
			paint.call()
			hue.set_value_no_signal(current().h)
			if on_change.is_valid():
				on_change.call())
	hue.value_changed.connect(func(v: float) -> void:
		Game.settings["hud_color"] = Color.from_hsv(v, 0.72, 1.0).to_html(false)
		apply()
		paint.call()
		if on_change.is_valid():
			on_change.call())
	hue.drag_ended.connect(func(_c: bool) -> void: Game.save_settings())
	box.add_child(hue)
	return box
