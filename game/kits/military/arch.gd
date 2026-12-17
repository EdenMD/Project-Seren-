## arch.gd - builds rooms out of the 4 m Quaternius modules.
## Room origin (x0,z0) is the min corner in metres; nx,nz are tile counts (4 m each).
extends RefCounted
const Kit = preload("res://kits/military/kit.gd")

const TILE := 4.0

static func tile_center(x0: float, z0: float, i: int, j: int) -> Vector3:
	return Vector3(x0 + TILE * 0.5 + TILE * i, 0.0, z0 + TILE * 0.5 + TILE * j)

static func floor_tiles(parent: Node, x0: float, z0: float, nx: int, nz: int, th: Dictionary, file := "Platforms/Platform_Metal2.gltf") -> void:
	var fth := Kit.floor_theme(th)
	for i in nx:
		for j in nz:
			Kit.place(parent, file, tile_center(x0, z0, i, j), 0.0, fth)

## opts: skip = ["S1", ...] (side letter + tile index along that side), window = ["W0", ...],
##       tall = true adds the 2 m cable "top" band (5 m total), accent = true adds the band trim.
static func wall_ring(parent: Node, x0: float, z0: float, nx: int, nz: int, th: Dictionary, opts := {}) -> void:
	var skip: Array = opts.get("skip", [])
	var win: Array = opts.get("window", [])
	var tall: bool = opts.get("tall", false)
	var band: bool = opts.get("band", true)
	for side in ["W", "E", "N", "S"]:
		var count := nz if (side == "W" or side == "E") else nx
		for k in count:
			var key: String = side + str(k)
			if key in skip:
				continue
			var c: Vector3 = tile_center(x0, z0, 0 if side == "W" else (nx - 1 if side == "E" else k), 0 if side == "N" else (nz - 1 if side == "S" else k))
			var yaw := Kit.side_yaw(side)
			# optional inset (metres) pulls W/E walls inwards, e.g. to make a 4 m tile a 3 m corridor
			c += -Kit.side_dir(side) * float(opts.get("inset_x", 0.0)) if (side == "W" or side == "E") else Vector3.ZERO
			var flat: bool = opts.get("style", "astra") == "flat"
			if key in win:
				Kit.place(parent, "Walls/WallAstra_Straight_Window.gltf", c, yaw, th)
			elif flat:
				Kit.place(parent, "Walls/WallBand_Straight.gltf", c, yaw, th)
				Kit.place(parent, "Walls/BottomMetal_Straight.gltf", c, yaw, th)
			else:
				Kit.place(parent, "Walls/WallAstra_Straight.gltf", c, yaw, th)
				if band:
					Kit.place(parent, "Walls/WallBand_Straight.gltf", c, yaw, th)
			if tall:
				Kit.place(parent, "Walls/TopCables_Straight.gltf", c, yaw, th)

static func corner_columns(parent: Node, x0: float, z0: float, nx: int, nz: int, th: Dictionary, tall := false) -> void:
	# plain trim pillars hide the open corner joints (the kit's wall pieces only cover one edge)
	var h := 5.1 if tall else 3.05
	var m := Kit.mat_for("MI_Trim_02", th)
	for p in [Vector2(x0, z0), Vector2(x0 + nx * TILE, z0), Vector2(x0, z0 + nz * TILE), Vector2(x0 + nx * TILE, z0 + nz * TILE)]:
		Kit.box(parent, Vector3(1.0, h, 1.0), Vector3(p.x, h * 0.5, p.y), m)

## Flat ceiling slab (dark trim) so the room is closed; returns the slab.
static func ceiling(parent: Node, x0: float, z0: float, nx: int, nz: int, y: float, th: Dictionary, light := false) -> MeshInstance3D:
	var m := Kit.mat_for("MI_Trim_03" if light else "MI_Trim_03_Dark", th)
	return Kit.box(parent, Vector3(nx * TILE + 1.6, 0.3, nz * TILE + 1.6), Vector3(x0 + nx * TILE * 0.5, y + 0.15, z0 + nz * TILE * 0.5), m)

## Door frame from the kit (5 m tall rooms). side is the room side, idx the tile index along it.
static func kit_door(parent: Node, x0: float, z0: float, nx: int, nz: int, side: String, idx: int, th: Dictionary) -> Node3D:
	var c := tile_center(x0, z0, 0 if side == "W" else (nx - 1 if side == "E" else idx), 0 if side == "N" else (nz - 1 if side == "S" else idx))
	var pos := c + Kit.side_dir(side) * 2.0
	var yaw := 90.0 if (side == "W" or side == "E") else 0.0
	return Kit.place(parent, "Platforms/Door_Frame_A.gltf", pos, yaw, th)

## Ceiling strip lights (kit fixture + a real light below each). Returns count.
static func ceiling_lights(parent: Node, x0: float, z0: float, nx: int, nz: int, y: float, th: Dictionary, energy := 1.6, rng := 7.0, lit := []) -> void:
	# lit = list of Vector2i tiles that also get a real light (compat renderer: keep <= 8 per object)
	for i in nx:
		for j in nz:
			var c := tile_center(x0, z0, i, j)
			Kit.place(parent, "Props/Prop_Light_Wide.gltf", Vector3(c.x + 0.66, y, c.z), 0.0, th)
			if lit.is_empty() or Vector2i(i, j) in lit:
				Kit.omni(parent, Vector3(c.x, y - 0.6, c.z), th.light, energy, rng)


## Upper wall filler for rooms taller than the kit's 5.03 m (wall + cable top band).
static func upper_filler(parent: Node, x0: float, z0: float, nx: int, nz: int, h: float, th: Dictionary, skip_sides := []) -> void:
	if h <= 5.1:
		return
	var y0 := 5.03
	var hh := h - y0
	var m := Kit.mat_for("MI_Trim_03_Dark", th)
	var accent := Kit.mk(Color.BLACK, 0, 1, th.emis, 0.6)
	var w := nx * TILE
	var d := nz * TILE
	var cy := y0 + hh * 0.5
	var specs := {
		"N": [Vector3(w + 1.2, hh, 1.0), Vector3(x0 + w * 0.5, cy, z0)],
		"S": [Vector3(w + 1.2, hh, 1.0), Vector3(x0 + w * 0.5, cy, z0 + d)],
		"W": [Vector3(1.0, hh, d + 1.2), Vector3(x0, cy, z0 + d * 0.5)],
		"E": [Vector3(1.0, hh, d + 1.2), Vector3(x0 + w, cy, z0 + d * 0.5)],
	}
	for s in specs.keys():
		Kit.box(parent, specs[s][0], specs[s][1], m)

## Connect two rooms through the 2.6 m thick double wall. `axis` = "z" (rooms stacked north/south)
## or "x" (side by side). `centre` = midpoint of the connection on the floor.
## state: "open" (green) | "locked" (red, doors closed) 
static func doorway(parent: Node, centre: Vector3, axis: String, top_h: float, th: Dictionary, state := "open", L := 2.6, label := "") -> Node3D:
	var d := Node3D.new()
	d.position = centre
	d.rotation_degrees.y = 0.0 if axis == "z" else 90.0
	parent.add_child(d)
	var navy := Kit.mk(Color(0.1, 0.13, 0.2), 0.5, 0.5)
	var panel := Kit.mk(Color(0.16, 0.2, 0.3), 0.6, 0.4)
	var floor_m := Kit.mk(Color(0.08, 0.09, 0.11), 0.4, 0.55)
	var ow := 2.4
	var oh := 3.0
	var jw := (4.2 - ow) * 0.5
	# jambs, lintel, floor and soffit
	for s in [-1.0, 1.0]:
		Kit.box(d, Vector3(jw, top_h, L), Vector3(s * (ow * 0.5 + jw * 0.5), top_h * 0.5, 0), navy).set_meta("solid", true)
		# raised frame trim on both faces
		for zf in [-1.0, 1.0]:
			Kit.box(d, Vector3(0.22, oh, 0.1), Vector3(s * (ow * 0.5 + 0.11), oh * 0.5, zf * (L * 0.5 + 0.02)), panel)
	Kit.box(d, Vector3(ow, top_h - oh, L), Vector3(0, oh + (top_h - oh) * 0.5, 0), navy)
	Kit.box(d, Vector3(ow + 0.44, 0.22, 0.1), Vector3(0, oh - 0.11, -(L * 0.5 + 0.02)), panel)
	Kit.box(d, Vector3(ow + 0.44, 0.22, 0.1), Vector3(0, oh - 0.11, (L * 0.5 + 0.02)), panel)
	Kit.box(d, Vector3(ow, 0.02, L), Vector3(0, 0.01, 0), floor_m)
	# floor threshold hazard strips (yellow/black look via two tones)
	var yel := Kit.mk(Color(0.85, 0.65, 0.05), 0.0, 0.5)
	var blk := Kit.mk(Color(0.05, 0.05, 0.06), 0.0, 0.6)
	for k in 6:
		Kit.box(d, Vector3(ow / 6.0, 0.012, 0.18), Vector3(-ow * 0.5 + ow / 12.0 + k * ow / 6.0, 0.022, 0.0), yel if k % 2 == 0 else blk)
	# soffit light panel
	Kit.box(d, Vector3(1.4, 0.03, 0.35), Vector3(0, oh - 0.02, 0), Kit.mk(Color(0.8, 0.88, 1.0), 0, 0.3, Color(0.8, 0.9, 1.0), 0.8))
	# status lamps on both faces
	var lamp_col := Color(0.15, 1.0, 0.45) if state == "open" else Color(1.0, 0.12, 0.08)
	for zf in [-1.0, 1.0]:
		Kit.box(d, Vector3(0.9, 0.08, 0.05), Vector3(0, oh + 0.3, zf * (L * 0.5 + 0.03)), Kit.mk(Color.BLACK, 0, 1, lamp_col, 1.4))
		if label != "":
			Kit.sign_text(d, label, Vector3(0, oh + 0.75, zf * (L * 0.5 + 0.045)), 0.0 if zf > 0 else 180.0, 0.34, Color(0.85, 0.9, 1.0))
	if state == "locked":
		# closed blast doors
		for s in [-1.0, 1.0]:
			Kit.box(d, Vector3(ow * 0.5, oh, 0.18), Vector3(s * ow * 0.25, oh * 0.5, 0), Kit.mk(Color(0.17, 0.2, 0.26), 0.8, 0.35)).set_meta("solid", true)
			Kit.box(d, Vector3(0.05, oh - 0.3, 0.2), Vector3(s * ow * 0.25, oh * 0.5, 0), Kit.mk(Color.BLACK, 0, 1, Color(1.0, 0.1, 0.06), 0.8))
	return d
