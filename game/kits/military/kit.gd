## kit.gd - shared helpers for building the Chapter 1 test areas from CC0 Quaternius pieces
## plus hand-built procedural props. Everything is code, so scenes are reproducible in CI.
extends RefCounted

const Q := "res://kits/military/quaternius/"
static var _tex_cache := {}
static var _mat_cache := {}

# ---------------------------------------------------------------- THEMES
## A theme re-skins the same kit: hospital (white/green), lab (blue), ruin (red), etc.
static func theme(id: String) -> Dictionary:
	match id:
		"hospital":
			return {"id": id, "t1": Color(0.95, 1.0, 1.0), "t2": Color(0.95, 1.0, 1.0), "t3": Color(0.85, 0.9, 0.9),
				"emis": Color(0.55, 1.0, 0.8), "emis_e": 0.35, "light": Color(0.85, 1.0, 0.95), "light_e": 2.0,
				"screen": Color(0.4, 1.0, 0.7), "decal": Color(0.4, 0.9, 0.7)}
		"lab":
			return {"id": id, "t1": Color(0.9, 1.0, 1.15), "t2": Color(0.95, 1.05, 1.2), "t3": Color(0.9, 1.0, 1.15),
				"emis": Color(0.25, 0.65, 1.0), "emis_e": 0.9, "light": Color(0.7, 0.9, 1.0), "light_e": 2.2,
				"screen": Color(0.3, 0.8, 1.0), "decal": Color(0.3, 0.7, 1.0)}
		"awakening":
			return {"id": id, "t1": Color(1.1, 1.05, 1.0), "t2": Color(1.1, 1.05, 1.0), "t3": Color(1.05, 1.0, 0.95),
				"emis": Color(0.4, 0.8, 1.0), "emis_e": 2.2, "light": Color(1.0, 0.92, 0.8), "light_e": 3.5,
				"screen": Color(0.4, 0.9, 1.0), "decal": Color(0.4, 0.8, 1.0)}
		"ruin":
			return {"id": id, "t1": Color(0.55, 0.5, 0.5), "t2": Color(0.55, 0.5, 0.5), "t3": Color(0.5, 0.45, 0.45),
				"emis": Color(1.0, 0.15, 0.08), "emis_e": 2.5, "light": Color(1.0, 0.25, 0.15), "light_e": 2.0,
				"screen": Color(1.0, 0.2, 0.1), "decal": Color(1.0, 0.2, 0.1)}
		"military":
			return {"id": id, "t1": Color(0.55, 0.65, 0.95), "t2": Color(0.6, 0.7, 1.0), "t3": Color(0.5, 0.6, 0.9),
				"emis": Color(1.0, 0.22, 0.14), "emis_e": 0.3, "light": Color(0.85, 0.92, 1.0), "light_e": 1.6,
				"screen": Color(0.35, 0.7, 1.0), "decal": Color(0.9, 0.12, 0.1)}
	return theme("lab")

## Same theme but with emission switched off (floors must never glow).
static func floor_theme(th: Dictionary) -> Dictionary:
	var f := th.duplicate()
	f["id"] = th.id + "_floor"
	f["no_emis"] = true
	f["t1"] = th.t1 * 0.8
	f["t2"] = th.t2 * 0.75
	return f

# ---------------------------------------------------------------- TEXTURES / MATERIALS
static func tex(n: String) -> Texture2D:
	if not _tex_cache.has(n):
		_tex_cache[n] = load(Q + "Textures/" + n + ".png")
	return _tex_cache[n]

static func _trim(set_name: String, tint: Color, emis_tex: String, emis_col: Color, emis_e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(set_name + "_BaseColor")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = tex(set_name + "_Normal")
	var orm := tex(set_name + "_ORM")
	m.ao_enabled = true
	m.ao_texture = orm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.metallic = 1.0
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if emis_tex != "" and emis_e > 0.0:
		m.emission_enabled = true
		m.emission_texture = tex(emis_tex)
		m.emission = emis_col
		m.emission_energy_multiplier = emis_e
	return m

## Build a material for a glTF material name. This is the "touch-up" step: the kit's glTF files
## ship without textures, so we map each MI_* / M_* name to a hand-assembled PBR material.
static func mat_for(mat_name: String, th: Dictionary) -> Material:
	var key: String = th.id + "|" + mat_name
	if _mat_cache.has(key):
		return _mat_cache[key]
	if th.get("no_emis", false):
		th = th.duplicate()
		th["emis_e"] = 0.0
	var m: Material
	match mat_name:
		"MI_Trim_01", "MI_Trim_01_Floor", "MI_Trim_01_Stairs":
			m = _trim("T_Trim_01", th.t1, "T_Trim_01_Emissive", th.emis, th.emis_e)
		"MI_Trim_02":
			m = _trim("T_Trim_02", th.t2, "", Color.BLACK, 0)
		"MI_Trim_03":
			m = _trim("T_Trim_03", th.t3, "", Color.BLACK, 0)
		"MI_Trim_03_Dark":
			m = _trim("T_Trim_03", th.t3 * 0.35, "", Color.BLACK, 0)
		"MI_PaddedWall":
			m = _trim("T_PaddedWall", th.t3, "T_PaddingWall_Emissive", th.emis, th.emis_e)
		"MI_Trim_03_Cables", "MI_Trim_03_Cables_Blue":
			var c := StandardMaterial3D.new()
			c.albedo_texture = tex("T_Trim_03_Cables")
			c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			c.albedo_color = Color(0.2, 0.25, 0.3) if mat_name == "MI_Trim_03_Cables" else th.emis * 0.6
			c.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = c
		"M_Light":
			var l := StandardMaterial3D.new()
			l.albedo_color = th.light
			l.emission_enabled = true
			l.emission = th.light
			l.emission_energy_multiplier = th.light_e
			m = l
		"M_LightFade_Red":
			m = mk(Color(0.2, 0, 0), 0, 0.5, Color(1, 0.1, 0.05), 3.0)
		"M_Glass":
			m = mk(Color(0.55, 0.8, 0.95, 0.22), 0.0, 0.05, Color.BLACK, 0.0, 0.22)
		"M_Black":
			m = mk(Color(0.02, 0.02, 0.025), 0.3, 0.4)
		"M_Decal_Screen":
			m = mk(Color(0.02, 0.05, 0.06), 0.0, 0.3, th.screen, 2.2)
		"M_Decal_Red", "M_Decal_White", "M_Decal_Grey", "MI_Decal_Red", "MI_Decal_Grey", "MI_Decal_White":
			var d := StandardMaterial3D.new()
			d.albedo_texture = tex("T_Decals")
			d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			d.albedo_color = th.decal if mat_name.ends_with("Red") else (Color(0.85, 0.85, 0.85) if mat_name.ends_with("White") else Color(0.4, 0.4, 0.4))
			d.emission_enabled = mat_name.ends_with("Red")
			d.emission = th.decal
			d.emission_energy_multiplier = 1.5
			m = d
		_:
			m = mk(Color(0.5, 0.5, 0.5), 0.2, 0.6)
	_mat_cache[key] = m
	return m

## Quick colour material for procedural props.
static func mk(color: Color, metal := 0.0, rough := 0.5, emis := Color.BLACK, emis_e := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if emis_e > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = emis_e
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = alpha
	return m

# ---------------------------------------------------------------- PIECE PLACEMENT
static func place(parent: Node, file: String, pos: Vector3, yaw := 0.0, th := {}, scale := 1.0) -> Node3D:
	var ps: PackedScene = load(Q + file)
	var n: Node3D = ps.instantiate()
	parent.add_child(n)
	# pieces the player must not walk through (read by kits/military/collision.gd)
	if file.begins_with("Walls/WallBand") or file.begins_with("Walls/WallAstra") or file.begins_with("Columns/") \
			or file.contains("Prop_Crate") or file.contains("Prop_Barrel") or file.contains("Prop_Computer"):
		n.set_meta("solid", true)
	n.position = pos
	n.rotation_degrees.y = yaw
	n.scale = Vector3.ONE * scale
	if th.size() > 0:
		_apply(n, th)
	return n

static func _apply(n: Node, th: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, mat_for(src.resource_name if src else "", th))
	for c in n.get_children():
		_apply(c, th)

## Side -> yaw so a wall authored on the tile's west edge lands on the requested side.
static func side_yaw(side: String) -> float:
	return {"W": 0.0, "S": 90.0, "E": 180.0, "N": 270.0}[side]

static func side_dir(side: String) -> Vector3:
	return {"W": Vector3(-1, 0, 0), "E": Vector3(1, 0, 0), "S": Vector3(0, 0, 1), "N": Vector3(0, 0, -1)}[side]

# ---------------------------------------------------------------- PRIMITIVES
static func box(parent: Node, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func cyl(parent: Node, r_top: float, r_bot: float, h: float, pos: Vector3, material: Material, rot := Vector3.ZERO, sides := 40) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	mi.mesh = c
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func sph(parent: Node, r: float, pos: Vector3, material: Material, squash := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 32
	s.rings = 16
	mi.mesh = s
	mi.material_override = material
	mi.position = pos
	mi.scale = squash
	parent.add_child(mi)
	return mi

static func caps(parent: Node, r: float, h: float, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 24
	mi.mesh = c
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func quad(parent: Node, size: Vector2, pos: Vector3, yaw: float, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees.y = yaw
	parent.add_child(mi)
	return mi

# ---------------------------------------------------------------- LIGHTS / ENVIRONMENT
static func omni(parent: Node, pos: Vector3, color: Color, energy: float, rng: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = shadow
	parent.add_child(l)
	return l

static func spot(parent: Node, pos: Vector3, target: Vector3, color: Color, energy: float, rng: float, angle := 50.0, shadow := false) -> SpotLight3D:
	var l := SpotLight3D.new()
	parent.add_child(l)
	l.light_color = color
	l.light_energy = energy
	l.spot_range = rng
	l.spot_angle = angle
	l.spot_attenuation = 1.2
	l.shadow_enabled = shadow
	l.look_at_from_position(pos, target, Vector3.UP if abs((target - pos).normalized().y) < 0.99 else Vector3.RIGHT)
	return l

static func set_env(root: Node, bg: Color, ambient: Color, ambient_e: float, fog: Color, fog_density: float, exposure := 1.0, glow := false) -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = bg
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = ambient
	e.ambient_light_energy = ambient_e
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = exposure
	e.glow_enabled = glow
	# neutral "studio" sky used ONLY for reflections/ambient shape: metals need something to reflect
	var sk := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color(0.42, 0.45, 0.52)
	pm.sky_horizon_color = Color(0.6, 0.62, 0.68)
	pm.ground_horizon_color = Color(0.6, 0.62, 0.68)
	pm.ground_bottom_color = Color(0.1, 0.11, 0.14)
	pm.sky_energy_multiplier = 0.7
	sk.sky_material = pm
	e.sky = sk
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.glow_intensity = 0.45
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.0
	if fog_density > 0.0:
		e.fog_enabled = true
		e.fog_light_color = fog
		e.fog_density = fog_density
	we.environment = e
	root.add_child(we)

# ---------------------------------------------------------------- PROCEDURAL TEXTURES
## Lit-window skyline texture for the city seen through windows.
static func skyline_tex(seed_v: int, warm := 0.6) -> ImageTexture:
	var img := Image.create(256, 512, false, Image.FORMAT_RGB8)
	img.fill(Color(0.02, 0.025, 0.04))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for y in range(6, 508, 8):
		for x in range(4, 252, 6):
			if rng.randf() < 0.42:
				var c := Color(1.0, 0.85, 0.55) if rng.randf() < warm else Color(0.5, 0.8, 1.0)
				c *= rng.randf_range(0.5, 1.0)
				img.fill_rect(Rect2i(x, y, 3, 4), c)
	return ImageTexture.create_from_image(img)

## ECG trace for hospital monitors.
static func ecg_tex(color: Color) -> ImageTexture:
	var img := Image.create(256, 128, false, Image.FORMAT_RGB8)
	img.fill(Color(0.01, 0.03, 0.03))
	for gx in range(0, 256, 16):
		for y in 128:
			img.set_pixel(gx, y, Color(0.04, 0.12, 0.1))
	for gy in range(0, 128, 16):
		for x in 256:
			img.set_pixel(x, gy, Color(0.04, 0.12, 0.1))
	var prev := 64
	for x in 256:
		var p := float(x % 64) / 64.0
		var y := 64.0
		if p > 0.30 and p < 0.34:
			y = 64.0 + 8.0
		elif p >= 0.34 and p < 0.38:
			y = 64.0 - 46.0
		elif p >= 0.38 and p < 0.42:
			y = 64.0 + 14.0
		elif p > 0.58 and p < 0.72:
			y = 64.0 - 8.0 * sin((p - 0.58) / 0.14 * PI)
		var yi := int(y)
		for yy in range(min(prev, yi), max(prev, yi) + 1):
			for t in 2:
				img.set_pixel(x, clampi(yy + t, 0, 127), color)
		prev = yi
	return ImageTexture.create_from_image(img)

## Holographic grid for lab displays (transparent, additive look).
static func holo_tex(color: Color) -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(color.r, color.g, color.b, 0.07))
	for i in range(0, 256, 32):
		for j in 256:
			img.set_pixel(i, j, Color(color.r, color.g, color.b, 0.55))
			img.set_pixel(j, i, Color(color.r, color.g, color.b, 0.55))
	# a brain-like network: nodes + links
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pts: Array[Vector2] = []
	for k in 28:
		pts.append(Vector2(rng.randf_range(70, 190), rng.randf_range(50, 190)))
	for a in pts:
		for b in pts:
			if a.distance_to(b) < 48.0:
				for s in 24:
					var q := a.lerp(b, s / 23.0)
					img.set_pixel(int(q.x), int(q.y), Color(color.r, color.g, color.b, 0.9))
	for a in pts:
		img.fill_rect(Rect2i(int(a.x) - 2, int(a.y) - 2, 5, 5), Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)

static func emissive_tex_mat(t: Texture2D, energy := 1.6, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.emission_enabled = true
	m.emission_texture = t
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if not alpha else BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------------------------------------------------------------- CLEAN-LIGHTING HELPERS
## Fake light pool: soft radial additive quad lying on a surface (costs ~nothing, replaces real lights).
static func light_pool(parent: Node, pos: Vector3, w: float, d: float, color: Color, strength := 0.35, vertical := false) -> MeshInstance3D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = gt
	m.albedo_color = Color(color.r * strength, color.g * strength, color.b * strength, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, d)
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	if not vertical:
		mi.rotation_degrees.x = -90.0
	parent.add_child(mi)
	return mi

## Text sign (Label3D) - flat, unlit-ish, crisp.
static func sign_text(parent: Node, text: String, pos: Vector3, yaw: float, size := 0.5, color := Color(0.9, 0.93, 1.0), emissive := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = color
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.position = pos
	l.rotation_degrees.y = yaw
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	parent.add_child(l)
	return l

## Military emblem (ring + chevrons) on transparent background.
static func emblem_tex(col: Color) -> ImageTexture:
	var n := 512
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(n * 0.5, n * 0.5)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c) * 0.5
			# anti-aliased rings (1 px soft edge)
			var a := 0.0
			a = max(a, clampf(1.0 - (absf(d - 114.0) - 6.0) * 1.0, 0.0, 1.0))
			a = max(a, clampf(1.0 - (absf(d - 93.0) - 3.0) * 1.0, 0.0, 1.0))
			if a > 0.0:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * a))
	# two stacked chevrons + centre bar (drawn 2x2 thick for a clean edge)
	for k in 2:
		var off := 68 * k
		for t in range(0, 140):
			for w in 20:
				for dx in 2:
					var xl := 256 - t + dx
					var xr := 256 + t + dx
					var yy := 156 + t + off + w
					if yy < n - 2:
						img.set_pixel(clampi(xl, 0, n - 1), yy, col)
						img.set_pixel(clampi(xr, 0, n - 1), yy, col)
	for y in range(104, 148):
		for x in range(244, 268):
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func target_tex() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	img.fill(Color(0.9, 0.9, 0.88))
	var c := Vector2(n * 0.5, n * 0.5)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c)
			var ring := int(d / 20.0)
			if d < 120.0:
				img.set_pixel(x, y, Color(0.8, 0.1, 0.1) if ring % 2 == 0 else Color(0.92, 0.92, 0.9))
			if d < 12.0:
				img.set_pixel(x, y, Color(0.1, 0.1, 0.1))
	return ImageTexture.create_from_image(img)

## Fake file-list screen for the classified terminal.
static func files_tex() -> ImageTexture:
	var img := Image.create(512, 256, false, Image.FORMAT_RGB8)
	img.fill(Color(0.02, 0.04, 0.07))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	img.fill_rect(Rect2i(0, 0, 512, 22), Color(0.1, 0.25, 0.45))
	for r in 9:
		var y := 36 + r * 24
		img.fill_rect(Rect2i(14, y, 10, 10), Color(0.8, 0.15, 0.12) if r == 3 else Color(0.3, 0.6, 0.9))
		img.fill_rect(Rect2i(36, y + 2, rng.randi_range(120, 300), 6), Color(0.55, 0.75, 0.95) if r != 3 else Color(1.0, 0.45, 0.4))
		img.fill_rect(Rect2i(400, y + 2, rng.randi_range(40, 90), 6), Color(0.25, 0.4, 0.6))
	return ImageTexture.create_from_image(img)


## Dark tactical map: grid, coastline-like contours, red hot-spots.
static func map_tex() -> ImageTexture:
	var img := Image.create(512, 256, false, Image.FORMAT_RGB8)
	img.fill(Color(0.025, 0.05, 0.085))
	for gx in range(0, 512, 32):
		for y in 256:
			img.set_pixel(gx, y, Color(0.07, 0.15, 0.25))
	for gy in range(0, 256, 32):
		for x in 512:
			img.set_pixel(x, gy, Color(0.07, 0.15, 0.25))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for blob in 7:
		var c := Vector2(rng.randf_range(40, 470), rng.randf_range(30, 226))
		var r := rng.randf_range(24, 60)
		for a in 720:
			var ang := a / 720.0 * TAU
			var rr := r * (1.0 + 0.35 * sin(ang * 3.0 + blob) + 0.2 * sin(ang * 7.0))
			var p := c + Vector2(cos(ang), sin(ang)) * rr
			if p.x > 1 and p.x < 510 and p.y > 1 and p.y < 254:
				img.set_pixel(int(p.x), int(p.y), Color(0.2, 0.5, 0.75))
				img.set_pixel(int(p.x) + 1, int(p.y), Color(0.2, 0.5, 0.75))
	for k in 5:
		var p := Vector2(rng.randf_range(40, 470), rng.randf_range(30, 226))
		img.fill_rect(Rect2i(int(p.x) - 4, int(p.y) - 4, 9, 9), Color(0.9, 0.2, 0.15))
	return ImageTexture.create_from_image(img)
