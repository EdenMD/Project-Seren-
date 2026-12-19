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

const UI = preload("res://scripts/ui.gd")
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
var _fire_cd := 0.0
var _rl_dur := 1.4


func cur_weapon() -> Dictionary:
    return weapons[wi]


func _ready() -> void:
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

    var psize := minf(H * 0.76, W * 0.4) * PAD_MULT
    pad.s = psize / (2.0 * MovePad.R)
    pad.size = Vector2(psize, psize)
    var pc := Vector2(maxf(psize * 0.58, ml + psize * 0.5), H - maxf(psize * 0.58, mb + psize * 0.5))
    pad.position = pc - pad.size * 0.5

    var rs := maxf(30.0, H * 0.12 * BTN_MULT)
    var rsb := rs * SHOOT_MULT
    var sc := Vector2(W - maxf(rs * 2.3, mr + rsb * 1.4), H - maxf(rs * 2.1, mb + rsb * 1.4))
    b_shoot.setup(CircuitButton.Kind.SHOOT, rs * SHOOT_MULT, sc)
    b_reload.setup(CircuitButton.Kind.RELOAD, rs * 0.72, sc + _polar(190.0, rs * 3.1))
    b_gren.setup(CircuitButton.Kind.GRENADE, rs * 0.72, sc + _polar(145.0, rs * 3.1))
    b_jump.setup(CircuitButton.Kind.JUMP, rs * 0.8, sc + _polar(100.0, rs * 3.1))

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
    b_util.setup(CircuitButton.Kind.UTIL, ur, Vector2(W - mr - ur * 1.1, wpanel.position.y + wpanel.size.y * pu + ur * 2.0), false, 1.5)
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


func _polar(deg: float, r: float) -> Vector2:
    var a := deg_to_rad(deg)
    return Vector2(cos(a) * r, -sin(a) * r)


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
