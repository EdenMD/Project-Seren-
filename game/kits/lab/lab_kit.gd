extends RefCounted
## lab_kit.gd - THE LAB KIT. Builds first-person-shooter rooms from data.
##
##     const LabKit = preload("res://kits/lab/lab_kit.gd")
##     LabKit.apply_env(self, "bright")                      # sky, ambient, fog, restrained bloom
##     var kit := LabKit.new()
##     var room := kit.build_room(self, {
##         "id": "arena_a", "kind": "arena", "size": Vector3(20, 8, 28), "pos": Vector3.ZERO,
##         "mood": "dark_red", "cover": "scatter", "enemies": 8,
##         "doors": [ {"side": "S", "type": "wide", "entry": true}, {"side": "N", "type": "wide", "locked": true} ],
##     })
##     room.player_spawn, room.enemy_spawns, room.cover, room.doors["N"].set_locked(false), room.warnings
##
## Kinds   : "hall" (4 m modules), "arena" (hall + cover + enemy spawns), "boss" (36-50 m arena), "corridor" (3.6 m modules)
## Moods   : bright (L2) | soft (L4) | dark_red (L6/L8) | damaged (L10) | hospital (L1)
## Cover   : "none" | "scatter" | "lanes" | "ring"          Props: see _build_props()
##
## FPS rules baked in (player capsule 0.7 x 1.8 m, eyes 1.6 m, run 5 m/s):
##   doors >= 2.0 x 2.7 m (wide) or 1.3 x 2.6 m (single); cover is chest high (1.2 m);
##   cover keeps >= 1.6 m clear to walls and to other cover, so a 1.2 m heavy bot always fits;
##   enemy spawns are 9+ m from the player and away from cover; nothing blocks a door lane.
## Light: emissive only where it means something (ceiling light bars, console screens, door status).
## Speed: kit meshes are batched with MultiMesh - a whole room is a handful of draw calls.

const PACK := "kenney_space_station"
const PAL_DIR := "res://kits/lab/packs/kenney_space_station/_palettes/"
const PROP := 2.0                  # prop scale (computer 1.0 m tall, container 1.2 m = chest-high cover)
const CLEAR := 1.6                 # minimum clear gap between cover / walls (heavy bot is 1.2 m wide)
const EYE := 1.6
const DOOR_OPEN := {"wide": Vector2(2.0, 2.7), "single": Vector2(1.3, 2.6)}

# colours the moods use. strip = ceiling light bars, key/fill = the few real lights.
const MOODS := {
	"bright":   {"pal": "bright", "tint": Color(1.00, 1.00, 1.00), "ambient": Color(0.55, 0.66, 0.82), "amb_e": 0.80,
		"fog": Color(0.30, 0.40, 0.55), "fog_d": 0.004, "strip": Color(0.80, 0.95, 1.00), "strip_e": 1.5,
		"key": Color(0.80, 0.92, 1.00), "key_e": 1.0, "screen": Color(0.45, 0.85, 1.00)},
	"soft":     {"pal": "soft", "tint": Color(1.00, 1.00, 1.00), "ambient": Color(0.62, 0.72, 0.88), "amb_e": 1.15,
		"fog": Color(0.38, 0.48, 0.62), "fog_d": 0.003, "strip": Color(0.88, 0.96, 1.00), "strip_e": 1.4,
		"key": Color(0.85, 0.93, 1.00), "key_e": 1.4, "screen": Color(0.55, 0.85, 1.00)},
	"dark_red": {"pal": "dark_red", "tint": Color(0.92, 0.92, 1.00), "ambient": Color(0.44, 0.46, 0.62), "amb_e": 1.0,
		"fog": Color(0.16, 0.12, 0.17), "fog_d": 0.006, "strip": Color(1.00, 0.35, 0.30), "strip_e": 1.2,
		"key": Color(1.00, 0.55, 0.45), "key_e": 1.5, "screen": Color(1.00, 0.45, 0.35)},
	"damaged":  {"pal": "damaged", "tint": Color(0.95, 0.92, 0.90), "ambient": Color(0.50, 0.44, 0.43), "amb_e": 1.0,
		"fog": Color(0.22, 0.16, 0.14), "fog_d": 0.007, "strip": Color(1.00, 0.62, 0.35), "strip_e": 1.1,
		"key": Color(1.00, 0.68, 0.45), "key_e": 1.4, "screen": Color(1.00, 0.60, 0.35)},
	"hospital": {"pal": "hospital", "tint": Color(1.00, 1.00, 1.00), "ambient": Color(0.70, 0.78, 0.74), "amb_e": 0.90,
		"fog": Color(0.55, 0.65, 0.58), "fog_d": 0.003, "strip": Color(0.90, 1.00, 0.92), "strip_e": 1.4,
		"key": Color(0.92, 1.00, 0.94), "key_e": 1.0, "screen": Color(0.55, 1.00, 0.70)},
}

var info := {}
var root: Node3D = null
var _def := {}
var _mood := {}
var _paths := {}
var _scenes := {}
var _bases := {}               # key -> {ok, mesh, base}
var _batches := {}             # key -> Array[Transform3D]
var _mat: StandardMaterial3D = null
var _rng := RandomNumberGenerator.new()
var _w := 24.0
var _l := 16.0
var _h := 8.0
var _m := 4.0                  # module
var _depth := 1.2              # wall depth
var _obstacles: Array = []     # {c: Vector2, h: Vector2} things that block walking (cover + props)
var _cover: Array = []
var _door_lanes: Array = []    # rects that must stay empty in front of doors
var _doors: Dictionary = {}
var _ceiling_nodes: Array = []
var _warnings: Array = []
var _player_spawn := Vector3.ZERO
var _enemy_spawns: Array = []
var _stats := {"batched": 0, "single": 0, "missing": 0}


# ====================================================================== environment (static)
static func apply_env(parent: Node, mood_name: String = "bright", with_sky: bool = true) -> void:
	var we := WorldEnvironment.new()
	we.environment = make_env(mood_name, with_sky)
	parent.add_child(we)


static func make_env(mood_name: String = "bright", with_sky: bool = true) -> Environment:
	var m: Dictionary = MOODS.get(mood_name, MOODS["bright"])
	var env := Environment.new()
	if with_sky:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.03, 0.06, 0.16)
		sky_mat.sky_horizon_color = Color(0.95, 0.50, 0.34)
		sky_mat.sky_curve = 0.12
		sky_mat.ground_horizon_color = Color(0.55, 0.30, 0.30)
		sky_mat.ground_bottom_color = Color(0.05, 0.05, 0.09)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.03, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = m["ambient"]
	env.ambient_light_energy = m["amb_e"]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if with_sky else Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# restrained bloom: only things that are really bright (light bars, screens, door lamps) bleed
	env.glow_enabled = OS.get_environment("LAB_NOGLOW") != "1"
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = m["fog"]
	env.fog_density = m["fog_d"]
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	return env


# ====================================================================== static helpers (chains)
static func dims(def: Dictionary) -> Dictionary:
	var kind := String(def.get("kind", "hall"))
	var m := 3.6 if kind == "corridor" else 4.0
	var size: Vector3 = def.get("size", Vector3(24, 8, 16))
	var nx := maxi(1, int(round(size.x / m)))
	var nz := maxi(1, int(round(size.z / m)))
	var rows := maxi(1, int(round(size.y / m)))
	return {"m": m, "depth": 0.3 * m, "w": float(nx) * m, "l": float(nz) * m, "h": float(rows) * m}


## Where a door of this room sits (room-local, on the inner wall face, centre of the opening).
static func door_local(def: Dictionary, side: String, offset: float = 0.0) -> Vector3:
	var d := dims(def)
	var span: float = d["w"] if (side == "N" or side == "S") else d["l"]
	var n := int(round(span / float(d["m"])))
	var cell := clampi(int(floor((offset + span * 0.5) / float(d["m"]))), 0, n - 1)
	var a := -span * 0.5 + float(d["m"]) * (float(cell) + 0.5)
	match side:
		"N": return Vector3(a, 0.0, -float(d["l"]) * 0.5)
		"S": return Vector3(a, 0.0, float(d["l"]) * 0.5)
		"W": return Vector3(-float(d["w"]) * 0.5, 0.0, a)
		_: return Vector3(float(d["w"]) * 0.5, 0.0, a)


# ====================================================================== door node
class LabDoor extends Node3D:
	signal state_changed(locked: bool)
	var locked := false
	var leaf: StaticBody3D = null
	var lamp_mat: StandardMaterial3D = null
	var lamp: OmniLight3D = null

	func set_locked(v: bool) -> void:
		locked = v
		if leaf != null:
			leaf.visible = v
			leaf.collision_layer = 1 if v else 0
			leaf.collision_mask = 0
		if lamp_mat != null:
			var c := Color(1.0, 0.18, 0.12) if v else Color(0.25, 1.0, 0.45)
			lamp_mat.albedo_color = c
			lamp_mat.emission = c
		if lamp != null:
			lamp.light_color = Color(1.0, 0.2, 0.15) if v else Color(0.3, 1.0, 0.5)
		state_changed.emit(v)


# ====================================================================== build
func build_room(parent: Node3D, def: Dictionary) -> Dictionary:
	_def = def
	_mood = MOODS.get(String(def.get("mood", "bright")), MOODS["bright"])
	var kind := String(def.get("kind", "hall"))
	_m = 3.6 if kind == "corridor" else 4.0
	_depth = 0.3 * _m
	var size: Vector3 = def.get("size", Vector3(24, 8, 16))
	var nx := maxi(1, int(round(size.x / _m)))
	var nz := maxi(1, int(round(size.z / _m)))
	var rows := maxi(1, int(round(size.y / _m)))
	_w = float(nx) * _m
	_l = float(nz) * _m
	_h = float(rows) * _m
	if absf(_w - size.x) > 0.01 or absf(_l - size.z) > 0.01 or absf(_h - size.y) > 0.01:
		_warnings.append("size snapped to the module grid: %.1f x %.1f x %.1f" % [_w, _h, _l])
	_rng.seed = int(def.get("seed", 1189))
	root = Node3D.new()
	root.name = String(def.get("id", "room"))
	root.position = def.get("pos", Vector3.ZERO)
	parent.add_child(root)
	_load_index()
	_build_floor(nx, nz)
	_build_walls(nx, nz, rows)
	_build_ceiling(nx, nz)
	_build_doors()
	_build_props()
	_build_cover(String(def.get("cover", "none")))
	_choose_spawns(int(def.get("enemies", 0)))
	_build_lights()
	if String(def.get("mood", "")) == "damaged":
		_build_damage()
	_flush_batches()
	_validate(kind)
	var half := Vector3(_w * 0.5, 0.0, _l * 0.5)
	info = {
		"id": root.name, "root": root, "kind": kind, "mood": String(def.get("mood", "bright")),
		"size": Vector3(_w, _h, _l), "bounds": AABB(root.position - half, Vector3(_w, _h, _l)),
		"player_spawn": root.to_global(_player_spawn), "enemy_spawns": _enemy_spawns.map(func(p): return root.to_global(p)),
		"cover": _cover, "doors": _doors, "warnings": _warnings, "stats": _stats, "ceiling": _ceiling_nodes,
		"obstacles": _obstacles,
	}
	print("SEREN: kit room %s %s %.0fx%.0fx%.0f batched=%d single=%d missing=%d cover=%d enemies=%d warnings=%d" % [
		root.name, kind, _w, _h, _l, _stats["batched"], _stats["single"], _stats["missing"],
		_cover.size(), _enemy_spawns.size(), _warnings.size()])
	for wmsg in _warnings:
		print("SEREN: kit warning [%s] %s" % [root.name, wmsg])
	return info


# ====================================================================== piece lookup / batching
func _load_index() -> void:
	var p := "res://kits/lab/packs_manifest.gd"
	if not ResourceLoader.exists(p):
		return
	var scr := load(p) as Script
	var data: Dictionary = scr.get_script_constant_map().get("DATA", {})
	for path in data.get("packs", {}).get(PACK, []):
		_paths[String(path).get_file().get_basename().to_lower()] = String(path)


func _aabb(node: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var t: Transform3D = node.global_transform.affine_inverse() * mi.global_transform
			var a: AABB = t * mi.get_aabb()
			if first:
				result = a
				first = false
			else:
				result = result.merge(a)
	return result


func _room_material() -> StandardMaterial3D:
	if _mat != null:
		return _mat
	_mat = StandardMaterial3D.new()
	var pal := PAL_DIR + "colormap_%s.png" % String(_mood["pal"])
	if ResourceLoader.exists(pal):
		_mat.albedo_texture = load(pal)
	_mat.albedo_color = _mood["tint"]
	_mat.metallic = 0.30
	_mat.metallic_specular = 0.5
	_mat.roughness = 0.55
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return _mat


## Returns {ok, mesh, base} for a kit piece at a uniform scale; base maps mesh space -> room space
## for a piece standing on y = 0, centred on x/z.
func _base_for(stem: String, scale: float) -> Dictionary:
	var key := "%s|%.3f" % [stem, scale]
	if _bases.has(key):
		return _bases[key]
	var res := {"ok": false, "key": key}
	var path: String = _paths.get(stem, "")
	if path == "":
		_stats["missing"] += 1
		print("SEREN: kit missing piece %s" % stem)
		_bases[key] = res
		return res
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var scene := _scenes[path] as PackedScene
	if scene == null:
		_bases[key] = res
		return res
	var inst := scene.instantiate() as Node3D
	var holder := Node3D.new()
	root.add_child(holder)
	holder.add_child(inst)
	inst.scale = Vector3.ONE * scale
	var box := _aabb(holder)
	inst.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
	var meshes: Array[MeshInstance3D] = []
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			meshes.append(n as MeshInstance3D)
	if meshes.size() == 1 and meshes[0].mesh != null and meshes[0].mesh.get_surface_count() == 1:
		res["ok"] = true
		res["mesh"] = meshes[0].mesh
		res["base"] = holder.global_transform.affine_inverse() * meshes[0].global_transform
		if _mat == null:      # remember the kit's own atlas as a fallback if no palette file exists
			var sm := meshes[0].mesh.surface_get_material(0)
			if sm is StandardMaterial3D:
				_fallback_tex = (sm as StandardMaterial3D).albedo_texture
	holder.queue_free()
	_bases[key] = res
	return res

var _fallback_tex: Texture2D = null


## Add a kit piece. Batched into a MultiMesh when possible, otherwise instanced normally.
func _piece(stem: String, pos: Vector3, yaw: float = 0.0, scale: float = 4.0) -> bool:
	var b := _base_for(stem, scale)
	if b["ok"]:
		var key: String = b["key"]
		if not _batches.has(key):
			_batches[key] = []
		(_batches[key] as Array).append(Transform3D(Basis(Vector3.UP, yaw), pos) * (b["base"] as Transform3D))
		_stats["batched"] += 1
		return true
	var path: String = _paths.get(stem, "")
	if path == "" or not _scenes.has(path) or _scenes[path] == null:
		return false
	var inst := (_scenes[path] as PackedScene).instantiate() as Node3D
	var holder := Node3D.new()
	root.add_child(holder)
	holder.add_child(inst)
	inst.scale = Vector3.ONE * scale
	var box := _aabb(holder)
	inst.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
	holder.position = pos
	holder.rotation.y = yaw
	var stack: Array[Node] = [holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_override = _room_material()
	_stats["single"] += 1
	return true


func _flush_batches() -> void:
	var mat := _room_material()
	if mat.albedo_texture == null and _fallback_tex != null:
		mat.albedo_texture = _fallback_tex
	for key in _batches:
		var xfs: Array = _batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (_bases[key]["mesh"] as Mesh)
		mm.instance_count = xfs.size()
		for i in range(xfs.size()):
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "mm_" + String(key).split("|")[0]
		mmi.multimesh = mm
		mmi.material_override = mat
		root.add_child(mmi)


# ====================================================================== small helpers
func _pbr(color: Color, rough: float = 0.5, metal: float = 0.0, emit: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _mesh_node(mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	root.add_child(mi)
	return mi


func _box(size: Vector3, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mesh_node(bm, mat, pos, rot_deg)


func _solid(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	body.position = pos
	root.add_child(body)
	return body


func _steel() -> StandardMaterial3D:
	return _pbr(Color(0.16, 0.19, 0.24) * _mood["tint"], 0.35, 0.8)


func _lightbar_mat() -> StandardMaterial3D:
	return _pbr(_mood["strip"], 0.5, 0.0, _mood["strip_e"])


func _open(typ: String) -> Vector2:
	return (DOOR_OPEN[typ] as Vector2) * (_m / 4.0)


func _side_vec(side: String) -> Dictionary:
	# unit vector pointing OUT of the room, along-wall axis, wall centre position, yaw so a piece faces inward
	match side:
		"N": return {"out": Vector3(0, 0, -1), "along": Vector3(1, 0, 0), "len": _w, "dist": _l * 0.5, "yaw": 0.0}
		"S": return {"out": Vector3(0, 0, 1), "along": Vector3(1, 0, 0), "len": _w, "dist": _l * 0.5, "yaw": PI}
		"W": return {"out": Vector3(-1, 0, 0), "along": Vector3(0, 0, 1), "len": _l, "dist": _w * 0.5, "yaw": PI * 0.5}
		_: return {"out": Vector3(1, 0, 0), "along": Vector3(0, 0, 1), "len": _l, "dist": _w * 0.5, "yaw": -PI * 0.5}


func _door_cell(side: String, offset: float) -> int:
	var sv := _side_vec(side)
	var n := int(round(float(sv["len"]) / _m))
	var idx := int(floor((offset + float(sv["len"]) * 0.5) / _m))
	return clampi(idx, 0, n - 1)


# ====================================================================== shell
func _build_floor(nx: int, nz: int) -> void:
	var thick := 0.3 * _m
	for i in range(nx):
		for j in range(nz):
			var x := -_w * 0.5 + _m * (float(i) + 0.5)
			var z := -_l * 0.5 + _m * (float(j) + 0.5)
			var stem := "floor"
			var r := (i * 7 + j * 13) % 5
			if r == 0:
				stem = "floor-panel"
			elif r == 3:
				stem = "floor-detail"
			_piece(stem, Vector3(x, -thick + 0.04, z), 0.0, _m)
	_solid(Vector3(_w + 4.0, 1.0, _l + 4.0), Vector3(0.0, -0.5, 0.0))


func _build_walls(nx: int, nz: int, rows: int) -> void:
	var glass_side := String(_def.get("glass", ""))
	var door_cells := {}
	for d in _def.get("doors", []):
		var s := String(d["side"])
		door_cells["%s%d" % [s, _door_cell(s, float(d.get("offset", 0.0)))]] = String(d.get("type", "wide"))
	for side in ["N", "S", "W", "E"]:
		var sv := _side_vec(side)
		var n := int(round(float(sv["len"]) / _m))
		var out: Vector3 = sv["out"]
		var along: Vector3 = sv["along"]
		var dist := float(sv["dist"]) + _depth * 0.5
		if side == glass_side:
			_build_glass_wall(side)
			continue
		for r in range(rows):
			for k in range(n):
				var a := -float(sv["len"]) * 0.5 + _m * (float(k) + 0.5)
				var pos: Vector3 = out * dist + along * a + Vector3(0, float(r) * _m, 0)
				var stem := "wall"
				var cell := "%s%d" % [side, k]
				if r == 0 and door_cells.has(cell):
					stem = "wall-door-wide" if door_cells[cell] == "wide" else "wall-door"
				_piece(stem, pos, float(sv["yaw"]), _m)
		_wall_collision(side, door_cells)
	# corner posts (hide the seams, add silhouette)
	var post := _steel()
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			_box(Vector3(_depth * 1.3, _h, _depth * 1.3), post, Vector3(cx * (_w * 0.5 + _depth * 0.5), _h * 0.5, cz * (_l * 0.5 + _depth * 0.5)))


func _wall_collision(side: String, door_cells: Dictionary) -> void:
	var sv := _side_vec(side)
	var n := int(round(float(sv["len"]) / _m))
	var out: Vector3 = sv["out"]
	var along: Vector3 = sv["along"]
	var centre := out * (float(sv["dist"]) + 0.5)
	var thick := Vector3(1.0, _h, 1.0)
	# full wall minus door openings, plus a lintel above each opening
	var open_cells: Array = []
	for k in range(n):
		if door_cells.has("%s%d" % [side, k]):
			open_cells.append(k)
	var seg_start := 0
	var list_cells: Array = open_cells.duplicate()
	list_cells.append(n)
	for oc in list_cells:
		var seg_len := (int(oc) - seg_start)
		if seg_len > 0:
			var a0 := -float(sv["len"]) * 0.5 + _m * float(seg_start)
			var a1 := -float(sv["len"]) * 0.5 + _m * float(int(oc))
			var mid := (a0 + a1) * 0.5
			var ext := a1 - a0
			var size := Vector3(ext, _h, 1.0) if absf(along.x) > 0.5 else Vector3(1.0, _h, ext)
			_solid(size, centre + along * mid + Vector3(0, _h * 0.5, 0))
		if int(oc) < n:
			var typ := String(door_cells["%s%d" % [side, int(oc)]])
			var open: Vector2 = _open(typ)
			var cell_mid := -float(sv["len"]) * 0.5 + _m * (float(int(oc)) + 0.5)
			var side_w := (_m - open.x) * 0.5
			for sgn in [-1.0, 1.0]:
				var sz := Vector3(side_w, _h, 1.0) if absf(along.x) > 0.5 else Vector3(1.0, _h, side_w)
				_solid(sz, centre + along * (cell_mid + sgn * (open.x * 0.5 + side_w * 0.5)) + Vector3(0, _h * 0.5, 0))
			var lh := _h - open.y
			var lsz := Vector3(open.x, lh, 1.0) if absf(along.x) > 0.5 else Vector3(1.0, lh, open.x)
			_solid(lsz, centre + along * cell_mid + Vector3(0, open.y + lh * 0.5, 0))
		seg_start = int(oc) + 1


func _build_glass_wall(side: String) -> void:
	# approved look: panoramic glass between steel pillars, skyline beyond (hall only)
	var sv := _side_vec(side)
	var out: Vector3 = sv["out"]
	var along: Vector3 = sv["along"]
	var dist := float(sv["dist"])
	var glass := _pbr(Color(0.55, 0.85, 1.0), 0.05, 0.0, 0.0, 0.07)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(float(sv["len"]), _h)
	var yaw_deg := 0.0
	match side:
		"S": yaw_deg = 180.0
		"W": yaw_deg = 90.0
		"E": yaw_deg = -90.0
	_mesh_node(q, glass, out * (dist - 0.1) + Vector3(0, _h * 0.5, 0), Vector3(0, yaw_deg, 0))
	var n := int(round(float(sv["len"]) / _m))
	var steel := _steel()
	for k in range(n + 1):
		var a := -float(sv["len"]) * 0.5 + _m * float(k)
		_box(Vector3(0.5, _h, 0.5), steel, out * (dist - 0.3) + along * a + Vector3(0, _h * 0.5, 0))
	var bar := Vector3(float(sv["len"]), 0.3, 0.5) if absf(along.x) > 0.5 else Vector3(0.5, 0.3, float(sv["len"]))
	_box(bar, steel, out * (dist - 0.3) + Vector3(0, _h * 0.5, 0))
	var sill := Vector3(float(sv["len"]), 0.9, 0.8) if absf(along.x) > 0.5 else Vector3(0.8, 0.9, float(sv["len"]))
	_box(sill, steel, out * (dist - 0.5) + Vector3(0, 0.45, 0))
	_solid(Vector3(float(sv["len"]), _h, 1.0) if absf(along.x) > 0.5 else Vector3(1.0, _h, float(sv["len"])), out * (dist + 0.5) + Vector3(0, _h * 0.5, 0))
	if bool(_def.get("skyline", true)):
		_build_skyline(side)


func _build_skyline(side: String) -> void:
	var sv := _side_vec(side)
	var out: Vector3 = sv["out"]
	var along: Vector3 = sv["along"]
	var base := out * (float(sv["dist"]) + 3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for layer in range(4):
		var t := float(layer) / 3.0
		var col := Color(0.10, 0.11, 0.22).lerp(Color(0.95, 0.52, 0.40), pow(t, 0.8))
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var dist := 62.0 + float(layer) * 58.0
		var x := -190.0
		while x < 190.0:
			var bw := rng.randf_range(8.0, 20.0)
			var bh := rng.randf_range(25.0, 95.0) * lerpf(0.28, 1.15, t)
			var bm := BoxMesh.new()
			bm.size = Vector3(bw, bh, bw)
			var p := base + out * dist + along * (x + bw * 0.5) + Vector3(0, bh * 0.5 - 6.0, 0)
			_mesh_node(bm, m, p)
			if layer < 2:
				var wm := StandardMaterial3D.new()
				wm.albedo_color = Color(1.0, 0.8, 0.5) if rng.randf() < 0.6 else Color(0.5, 0.9, 1.0)
				wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				for q in range(rng.randi_range(2, 5)):
					var wb := BoxMesh.new()
					wb.size = Vector3(1.0, 1.4, 1.0)
					_mesh_node(wb, wm, p - out * (bw * 0.5) + along * rng.randf_range(-bw * 0.35, bw * 0.35) + Vector3(0, rng.randf_range(-bh * 0.4, bh * 0.4), 0))
			x += bw + rng.randf_range(1.0, 6.0)
	var sun_m := StandardMaterial3D.new()
	sun_m.albedo_color = Color(1.0, 0.72, 0.45)
	sun_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sun := SphereMesh.new()
	sun.radius = 26.0
	sun.height = 52.0
	_mesh_node(sun, sun_m, base + out * 360.0 + along * 40.0 + Vector3(0, 34.0, 0))


func _build_ceiling(nx: int, nz: int) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(_w, _l)
	var cmat := _pbr(Color(0.07, 0.09, 0.12) * _mood["tint"], 0.55, 0.5)
	_ceiling_nodes.append(_mesh_node(plane, cmat, Vector3(0, _h, 0), Vector3(180, 0, 0)))
	var beam := _pbr(Color(0.10, 0.13, 0.17) * _mood["tint"], 0.5, 0.6)
	var bar := _lightbar_mat()
	var spacing := 6.0 if _m > 3.8 else 7.2
	var n_bars := int(floor(_l / spacing))
	for k in range(n_bars):
		var z := -_l * 0.5 + spacing * (float(k) + 0.5) + (_l - spacing * float(n_bars)) * 0.5
		_ceiling_nodes.append(_box(Vector3(_w, 0.32, 0.5), beam, Vector3(0, _h - 0.16, z)))
		# light bars: two short bars per cross beam (not full-width strips)
		var span := minf(_w * 0.7, 9.0)
		if _m > 3.8:
			for sx in [-1.0, 1.0]:
				_ceiling_nodes.append(_box(Vector3(span * 0.42, 0.06, 0.22), bar, Vector3(sx * span * 0.28, _h - 0.35, z)))
		else:
			_ceiling_nodes.append(_box(Vector3(_w * 0.55, 0.06, 0.22), bar, Vector3(0, _h - 0.35, z)))


# ====================================================================== doors
func _build_doors() -> void:
	var player_door := ""
	for d in _def.get("doors", []):
		var side := String(d["side"])
		var typ := String(d.get("type", "wide"))
		var open: Vector2 = _open(typ)
		var sv := _side_vec(side)
		var out: Vector3 = sv["out"]
		var along: Vector3 = sv["along"]
		var cell := _door_cell(side, float(d.get("offset", 0.0)))
		var a := -float(sv["len"]) * 0.5 + _m * (float(cell) + 0.5)
		var base := out * float(sv["dist"]) + along * a
		var door := LabDoor.new()
		door.name = "Door_" + side
		door.position = base
		door.rotation.y = float(sv["yaw"])
		root.add_child(door)
		# sliding leaf
		var leaf := StaticBody3D.new()
		var lm := _box(Vector3(open.x, open.y, 0.14), _pbr(Color(0.12, 0.14, 0.18) * _mood["tint"], 0.4, 0.8), Vector3(0, open.y * 0.5, 0))
		root.remove_child(lm)
		leaf.add_child(lm)
		lm.position = Vector3.ZERO
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(open.x, open.y, 0.3)
		cs.shape = bs
		leaf.add_child(cs)
		leaf.position = Vector3(0, open.y * 0.5, 0)
		door.add_child(leaf)
		door.leaf = leaf
		# status lamp above the door on the room side (the only glow at a door)
		var lamp_mat := _pbr(Color(0.25, 1.0, 0.45), 0.5, 0.0, 2.2)
		var lamp := _box(Vector3(0.6, 0.07, 0.07), lamp_mat, Vector3.ZERO)
		root.remove_child(lamp)
		door.add_child(lamp)
		lamp.position = Vector3(0, open.y + 0.22, 0.38)
		door.lamp_mat = lamp_mat
		var ol := OmniLight3D.new()
		ol.omni_range = 4.0
		ol.light_energy = 0.5
		ol.position = Vector3(0, open.y - 0.2, 1.1)
		door.add_child(ol)
		door.lamp = ol
		door.set_locked(bool(d.get("locked", false)))
		_doors[side] = door
		# threshold: a floor plate through the wall thickness (chained rooms share this gap)
		var plate := _box(Vector3(_m, 0.08, _depth + 0.1) if absf(out.z) > 0.5 else Vector3(_depth + 0.1, 0.08, _m),
			_pbr(Color(0.10, 0.12, 0.15) * _mood["tint"], 0.45, 0.8), base + out * (_depth * 0.5) + Vector3(0, 0.0, 0))
		# keep the lane in front of the door empty
		var inward := -out
		var lane_c := base + inward * 3.2
		var lc := Vector2(lane_c.x, lane_c.z)
		var lsize := Vector2(open.x + 1.6, 6.4) if absf(inward.z) > 0.5 else Vector2(6.4, open.x + 1.6)
		_door_lanes.append(Rect2(lc - lsize * 0.5, lsize))
		if bool(d.get("entry", false)) or player_door == "":
			player_door = side
	if player_door != "":
		var sv2 := _side_vec(player_door)
		var d0 := _doors[player_door] as Node3D
		_player_spawn = d0.position - (sv2["out"] as Vector3) * 2.2
		_player_spawn.y = 0.0
	else:
		_player_spawn = Vector3(0, 0, _l * 0.5 - 3.0)


# ====================================================================== cover
func _rect_of(c: Vector3, half: Vector2) -> Rect2:
	return Rect2(Vector2(c.x, c.z) - half, half * 2.0)


func _in_door_lane(r: Rect2) -> bool:
	for lane in _door_lanes:
		if (lane as Rect2).intersects(r):
			return true
	return false


func _gap_ok(r: Rect2, extra: float = CLEAR) -> bool:
	# clear of walls, and of every obstacle by `extra` metres
	if r.position.x < -_w * 0.5 + extra or r.end.x > _w * 0.5 - extra:
		return false
	if r.position.y < -_l * 0.5 + extra or r.end.y > _l * 0.5 - extra:
		return false
	var grown := r.grow(extra)
	for o in _obstacles:
		if grown.intersects(Rect2(o["c"] - o["h"], o["h"] * 2.0)):
			return false
	return true


func _add_cover(stem: String, c: Vector3, size: Vector2, yaw: float, tall: float) -> void:
	var q := yaw / (PI * 0.5)
	var half := size * 0.5
	if absf(q - round(q)) > 0.01:
		half = Vector2.ONE * maxf(size.x, size.y) * 0.5          # rotated at an angle: conservative square
	elif int(round(q)) % 2 != 0:
		half = Vector2(size.y, size.x) * 0.5
	_piece(stem, c, yaw, PROP)
	_solid(Vector3(half.x * 2.0, tall, half.y * 2.0), c + Vector3(0, tall * 0.5, 0))
	_obstacles.append({"c": Vector2(c.x, c.z), "h": half})
	_cover.append({"pos": root.to_global(c), "half": half, "stem": stem, "height": tall})


func _build_cover(kind: String) -> void:
	if kind == "none":
		return
	var specs := [
		{"stem": "container-flat", "size": Vector2(1.32, 2.18), "h": 1.2},
		{"stem": "container", "size": Vector2(1.15, 1.15), "h": 1.2},
		{"stem": "computer-system", "size": Vector2(1.8, 1.39), "h": 1.2},
		{"stem": "table-large", "size": Vector2(2.8, 1.8), "h": 0.8},
	]
	var sp := _player_spawn
	if kind == "scatter":
		var x := -_w * 0.5 + 3.5
		while x <= _w * 0.5 - 3.5:
			var z := -_l * 0.5 + 3.5
			while z <= _l * 0.5 - 3.5:
				if _rng.randf() < 0.85:
					var s: Dictionary = specs[_rng.randi() % specs.size()]
					var yaw := 0.0 if _rng.randf() < 0.5 else PI * 0.5
					var c := Vector3(x + _rng.randf_range(-0.5, 0.5), 0.0, z + _rng.randf_range(-0.5, 0.5))
					var half: Vector2 = (s["size"] as Vector2) * 0.5
					if yaw != 0.0:
						half = Vector2(half.y, half.x)
					var r := _rect_of(c, half)
					if _gap_ok(r) and not _in_door_lane(r) and Vector2(c.x - sp.x, c.z - sp.z).length() > 3.2:
						_add_cover(String(s["stem"]), c, s["size"], yaw, float(s["h"]))
				z += 5.2
			x += 4.8
	elif kind == "lanes":
		var lane_gap := 3.4
		var col_w := 1.2
		var pitch := lane_gap + col_w
		var ax := 0.0
		for dside in ["S", "N"]:
			if _doors.has(dside):
				ax = (_doors[dside] as Node3D).position.x
				break
		var xx := ax + pitch * 0.5
		while xx - pitch >= -_w * 0.5 + 3.0:
			xx -= pitch
		while xx < _w * 0.5 - 3.0:
			var zz := -_l * 0.5 + 5.0
			var idx := 0
			while zz < _l * 0.5 - 5.0:
				if idx % 7 != 3 and idx % 7 != 4:
					var c := Vector3(xx, 0, zz)
					var r := _rect_of(c, Vector2(0.6, 0.6))
					if _gap_ok(r, 1.2) and not _in_door_lane(r):
						_add_cover("container-tall", c, Vector2(1.2, 1.2), 0.0, 1.8)
				zz += 1.25
				idx += 1
			xx += pitch
	elif kind == "ring":
		var radius := 0.28 * minf(_w, _l)
		var count := 12
		for i in range(count):
			if i % 4 == 0:
				continue            # three 3 m gaps
			var ang := float(i) / float(count) * TAU
			var c := Vector3(cos(ang) * radius, 0, sin(ang) * radius)
			_add_cover("container-flat", c, Vector2(1.32, 2.18), -ang + PI * 0.5, 1.2)


# ====================================================================== props
func _build_props() -> void:
	var list: Array = _def.get("props", [])
	var hw := _w * 0.5
	var hl := _l * 0.5
	var screen_mat := _pbr(_mood["screen"], 0.5, 0.0, 1.6)
	if list.has("consoles_east"):
		var n := int((_l - 3.0) / 3.0)
		for k in range(n):
			var z := -hl + 2.2 + float(k) * 3.0
			var c := Vector3(hw - 0.75, 0.0, z)
			var r := _rect_of(c, Vector2(0.55, 0.85))
			if _in_door_lane(r):
				continue
			_piece("computer-wide", c, -PI * 0.5, PROP)
			_box(Vector3(0.05, 0.62, 1.2), screen_mat, Vector3(hw - 0.42, 1.28, z))
			_solid(Vector3(1.1, 1.0, 1.6), c + Vector3(0, 0.5, 0))
			_obstacles.append({"c": Vector2(c.x, c.z), "h": Vector2(0.6, 0.85)})
	if list.has("consoles_west"):
		var n2 := int((_l - 3.0) / 3.0)
		for k in range(n2):
			var z2 := -hl + 2.2 + float(k) * 3.0
			var c2 := Vector3(-hw + 0.75, 0.0, z2)
			if _in_door_lane(_rect_of(c2, Vector2(0.55, 0.85))):
				continue
			_piece("computer-wide", c2, PI * 0.5, PROP)
			_box(Vector3(0.05, 0.62, 1.2), screen_mat, Vector3(-hw + 0.42, 1.28, z2))
			_solid(Vector3(1.1, 1.0, 1.6), c2 + Vector3(0, 0.5, 0))
			_obstacles.append({"c": Vector2(c2.x, c2.z), "h": Vector2(0.6, 0.85)})
	if list.has("holo_tables"):
		for px in [-6.5, 6.5]:
			var c3 := Vector3(px, 0.0, hl * 0.45)
			if _gap_ok(_rect_of(c3, Vector2(1.4, 0.9)), 1.2) and not _in_door_lane(_rect_of(c3, Vector2(1.4, 0.9))):
				_piece("table-display-planet" if px < 0.0 else "table-display", c3, 0.0, PROP)
				_solid(Vector3(2.8, 0.9, 1.8), c3 + Vector3(0, 0.45, 0))
				_obstacles.append({"c": Vector2(c3.x, c3.z), "h": Vector2(1.4, 0.9)})
	if list.has("rig"):
		_build_rig(Vector3(0, 0, 0))
	if list.has("pipes"):
		var pipe := _pbr(Color(0.30, 0.34, 0.40) * _mood["tint"], 0.35, 0.8)
		for sx in [-1.0, 1.0]:
			for dy in [0.7, 1.25]:
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.14
				cyl.bottom_radius = 0.14
				cyl.height = _l
				cyl.radial_segments = 10
				_mesh_node(cyl, pipe, Vector3(sx * (hw - 0.4), _h - dy - 0.45, 0), Vector3(90, 0, 0))
	if list.has("crates_corner"):
		for pos in [Vector3(-hw + 1.8, 0, hl - 1.8), Vector3(hw - 1.8, 0, -hl + 1.8)]:
			var r4 := _rect_of(pos, Vector2(0.6, 0.6))
			if not _in_door_lane(r4):
				_add_cover("container-tall", pos, Vector2(1.2, 1.2), 0.0, 1.8)


func _build_rig(c: Vector3) -> void:
	var metal := _steel()
	var accent := _pbr(_mood["screen"], 0.4, 0.0, 1.5)
	var disc := CylinderMesh.new()
	disc.top_radius = 3.2
	disc.bottom_radius = 3.4
	disc.height = 0.45
	disc.radial_segments = 36
	_mesh_node(disc, metal, c + Vector3(0, 0.22, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 2.75
	ring.outer_radius = 2.88
	ring.rings = 48
	ring.ring_segments = 6
	_mesh_node(ring, accent, c + Vector3(0, 0.47, 0))
	var tube := CylinderMesh.new()
	tube.top_radius = 0.95
	tube.bottom_radius = 0.95
	tube.height = 4.6
	tube.radial_segments = 28
	var glass := _pbr(Color(0.5, 0.8, 1.0), 0.05, 0.0, 0.0, 0.16)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_node(tube, glass, c + Vector3(0, 2.75, 0))
	var cap := CylinderMesh.new()
	cap.top_radius = 1.1
	cap.bottom_radius = 1.1
	cap.height = 0.22
	_mesh_node(cap, metal, c + Vector3(0, 5.1, 0))
	_mesh_node(cap, metal, c + Vector3(0, 0.55, 0))
	var body := CapsuleMesh.new()
	body.radius = 0.3
	body.height = 1.7
	_mesh_node(body, _pbr(Color(0.75, 0.9, 1.0), 0.6, 0.0, 0.5), c + Vector3(0, 2.85, 0))
	var top := TorusMesh.new()
	top.inner_radius = 2.3
	top.outer_radius = 2.6
	top.rings = 40
	top.ring_segments = 8
	_mesh_node(top, metal, c + Vector3(0, _h - 1.6, 0))
	for a in range(4):
		var ang := float(a) * PI * 0.5 + PI * 0.25
		_box(Vector3(0.22, 1.4, 0.22), metal, c + Vector3(cos(ang) * 2.45, _h - 0.9, sin(ang) * 2.45))
	_solid(Vector3(6.6, 5.0, 6.6), c + Vector3(0, 2.5, 0))
	_obstacles.append({"c": Vector2(c.x, c.z), "h": Vector2(3.3, 3.3)})


# ====================================================================== spawns, lights, damage
func _choose_spawns(count: int) -> void:
	if count <= 0:
		return
	var cands: Array = []
	var xs: Array = []
	var zs: Array = []
	if _w < 6.0:
		xs = [0.0]
	else:
		var xx := -_w * 0.5 + 2.4
		while xx <= _w * 0.5 - 2.4 + 0.001:
			xs.append(xx)
			xx += 2.0
	var zz := -_l * 0.5 + minf(2.4, _l * 0.5 - 0.7)
	while zz <= _l * 0.5 - minf(2.4, _l * 0.5 - 0.7) + 0.001:
		zs.append(zz)
		zz += 2.0
	for px in xs:
		for pz in zs:
			var p := Vector3(float(px), 0, float(pz))
			var r := _rect_of(p, Vector2(0.4, 0.4))
			var dp := Vector2(p.x - _player_spawn.x, p.z - _player_spawn.z).length()
			if dp >= 9.0 and _gap_ok(r, minf(1.0, _w * 0.5 - 0.6)) and not _in_door_lane(r):
				cands.append({"p": p, "d": dp})
	cands.sort_custom(func(a, b): return a["d"] > b["d"])
	for c in cands:
		if _enemy_spawns.size() >= count:
			break
		var ok := true
		for e in _enemy_spawns:
			if Vector2((c["p"] as Vector3).x - (e as Vector3).x, (c["p"] as Vector3).z - (e as Vector3).z).length() < 3.0:
				ok = false
				break
		if ok:
			_enemy_spawns.append(c["p"])
	if _enemy_spawns.size() < count:
		_warnings.append("only %d of %d enemy spawn points fit (room too small or too much cover)" % [_enemy_spawns.size(), count])


func _build_lights() -> void:
	var key := OmniLight3D.new()
	key.position = Vector3(0, _h - 1.5, 0)
	key.light_color = _mood["key"]
	key.light_energy = float(_mood["key_e"])
	key.omni_range = maxf(_w, _l) * 0.5 + 2.0
	root.add_child(key)
	if _l > 18.0:
		for sz in [-1.0, 1.0]:
			var f := OmniLight3D.new()
			f.position = Vector3(0, _h - 1.5, sz * _l * 0.3)
			f.light_color = _mood["key"]
			f.light_energy = float(_mood["key_e"]) * 0.6
			f.omni_range = _l * 0.3 + 2.0
			root.add_child(f)


func _build_damage() -> void:
	var panel := _pbr(Color(0.10, 0.11, 0.13), 0.7, 0.5)
	for i in range(5):
		var p := Vector3(_rng.randf_range(-_w * 0.4, _w * 0.4), _h - 0.7, _rng.randf_range(-_l * 0.4, _l * 0.4))
		_ceiling_nodes.append(_box(Vector3(_rng.randf_range(2.0, 3.4), 0.12, _rng.randf_range(1.2, 2.2)), panel, p,
			Vector3(_rng.randf_range(-22, 22), _rng.randf_range(0, 180), _rng.randf_range(-22, 22))))
	var debris := _pbr(Color(0.20, 0.19, 0.19), 0.9, 0.2)
	for i in range(8):
		var side := -1.0 if i % 2 == 0 else 1.0
		var p2 := Vector3(side * (_w * 0.5 - 0.55), 0.18, _rng.randf_range(-_l * 0.42, _l * 0.42))
		if _in_door_lane(_rect_of(p2, Vector2(0.5, 0.5))):
			continue
		_box(Vector3(_rng.randf_range(0.4, 0.9), _rng.randf_range(0.25, 0.5), _rng.randf_range(0.4, 0.9)), debris, p2, Vector3(0, _rng.randf_range(0, 90), 0))
	for sp in [Vector3(0, _h - 0.9, -_l * 0.25), Vector3(0, _h - 0.9, _l * 0.2)]:
		var pt := CPUParticles3D.new()
		pt.position = sp
		pt.amount = 10
		pt.lifetime = 0.7
		pt.direction = Vector3.DOWN
		pt.spread = 35.0
		pt.initial_velocity_min = 1.5
		pt.initial_velocity_max = 3.0
		pt.gravity = Vector3(0, -6, 0)
		pt.scale_amount_min = 0.5
		var sm := SphereMesh.new()
		sm.radius = 0.04
		sm.height = 0.08
		sm.radial_segments = 4
		sm.rings = 2
		sm.material = _pbr(Color(1.0, 0.7, 0.3), 0.5, 0.0, 3.0)
		pt.mesh = sm
		root.add_child(pt)


# ====================================================================== validation
func _validate(kind: String) -> void:
	if kind == "corridor" and _w < 3.0:
		_warnings.append("corridor narrower than 3.0 m")
	var sight := maxf(_w, _l)
	var limit := 50.0 if kind == "boss" else 30.0
	if sight > limit and kind != "corridor":
		_warnings.append("longest sightline %.0f m is over the %.0f m limit" % [sight, limit])
	if kind == "corridor" and _l > 45.0:
		_warnings.append("corridor longer than 45 m")
	if _doors.is_empty():
		_warnings.append("room has no doors")
	if (kind == "arena" or kind == "boss") and _cover.size() < 3 and String(_def.get("cover", "none")) != "none":
		_warnings.append("fewer than 3 cover pieces placed")
	var area := _w * _l
	var n_en := int(_def.get("enemies", 0))
	if n_en > 0 and area / float(n_en) < 30.0:
		_warnings.append("under 30 m2 per enemy - too crowded to fight in")
	if _stats["missing"] > 0:
		_warnings.append("%d kit pieces were missing from the pack" % _stats["missing"])
