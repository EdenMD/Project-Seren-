extends "res://enemies/enemy_base.gd"
## SENTRY - heavy ground shooter (model: Godot TPS demo "red robot", CC-BY 3.0).
## Behaviour: IDLE -> ALERT (turns to you) -> CHASE (walks into range) -> AIM (red laser telegraph, tracks you for
## 0.7 s then LOCKS for 0.3 s so you can dodge) -> FIRE (hitscan along the locked line) -> COOLDOWN -> CHASE ...
## Takes a flinch on every hit; an AIM in progress is cancelled by a hit. Dies in a burst of parts.

const Fx = preload("res://enemies/fx.gd")
const MODEL := preload("res://enemies/sentry/red_robot.glb")
const PART_HEAD := preload("res://enemies/sentry/part_head.glb")
const PART_SHIELD := preload("res://enemies/sentry/part_shield.glb")
const MODEL_SCALE := 0.55
const AIM_TIME := 0.85            # laser tracks for 0.6 s, then LOCKS for 0.25 s (dodge window)
const LOCK_TIME := 0.25
const COOLDOWN := 1.3

var visual: Node3D
var model: Node3D
var anim: AnimationPlayer
var muzzle: BoneAttachment3D
var _t := 0.0
var _aim_to := Vector3.ZERO
var _locked := false
var _telegraph: MeshInstance3D
var _charge_light: OmniLight3D
var _stagger := 0.0
var _skin_mat: StandardMaterial3D
var _stuck_t := 0.0
var _stuck_pos := Vector3.ZERO
var _detour := 0.0
var _detour_side := 1.0


func _ready() -> void:
	enemy_name = "SENTRY"
	max_health = 240.0        # semi-high: 12 hits with the 20-damage rifle
	move_speed = 4.4          # fast: nearly as quick as the player runs
	damage = 12.0
	attack_range = 15.0
	bar_height = 1.9
	bar_width = 1.3
	super._ready()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.5
	cs.shape = cap
	cs.position = Vector3(0, 0.78, 0)
	add_child(cs)
	visual = Node3D.new()
	visual.rotation.y = PI                      # the model's front is +Z, the game's forward is -Z
	add_child(visual)
	model = MODEL.instantiate()
	model.scale = Vector3.ONE * MODEL_SCALE
	visual.add_child(model)
	_apply_skin(model)
	_collect_meshes(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	muzzle = BoneAttachment3D.new()
	muzzle.bone_name = "CannonAnimRecoil"
	skel.add_child(muzzle)
	# the clips contain the walking distance in the root bone; remove it from the pose, we move the body ourselves
	anim.root_motion_track = NodePath("Armature/Skeleton3D:MASTER")
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	for n in ["Idle", "Walk"]:
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_play("Idle")
	set_state("idle")


func _apply_skin(root: Node) -> void:
	_skin_mat = StandardMaterial3D.new()
	_skin_mat.albedo_texture = load("res://enemies/sentry/textures/red_robot_albedo.png")
	_skin_mat.metallic = 0.5
	_skin_mat.metallic_texture = load("res://enemies/sentry/textures/red_robot_orm.png")
	_skin_mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	_skin_mat.roughness_texture = load("res://enemies/sentry/textures/red_robot_orm.png")
	_skin_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	_skin_mat.emission_enabled = true
	_skin_mat.emission_texture = load("res://enemies/sentry/textures/red_robot_emission.png")
	_skin_mat.emission_energy_multiplier = 3.0
	_skin_mat.normal_enabled = true
	_skin_mat.normal_texture = load("res://enemies/sentry/textures/red_robot_normal.png")
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.02, 0.02, 0.03)
	for node in _find_meshes(root):
		var mi := node as MeshInstance3D
		for s in range(mi.mesh.get_surface_count()):
			var orig: Material = mi.mesh.surface_get_material(s)
			mi.set_surface_override_material(s, black if (orig != null and orig.resource_name == "ShadelessBlack") else _skin_mat)


func _find_meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_meshes(c))
	return out


func _play(clip: String, speed: float = 1.0) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	anim.speed_scale = speed
	if anim.current_animation != clip:
		anim.play(clip, 0.2)


func muzzle_pos() -> Vector3:
	return muzzle.global_position


func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	_stagger = maxf(0.0, _stagger - delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	var want_move := Vector3.ZERO
	var flat := flat_to_target()
	var dist := flat.length()
	match state:
		"idle":
			_play("Idle")
			if target != null and dist < sight_range and can_see_target(global_position + Vector3(0, 1.0, 0)):
				set_state("alert")
				_t = 0.0
				raise_alarm()
		"alert":
			_play("Idle")
			face(flat, delta, 9.0)
			if _t > 0.4:
				set_state("chase")
		"chase":
			face(flat, delta, 7.0)
			var sees := can_see_target(muzzle_pos())
			if dist > attack_range * 0.85 or not sees:
				_play("Walk", clampf(move_speed / 1.5, 1.0, 2.2))
				want_move = -global_transform.basis.z * move_speed
				# blocked by a wall / cover: go around it for a moment
				_stuck_t += delta
				if _stuck_t >= 0.5:
					if global_position.distance_to(_stuck_pos) < 0.35:
						_detour = 1.1
						_detour_side = 1.0 if randf() < 0.5 else -1.0
					_stuck_pos = global_position
					_stuck_t = 0.0
				if _detour > 0.0:
					_detour -= delta
					want_move = want_move.rotated(Vector3.UP, _detour_side * 1.25)
			else:
				set_state("aim")
				_t = 0.0
				_locked = false
				_begin_telegraph()
		"aim":
			_play("Idle")
			if _stagger > 0.0:
				_cancel_aim()
				set_state("cooldown")
				_t = 0.0
			else:
				_update_aim(delta, flat)
		"fire":
			_play("Idle")
			if _t > 0.35:
				set_state("cooldown")
				_t = 0.0
		"cooldown":
			if _stagger <= 0.0:
				_play("Idle")
			face(flat, delta, 3.0)
			if _t > COOLDOWN:
				set_state("chase")
	velocity.x = want_move.x
	velocity.z = want_move.z
	move_and_slide()


func _begin_telegraph() -> void:
	_telegraph = Fx.beam(get_parent(), muzzle_pos(), muzzle_pos() + Vector3.FORWARD, Color(1.0, 0.15, 0.1), 0.012, 0.0)
	_charge_light = OmniLight3D.new()
	_charge_light.light_color = Color(1.0, 0.2, 0.1)
	_charge_light.omni_range = 4.0
	_charge_light.light_energy = 0.0
	add_child(_charge_light)


func _update_aim(delta: float, flat: Vector3) -> void:
	face(flat, delta, 4.5)
	var chest := target_chest()
	if _t < AIM_TIME - LOCK_TIME:
		_aim_to = chest                       # still tracking the player
	elif not _locked:
		_locked = true                        # locked: the line stops following - move!
		if _telegraph != null:
			((_telegraph.material_override) as StandardMaterial3D).emission = Color(1.0, 0.85, 0.7)
			((_telegraph.material_override) as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.7, 1.0)
	var a := muzzle_pos()
	var dir := (_aim_to - a).normalized()
	_set_beam(_telegraph, a, a + dir * 45.0, 0.012 + 0.02 * (_t / AIM_TIME))
	_charge_light.global_position = a
	_charge_light.light_energy = 3.0 * (_t / AIM_TIME)
	if _t >= AIM_TIME:
		_fire(a, dir)


func _set_beam(mi: MeshInstance3D, a: Vector3, b: Vector3, width: float) -> void:
	if mi == null:
		return
	var d := b - a
	# stop the telegraph on the first thing it hits
	var q := PhysicsRayQueryParameters3D.create(a, b, 0xFFFFFFFF, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		b = hit["position"]
		d = b - a
	var cm := mi.mesh as CylinderMesh
	cm.height = maxf(d.length(), 0.1)
	cm.top_radius = width
	cm.bottom_radius = width
	mi.global_transform = Transform3D(Fx._basis_along(d), (a + b) * 0.5)


func _cancel_aim() -> void:
	if _telegraph != null:
		_telegraph.queue_free()
		_telegraph = null
	if _charge_light != null:
		_charge_light.queue_free()
		_charge_light = null


func _fire(a: Vector3, dir: Vector3) -> void:
	_cancel_aim()
	set_state("fire")
	_t = 0.0
	_play("Cannon_Fire_Recoil")
	var b := a + dir * 45.0
	var q := PhysicsRayQueryParameters3D.create(a, b, 0xFFFFFFFF, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := b
	var landed := false
	if not hit.is_empty():
		end = hit["position"]
		if hit["collider"] == target:
			landed = true
			if target.has_method("take_damage"):
				target.take_damage(damage)
	Fx.beam(get_parent(), a, end, Color(1.0, 0.3, 0.15), 0.07, 0.3)
	Fx.beam(get_parent(), a, end, Color(1.0, 0.95, 0.85), 0.025, 0.2)
	Fx.sparks(get_parent(), end, Color(1.0, 0.5, 0.2))
	Fx.point_light(get_parent(), a, Color(1.0, 0.35, 0.2), 4.0, 6.0, 0.25)
	attacked.emit(self, damage, a, end, landed)


func wake() -> void:
	if state == "idle" and not dead and target != null:
		set_state("chase")


func _on_hurt(_amount: float, _pos: Vector3) -> void:
	raise_alarm()
	_stagger = 0.6
	_play("Damage_take1" if randi() % 2 == 0 else "Damage_take2")
	if state == "idle" and target != null:
		set_state("chase")


func _on_death(pos: Vector3) -> void:
	_cancel_aim()
	var scene := get_parent()
	visual.visible = false
	for cs in get_children():
		if cs is CollisionShape3D:
			cs.set_deferred("disabled", true)
	Fx.explosion(scene, global_position + Vector3(0, 0.9, 0), 1.3)
	var base := global_position + Vector3(0, 0.9, 0)
	_spawn_part(scene, PART_HEAD, base + Vector3(0, 0.45, 0), Vector3(0.0, 1.0, 0.0))
	_spawn_part(scene, PART_SHIELD, base + Vector3(-0.5, 0.1, 0), Vector3(-1.0, 0.6, 0.0))
	_spawn_part(scene, PART_SHIELD, base + Vector3(0.5, 0.1, 0), Vector3(1.0, 0.6, 0.0))
	get_tree().create_timer(7.0).timeout.connect(queue_free)


func _spawn_part(scene: Node, ps: PackedScene, pos: Vector3, dir: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.25
	cs.shape = sh
	rb.add_child(cs)
	var part := ps.instantiate() as Node3D
	part.scale = Vector3.ONE * MODEL_SCALE
	rb.add_child(part)
	for node in _find_meshes(part):
		var pm := node as MeshInstance3D
		for s in range(pm.mesh.get_surface_count()):
			pm.set_surface_override_material(s, _skin_mat)
	scene.add_child(rb)
	rb.global_position = pos
	rb.apply_central_impulse((dir.normalized() * 3.2 + Vector3(randf_range(-0.6, 0.6), 2.0, randf_range(-0.6, 0.6))) * rb.mass)
	rb.apply_torque_impulse(Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)))
	get_tree().create_timer(7.0).timeout.connect(rb.queue_free)
