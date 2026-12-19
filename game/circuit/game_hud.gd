class_name GameHUD
extends Control
## Full gaming HUD: move pad (left), shoot / jump / reload / grenade / utility (right),
## weapon panel + swap (top-right), health + armor (top-left), utility shop menu.
##
## Hook your game up through the signals below and the public API
## (take_damage, heal, add_grenades ...). All demo state (ammo, grenades, credits)
## lives in this script so you can swap it for your player's data.

signal move_changed(vec: Vector2)        ## -1..1, y up. Emitted every frame.
signal shot_fired(weapon: Dictionary)
signal jumped
signal reload_started(weapon: Dictionary)
signal reloaded(weapon: Dictionary)
signal grenade_thrown(left: int)
signal weapon_switched(weapon: Dictionary)
signal damaged(amount: float, hp: float, armor: float)
signal healed(amount: float, hp: float)
signal item_bought(item: String)
signal looked(rel: Vector2)              ## finger drag on the right side (camera look)
signal edit_selected(id: String)         ## edit mode: the player picked a control

const UI = preload("res://scripts/ui.gd")
const HudTheme = preload("res://scripts/hud_theme.gd")
## Size tuning (1.0 = the original 844x390 design, scaled to the screen height).
const PAD_MULT := 0.72       ## move pad
const BTN_MULT := 1.04       ## shoot / jump / reload / grenade (1.04 = the proportions of the original HTML HUD)
const SHOOT_MULT := 1.0      ## extra size factor for SHOOT only (1.0 = same base size as the HTML design)
const PANEL_MULT := 0.62     ## health + weapon panels
const MENU_MULT := 0.85      ## utility shop popup
const PAD_ZONE := 0.45       ## left 45% of the screen drives the pad, the rest looks around

var weapons: Array = [
    {"n": "AR-07 VANDAL", "k": "rifle", "mag": 30, "res": 120, "cur": 30, "rate": 0.11, "rl": 1.4, "dmg": 1.0},
    {"n": "SMG-3 HORNET", "k": "smg", "mag": 24, "res": 96, "cur": 24, "rate": 0.07, "rl": 1.2, "dmg": 0.7},
    {"n": "SG-12 BREAKER", "k": "sg", "mag": 6, "res": 30, "cur": 6, "rate": 0.65, "rl": 1.9, "dmg": 2.5},
    {"n": "P-9 SIDEARM", "k": "pistol", "mag": 12, "res": 60, "cur": 12, "rate": 0.22, "rl": 1.0, "dmg": 1.2},
]
var wi := 0
var grenades := 3
var packs := 1
var credits := 300

var pad: MovePad
var vitals: VitalsBar
var wpanel: WeaponPanel
var menu: UtilityMenu
var b_shoot: CircuitButton
var b_jump: CircuitButton
var b_reload: CircuitButton
var b_gren: CircuitButton
var b_swap: CircuitButton
var b_util: CircuitButton

var _backdrop: Control      ## soft dark discs behind the pad + buttons (additive glow is invisible on bright scenes)
var _buttons: Array = []
var _blockers: Array = []   ## Controls (e.g. the pause button) that swallow touches
var _touches := {}
## --- player layout: per-control position + size, saved in Game.settings["hud_layout"] ---------------
## id -> {"x": 0..1 of screen width, "y": 0..1 of screen height, "s": size factor}. Missing = the default.
const EDIT_IDS := ["pad", "shoot", "jump", "gren", "reload", "util"]
const EDIT_NAMES := {"pad": "MOVE PAD", "shoot": "SHOOT", "jump": "JUMP", "gren": "GRENADE", "reload": "RELOAD", "util": "SHOP"}
const SIZE_MIN := 0.5
const SIZE_MAX := 1.8
var edit_mode := false       ## true in the HUD editor: controls are dragged / selected instead of used
var edit_sel := ""
var layout_store: Dictionary = {}
var util_home := Vector2.ZERO        ## default centre of the utility button (the pause button hangs below it)
var util_home_r := 30.0
var _edit_drag := false
var _edit_off := Vector2.ZERO
var _fire_cd := 0.0
var _rl_dur := 1.4


func cur_weapon() -> Dictionary:
    return weapons[wi]


func _ready() -> void:
    var hl: Variant = Game.settings.get("hud_layout", {})
    if typeof(hl) != TYPE_DICTIONARY:
        hl = {}
    layout_store = hl
    Game.settings["hud_layout"] = layout_store      # same object: edits are saved with the settings
    HudTheme.apply()                                 # the player's colour for the pad + buttons
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE

    _backdrop = Control.new()
    _backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_backdrop)
    _backdrop.draw.connect(_draw_backdrop)

    vitals = VitalsBar.new()
    add_child(vitals)
    wpanel = WeaponPanel.new()
    wpanel.weapons = weapons
    add_child(wpanel)
    pad = MovePad.new()
    add_child(pad)

    b_shoot = _mk(CircuitButton.Kind.SHOOT)
    b_jump = _mk(CircuitButton.Kind.JUMP)
    b_reload = _mk(CircuitButton.Kind.RELOAD)
    b_gren = _mk(CircuitButton.Kind.GRENADE)
    b_swap = _mk(CircuitButton.Kind.SWAP)
    b_util = _mk(CircuitButton.Kind.UTIL)

    menu = UtilityMenu.new()
    add_child(menu)
    menu.buy_grenade.connect(func(): if credits >= UtilityMenu.COST_G: credits -= UtilityMenu.COST_G; grenades += 1; b_gren.fx_flash(0.8); b_gren.fx_badge(); item_bought.emit("grenade"); _refresh())
    menu.buy_pack.connect(func(): if credits >= UtilityMenu.COST_P: credits -= UtilityMenu.COST_P; packs += 1; item_bought.emit("pack"); _refresh())
    menu.use_pack.connect(func(): if packs > 0 and vitals.hp < vitals.hp_max: packs -= 1; heal(40.0); _refresh())
    menu.closed.connect(func(): b_util.active = false)

    vitals.damaged.connect(func(a, h, ar): damaged.emit(a, h, ar))
    vitals.healed.connect(func(a, h): healed.emit(a, h); _refresh())
    pad.moved.connect(func(v): move_changed.emit(v))
    apply_stats(Game.player_stats())
    resized.connect(layout)
    layout()
    _refresh()


func _mk(k: int) -> CircuitButton:
    var b := CircuitButton.new()
    b.kind = k
    add_child(b)
    _buttons.append(b)
    return b


# ---- layout (same look as the HTML version, scaled to the screen, safe-area aware) -----
func add_blocker(c: Control) -> void:
    _blockers.append(c)


func layout() -> void:
    var W := size.x
    var H := size.y
    if W < 50.0 or H < 50.0:
        return
    var sm := UI.safe_margins(get_viewport())
    var ml := maxf(14.0, float(sm.x) - 16.0)
    var mt := maxf(10.0, float(sm.y) - 8.0)
    var mr := maxf(14.0, float(sm.z) - 16.0)
    var mb := maxf(8.0, float(sm.w) - 8.0)

    var psize0 := minf(H * 0.76, W * 0.4) * PAD_MULT
    var psize := psize0 * size_factor("pad")
    pad.s = psize / (2.0 * MovePad.R)
    pad.size = Vector2(psize, psize)
    var pc := _placed("pad", Vector2(maxf(psize0 * 0.58, ml + psize0 * 0.5), H - maxf(psize0 * 0.58, mb + psize0 * 0.5)), W, H)
    pad.position = pc - pad.size * 0.5

    var rs := maxf(30.0, H * 0.12 * BTN_MULT)
    var rsb := rs * SHOOT_MULT
    var sc := Vector2(W - maxf(rs * 2.3, mr + rsb * 1.4), H - maxf(rs * 2.1, mb + rsb * 1.4))
    b_shoot.setup(CircuitButton.Kind.SHOOT, rs * SHOOT_MULT * size_factor("shoot"), _placed("shoot", sc, W, H))
    b_reload.setup(CircuitButton.Kind.RELOAD, rs * 0.72 * size_factor("reload"), _placed("reload", sc + _polar(190.0, rs * 3.1), W, H))
    b_gren.setup(CircuitButton.Kind.GRENADE, rs * 0.72 * size_factor("gren"), _placed("gren", sc + _polar(145.0, rs * 3.1), W, H))
    b_jump.setup(CircuitButton.Kind.JUMP, rs * 0.8 * size_factor("jump"), _placed("jump", sc + _polar(100.0, rs * 3.1), W, H))

    var pu := H / 390.0 * PANEL_MULT      # screen px per design unit for the two panels
    vitals.scale = Vector2(pu, pu)
    vitals.bar_width = minf(270.0, (W - ml - mr) / pu * 0.30)
    vitals.size = Vector2(vitals.bar_width + 70.0, 60.0)
    vitals.position = Vector2(ml, mt)
    wpanel.scale = Vector2(pu, pu)
    wpanel.size = Vector2(minf(270.0, (W - ml - mr) / pu * 0.28), 64.0)
    wpanel.position = Vector2(W - mr - wpanel.size.x * pu, mt)
    b_swap.setup(CircuitButton.Kind.SWAP, 20.0 * pu, wpanel.position + Vector2(wpanel.size.x - 30.0, wpanel.size.y * 0.5) * pu, true, 1.9)
    var ur := maxf(30.0, H * 0.12 * 0.62) * 0.55      # utility button keeps its small size
    util_home = Vector2(W - mr - ur * 1.1, wpanel.position.y + wpanel.size.y * pu + ur * 2.0)
    util_home_r = ur
    b_util.setup(CircuitButton.Kind.UTIL, ur * size_factor("util"), _placed("util", util_home, W, H), false, 1.5)
    var mk := H / 390.0 * MENU_MULT
    menu.set_ui_scale(clampf(mk, 1.0, 2.2))
    _backdrop.queue_redraw()


func _draw_backdrop() -> void:
    var tint := Color(0.012, 0.04, 0.09, 0.55)
    var tex := CFx.glow_tex()
    var pc := pad.position + pad.size * 0.5
    var pr := pad.size.x * 0.58
    _backdrop.draw_texture_rect(tex, Rect2(pc - Vector2(pr, pr), Vector2(pr, pr) * 2.0), false, tint)
    for b in _buttons:
        if b == b_swap:
            continue          # sits on the weapon panel, which has its own scrim
        var r: float = b.radius * 1.55
        _backdrop.draw_texture_rect(tex, Rect2(b.center() - Vector2(r, r), Vector2(r, r) * 2.0), false, tint)
    if edit_mode:
        var f := ThemeDB.fallback_font
        for id in EDIT_IDS:
            var c := edit_center(id)
            var rr := edit_radius(id)
            var sel: bool = (id == edit_sel)
            var col := Color(0.22, 0.91, 1.0, 1.0) if sel else Color(1, 1, 1, 0.35)
            _backdrop.draw_arc(c, rr * 1.12, 0.0, TAU, 56, col, 4.0 if sel else 2.0, true)
            var fs := int(clampf(rr * 0.32, 15.0, 26.0))
            _backdrop.draw_string(f, c + Vector2(-100.0, rr * 1.12 + float(fs) + 6.0), str(EDIT_NAMES[id]), HORIZONTAL_ALIGNMENT_CENTER, 200.0, fs, col)


func _polar(deg: float, r: float) -> Vector2:
    var a := deg_to_rad(deg)
    return Vector2(cos(a) * r, -sin(a) * r)


# ---- player layout / edit mode -------------------------------------------------
func size_factor(id: String) -> float:
    var o: Variant = layout_store.get(id, {})
    return clampf(float(o.get("s", 1.0)), SIZE_MIN, SIZE_MAX) if typeof(o) == TYPE_DICTIONARY else 1.0


func _placed(id: String, default_c: Vector2, W: float, H: float) -> Vector2:
    var o: Variant = layout_store.get(id, {})
    if typeof(o) == TYPE_DICTIONARY and o.has("x") and o.has("y"):
        return Vector2(clampf(float(o["x"]), 0.03, 0.97) * W, clampf(float(o["y"]), 0.05, 0.97) * H)
    return default_c


func edit_center(id: String) -> Vector2:
    match id:
        "pad":
            return pad.position + pad.size * 0.5
        "shoot":
            return b_shoot.center()
        "jump":
            return b_jump.center()
        "gren":
            return b_gren.center()
        "reload":
            return b_reload.center()
    return b_util.center()


func edit_radius(id: String) -> float:
    match id:
        "pad":
            return pad.size.x * 0.5
        "shoot":
            return b_shoot.radius
        "jump":
            return b_jump.radius
        "gren":
            return b_gren.radius
        "reload":
            return b_reload.radius
    return b_util.radius


func edit_select(id: String) -> void:
    edit_sel = id
    _backdrop.queue_redraw()
    edit_selected.emit(id)


func edit_set_size(id: String, f: float) -> void:
    var o: Dictionary = layout_store.get(id, {})
    o["s"] = clampf(f, SIZE_MIN, SIZE_MAX)
    layout_store[id] = o
    layout()


func edit_reset(id := "") -> void:
    if id == "":
        layout_store.clear()
    else:
        layout_store.erase(id)
    layout()


func _edit_pick(p: Vector2) -> String:
    var best := ""
    var best_d := 1.0
    for id in EDIT_IDS:
        var d := p.distance_to(edit_center(id)) / (edit_radius(id) * (1.0 if id == "pad" else 1.35))
        if d < best_d:
            best_d = d
            best = id
    return best


func _edit_move(id: String, c: Vector2) -> void:
    for b in _blockers:         # never park a control under the editor panel (it could not be grabbed again)
        if is_instance_valid(b) and b.is_visible_in_tree():
            var r: Rect2 = (b as Control).get_global_rect().grow(edit_radius(id) * 1.1)
            if r.has_point(c):
                var best := c
                var best_d := INF
                for q in [Vector2(r.position.x, c.y), Vector2(r.end.x, c.y), Vector2(c.x, r.position.y), Vector2(c.x, r.end.y)]:
                    var inside_screen: bool = q.x >= size.x * 0.03 and q.x <= size.x * 0.97 and q.y >= size.y * 0.05 and q.y <= size.y * 0.97
                    if inside_screen and q.distance_to(c) < best_d:
                        best_d = q.distance_to(c)
                        best = q
                c = best
    var o: Dictionary = layout_store.get(id, {})
    o["x"] = clampf(c.x / size.x, 0.03, 0.97)
    o["y"] = clampf(c.y / size.y, 0.05, 0.97)
    if not o.has("s"):
        o["s"] = 1.0
    layout_store[id] = o
    layout()


func _edit_input(event: InputEvent) -> void:
    var p := Vector2.ZERO
    var kind := 0          # 1 = down, 2 = move, 3 = up
    if event is InputEventScreenTouch:
        p = event.position
        kind = 1 if event.pressed else 3
    elif event is InputEventScreenDrag:
        p = event.position
        kind = 2
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        p = event.position
        kind = 1 if event.pressed else 3
    elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
        p = event.position
        kind = 2
    if kind == 1:
        if _blocked(p):
            return
        var id := _edit_pick(p)
        if id != "":
            edit_select(id)
            _edit_drag = true
            _edit_off = edit_center(id) - p
    elif kind == 2 and _edit_drag and edit_sel != "":
        _edit_move(edit_sel, p + _edit_off)
    elif kind == 3:
        _edit_drag = false


## Health / armor limits (and refill) from Game.player_stats(): later rank + assets decide them.
func apply_stats(st: Dictionary, refill := true) -> void:
    vitals.hp_max = float(st.get("hp_max", 100.0))
    vitals.armor_max = float(st.get("armor_max", 100.0))
    if refill:
        vitals.hp = vitals.hp_max
        vitals.armor = vitals.armor_max


# ---- gameplay API ----------------------------------------------------------
func take_damage(n: float) -> void:
    vitals.damage(n)


func heal(n: float) -> void:
    vitals.heal(n)


func add_grenades(n: int) -> void:
    grenades += n
    b_gren.fx_badge()
    _refresh()


func _refresh() -> void:
    menu.refresh(credits, grenades, packs, vitals.hp >= vitals.hp_max)
    b_gren.count = grenades
    b_gren.dim = grenades == 0


func _shoot_try() -> void:
    var w := cur_weapon()
    if int(w["cur"]) > 0 and not b_reload.busy:
        w["cur"] = int(w["cur"]) - 1
        wpanel.shot_flash(int(w["cur"]))
        b_shoot.fx_fire()
        shot_fired.emit(w)
    else:
        b_shoot.fx_deny()


func _reload_try() -> void:
    var w := cur_weapon()
    if b_reload.busy:
        return
    if int(w["cur"]) >= int(w["mag"]) or int(w["res"]) <= 0:
        b_reload.fx_deny()
        return
    _rl_dur = float(w["rl"])
    b_reload.busy = true
    b_reload.prog = 0.0
    b_reload.fx_flash(0.6)
    reload_started.emit(w)


func _swap_weapon() -> void:
    wi = (wi + 1) % weapons.size()
    wpanel.swap_anim(wi)
    b_swap.fx_flash(1.0)
    b_reload.busy = false
    b_reload.prog = 0.0
    weapon_switched.emit(cur_weapon())


func _throw_try() -> void:
    if grenades > 0:
        grenades -= 1
        b_gren.fx_throw()
        grenade_thrown.emit(grenades)
        _refresh()
    else:
        b_gren.fx_deny()


func _press(b: CircuitButton) -> void:
    b.down = true
    match b.kind:
        CircuitButton.Kind.SHOOT:
            _fire_cd = float(cur_weapon()["rate"])
            _shoot_try()
        CircuitButton.Kind.JUMP:
            b.fx_jump()
            jumped.emit()
        CircuitButton.Kind.RELOAD:
            _reload_try()
        CircuitButton.Kind.GRENADE:
            _throw_try()
        CircuitButton.Kind.SWAP:
            _swap_weapon()
        CircuitButton.Kind.UTIL:
            b.fx_flash(0.8)
            menu.toggle()
            b.active = menu.is_open()
            _refresh()


func _release(b: CircuitButton) -> void:
    b.down = false


func _process(delta: float) -> void:
    if b_shoot.down:
        _fire_cd -= delta
        if _fire_cd <= 0.0:
            _fire_cd = float(cur_weapon()["rate"])
            _shoot_try()
    if b_reload.busy:
        b_reload.prog += delta / _rl_dur
        if b_reload.prog >= 1.0:
            var w := cur_weapon()
            var take := mini(int(w["mag"]) - int(w["cur"]), int(w["res"]))
            w["cur"] = int(w["cur"]) + take
            w["res"] = int(w["res"]) - take
            b_reload.busy = false
            b_reload.prog = 0.0
            b_reload.fx_flash(1.0)
            reloaded.emit(w)
    b_reload.need = int(cur_weapon()["cur"]) == 0 and not b_reload.busy
    wpanel.index = wi
    wpanel.reloading = b_reload.busy
    wpanel.reload_prog = b_reload.prog


# ---- multi-touch input -------------------------------------------------------
func _hit(p: Vector2) -> CircuitButton:
    var best: CircuitButton = null
    var bd := 1e9
    for b in _buttons:
        var d: float = p.distance_to(b.center())
        if d <= b.radius * 1.4 and d < bd:
            best = b
            bd = d
    return best


func _input(event: InputEvent) -> void:
    if edit_mode:
        _edit_input(event)
        return
    if menu.is_open():
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            _touch_down(event.index, event.position)
        else:
            _touch_up(event.index)
    elif event is InputEventScreenDrag:
        var o: Variant = _touches.get(event.index)
        if o is String:
            if o == "pad":
                pad.drag(event.position)
            elif o == "look":
                looked.emit(event.relative)


func _blocked(p: Vector2) -> bool:
    for c in _blockers:
        if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
            return true
    return false


func _touch_down(idx: int, p: Vector2) -> void:
    if _blocked(p):
        return
    var b := _hit(p)
    if b != null:
        _touches[idx] = b
        _press(b)
    elif p.x < size.x * PAD_ZONE:
        if not pad.down:
            _touches[idx] = "pad"
            pad.begin(p)
    elif not _touches.values().has("look"):
        _touches[idx] = "look"


func _touch_up(idx: int) -> void:
    var o: Variant = _touches.get(idx)
    _touches.erase(idx)
    if o is String:
        if o == "pad":
            pad.end()
    elif o is CircuitButton:
        _release(o)


# ---- scripted input for tests / screenshots ----------------------------------
func sim_pad(is_down: bool, offset: Vector2) -> void:
    var c := pad.global_position + pad.size * 0.5
    if is_down:
        if pad.down:
            pad.drag(c + offset)
        else:
            pad.begin(c + offset)
    else:
        pad.end()


func sim_press(btn_name: String, is_down: bool) -> void:
    var b: CircuitButton = {"shoot": b_shoot, "jump": b_jump, "reload": b_reload, "grenade": b_gren, "swap": b_swap, "util": b_util}[btn_name]
    if is_down:
        _press(b)
    else:
        _release(b)
