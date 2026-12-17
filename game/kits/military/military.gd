## LOCATION C - MILITARY BASE (Levels 6, 7 interiors, 9 HQ). Dark navy + red.
## Built from the room list in the architecture guide. Rooms snap to the kit's 4 m grid and are chained
## one after another (one direction, no backtracking) with a 1.6 m gap that hides the thick kit walls;
## Arch.doorway() joins them with a proper door tunnel.
##
## Phone budget: ONE directional light (no shadows), everything else is emissive panels, fake light pools
## and baked ambient occlusion in the kit textures. Glow/bloom is OFF.
extends RefCounted
const Kit = preload("res://kits/military/kit.gd")
const Arch = preload("res://kits/military/arch.gd")

const GAP := 1.2
const T := 4.0
const NAVY := Color(0.12, 0.16, 0.25)
const NAVY_LT := Color(0.22, 0.27, 0.38)
const STEEL := Color(0.55, 0.58, 0.64)
const RED := Color(0.95, 0.16, 0.1)

# ------------------------------------------------------------------ layout (data, not hand placement)
## id, tiles x, tiles z, wall height. Order = the order the player walks through them.
const CHAIN := [
	["hall", 5, 4, 7.0],     # guide: entrance hall 20x14x7
	["corr", 1, 6, 3.05],    # guide: corridor 3x24 (4 m tile => 3.1 m clear)
	["bay", 3, 3, 5.03],     # guide: strength bay 14x10x5
	["refl", 3, 6, 5.03],    # guide: reflex course 24x8x4 (turned to run along the walk direction)
	["range", 3, 7, 5.03],   # guide: shooting range, 4 lanes 3x28
	["arena", 5, 7, 7.0],    # guide: combat sim arena (medium 20x28)
]

static func layout() -> Dictionary:
	var rooms := {}
	var prev := 0.0
	for i in CHAIN.size():
		var r: Array = CHAIN[i]
		var nx: int = r[1]
		var nz: int = r[2]
		var z0 := 0.0 if i == 0 else prev - GAP - nz * T
		rooms[r[0]] = {"id": r[0], "x0": -2.0 - T * float(nx / 2), "z0": z0, "nx": nx, "nz": nz, "h": r[3]}
		prev = z0
	var c: Dictionary = rooms["corr"]
	rooms["term"] = {"id": "term", "x0": c.x0 - GAP - 8.0, "z0": c.z0 + 8.0, "nx": 2, "nz": 2, "h": 3.05}
	return rooms

static func rm(id: String) -> Dictionary:
	return layout()[id]

static func zmax(r: Dictionary) -> float:
	return r.z0 + r.nz * T

# ------------------------------------------------------------------ build
static func build(root: Node3D, variant := "base") -> void:
	var th := Kit.theme("military")
	Kit.set_env(root, Color(0.02, 0.025, 0.04), Color(0.7, 0.75, 0.85), 0.65, Color(0.3, 0.35, 0.45), 0.003, 1.05, false)
	# the ONE light: a soft cool directional fill, no shadows (cheap on phones)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.85, 0.9, 1.0)
	sun.light_energy = 0.75
	sun.shadow_enabled = false
	sun.rotation_degrees = Vector3(-58, 28, 0)
	root.add_child(sun)

	var L := layout()
	_shell(root, L.hall, th, ["N2"], {})
	_shell(root, L.corr, th, ["S0", "N0", "W2"], {"inset_x": 0.45})
	_shell(root, L.bay, th, ["S1", "N1"], {})
	_shell(root, L.refl, th, ["S1", "N1"], {})
	_shell(root, L.range, th, ["S1", "N1"], {})
	_shell(root, L.arena, th, ["S2", "N2"], {"window": ["W2", "W3", "W4"]})
	_shell(root, L.term, th, ["E0"], {})

	# door tunnels between rooms (green = open, red = locked)
	var tops := {"hall": 7.0, "corr": 3.05, "bay": 5.03, "refl": 5.03, "range": 5.03, "arena": 7.0, "term": 3.05}
	var pairs := [["hall", "corr", "open", "EVALUATION WING"], ["corr", "bay", "open", "01 STRENGTH"], ["bay", "refl", "open", "02 REFLEX"],
		["refl", "range", "open", "03 RANGE"], ["range", "arena", "open", "04 COMBAT SIM"]]
	for p in pairs:
		var a: Dictionary = L[p[0]]
		var b: Dictionary = L[p[1]]
		Arch.doorway(root, Vector3(0, 0, a.z0 - GAP * 0.5), "z", max(tops[p[0]], tops[p[1]]), th, p[2], 1.3, p[3])
	var cz: Dictionary = L.corr
	Arch.doorway(root, Vector3(cz.x0 - GAP * 0.5 + 0.225, 0, cz.z0 + 10.0), "x", 3.05, th, "open", GAP + 0.45 + 0.1, "FILES")
	var ar: Dictionary = L.arena
	Arch.doorway(root, Vector3(0, 0, ar.z0 - GAP * 0.5), "z", 7.0, th, "locked", 1.3, "EXIT LOCKED")

	_hall(root, L.hall, th)
	_corridor(root, L.corr, th)
	_bay(root, L.bay, th)
	_reflex(root, L.refl, th)
	_range(root, L.range, th)
	_arena(root, L.arena, th)
	_terminal(root, L.term, th)

static func _shell(root: Node3D, r: Dictionary, th: Dictionary, skip: Array, opts: Dictionary) -> void:
	Arch.floor_tiles(root, r.x0, r.z0, r.nx, r.nz, th, "Platforms/Platform_Metal2.gltf")
	var tall: bool = r.h > 3.5
	Arch.wall_ring(root, r.x0, r.z0, r.nx, r.nz, th, {"skip": skip, "tall": tall, "style": "flat", "window": opts.get("window", []), "inset_x": opts.get("inset_x", 0.0)})
	Arch.upper_filler(root, r.x0, r.z0, r.nx, r.nz, r.h, th)
	# ceiling: the kit's dark floor plate flipped upside down, tiled
	var cth := Kit.floor_theme(th)
	for i in r.nx:
		for j in r.nz:
			var n := Kit.place(root, "Platforms/Platform_Metal2.gltf", Arch.tile_center(r.x0, r.z0, i, j) + Vector3(0, r.h, 0), 0.0, cth)
			n.rotation_degrees.x = 180.0
	Kit.box(root, Vector3(r.nx * T + 2.0, 0.4, r.nz * T + 2.0), Vector3(r.x0 + r.nx * T * 0.5, r.h + 0.25, r.z0 + r.nz * T * 0.5), Kit.mk(Color(0.2, 0.24, 0.32), 0.2, 0.7))
	# corner pillars hide the open corner joints (skip in the narrow corridor)
	if r.nx > 1:
		var pm := Kit.mk(NAVY_LT, 0.6, 0.45)
		for p in [Vector2(r.x0, r.z0), Vector2(r.x0 + r.nx * T, r.z0), Vector2(r.x0, r.z0 + r.nz * T), Vector2(r.x0 + r.nx * T, r.z0 + r.nz * T)]:
			Kit.box(root, Vector3(1.0, r.h, 1.0), Vector3(p.x, r.h * 0.5, p.y), pm).set_meta("solid", true)

## recessed ceiling light panels + soft pool on the floor under each (instead of real lights)
static func _panels(root: Node3D, r: Dictionary, stride := 1, pool := 0.2) -> void:
	var pm := Kit.mk(Color(0.8, 0.86, 0.95), 0.0, 0.3, Color(0.8, 0.88, 1.0), 0.9)
	var k := 0
	for i in r.nx:
		for j in r.nz:
			k += 1
			if stride > 1 and (i + j) % stride != 0:
				continue
			var c := Arch.tile_center(r.x0, r.z0, i, j)
			Kit.box(root, Vector3(2.4, 0.05, 0.55), Vector3(c.x, r.h - 0.025, c.z), pm)
			Kit.light_pool(root, Vector3(c.x, 0.03, c.z), 6.5, 6.5, Color(0.7, 0.82, 1.0), pool)

static func _decal(root: Node3D, t: Texture2D, pos: Vector3, size: Vector2, yaw := 0.0, tint := Color.WHITE) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = Vector3(-90, yaw, 0)
	root.add_child(mi)
	return mi

static func _screen(root: Node3D, t: Texture2D, pos: Vector3, size: Vector2, yaw: float, energy := 1.1) -> void:
	var m := Kit.emissive_tex_mat(t, energy)
	Kit.box(root, Vector3(size.x + 0.14, size.y + 0.14, 0.08), pos, Kit.mk(Color(0.03, 0.035, 0.045), 0.6, 0.4), Vector3(0, yaw, 0))
	var q := Kit.quad(root, size, pos, yaw, m)
	q.translate_object_local(Vector3(0, 0, 0.045))

# ------------------------------------------------------------------ HALL  (entrance, checkpoint, banners)
static func _hall(root: Node3D, r: Dictionary, th: Dictionary) -> void:
	_panels(root, r, 1, 0.2)
	var z0: float = r.z0
	var navy := Kit.mk(NAVY_LT, 0.55, 0.45)
	var top := Kit.mk(Color(0.62, 0.65, 0.7), 0.5, 0.3)
	var red := Kit.mk(Color.BLACK, 0, 1, RED, 0.75)
	# floor emblem + painted lane to the door
	_decal(root, Kit.emblem_tex(Color(0.62, 0.09, 0.08, 0.8)), Vector3(0, 0.025, z0 + 9.5), Vector2(8.5, 8.5))
	Kit.box(root, Vector3(0.12, 0.012, 9.0), Vector3(-1.5, 0.026, z0 + 3.5), Kit.mk(Color(0.85, 0.85, 0.88)))
	Kit.box(root, Vector3(0.12, 0.012, 9.0), Vector3(1.5, 0.026, z0 + 3.5), Kit.mk(Color(0.85, 0.85, 0.88)))
	# checkpoint desks left and right of the central aisle, with gate posts
	for s in [-1.0, 1.0]:
		var x: float = s * 5.0
		Kit.box(root, Vector3(5.2, 1.05, 1.1), Vector3(x, 0.525, z0 + 4.2), navy)
		Kit.box(root, Vector3(5.4, 0.06, 1.3), Vector3(x, 1.08, z0 + 4.2), top)
		Kit.box(root, Vector3(5.0, 0.05, 0.04), Vector3(x, 0.3, z0 + 4.77), red)
		for k in 2:
			var mx: float = x + (-1.2 + k * 2.4)
			Kit.box(root, Vector3(0.62, 0.38, 0.05), Vector3(mx, 1.5, z0 + 4.1), Kit.mk(Color(0.03, 0.035, 0.045), 0.5, 0.4), Vector3(-12, 0, 0))
			var sq := Kit.quad(root, Vector2(0.56, 0.32), Vector3(mx, 1.5, z0 + 4.14), 0.0, Kit.emissive_tex_mat(Kit.files_tex(), 0.9))
			sq.rotation_degrees.x = -12.0
		# gate post + status lamp
		Kit.box(root, Vector3(0.18, 1.2, 0.18), Vector3(s * 1.5, 0.6, z0 + 4.2), Kit.mk(Color(0.5, 0.52, 0.58), 0.8, 0.3))
		Kit.box(root, Vector3(0.1, 0.1, 0.1), Vector3(s * 1.5, 1.25, z0 + 4.2), Kit.mk(Color.BLACK, 0, 1, Color(0.2, 1.0, 0.5), 2.0))
	# sign over the evaluation door
	Kit.sign_text(root, "EVALUATION WING", Vector3(0, 6.0, z0 + 1.35), 0.0, 0.62, Color(0.92, 0.95, 1.0))
	Kit.box(root, Vector3(5.2, 0.06, 0.05), Vector3(0, 5.55, z0 + 1.33), red)
	Kit.sign_text(root, "SECURITY CHECKPOINT", Vector3(0, 5.1, z0 + 1.35), 0.0, 0.32, Color(0.7, 0.78, 0.95))
	# banners on the side walls
	var cloth := Kit.mk(Color(0.45, 0.04, 0.05), 0.0, 0.9)
	var etex := Kit.emblem_tex(Color(0.95, 0.95, 0.97, 1.0))
	for s in [-1.0, 1.0]:
		for zz in [z0 + 5.0, z0 + 11.0]:
			Kit.box(root, Vector3(0.06, 4.6, 1.7), Vector3(s * 9.93, 4.2, zz), cloth)
			var em := Kit.emissive_tex_mat(etex, 0.0)
			em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			em.emission_enabled = false
			Kit.quad(root, Vector2(1.2, 1.2), Vector3(s * 9.89, 4.7, zz), -90.0 * s, em)
			Kit.box(root, Vector3(0.08, 0.1, 1.9), Vector3(s * 9.91, 6.55, zz), Kit.mk(Color(0.5, 0.52, 0.58), 0.9, 0.3))
	# tactical map wall (west)
	_screen(root, Kit.map_tex(), Vector3(-9.9, 2.4, z0 + 8.0), Vector2(5.2, 2.6), 90.0, 1.0)
	# pillars with red edge strips
	var pil := Kit.mk(NAVY_LT, 0.6, 0.4)
	for p in [Vector2(-7.5, z0 + 8.0), Vector2(7.5, z0 + 8.0), Vector2(-7.5, z0 + 13.0), Vector2(7.5, z0 + 13.0)]:
		Kit.box(root, Vector3(0.9, 7.0, 0.9), Vector3(p.x, 3.5, p.y), pil)
		Kit.box(root, Vector3(0.05, 6.2, 0.05), Vector3(p.x - 0.48, 3.4, p.y - 0.48), red)
		Kit.box(root, Vector3(0.05, 6.2, 0.05), Vector3(p.x + 0.48, 3.4, p.y - 0.48), red)
	# waiting benches along the east wall
	for k in 3:
		var bz := z0 + 8.0 + k * 2.6
		Kit.box(root, Vector3(0.7, 0.07, 2.0), Vector3(9.2, 0.48, bz), Kit.mk(Color(0.12, 0.14, 0.2), 0.2, 0.7))
		Kit.box(root, Vector3(0.1, 0.46, 1.8), Vector3(9.2, 0.23, bz), Kit.mk(Color(0.5, 0.52, 0.58), 0.8, 0.3))
	# holo table
	var ht := Node3D.new()
	ht.position = Vector3(-6.0, 0, z0 + 13.2)
	root.add_child(ht)
	Kit.cyl(ht, 0.9, 1.0, 0.95, Vector3(0, 0.475, 0), navy)
	Kit.cyl(ht, 1.05, 1.05, 0.06, Vector3(0, 0.98, 0), top)
	var hm := Kit.emissive_tex_mat(Kit.holo_tex(Color(0.35, 0.7, 1.0)), 0.9, true)
	var hq := Kit.quad(ht, Vector2(1.7, 1.7), Vector3(0, 1.4, 0), 0.0, hm)
	hq.rotation_degrees.x = -90.0
	# supply crates (kit) + barrels in the south-east corner
	Kit.place(root, "Props/Prop_Crate4.gltf", Vector3(8.3, 0.56, z0 + 14.4), 10.0, th)
	Kit.place(root, "Props/Prop_Crate3.gltf", Vector3(7.1, 0.5, z0 + 14.9), -6.0, th)
	Kit.place(root, "Props/Prop_Crate3.gltf", Vector3(8.2, 1.56, z0 + 14.5), 24.0, th)
	Kit.place(root, "Props/Prop_Barrel_Large.gltf", Vector3(6.2, 0, z0 + 14.9), 0.0, th)
	Kit.place(root, "Props/Prop_Barrel_Large.gltf", Vector3(5.6, 0, z0 + 14.5), 0.0, th)
	Kit.sign_text(root, "ENTRANCE HALL // LEVEL 6", Vector3(0, 6.0, z0 + 15.93), 180.0, 0.4, Color(0.7, 0.78, 0.95))

# ------------------------------------------------------------------ CORRIDOR
static func _corridor(root: Node3D, r: Dictionary, th: Dictionary) -> void:
	_panels(root, r, 1, 0.2)
	var z0: float = r.z0
	var pipe := Kit.mk(Color(0.3, 0.33, 0.4), 0.85, 0.35)
	for s in [-1.0, 1.0]:
		Kit.cyl(root, 0.07, 0.07, 24.0, Vector3(s * 1.25, 2.82, z0 + 12.0), pipe, Vector3(90, 0, 0), 12)
	var line := Kit.mk(Color.BLACK, 0, 1, RED, 0.6)
	for s in [-1.0, 1.0]:
		Kit.box(root, Vector3(0.05, 0.012, 22.0), Vector3(s * 1.0, 0.03, z0 + 12.0), line)
	# door numbers on the walls
	for k in 6:
		var zz := z0 + 2.0 + k * 4.0
		Kit.sign_text(root, "C-%02d" % (k + 1), Vector3(1.5, 1.9, zz), -90.0, 0.2, Color(0.75, 0.8, 0.95))
		Kit.sign_text(root, "C-%02d" % (k + 1), Vector3(-1.5, 1.9, zz), 90.0, 0.2, Color(0.75, 0.8, 0.95))
	# badge reader + wall-mounted fire panel
	Kit.box(root, Vector3(0.1, 0.35, 0.22), Vector3(1.46, 1.35, z0 + 7.6), Kit.mk(NAVY, 0.6, 0.4))
	Kit.box(root, Vector3(0.02, 0.15, 0.14), Vector3(1.4, 1.42, z0 + 7.6), Kit.mk(Color.BLACK, 0, 1, Color(0.3, 0.8, 1.0), 1.4))
	Kit.box(root, Vector3(0.1, 0.5, 0.35), Vector3(-1.46, 1.3, z0 + 16.0), Kit.mk(Color(0.6, 0.06, 0.05), 0.3, 0.5))
	# cable bundle along the floor edge
	for k in 4:
		Kit.cyl(root, 0.025, 0.025, 20.0, Vector3(-1.4 + k * 0.05, 0.05, z0 + 12.0), Kit.mk(Color(0.05, 0.05, 0.06), 0.2, 0.6), Vector3(90, 0, 0), 8)

# ------------------------------------------------------------------ STRENGTH BAY
static func _bay(root: Node3D, r: Dictionary, th: Dictionary) -> void:
	_panels(root, r, 1, 0.2)
	var z0: float = r.z0
	var zN := z0 + 0.02
	var yel := Kit.mk(Color(0.85, 0.65, 0.05), 0.0, 0.5)
	var steel := Kit.mk(STEEL, 0.9, 0.3)
	var dark := Kit.mk(NAVY, 0.7, 0.4)
	# painted work zones
	for p in [Vector3(-3.8, 0, z0 + 7.0), Vector3(-3.8, 0, z0 + 3.5), Vector3(3.2, 0, z0 + 6.0)]:
		for e in [[Vector3(3.0, 0.012, 0.1), Vector3(0, 0, -1.4)], [Vector3(3.0, 0.012, 0.1), Vector3(0, 0, 1.4)], [Vector3(0.1, 0.012, 2.9), Vector3(-1.45, 0, 0)], [Vector3(0.1, 0.012, 2.9), Vector3(1.45, 0, 0)]]:
			Kit.box(root, e[0], Vector3(p.x, 0.03, p.z) + e[1], yel)
	# lifting stations: kit crates in the west zones
	Kit.place(root, "Props/Prop_Crate4.gltf", Vector3(-3.8, 0.56, z0 + 7.0), 8.0, th)
	Kit.place(root, "Props/Prop_Crate3.gltf", Vector3(-3.8, 0.5, z0 + 3.5), -12.0, th)
	Kit.place(root, "Props/Prop_Crate3.gltf", Vector3(-4.8, 0.5, z0 + 9.5), 20.0, th)
	Kit.place(root, "Props/Prop_Crate3.gltf", Vector3(-5.0, 0.5, z0 + 10.9), 0.0, th)
	Kit.place(root, "Props/Prop_Crate4.gltf", Vector3(5.0, 0.56, z0 + 10.2), -10.0, th)
	# hydraulic strength-test press (east zone)
	var p := Node3D.new()
	p.position = Vector3(3.2, 0, z0 + 6.0)
	root.add_child(p)
	Kit.box(p, Vector3(2.4, 0.25, 2.0), Vector3(0, 0.125, 0), dark)
	for s in [-1.0, 1.0]:
		Kit.box(p, Vector3(0.28, 3.6, 0.28), Vector3(s * 1.0, 1.9, 0), steel)
	Kit.box(p, Vector3(2.6, 0.45, 0.6), Vector3(0, 3.7, 0), steel)
	Kit.cyl(p, 0.14, 0.14, 1.2, Vector3(0, 3.0, 0), steel)
	Kit.box(p, Vector3(1.5, 0.22, 1.2), Vector3(0, 2.2, 0), Kit.mk(Color(0.8, 0.5, 0.08), 0.6, 0.4))
	Kit.box(p, Vector3(0.5, 0.3, 0.4), Vector3(0, 0.4, 0), Kit.mk(Color(0.1, 0.1, 0.12), 0.5, 0.5))
	Kit.box(p, Vector3(0.9, 0.04, 0.04), Vector3(0, 3.45, 0.32), Kit.mk(Color.BLACK, 0, 1, RED, 0.7))
	# throw-target on the north wall
	var tm := Kit.emissive_tex_mat(Kit.target_tex(), 0.0)
	tm.emission_enabled = false
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	Kit.box(root, Vector3(2.9, 2.9, 0.08), Vector3(0, 2.2, zN + 0.05), dark)
	Kit.quad(root, Vector2(2.6, 2.6), Vector3(0, 2.2, zN + 0.11), 0.0, tm)
	Kit.sign_text(root, "STRENGTH EVALUATION", Vector3(0, 4.3, zN + 0.1), 0.0, 0.42, Color(0.9, 0.93, 1.0))
	Kit.sign_text(root, "STATION 01  //  LIFT   STATION 02  //  PRESS", Vector3(0, 3.95, zN + 0.1), 0.0, 0.16, Color(0.65, 0.72, 0.9))
	Kit.box(root, Vector3(0.8, 0.8, 0.08), Vector3(-5.4, 1.8, z0 + 5.6), Kit.mk(NAVY, 0.5, 0.5), Vector3(0, 90, 0))
	Kit.place(root, "Props/Prop_Computer.gltf", Vector3(5.2, 0, z0 + 2.6), 180.0, th)

# ------------------------------------------------------------------ REFLEX COURSE
static func _reflex(root: Node3D, r: Dictionary, th: Dictionary) -> void:
	_panels(root, r, 1, 0.2)
	var z0: float = r.z0
	var steel := Kit.mk(STEEL, 0.9, 0.3)
	var dark := Kit.mk(NAVY, 0.7, 0.4)
	var heights := [0.55, 1.75, 1.1, 2.25, 0.8, 1.5]
	for k in 6:
		var z := z0 + 2.6 + k * 3.7
		var h: float = heights[k]
		for s in [-1.0, 1.0]:
			Kit.box(root, Vector3(0.22, 4.6, 0.22), Vector3(s * 5.25, 2.3, z), steel)
			Kit.box(root, Vector3(0.5, 0.5, 0.5), Vector3(s * 5.15, h, z), dark)
		# sweeping bar (the laser-light hazard) - emissive red, slim
		Kit.box(root, Vector3(10.2, 0.07, 0.07), Vector3(0, h, z), Kit.mk(Color.BLACK, 0, 1, RED, 2.4))
		Kit.light_pool(root, Vector3(0, 0.035, z), 9.0, 1.4, Color(1.0, 0.1, 0.06), 0.1)
	# floor: lane lines + dodge squares
	var wl := Kit.mk(Color(0.85, 0.85, 0.9))
	for s in [-1.0, 1.0]:
		Kit.box(root, Vector3(0.1, 0.012, 22.0), Vector3(s * 3.4, 0.03, z0 + 12.0), wl)
	for k in 12:
		var sq := Kit.mk(Color(0.2, 0.24, 0.32) if k % 2 == 0 else Color(0.3, 0.12, 0.12))
		Kit.box(root, Vector3(1.4, 0.012, 1.4), Vector3(-1.2 + (k % 2) * 2.4, 0.03, z0 + 2.2 + k * 1.8), sq)
	Kit.sign_text(root, "REFLEX COURSE", Vector3(0, 4.3, z0 + 0.07), 0.0, 0.5, Color(0.9, 0.93, 1.0))
	Kit.sign_text(root, "CLEAR EACH BAR  //  TIME LIMIT 00:45", Vector3(0, 3.85, z0 + 0.07), 0.0, 0.16, Color(0.65, 0.72, 0.9))
	# timer display on the south wall
	_screen(root, Kit.files_tex(), Vector3(0, 3.4, z0 + 23.93), Vector2(2.6, 1.3), 180.0, 0.9)

# ------------------------------------------------------------------ SHOOTING RANGE
static func _range(root: Node3D, r: Dictionary, th: Dictionary) -> void:
	_panels(root, r, 1, 0.2)
	var z0: float = r.z0
	var zS := z0 + 28.0
	var counter_z := z0 + 24.6
	var navy := Kit.mk(NAVY_LT, 0.55, 0.45)
	var top := Kit.mk(Color(0.62, 0.65, 0.7), 0.5, 0.3)
	var steel := Kit.mk(STEEL, 0.9, 0.3)
	var dark := Kit.mk(NAVY, 0.7, 0.4)
	# firing counter in two halves (a gap keeps the walking path)
	for s in [-1.0, 1.0]:
		Kit.box(root, Vector3(4.4, 1.0, 0.7), Vector3(s * 3.4, 0.5, counter_z), navy)
		Kit.box(root, Vector3(4.5, 0.06, 0.9), Vector3(s * 3.4, 1.03, counter_z), top)
		Kit.box(root, Vector3(4.2, 0.04, 0.03), Vector3(s * 3.4, 0.25, counter_z + 0.36), Kit.mk(Color.BLACK, 0, 1, RED, 0.6))
	# lane dividers (low booth walls) and lane signs
	for x in [-3.0, 0.0, 3.0]:
		Kit.box(root, Vector3(0.1, 1.3, 20.2), Vector3(x, 0.65, z0 + 14.0), navy)
		Kit.box(root, Vector3(0.14, 0.05, 20.2), Vector3(x, 1.32, z0 + 14.0), top)
	var lanes := [-4.5, -1.5, 1.5, 4.5]
	for k in 4:
		Kit.sign_text(root, "%02d" % (k + 1), Vector3(lanes[k], 0.62, counter_z + 0.37), 0.0, 0.3, Color(0.9, 0.93, 1.0))
		# lane floor stripe
		Kit.box(root, Vector3(0.08, 0.012, 20.0), Vector3(lanes[k], 0.03, z0 + 14.0), Kit.mk(Color(0.8, 0.82, 0.88)))
	# targets at 8 / 15 / 22 m from the counter (room is 28 m long, so 25 m is replaced by 22 m)
	var ttex := Kit.target_tex()
	var tmat := StandardMaterial3D.new()
	tmat.albedo_texture = ttex
	tmat.roughness = 0.8
	for k in 4:
		for d in [8.0, 15.0, 22.0]:
			var tz: float = counter_z - d
			if tz < z0 + 1.0:
				continue
			Kit.cyl(root, 0.03, 0.03, 1.4, Vector3(lanes[k], 0.7, tz), steel, Vector3.ZERO, 8)
			Kit.box(root, Vector3(0.82, 0.82, 0.04), Vector3(lanes[k], 1.5, tz), dark)
			Kit.quad(root, Vector2(0.74, 0.74), Vector3(lanes[k], 1.5, tz + 0.025), 0.0, tmat)
			Kit.sign_text(root, "%dm" % int(d), Vector3(lanes[k], 0.35, tz + 0.04), 0.0, 0.12, Color(0.9, 0.9, 0.95))
	# lane lights (red = not ready) above the counter
	for k in 4:
		Kit.box(root, Vector3(0.5, 0.1, 0.1), Vector3(lanes[k], 3.0, counter_z - 0.4), Kit.mk(Color.BLACK, 0, 1, Color(0.2, 1.0, 0.5), 1.6))
	# bullet trap at the far end: slanted dark plates
	for k in 3:
		Kit.box(root, Vector3(11.0, 1.3, 0.12), Vector3(0, 0.9 + k * 1.3, z0 + 1.1 - k * 0.1), dark, Vector3(-8 - k * 4, 0, 0))
	# weapon rack by the entrance (first weapon pick-up)
	Kit.box(root, Vector3(0.12, 2.2, 3.0), Vector3(-5.85, 1.1, zS - 1.8), navy)
	for k in 3:
		var gz := zS - 0.9 - k * 0.9
		Kit.box(root, Vector3(0.2, 0.12, 0.8), Vector3(-5.65, 1.5, gz), Kit.mk(Color(0.04, 0.04, 0.05), 0.8, 0.35))
		Kit.box(root, Vector3(0.1, 0.35, 0.18), Vector3(-5.65, 1.3, gz - 0.2), Kit.mk(Color(0.04, 0.04, 0.05), 0.8, 0.35))
		Kit.box(root, Vector3(0.16, 0.06, 0.06), Vector3(-5.65, 1.6, gz + 0.1), Kit.mk(Color.BLACK, 0, 1, RED, 0.7))
	Kit.sign_text(root, "WEAPONS RACK", Vector3(-5.78, 2.45, zS - 1.8), 90.0, 0.2, Color(0.9, 0.93, 1.0))
	Kit.sign_text(root, "SHOOTING RANGE", Vector3(0, 4.2, zS - 0.07), 180.0, 0.45, Color(0.9, 0.93, 1.0))

# ------------------------------------------------------------------ COMBAT SIMULATION ARENA
static func _arena(root: Node3D, r: Dictionary, th: Dictionary) -> void:
	_panels(root, r, 2, 0.2)
	var z0: float = r.z0
	var navy := Kit.mk(NAVY_LT, 0.55, 0.45)
	var top := Kit.mk(Color(0.62, 0.65, 0.7), 0.5, 0.3)
	var steel := Kit.mk(STEEL, 0.9, 0.3)
	var dark := Kit.mk(NAVY, 0.7, 0.4)
	var red := Kit.mk(Color.BLACK, 0, 1, RED, 0.7)
	# floor markings
	_decal(root, Kit.emblem_tex(Color(0.62, 0.09, 0.08, 0.75)), Vector3(0, 0.025, z0 + 14.0), Vector2(9.0, 9.0))
	# cover (8 pieces): low barriers, crate stacks, pillars
	var covers := [Vector3(-5.5, 0, z0 + 21.0), Vector3(5.5, 0, z0 + 21.0), Vector3(-7.0, 0, z0 + 14.0), Vector3(7.0, 0, z0 + 14.0), Vector3(-4.0, 0, z0 + 8.0), Vector3(4.0, 0, z0 + 8.0)]
	for i in covers.size():
		var c: Vector3 = covers[i]
		Kit.box(root, Vector3(3.0, 1.1, 0.55), c + Vector3(0, 0.55, 0), navy)
		Kit.box(root, Vector3(3.1, 0.06, 0.65), c + Vector3(0, 1.13, 0), top)
		Kit.box(root, Vector3(2.6, 0.05, 0.03), c + Vector3(0, 0.5, 0.3), red)
		Kit.box(root, Vector3(0.12, 1.0, 0.65), c + Vector3(-1.45, 0.5, 0), steel)
		Kit.box(root, Vector3(0.12, 1.0, 0.65), c + Vector3(1.45, 0.5, 0), steel)
	Kit.place(root, "Props/Prop_Crate4.gltf", Vector3(-8.0, 0.56, z0 + 4.5), 14.0, th)
	Kit.place(root, "Props/Prop_Crate3.gltf", Vector3(-6.7, 0.5, z0 + 5.0), -8.0, th)
	Kit.place(root, "Props/Prop_Crate3.gltf", Vector3(-7.8, 1.56, z0 + 4.6), 30.0, th)
	Kit.place(root, "Props/Prop_Crate4.gltf", Vector3(8.0, 0.56, z0 + 24.0), -14.0, th)
	Kit.place(root, "Props/Prop_Crate3.gltf", Vector3(6.6, 0.5, z0 + 24.4), 10.0, th)
	Kit.place(root, "Props/Prop_Barrel_Large.gltf", Vector3(8.6, 0, z0 + 22.4), 0.0, th)
	for p in [Vector2(-2.0, z0 + 11.0), Vector2(2.0, z0 + 17.0)]:
		Kit.cyl(root, 0.55, 0.55, 7.0, Vector3(p.x, 3.5, p.y), dark)
		Kit.cyl(root, 0.6, 0.6, 0.12, Vector3(p.x, 1.1, p.y), red)
	# raised gantry platform at the far end, procedural stairs up the front
	var gx := 0.0
	var gz := z0 + 3.2
	Kit.box(root, Vector3(10.0, 0.4, 4.2), Vector3(gx, 2.4, gz), navy)
	Kit.box(root, Vector3(10.2, 0.08, 4.4), Vector3(gx, 2.63, gz), top)
	for s in [-1.0, 1.0]:
		for q in [-1.0, 1.0]:
			Kit.box(root, Vector3(0.3, 2.2, 0.3), Vector3(gx + s * 4.7, 1.1, gz + q * 1.9), steel)
	Kit.box(root, Vector3(10.0, 0.06, 0.06), Vector3(gx, 3.5, gz + 2.1), steel)
	for s in [-1.0, 1.0]:
		Kit.box(root, Vector3(0.06, 0.06, 4.0), Vector3(gx + s * 4.95, 3.5, gz), steel)
	# stairs on the south face (10 steps)
	for k in 10:
		var h := 0.24 * float(k + 1)
		Kit.box(root, Vector3(2.4, h, 0.4), Vector3(0.0, h * 0.5, gz + 2.1 + 0.4 * float(9 - k) + 0.2), navy)
		Kit.box(root, Vector3(2.4, 0.02, 0.08), Vector3(0.0, h + 0.01, gz + 2.1 + 0.4 * float(9 - k) + 0.02), Kit.mk(Color(0.85, 0.65, 0.05)))
	# spawn hatches (training bots) in the side walls, red-lit
	for s in [-1.0, 1.0]:
		for zz in [z0 + 8.5, z0 + 14.0, z0 + 19.5]:
			if s < 0 and zz > z0 + 13.0:
				continue
			Kit.box(root, Vector3(0.12, 2.5, 2.0), Vector3(s * 9.5, 1.25, zz), dark)
			Kit.box(root, Vector3(0.05, 2.3, 0.05), Vector3(s * 9.44, 1.25, zz - 0.95), red)
			Kit.box(root, Vector3(0.05, 2.3, 0.05), Vector3(s * 9.44, 1.25, zz + 0.95), red)
	# observation room behind the west windows (dark glass, a few monitors)
	Kit.box(root, Vector3(3.0, 3.2, 14.0), Vector3(-12.2, 1.6, z0 + 14.0), Kit.mk(Color(0.02, 0.025, 0.035)))
	for k in 4:
		Kit.box(root, Vector3(0.05, 0.5, 0.8), Vector3(-10.75, 1.4, z0 + 9.8 + k * 1.2), Kit.mk(Color.BLACK, 0, 1, Color(0.3, 0.65, 1.0), 1.0))
	# signs
	Kit.sign_text(root, "COMBAT SIMULATION", Vector3(0, 5.8, z0 + 28.0 - 0.07), 180.0, 0.6, Color(0.92, 0.95, 1.0))
	Kit.sign_text(root, "ARENA 01  //  3 WAVES  //  DOORS LOCK ON START", Vector3(0, 5.15, z0 + 28.0 - 0.07), 180.0, 0.2, Color(0.7, 0.78, 0.95))
	Kit.sign_text(root, "EXIT SEALED", Vector3(0, 4.3, z0 + 0.07), 0.0, 0.35, Color(1.0, 0.3, 0.25))

# ------------------------------------------------------------------ CLASSIFIED FILES TERMINAL
static func _terminal(root: Node3D, r: Dictionary, th: Dictionary) -> void:
	_panels(root, r, 1, 0.22)
	var x0: float = r.x0
	var z0: float = r.z0
	var navy := Kit.mk(NAVY_LT, 0.55, 0.45)
	var top := Kit.mk(Color(0.62, 0.65, 0.7), 0.5, 0.3)
	var steel := Kit.mk(STEEL, 0.9, 0.3)
	var red := Kit.mk(Color.BLACK, 0, 1, RED, 0.75)
	# big file screen on the west wall
	_screen(root, Kit.files_tex(), Vector3(x0 + 0.07, 1.9, z0 + 4.0), Vector2(4.6, 2.3), 90.0, 1.0)
	# desk + chair + three kit consoles
	Kit.box(root, Vector3(3.4, 0.95, 1.1), Vector3(x0 + 4.2, 0.475, z0 + 4.0), navy)
	Kit.box(root, Vector3(3.5, 0.06, 1.2), Vector3(x0 + 4.2, 0.98, z0 + 4.0), top)
	Kit.box(root, Vector3(0.62, 0.38, 0.05), Vector3(x0 + 3.3, 1.35, z0 + 4.1), Kit.mk(Color(0.03, 0.035, 0.045), 0.5, 0.4), Vector3(0, 80, 0))
	Kit.box(root, Vector3(0.62, 0.38, 0.05), Vector3(x0 + 4.2, 1.35, z0 + 4.1), Kit.mk(Color(0.03, 0.035, 0.045), 0.5, 0.4), Vector3(0, 90, 0))
	var cs := Kit.quad(root, Vector2(0.56, 0.32), Vector3(x0 + 4.17, 1.35, z0 + 4.1), 90.0, Kit.emissive_tex_mat(Kit.files_tex(), 0.9))
	Kit.box(root, Vector3(0.5, 0.06, 0.5), Vector3(x0 + 5.6, 0.48, z0 + 4.0), Kit.mk(Color(0.1, 0.12, 0.17), 0.1, 0.8))
	Kit.box(root, Vector3(0.05, 0.5, 0.5), Vector3(x0 + 5.85, 0.78, z0 + 4.0), Kit.mk(Color(0.1, 0.12, 0.17), 0.1, 0.8))
	Kit.cyl(root, 0.03, 0.03, 0.45, Vector3(x0 + 5.6, 0.22, z0 + 4.0), steel, Vector3.ZERO, 8)
	Kit.place(root, "Props/Prop_Computer.gltf", Vector3(x0 + 7.0, 0, z0 + 6.8), 180.0, th)
	# lockers on the north wall
	for k in 5:
		Kit.box(root, Vector3(0.62, 2.0, 0.5), Vector3(x0 + 1.4 + k * 0.7, 1.0, z0 + 0.7), Kit.mk(Color(0.2, 0.24, 0.33), 0.7, 0.4))
		Kit.box(root, Vector3(0.04, 0.3, 0.03), Vector3(x0 + 1.55 + k * 0.7, 1.15, z0 + 0.97), steel)
	Kit.sign_text(root, "CLASSIFIED", Vector3(x0 + 4.0, 2.6, z0 + 0.07), 0.0, 0.5, Color(1.0, 0.3, 0.25))
	Kit.sign_text(root, "RESTRICTED ACCESS  //  LEVEL 6 FILES", Vector3(x0 + 4.0, 2.2, z0 + 0.07), 0.0, 0.14, Color(0.75, 0.8, 0.95))
	Kit.box(root, Vector3(3.2, 0.05, 0.04), Vector3(x0 + 4.0, 2.45, z0 + 0.05), red)

# ------------------------------------------------------------------ cameras
static func shots() -> Array:
	var L := layout()
	var h: Dictionary = L.hall
	var c: Dictionary = L.corr
	var b: Dictionary = L.bay
	var f: Dictionary = L.refl
	var g: Dictionary = L.range
	var a: Dictionary = L.arena
	var t: Dictionary = L.term
	return [
		["01_hall_wide", Vector3(0, 1.7, h.z0 + 15.0), Vector3(0, 2.6, h.z0 + 2.0), 74.0],
		["02_hall_checkpoint", Vector3(-1.0, 1.7, h.z0 + 11.0), Vector3(4.0, 1.1, h.z0 + 4.2), 60.0],
		["03_hall_banners", Vector3(-3.0, 1.7, h.z0 + 13.5), Vector3(-9.0, 3.4, h.z0 + 8.0), 74.0],
		["04_corridor", Vector3(0, 1.65, c.z0 + 22.0), Vector3(0, 1.6, c.z0 + 1.0), 62.0],
		["05_strength_bay", Vector3(0, 1.7, b.z0 + 10.8), Vector3(0.5, 1.8, b.z0 + 1.0), 74.0],
		["06_reflex_course", Vector3(0, 1.7, f.z0 + 22.0), Vector3(0, 1.3, f.z0 + 2.0), 66.0],
		["07_shooting_range", Vector3(0, 1.7, g.z0 + 26.8), Vector3(0, 1.4, g.z0 + 4.0), 64.0],
		["08_arena_wide", Vector3(0, 1.7, a.z0 + 26.8), Vector3(0, 2.2, a.z0 + 3.0), 78.0],
		["09_arena_high", Vector3(8.0, 5.3, a.z0 + 26.0), Vector3(-1.0, 1.0, a.z0 + 10.0), 76.0],
		["10_files_terminal", Vector3(t.x0 + 6.8, 1.7, t.z0 + 6.6), Vector3(t.x0 + 1.0, 1.5, t.z0 + 3.0), 74.0],
	]

static func path() -> Array:
	var L := layout()
	var h: Dictionary = L.hall
	var c: Dictionary = L.corr
	var b: Dictionary = L.bay
	var f: Dictionary = L.refl
	var g: Dictionary = L.range
	var a: Dictionary = L.arena
	var y := 1.7
	return [
		[Vector3(0, y, h.z0 + 15.2), Vector3(0, 2.4, h.z0 + 2.0)],
		[Vector3(-1.2, y, h.z0 + 10.5), Vector3(-4.0, 1.4, h.z0 + 4.2)],
		[Vector3(0.6, y, h.z0 + 6.5), Vector3(0, 2.2, h.z0 - 4.0)],
		[Vector3(0, y, -0.8), Vector3(0, y, -14.0)],
		[Vector3(0, y, c.z0 + 14.0), Vector3(0, y, c.z0 - 4.0)],
		[Vector3(0, y, c.z0 + 1.0), Vector3(0, 1.7, b.z0 + 4.0)],
		[Vector3(0, y, b.z0 + 9.5), Vector3(1.0, 1.9, b.z0 + 1.0)],
		[Vector3(0, y, b.z0 + 2.0), Vector3(0, 1.6, f.z0 + 14.0)],
		[Vector3(0, y, f.z0 + 20.0), Vector3(0, 1.4, f.z0 + 2.0)],
		[Vector3(0, y, f.z0 + 4.0), Vector3(0, 1.5, g.z0 + 16.0)],
		[Vector3(0, y, g.z0 + 26.5), Vector3(0, 1.4, g.z0 + 6.0)],
		[Vector3(0, y, g.z0 + 12.0), Vector3(0, 1.6, a.z0 + 22.0)],
		[Vector3(0, y, g.z0 + 1.0), Vector3(0, 2.0, a.z0 + 14.0)],
		[Vector3(0, y, a.z0 + 24.0), Vector3(0, 2.4, a.z0 + 4.0)],
		[Vector3(2.5, 2.6, a.z0 + 17.0), Vector3(-2.5, 1.2, a.z0 + 7.0)],
		[Vector3(-1.0, 3.2, a.z0 + 11.0), Vector3(2.0, 2.0, a.z0 + 2.0)],
	]
