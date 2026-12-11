extends "res://scripts/screen.gd"
## Store shell: tabs + item grid. Placeholder items; real purchases come later.

const TABS := [
	{"key": "credits", "name": "CREDITS", "icon": "icon_coins_stack"},
	{"key": "outfits", "name": "OUTFITS", "icon": "icon_helmet"},
	{"key": "chapters", "name": "CHAPTERS", "icon": "icon_map"},
]
const ITEMS := {
	"credits": [
		{"name": "Handful of Credits", "icon": "icon_coins_pile", "note": "+500", "price": "$0.99"},
		{"name": "Stack of Credits", "icon": "icon_coins_stack", "note": "+1,800", "price": "$2.99"},
		{"name": "Credit Crate", "icon": "icon_chest_common", "note": "+5,000", "price": "$6.99"},
		{"name": "Shard Cluster", "icon": "icon_crystal_cluster_blue", "note": "+60 shards", "price": "$1.99"},
		{"name": "Shard Vault", "icon": "icon_chest_epic", "note": "+350 shards", "price": "$7.99"},
		{"name": "Genesis Hoard", "icon": "icon_chest_legendary", "note": "+900 shards", "price": "$17.99"},
	],
	"outfits": [
		{"name": "Field Vest", "icon": "icon_armor_vest", "note": "Outfit", "price": "120"},
		{"name": "Recon Helm", "icon": "icon_helmet", "note": "Outfit", "price": "150"},
		{"name": "Guardian Crest", "icon": "icon_shield_star", "note": "Emblem", "price": "90"},
		{"name": "Founder Crown", "icon": "icon_crown", "note": "Founder", "price": "300"},
	],
	"chapters": [
		{"name": "Chapter 2", "icon": "icon_lock", "note": "Classified", "price": "SOON"},
		{"name": "Chapter 3", "icon": "icon_lock", "note": "Classified", "price": "SOON"},
	],
}

var _grid_holder: Control
var _tab_buttons := {}


func _init() -> void:
	screen_name = "store"
	bg_path = "bg/bg_store.webp"
	bg_dim = 0.55


func build() -> void:
	make_top_bar("STORE")
	var vp := get_viewport_rect().size
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	var tabs := VBoxContainer.new()
	tabs.custom_minimum_size = Vector2(280, 0)
	tabs.add_theme_constant_override("separation", 12)
	body.add_child(tabs)
	var group := ButtonGroup.new()
	for t in TABS:
		var b := UI.button("  " + str(t["name"]), "seg", 28, 76)
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = UI.tex("icon/%s.webp" % str(t["icon"]))
		b.add_theme_constant_override("icon_max_width", 46)
		b.pressed.connect(_show_tab.bind(str(t["key"])))
		tabs.add_child(b)
		_tab_buttons[str(t["key"])] = b
		UI.target(b, "tab_%s" % str(t["key"]))
	tabs.add_child(UI.spacer(false, true))
	var note := UI.label("Purchases are not live yet.\nEverything here is a preview.", 20, UI.DIM, false)
	tabs.add_child(note)

	_grid_holder = Control.new()
	_grid_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_grid_holder)
	_tab_buttons["credits"].button_pressed = true
	_show_tab("credits")


func _show_tab(key: String) -> void:
	for c in _grid_holder.get_children():
		c.queue_free()
	var vp := get_viewport_rect().size
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid_holder.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4 if vp.x >= 1500.0 else 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	scroll.add_child(grid)
	var i := 0
	for item in ITEMS[key]:
		var card := _item_card(item, i)
		grid.add_child(card)
		fade_in(card, 0.05 * i)
		i += 1


func _item_card(item: Dictionary, idx: int) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := UI.flat(Color(UI.PANEL.r, UI.PANEL.g, UI.PANEL.b, 0.86), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.4), 18, 2, 0.12)
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var ic := UI.icon_rect(str(item["icon"]), 120)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var nm := UI.label(str(item["name"]), 26, UI.TEXT, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(80, 0)
	v.add_child(nm)
	var nt := UI.label(str(item["note"]), 22, UI.CYAN, false)
	nt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nt)
	var price := UI.button(str(item["price"]), "primary", 26, 62)
	price.pressed.connect(_on_price)
	v.add_child(price)
	if idx == 0:
		UI.target(price, "price_0")
	return p


func _on_price() -> void:
	UI.toast(self, "The store opens in a future update", "icon_info")
