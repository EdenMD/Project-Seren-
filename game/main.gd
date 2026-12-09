extends Node3D
## Seren - first person test: realistic open-source (CC0) world, touch controls, shooting.
## Everything is built in code. Assets come from res://assets/manifest.gd (made by the
## workflow); if they are missing the game falls back to plain shapes.

const SPEED := 5.0
const JUMP_VELOCITY := 5.5
const GRAVITY := 18.0
const LOOK_SENS := 0.12      # degrees per screen pixel
const GUN_REST := Vector3(0.22, -0.2, -0.45)

var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var hud: Control
var gun: Node3D
var flash: MeshInstance3D
var fps_label: Label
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


func _ready() -> void:
	_low = OS.has_feature("emulator")
	if _low:
		get_viewport().scaling_3d_scale = 0.5
	if ResourceLoader.exists("res://assets/manifest.gd"):
		var m: Script = load("res://assets/manifest.gd")
		if m != null:
			_assets = m.get_script_constant_map().get("DATA", {})
	_build_environment()
	_build_ground()
	var props := _scatter_props()
	_build_player()
	_build_ui()
	print("SEREN: ready")
	print("SEREN: assets sky=%s ground=%d models=%d props=%d" % [
		str(_assets.get("sky", "") != ""), _assets.get("ground", {}).size(), _assets.get("models", []).size(), props])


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
	sun.shadow_enabled = not _low
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)


func _build_ground() -> void:
	var body := StaticBody3D.new()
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
	for i in (14 if _low else 40):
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


func _build_player() -> void:
	player = CharacterBody3D.new()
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
	cam.add_child(gun)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = preload("res://hud.gd").new()
	layer.add_child(hud)
	var label := Label.new()
	label.text = "SEREN - first person test (patch15)"
	label.position = Vector2(24, 16)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_font_size_override("font_size", 24)
	layer.add_child(label)
	fps_label = Label.new()
	fps_label.position = Vector2(24, 52)
	fps_label.add_theme_color_override("font_color", Color(1, 1, 0.4))
	fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	fps_label.add_theme_constant_override("outline_size", 6)
	fps_label.add_theme_font_size_override("font_size", 22)
	layer.add_child(fps_label)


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
	player.rotate_y(deg_to_rad(-d.x * LOOK_SENS))
	_pitch = clampf(_pitch - d.y * LOOK_SENS, -80.0, 80.0)
	head.rotation_degrees.x = _pitch


func _fire() -> void:
	if _fire_cd > 0.0:
		return
	_fire_cd = 0.18
	if not _logged_fire:
		_logged_fire = true
		print("SEREN: fired")
	# recoil + muzzle flash
	gun.position = GUN_REST + Vector3(0.0, 0.02, 0.07)
	create_tween().tween_property(gun, "position", GUN_REST, 0.12)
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
	var want_fire: bool = hud.fire_held or hud.fire_tapped or Input.is_key_pressed(KEY_F)
	hud.jump_tapped = false
	hud.fire_tapped = false

	var input := _get_move_input()
	var dir: Vector3 = player.global_transform.basis * Vector3(input.x, 0.0, input.y)
	dir.y = 0.0
	player.velocity.x = dir.x * SPEED
	player.velocity.z = dir.z * SPEED

	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif want_jump:
		player.velocity.y = JUMP_VELOCITY
		if not _logged_jump:
			_logged_jump = true
			print("SEREN: jumped")

	player.move_and_slide()

	if input.length() > 0.1 and not _logged_move:
		_logged_move = true
		print("SEREN: moved")

	if want_fire:
		_fire()

	if player.position.y < -15.0:
		player.position = Vector3(0, 1.0, 0)
		player.velocity = Vector3.ZERO


func _process(delta: float) -> void:
	_fps_timer += delta
	if _fps_timer >= 0.5:
		_fps_timer = 0.0
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()
