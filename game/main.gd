extends Node3D
## Seren - first person test: realistic open-source (CC0) world, touch controls, shooting.
## Everything is built in code. Assets come from res://assets/manifest.gd (made by the
## workflow); if they are missing the game falls back to plain shapes.

const SPEED := 5.0
const JUMP_VELOCITY := 5.5
const GRAVITY := 18.0
const LOOK_SENS := 0.12      # degrees per screen pixel (scaled by the Look speed setting)

const UI = preload("res://scripts/ui.gd")
const RadioScript = preload("res://scripts/radio.gd")
const PauseScript = preload("res://scripts/pause_menu.gd")
const Donut = preload("res://scripts/donut.gd")
const KitLevels = preload("res://scripts/kit_levels.gd")
const PlayerBody = preload("res://scripts/player_body.gd")
const SentryScript = preload("res://enemies/sentry.gd")
const PLAYER_DAMAGE := 20.0           # per rifle hit (a Sentry has 240 HP = 12 hits)
const MAX_SENTRIES := 6

# The first event ("A Normal Day"): the Orchestrator (Dr. Venn) guides Seren step by step.
const EVENT_ID := "prologue"
const STEPS := [
	{"id": "move", "emo": "neutral", "obj": "Walk forward",
		"text": "Seren, can you hear me? Good. Start by walking forward. Slowly."},
	{"id": "look", "emo": "neutral", "obj": "Look around",
		"text": "Now look around. Tell me what you see."},
	{"id": "fire", "emo": "worried", "obj": "Fire your weapon",
		"text": "I know it is frightening, but you may need this. Fire at the ground."},
	{"id": "jump", "emo": "neutral", "obj": "Jump",
		"text": "Last test. Jump for me."},
]
const GUN_REST := Vector3(0.22, -0.2, -0.45)

# Props you drop into game/props/<name>.glb  ->  target size in metres (longest horizontal side)
const USER_PROPS := {"car": 4.5, "prop1": 2.0, "prop2": 2.0, "prop3": 2.0}
const PROP_SLOTS := [Vector3(5, 0, -8), Vector3(-6, 0, -9), Vector3(10, 0, -3), Vector3(-10, 0, -4)]

var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var hud: Control
var gun: Node3D
var flash: MeshInstance3D
var flash_sprite: Sprite3D = null
var _flash_tex: Array = []
var _hole_tex: Array = []
var health := 100.0
var fps_label: Label
var obj_label: Label
var radio = null
var _pause = null
var _look_sens := LOOK_SENS
var _quality := 1
var _step := -1
var _step_wait := 0.0
var _start_pos := Vector3.ZERO
var _yaw_acc := 0.0
var _did_fire := false
var _did_jump := false
var _event_done := false
var _low := false          # emulator test build: lighter rendering so tests run fast
var _fps_timer := 0.0

var _assets: Dictionary = {}
var _pitch := 0.0
var _fire_cd := 0.0
var _logged_move := false
var _logged_jump := false
var _logged_look := false
var _logged_fire := false
var _logged_hit := false


# ---- kit levels (Lab Kit / Military Base Kit) ----
var _kit_mode := false
var _kit_name := ""
var _kit := {}
var _kit_room := -1
var _kit_done := false
var _spawn_pos := Vector3(0, 1.0, 0)
var _bot: Node = null


func _ready() -> void:
	Nav.register(scene_file_path)
	_low = OS.has_feature("emulator")
	_quality = int(Game.settings.get("quality", 1))
	_look_sens = LOOK_SENS * float(Game.settings.get("look", 1.0))
	if _low:
		get_viewport().scaling_3d_scale = 0.5
	elif _quality == 0:
		get_viewport().scaling_3d_scale = 0.7
	if ResourceLoader.exists("res://assets/manifest.gd"):
		var m: Script = load("res://assets/manifest.gd")
		if m != null:
			_assets = m.get_script_constant_map().get("DATA", {})
	if OS.get_environment("SEREN_LEVEL") != "":
		Game.dev_level = OS.get_environment("SEREN_LEVEL")      # test runs / CI
	_kit_name = Game.dev_level
	if _kit_name == "":
		_kit_name = OS.get_environment("SEREN_LEVEL")      # dev / CI override
	Game.dev_level = ""                  # one-shot: the next normal play starts the regular level
	if _kit_name == "" and Orchestrator.active():
		_kit_name = Orchestrator.level
	_kit_mode = KitLevels.has(_kit_name)
	var props := 0
	if _kit_mode:
		_kit = KitLevels.build(self, _kit_name)
		_spawn_pos = (_kit["spawn"] as Vector3) + Vector3(0, 1.0, 0)
		print("SEREN: kit level %s built (%s)" % [_kit_name, str(_kit["title"])])
	else:
		_build_environment()
		_build_backdrop()
		_build_ground()
		props = _scatter_props()
		_spawn_user_props()
	_build_player()
	_build_ui()
	print("SEREN: ready")
	print("SEREN: assets sky=%s ground=%d models=%d props=%d" % [
		str(_assets.get("sky", "") != ""), _assets.get("ground", {}).size(), _assets.get("models", []).size(), props])
	print("SEREN: screen gameplay")
	if _kit_mode:
		player.position = _spawn_pos
		_start_pos = player.position
		obj_label.text = "LEVEL:  " + str(_kit["title"])
		_kit_tick()
		if OS.get_environment("SEREN_BOT") != "1":          # the walk-through test bot has no enemies
			_spawn_kit_enemies()
		if OS.get_environment("SEREN_BOT") in ["1", "2"]:
			_bot = preload("res://scripts/kit_bot.gd").new()
			add_child(_bot)
		return
	_start_pos = player.position
	get_tree().create_timer(1.6).timeout.connect(_begin_step.bind(0))


func _tex(path: String) -> Texture2D:
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _build_environment() -> void:
	var env := Environment.new()
	var sky_tex := _tex(_assets.get("sky", ""))
	if sky_tex != null:
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = sky_tex
		var sky := Sky.new()
		sky.sky_material = pano
		env.background_mode = Environment.BG_SKY
		env.sky = sky
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.62, 0.78, 0.95)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.76, 0.88)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.80, 0.88)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_energy = 1.3
	sun.shadow_enabled = (not _low) and _quality > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)


func _build_backdrop() -> void:
	# A painted city skyline wrapped around the play area (ground level = the 75% line of the picture).
	var t := UI.tex("backdrop/backdrop_city_day.webp")
	if t == null:
		return
	var radius := 150.0
	var height := 200.0
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 64
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = t
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.disable_fog = true
	cyl.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.position = Vector3(0.0, height * 0.25, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.set_meta("ground", true)
	body.position = Vector3(0, -0.5, 0)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(400, 1, 400)
	var mat := StandardMaterial3D.new()
	var g: Dictionary = _assets.get("ground", {})
	var diffuse := _tex(g.get("diffuse", ""))
	if diffuse != null:
		mat.albedo_texture = diffuse
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.25, 0.25, 0.25)   # one texture repeat per 4 m
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var nrm := _tex(g.get("normal", ""))
		if nrm != null:
			mat.normal_enabled = true
			mat.normal_texture = nrm
		var rgh := _tex(g.get("rough", ""))
		if rgh != null:
			mat.roughness_texture = rgh
	else:
		mat.albedo_color = Color(0.42, 0.5, 0.36)
		mat.roughness = 1.0
	mesh.material = mat
	mi.mesh = mesh
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	col.shape = shape
	body.add_child(col)
	add_child(body)


func _combined_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var t: Transform3D = root.global_transform.affine_inverse() * mi.global_transform
			var a: AABB = t * mi.get_aabb()
			if first:
				result = a
				first = false
			else:
				result = result.merge(a)
	return result


func _add_box_collision(node: Node3D) -> void:
	var aabb := _combined_aabb(node)
	if aabb.size.length() < 0.05:
		return
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = aabb.size
	col.shape = box
	body.add_child(col)
	node.add_child(body)
	body.position = aabb.get_center()


func _scatter_props() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208
	var models: Array = _assets.get("models", [])
	var cache := {}
	var placed := 0
	for i in (14 if (_low or _quality == 0) else 40):
		var angle := rng.randf() * TAU
		var dist := rng.randf_range(7.0, 70.0)
		var pos := Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		var inst: Node3D = null
		if not models.is_empty():
			var path: String = models[rng.randi() % models.size()]
			if not cache.has(path):
				cache[path] = load(path) if ResourceLoader.exists(path) else null
			var scene := cache[path] as PackedScene
			if scene != null:
				inst = scene.instantiate() as Node3D
		if inst == null:
			# fallback: plain grey block
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(rng.randf_range(1, 3), rng.randf_range(1, 4), rng.randf_range(1, 3))
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.5, 0.5, 0.52)
			bm.material = m
			mi.mesh = bm
			mi.position.y = bm.size.y / 2.0
			inst = Node3D.new()
			inst.add_child(mi)
		inst.position = pos
		inst.rotation.y = rng.randf() * TAU
		add_child(inst)
		_add_box_collision(inst)
		placed += 1
	return placed


func _spawn_user_props() -> void:
	var slot := 0
	for pname in USER_PROPS:
		var path := "res://props/%s.glb" % pname
		if not ResourceLoader.exists(path):
			continue
		var scene := load(path) as PackedScene
		if scene == null:
			print("SEREN: prop %s failed to load" % pname)
			continue
		var holder := Node3D.new()
		add_child(holder)                       # holder sits at the origin while we measure
		var inst := scene.instantiate() as Node3D
		holder.add_child(inst)
		var target: float = USER_PROPS[pname]
		var box := _combined_aabb(holder)
		var longest := maxf(box.size.x, box.size.z)
		if longest < 0.0001:
			print("SEREN: prop %s is empty" % pname)
			continue
		inst.scale = Vector3.ONE * (target / longest)
		box = _combined_aabb(holder)            # measure again after scaling
		inst.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)  # centred, on the ground
		holder.position = PROP_SLOTS[slot % PROP_SLOTS.size()]
		_add_box_collision(holder)
		slot += 1
		print("SEREN: prop %s loaded size=%s" % [pname, str(box.size.snapped(Vector3(0.01, 0.01, 0.01)))])


func _place_fitted(scene: PackedScene, pos: Vector3, target: float, by_height: bool) -> Node3D:
	# Instances a model, scales it so its height (or longest side) = target metres, sits it on the ground.
	var holder := Node3D.new()
	add_child(holder)
	var inst := scene.instantiate() as Node3D
	if inst == null:
		holder.queue_free()
		return null
	holder.add_child(inst)
	var box := _combined_aabb(holder)
	var dim: float = box.size.y if by_height else maxf(box.size.x, box.size.z)
	if dim < 0.0001:
		holder.queue_free()
		return null
	inst.scale = Vector3.ONE * (target / dim)
	box = _combined_aabb(holder)
	inst.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
	holder.position = pos
	return holder


func _build_player() -> void:
	player = PlayerBody.new()
	player.damaged.connect(take_damage)
	player.position = Vector3(0, 1.0, 0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
	player.add_child(col)
	add_child(player)

	head = Node3D.new()
	head.position = Vector3(0, 0.7, 0)    # eye height 1.6 m above the feet
	player.add_child(head)

	cam = Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.05
	cam.far = 400.0
	head.add_child(cam)
	cam.make_current()

	# Simple gun model on the camera
	gun = Node3D.new()
	gun.position = GUN_REST
	var body_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 0.1, 0.42)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.12, 0.12, 0.14)
	gm.metallic = 0.6
	gm.roughness = 0.4
	bm.material = gm
	body_mesh.mesh = bm
	gun.add_child(body_mesh)
	flash = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.8, 0.3)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.7, 0.2)
	fm.emission_energy_multiplier = 3.0
	sm.material = fm
	flash.mesh = sm
	flash.position = Vector3(0, 0, -0.3)
	flash.visible = false
	gun.add_child(flash)
	for n in range(1, 7):
		var ft := UI.tex("hud/hud_muzzle_flash%s.webp" % ("" if n == 1 else "_%02d" % n))
		if ft != null:
			_flash_tex.append(ft)
	if not _flash_tex.is_empty():
		flash_sprite = Sprite3D.new()
		flash_sprite.texture = _flash_tex[0]
		flash_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		flash_sprite.shaded = false
		flash_sprite.transparent = true
		flash_sprite.pixel_size = 0.0014
		flash_sprite.position = Vector3(0, 0, -0.32)
		flash_sprite.visible = false
		gun.add_child(flash_sprite)
	for n in range(1, 9):
		var ht := UI.tex("hud/hud_bullet_hole%s.webp" % ("" if n == 1 else "_%02d" % n))
		if ht != null:
			_hole_tex.append(ht)
	cam.add_child(gun)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = preload("res://hud.gd").new()
	layer.add_child(hud)

	obj_label = UI.label("", 24, UI.TEXT, true)
	obj_label.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.14, 1.0))
	obj_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(obj_label)

	fps_label = UI.label("", 20, Color(1, 1, 0.5), true)
	fps_label.visible = bool(Game.settings.get("fps_counter", true))
	fps_label.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.14, 1.0))
	fps_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(fps_label)

	hud.pause_requested.connect(_toggle_pause)
	hud.shot_fired.connect(_on_hud_shot)
	hud.grenade_thrown.connect(_on_grenade)
	hud.weapon_switched.connect(func(w): print("SEREN: weapon %s" % w["k"]))
	hud.stack = [obj_label, fps_label]

	radio = RadioScript.new()
	layer.add_child(radio)


func take_damage(amount: float) -> void:
	hud.take_damage(amount)           # armor absorbs first, then health
	health = hud.vitals.hp
	hud.damage_flash()
	Audio.play("ui_error", -6.0)
	print("SEREN: hp %d" % int(health))
	if health <= 0.0:
		hud.vitals.armor = hud.vitals.armor_max
		hud.heal(hud.vitals.hp_max)
		health = hud.vitals.hp
		player.position = _spawn_pos
		player.velocity = Vector3.ZERO


# ---- pause / Android Back ----------------------------------------------------
func on_back() -> bool:
	_toggle_pause()
	return true


func _toggle_pause() -> void:
	if _pause != null:
		_pause.queue_free()
		_pause = null
		get_tree().paused = false
		print("SEREN: resumed")
		return
	_pause = PauseScript.new()
	_pause.resumed.connect(_toggle_pause)
	add_child(_pause)
	get_tree().paused = true


# ---- the Orchestrator: guides the player through the event ---------------------
func _begin_step(i: int) -> void:
	if i >= STEPS.size():
		_finish_event()
		return
	_step = i
	var st: Dictionary = STEPS[i]
	_did_fire = false
	_did_jump = false
	_yaw_acc = 0.0
	_start_pos = player.position
	obj_label.text = "OBJECTIVE:  " + str(st["obj"])
	radio.say("elias", str(st["text"]))
	print("SEREN: objective %s start" % str(st["id"]))


func _step_done() -> bool:
	var st: Dictionary = STEPS[_step]
	match str(st["id"]):
		"move":
			var d := player.position - _start_pos
			return Vector2(d.x, d.z).length() >= 3.0
		"look":
			return _yaw_acc >= 25.0
		"fire":
			return _did_fire
		"jump":
			return _did_jump
	return false


func _check_step(delta: float) -> void:
	if _step < 0 or _event_done:
		return
	if _step_wait > 0.0:
		_step_wait -= delta
		if _step_wait <= 0.0:
			_begin_step(_step + 1)
		return
	if _step_done():
		print("SEREN: objective %s done" % str(STEPS[_step]["id"]))
		Audio.play("objective")
		obj_label.text = "OBJECTIVE COMPLETE"
		_step_wait = 2.2


func _finish_event() -> void:
	if _event_done:
		return
	_event_done = true
	if Orchestrator.active():
		obj_label.text = ""
		radio.say("elias", "That is it. You did well, Seren. Come back to me.", 2.0)
		print("SEREN: level street_walk done")
		get_tree().create_timer(3.0).timeout.connect(Orchestrator.advance)
		return
	var before := Game.chapter_progress(Game.selected_chapter)
	Game.complete_event(EVENT_ID)
	var after := Game.chapter_progress(Game.selected_chapter)
	obj_label.text = ""
	radio.say("elias", "That is it. You did well, Seren. Come back to me.", 2.0)
	UI.toast(self, "Progress saved", "icon_saved")
	print("SEREN: event %s complete" % EVENT_ID)
	get_tree().create_timer(2.6).timeout.connect(_show_event_complete.bind(before, after))


func _show_event_complete(before: float, after: float) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 70
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.08, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var p := UI.panel()
	center.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(560, 0)
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var t := UI.label("EVENT COMPLETE", 50, UI.AMBER, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := UI.label("A NORMAL DAY", 28, UI.TEXT, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var d := Donut.new()
	d.custom_minimum_size = Vector2(230, 230)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(d)
	d.set_value(before, false)
	d.set_value(after, true)
	var gain := int(round((after - before) * 100.0))
	var l := UI.label("CHAPTER ONE  +%d%%" % gain if gain > 0 else "CHAPTER ONE", 26, UI.CYAN, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var btn := UI.button("CONTINUE", "primary", 32, 78)
	btn.pressed.connect(func(): Nav.go_root("res://scenes/menu.tscn"))
	v.add_child(btn)
	UI.target(btn, "btn_event_continue")
	Audio.play("ui_confirm")
	print("SEREN: event-complete shown")


func _get_move_input() -> Vector2:
	var v: Vector2 = hud.move
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.limit_length(1.0)


func _apply_look(d: Vector2) -> void:
	if not _logged_look and d.length() > 1.0:
		_logged_look = true
		print("SEREN: looked")
	_yaw_acc += absf(d.x) * _look_sens
	player.rotate_y(deg_to_rad(-d.x * _look_sens))
	var dy := d.y * (-1.0 if bool(Game.settings.get("invert_y", false)) else 1.0)
	_pitch = clampf(_pitch - dy * _look_sens, -80.0, 80.0)
	head.rotation_degrees.x = _pitch


func _on_hud_shot(w: Dictionary) -> void:
	_fire(float(w.get("dmg", 1.0)), true)      # the HUD already handled ammo and fire rate


func _on_grenade(_left: int) -> void:
	# Lob point = where the crosshair hits (max 22 m); after 1.2 s it hurts every enemy within 6 m.
	Audio.play("whoosh", -2.0)
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + (-cam.global_transform.basis.z) * 22.0)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var at: Vector3 = hit.position if not hit.is_empty() else from + (-cam.global_transform.basis.z) * 22.0
	get_tree().create_timer(1.2).timeout.connect(func():
		Audio.play("shoot", 2.0)
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node3D and e.has_method("hurt") and e.global_position.distance_to(at) < 6.0:
				e.hurt(PLAYER_DAMAGE * 4.0, e.global_position + Vector3(0, 1.0, 0))
		print("SEREN: grenade boom"))


func _fire(dmg_mult := 1.0, force := false) -> void:
	if _fire_cd > 0.0 and not force:
		return
	_fire_cd = 0.18
	_did_fire = true
	Audio.play("shoot", -4.0)
	if bool(Game.settings.get("vibration", true)):
		Input.vibrate_handheld(25)
	if not _logged_fire:
		_logged_fire = true
		print("SEREN: fired")
	# recoil + muzzle flash
	gun.position = GUN_REST + Vector3(0.0, 0.02, 0.07)
	create_tween().tween_property(gun, "position", GUN_REST, 0.12)
	if flash_sprite != null:
		flash_sprite.texture = _flash_tex[randi() % _flash_tex.size()]
		flash_sprite.visible = true
		get_tree().create_timer(0.06).timeout.connect(func(): flash_sprite.visible = false)
	else:
		flash.visible = true
		get_tree().create_timer(0.05).timeout.connect(func(): flash.visible = false)
	# hit scan from the centre of the screen
	var from := cam.global_position
	var to := from + (-cam.global_transform.basis.z) * 120.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		if not _logged_hit:
			_logged_hit = true
			print("SEREN: hit")
		var collider: Object = hit.collider
		if collider != null and not collider.has_meta("ground"):
			hud.show_hitmarker()
		if collider != null and collider.has_method("hurt"):
			collider.hurt(PLAYER_DAMAGE * dmg_mult, hit.position)      # enemy: no bullet hole, just the hit effects
			return
		if not _hole_tex.is_empty():
			var hole := Sprite3D.new()
			hole.texture = _hole_tex[randi() % _hole_tex.size()]
			hole.pixel_size = 0.0007
			hole.shaded = false
			hole.transparent = true
			add_child(hole)
			var nrm: Vector3 = hit.normal
			hole.global_position = hit.position + nrm * 0.012
			var upv := Vector3.UP if absf(nrm.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
			hole.look_at(hole.global_position + nrm, upv, true)
			get_tree().create_timer(14.0).timeout.connect(hole.queue_free)
		else:
			var mark := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.06
			sm.height = 0.12
			var mm := StandardMaterial3D.new()
			mm.albedo_color = Color(0.05, 0.05, 0.05)
			sm.material = mm
			mark.mesh = sm
			add_child(mark)
			mark.global_position = hit.position + hit.normal * 0.02
			get_tree().create_timer(10.0).timeout.connect(mark.queue_free)


func _physics_process(delta: float) -> void:
	_fire_cd = maxf(0.0, _fire_cd - delta)

	var look: Vector2 = hud.look_delta
	hud.look_delta = Vector2.ZERO
	if look != Vector2.ZERO:
		_apply_look(look)

	var want_jump: bool = hud.jump_held or hud.jump_tapped or Input.is_key_pressed(KEY_SPACE)
	var want_fire: bool = Input.is_key_pressed(KEY_F)       # keyboard only; the on-screen button goes through hud.shot_fired
	hud.jump_tapped = false

	var input := _get_move_input()
	var dir: Vector3 = player.global_transform.basis * Vector3(input.x, 0.0, input.y)
	dir.y = 0.0
	player.velocity.x = dir.x * SPEED
	player.velocity.z = dir.z * SPEED

	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif want_jump:
		player.velocity.y = JUMP_VELOCITY
		_did_jump = true
		Audio.play("jump", -3.0)
		if not _logged_jump:
			_logged_jump = true
			print("SEREN: jumped")

	player.move_and_slide()

	if input.length() > 0.1 and not _logged_move:
		_logged_move = true
		print("SEREN: moved")

	if want_fire:
		_fire()

	if _kit_mode:
		_kit_tick()
	else:
		_check_step(delta)

	if player.position.y < -15.0:
		player.position = _spawn_pos
		player.velocity = Vector3.ZERO


var _kills := 0


func _spawn_kit_enemies() -> void:
	var pts: Array = _kit.get("enemy_spawns", [])
	var n := 0
	for p in pts:
		if n >= MAX_SENTRIES:
			break
		var e = SentryScript.new()
		e.position = (p as Vector3) + Vector3(0, 0.05, 0)        # set before entering the tree
		add_child(e)
		e.target = player
		e.died.connect(_on_enemy_died)
		n += 1
	print("SEREN: enemies spawned %d" % n)


func _on_enemy_died(_e) -> void:
	_kills += 1
	print("SEREN: enemy down %d" % _kills)


## Kit levels: switch the lighting mood per room, log room changes, finish when the last room is reached.
func _kit_tick() -> void:
	if _kit.is_empty() or _kit_done:
		return
	var p := Vector2(player.global_position.x, player.global_position.z)
	var rooms: Array = _kit["rooms"]
	for i in range(rooms.size()):
		if (rooms[i]["rect"] as Rect2).has_point(p):
			if i != _kit_room:
				_kit_room = i
				KitLevels.apply_room_env(cam, rooms[i])
				print("SEREN: kit room %d %s" % [i, str(rooms[i]["id"])])
			break
	var g: Vector3 = _kit["goal"]
	if Vector2(g.x, g.z).distance_to(p) < 3.0:
		_kit_done = true
		print("SEREN: kit level %s done" % _kit_name)
		Audio.play("objective")
		obj_label.text = "LEVEL COMPLETE"
		UI.toast(self, "Level complete", "icon_saved")
		if Orchestrator.active():
			get_tree().create_timer(2.5).timeout.connect(Orchestrator.advance)


func _process(delta: float) -> void:
	_fps_timer += delta
	if _fps_timer >= 0.5:
		_fps_timer = 0.0
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()
