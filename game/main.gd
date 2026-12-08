extends Node3D
## Seren - pipeline test: simple character, white world, touch controls.
## Everything is built in code so the scene file stays tiny.

const SPEED := 6.0
const JUMP_VELOCITY := 8.0
const GRAVITY := 22.0

var player: CharacterBody3D
var model: Node3D
var cam: Camera3D
var hud: Control
var _logged_move := false
var _logged_jump := false


func _ready() -> void:
	_build_environment()
	_build_world()
	_build_player()
	_build_camera()
	_build_ui()
	print("SEREN: ready")


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.84, 0.88)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.light_energy = 0.9
	sun.shadow_enabled = false  # keeps shaders small enough for weak GPUs / emulators
	add_child(sun)


func _add_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mesh.material = mat
	mesh_inst.mesh = mesh
	body.add_child(mesh_inst)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)


func _build_world() -> void:
	# The white floor
	_add_box(Vector3(0, -0.5, 0), Vector3(300, 1, 300), Color(0.95, 0.95, 0.95))
	# A few pale blocks so there is something to see and jump on
	var pale := Color(0.88, 0.89, 0.92)
	_add_box(Vector3(5, 0.5, -6), Vector3(2, 1, 2), pale)
	_add_box(Vector3(8, 1.0, -9), Vector3(2, 2, 2), pale)
	_add_box(Vector3(-6, 0.75, -4), Vector3(3, 1.5, 3), pale)
	_add_box(Vector3(-3, 0.5, -12), Vector3(8, 1, 1), pale)
	_add_box(Vector3(0, 2.0, -16), Vector3(1.5, 4, 1.5), pale)
	_add_box(Vector3(10, 0.5, 4), Vector3(2, 1, 2), pale)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1.2, 0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	player.add_child(col)

	model = Node3D.new()
	player.add_child(model)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.11, 0.17, 0.33)
	var body_mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	capsule.material = body_mat
	body_mesh.mesh = capsule
	model.add_child(body_mesh)

	# Little "nose" so you can see which way she faces (forward = -Z)
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = Color(0.9, 0.25, 0.25)
	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.2, 0.2, 0.3)
	nose_mesh.material = nose_mat
	nose.mesh = nose_mesh
	nose.position = Vector3(0, 0.55, -0.4)
	model.add_child(nose)

	add_child(player)


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.position = player.position + Vector3(0, 7, 9)
	add_child(cam)
	cam.make_current()
	cam.look_at(player.position + Vector3(0, 1, 0))


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	hud = preload("res://hud.gd").new()
	layer.add_child(hud)

	var label := Label.new()
	label.text = "SEREN - pipeline test (patch12)"
	label.position = Vector2(24, 16)
	label.add_theme_color_override("font_color", Color.BLACK)
	label.add_theme_font_size_override("font_size", 26)
	layer.add_child(label)


func _get_move_input() -> Vector2:
	var v: Vector2 = hud.move
	# Keyboard fallback (handy when testing on a PC)
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.limit_length(1.0)


func _physics_process(delta: float) -> void:
	var input := _get_move_input()
	var dir := Vector3(input.x, 0.0, input.y)

	player.velocity.x = dir.x * SPEED
	player.velocity.z = dir.z * SPEED

	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif hud.jump_held or Input.is_key_pressed(KEY_SPACE):
		player.velocity.y = JUMP_VELOCITY
		if not _logged_jump:
			_logged_jump = true
			print("SEREN: jumped")

	player.move_and_slide()

	if dir.length() > 0.1:
		if not _logged_move:
			_logged_move = true
			print("SEREN: moved")
		var target_angle := atan2(-dir.x, -dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-14.0 * delta))

	# Fell off the world? Back to start.
	if player.position.y < -15.0:
		player.position = Vector3(0, 1.2, 0)
		player.velocity = Vector3.ZERO


func _process(delta: float) -> void:
	var target := player.position + Vector3(0, 7, 9)
	cam.position = cam.position.lerp(target, 1.0 - exp(-6.0 * delta))
	cam.look_at(player.position + Vector3(0, 1, 0))
