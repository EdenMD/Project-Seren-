extends RefCounted
## Small visual effects used by the enemies (no external textures, mobile friendly).


static func _basis_along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.99 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	return Basis(x, y, z)


static func glow_mat(col: Color, energy: float = 3.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


## A glowing beam from a to b that fades out over `life` seconds. Returns the node.
static func beam(parent: Node, a: Vector3, b: Vector3, col: Color, width: float, life: float) -> MeshInstance3D:
	var d := b - a
	var len := d.length()
	if len < 0.05:
		return null
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = width
	cm.bottom_radius = width
	cm.height = len
	cm.radial_segments = 6
	cm.rings = 1
	mi.mesh = cm
	var m := glow_mat(col, 4.0, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	parent.add_child(mi)
	mi.global_transform = Transform3D(_basis_along(d), (a + b) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if life > 0.0:
		var tw := mi.create_tween()
		tw.tween_property(m, "albedo_color:a", 0.0, life)
		tw.tween_callback(mi.queue_free)
	return mi


static func point_light(parent: Node, pos: Vector3, col: Color, energy: float, rng: float, life: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, life)
	tw.tween_callback(l.queue_free)
	return l


static func burst(parent: Node, pos: Vector3, col: Color, amount: int, speed: float, size: float, life: float, grav: float = 6.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -grav, 0)
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	p.material_override = glow_mat(col, 3.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static func explosion(parent: Node, pos: Vector3, scale: float = 1.0) -> void:
	burst(parent, pos, Color(1.0, 0.55, 0.15), int(36 * scale), 7.0 * scale, 0.10 * scale, 0.7, 4.0)
	burst(parent, pos, Color(1.0, 0.9, 0.5), int(18 * scale), 11.0 * scale, 0.04 * scale, 0.5, 9.0)
	burst(parent, pos, Color(0.25, 0.22, 0.2), int(14 * scale), 3.0 * scale, 0.22 * scale, 1.1, -1.5)   # smoke rises
	point_light(parent, pos + Vector3(0, 0.4, 0), Color(1.0, 0.6, 0.25), 6.0 * scale, 9.0 * scale, 0.45)
	# expanding flash sphere
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	var m := glow_mat(Color(1.0, 0.7, 0.3), 3.0, 0.85)
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 2.6 * scale, 0.3)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.3)
	tw.chain().tween_callback(mi.queue_free)


static func sparks(parent: Node, pos: Vector3, col: Color = Color(1.0, 0.8, 0.4)) -> void:
	burst(parent, pos, col, 10, 5.0, 0.025, 0.35, 12.0)
	point_light(parent, pos, col, 2.0, 3.0, 0.12)


static func popup(parent: Node, pos: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.outline_size = 10
	l.font_size = 64
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position:y", pos.y + 0.9, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(l.queue_free)
