extends CharacterBody3D
## Shared behaviour for every Seren enemy. NOT wired into the game yet - this is the contract the game will use:
##
##   enemy.target = player_body            # a CharacterBody3D that has take_damage(amount: float)
##   enemy.died.connect(...)               # (enemy)         -> count kills, unlock doors, drop loot
##   enemy.damaged.connect(...)            # (enemy, amount) -> hit marker, score
##   enemy.attacked.connect(...)           # (enemy, damage, from, to, hit) -> the game applies the damage / shows effects
##   enemy.hurt(amount, hit_position)      # call this from the player's weapon ray (collider.has_method("hurt"))
##
## Collision layers: world+player = 1, enemies = 2. The player's weapon ray should hit both.

signal died(enemy)
signal damaged(enemy, amount)
signal attacked(enemy, damage, from_pos, to_pos, hit)

@export var enemy_name := "ENEMY"
@export var max_health := 60.0
@export var move_speed := 2.0
@export var damage := 8.0
@export var sight_range := 45.0
@export var attack_range := 15.0
@export var bar_height := 2.2
@export var bar_width := 1.1

var health := 0.0
var target: Node3D = null
var state := "idle"
var dead := false
var show_state_label := false

var _bar_mat: ShaderMaterial
var _bar: MeshInstance3D
var _state_label: Label3D
var _flash_mat: StandardMaterial3D
var _visual_meshes: Array = []


func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	collision_layer = 2
	collision_mask = 1
	_build_bar()
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.albedo_color = Color(1, 1, 1, 0)
	_flash_mat.render_priority = 5


func _build_bar() -> void:
	_bar = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(bar_width, bar_width * 0.13)
	_bar.mesh = q
	_bar_mat = ShaderMaterial.new()
	_bar_mat.shader = load("res://enemies/healthbar.gdshader")
	_bar.material_override = _bar_mat
	_bar.position = Vector3(0, bar_height, 0)
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bar)
	_state_label = Label3D.new()
	_state_label.font_size = 42
	_state_label.pixel_size = 0.005
	_state_label.outline_size = 8
	_state_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_state_label.no_depth_test = true
	_state_label.position = Vector3(0, bar_height + 0.28, 0)
	_state_label.visible = false
	add_child(_state_label)


func _refresh_bar() -> void:
	var r := clampf(health / max_health, 0.0, 1.0)
	_bar_mat.set_shader_parameter("ratio", r)
	var col := Color(0.25, 0.9, 0.4).lerp(Color(0.95, 0.25, 0.2), 1.0 - r)
	if r > 0.5:
		col = Color(0.95, 0.85, 0.2).lerp(Color(0.25, 0.9, 0.4), (r - 0.5) * 2.0)
	else:
		col = Color(0.95, 0.25, 0.2).lerp(Color(0.95, 0.85, 0.2), r * 2.0)
	_bar_mat.set_shader_parameter("fill_col", col)


func set_state(s: String) -> void:
	if state == s:
		return
	state = s
	if _state_label != null:
		_state_label.text = s.to_upper()
		_state_label.visible = show_state_label and not dead


func _collect_meshes(n: Node) -> void:
	if n is MeshInstance3D:
		_visual_meshes.append(n)
	for c in n.get_children():
		_collect_meshes(c)


func _flash(strength: float = 0.75) -> void:
	for m in _visual_meshes:
		(m as MeshInstance3D).material_overlay = _flash_mat
	_flash_mat.albedo_color = Color(1, 1, 1, strength)
	var tw := create_tween()
	tw.tween_property(_flash_mat, "albedo_color:a", 0.0, 0.16)


## Called by the player's weapon. Returns true if this hit killed the enemy.
func hurt(amount: float, hit_pos: Vector3 = Vector3.ZERO) -> bool:
	if dead:
		return false
	health = maxf(0.0, health - amount)
	_refresh_bar()
	_flash()
	var pos := hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, bar_height * 0.6, 0)
	var fx = load("res://enemies/fx.gd")
	fx.popup(get_parent(), pos + Vector3(0, 0.3, 0), "-%d" % int(amount), Color(1.0, 0.9, 0.4))
	fx.sparks(get_parent(), pos)
	damaged.emit(self, amount)
	if health <= 0.0:
		dead = true
		_bar.visible = false
		_state_label.visible = false
		collision_layer = 0
		_on_death(pos)
		died.emit(self)
		return true
	_on_hurt(amount, pos)
	return false


func _on_hurt(_amount: float, _pos: Vector3) -> void:
	pass


func _on_death(_pos: Vector3) -> void:
	queue_free()


## Where to aim at the target (chest height).
func target_chest() -> Vector3:
	if target == null:
		return global_position
	if target.has_method("aim_point"):
		return target.aim_point()
	return target.global_position + Vector3(0, 1.0, 0)


## One enemy noticing the player (or being shot) wakes every idle enemy.
func raise_alarm() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.has_method("wake"):
			e.wake()


func wake() -> void:
	pass


## Line of sight from `from` to the target's chest (ignores this enemy).
func can_see_target(from: Vector3) -> bool:
	if target == null:
		return false
	var to := target_chest()
	var q := PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit["collider"] == target


func face(dir: Vector3, delta: float, turn_speed: float = 4.0) -> void:
	var want := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, want, clampf(turn_speed * delta, 0.0, 1.0))


func flat_to_target() -> Vector3:
	if target == null:
		return Vector3.ZERO
	var d := target.global_position - global_position
	d.y = 0.0
	return d
