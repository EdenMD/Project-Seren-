extends RefCounted
## lab.gd - the Lab Kit's room CHAINS (data, like military.gd). One-way chains of rooms along -Z;
## the builder aligns every door to the previous room's door, so the player walks straight through.
##
##     const Lab = preload("res://kits/lab/lab.gd")
##     var level := Lab.build(self, "genesis")          # any Node3D that is in the tree
##     level.rooms[i]  -> {player_spawn, enemy_spawns, cover, doors{S,N}, size, mood, warnings...}
##     level.rooms[3].doors["N"].set_locked(false)       # open the exit when the arena is cleared
##
## Room keys: id, kind (hall|arena|boss|corridor), size (w,h,l), mood, cover, enemies, props, glass, seed,
## doors (optional; default = entry S + exit N), via/focus (flythrough camera only).
## Heights snap to 4 m steps (corridors 3.6 m). Chains:  genesis (L2) | awakening (L4) | combat (L6-L10)

const LabKit = preload("res://kits/lab/lab_kit.gd")

const CHAINS := {
	# ---- Level 2 - Project Genesis: bright lab, six rooms
	"genesis": [
		{"id": "airlock", "kind": "hall", "size": Vector3(8, 4, 8), "mood": "bright", "props": ["crates_corner"]},
		{"id": "main_hall", "kind": "hall", "size": Vector3(24, 8, 16), "mood": "bright", "glass": "W",
			"props": ["rig", "consoles_east", "holo_tables", "pipes"], "via": Vector2(-7.0, 0.0), "focus": Vector3(0, 3.0, 0)},
		{"id": "organ_gallery", "kind": "hall", "size": Vector3(20, 4, 8), "mood": "bright", "props": ["consoles_west", "pipes"]},
		{"id": "muscle_bay", "kind": "hall", "size": Vector3(12, 4, 12), "mood": "bright", "props": ["crates_corner", "consoles_east"]},
		{"id": "failed_experiments", "kind": "hall", "size": Vector3(8, 4, 8), "mood": "dark_red", "props": ["crates_corner"]},
		{"id": "control_room", "kind": "hall", "size": Vector3(8, 4, 8), "mood": "soft", "props": ["consoles_west", "consoles_east"]},
	],
	# ---- Level 4 - The Awakening: soft blue, tutorial rooms
	"awakening": [
		{"id": "procedure_chamber", "kind": "hall", "size": Vector3(12, 8, 12), "mood": "soft", "props": ["rig"],
			"via": Vector2(-4.2, 0.0), "focus": Vector3(0, 3.0, 0)},
		{"id": "calibration_room", "kind": "hall", "size": Vector3(12, 4, 8), "mood": "soft", "props": ["consoles_west", "crates_corner"]},
		{"id": "reflex_corridor", "kind": "corridor", "size": Vector3(3.6, 3.6, 14.4), "mood": "soft"},
		{"id": "test_machine_room", "kind": "hall", "size": Vector3(12, 8, 12), "mood": "soft", "props": ["crates_corner", "consoles_east"]},
	],
	# ---- Levels 6 / 8 / 10 - combat: military red, server hall, damaged finale
	"combat": [
		{"id": "corridor_a", "kind": "corridor", "size": Vector3(3.6, 3.6, 28.8), "mood": "dark_red"},
		{"id": "arena_medium", "kind": "arena", "size": Vector3(20, 8, 28), "mood": "dark_red", "cover": "scatter", "enemies": 8, "props": ["pipes"]},
		{"id": "corridor_b", "kind": "corridor", "size": Vector3(3.6, 3.6, 25.2), "mood": "dark_red"},
		{"id": "server_hall", "kind": "arena", "size": Vector3(24, 8, 20), "mood": "dark_red", "cover": "lanes", "enemies": 6},
		{"id": "corridor_damaged", "kind": "corridor", "size": Vector3(3.6, 3.6, 28.8), "mood": "damaged", "enemies": 3},
		{"id": "boss_arena", "kind": "boss", "size": Vector3(40, 12, 40), "mood": "damaged", "cover": "ring", "enemies": 6, "props": ["pipes"]},
	],
}


## Builds a chain. locked_exits: exits start locked (game) or open (previews). markers: enemy capsules.
static func build(root: Node3D, chain: String, locked_exits: bool = false, markers: bool = false) -> Dictionary:
	var defs: Array = CHAINS[chain]
	var rooms: Array = []
	var path: Array = []
	var prev_pos := Vector3.ZERO
	var prev_d := {}
	var prev_exit_x := 0.0
	for i in range(defs.size()):
		var d: Dictionary = (defs[i] as Dictionary).duplicate(true)
		var last := (i == defs.size() - 1)
		if not d.has("doors"):
			var arr: Array = [{"side": "S", "type": "wide", "entry": true}]
			if not last:
				arr.append({"side": "N", "type": "wide", "locked": locked_exits})
			d["doors"] = arr
		var dm := LabKit.dims(d)
		var a_in := LabKit.door_local(d, "S").x
		var pos := Vector3.ZERO
		if i == 0:
			pos = Vector3(-a_in, 0, 0)
		else:
			pos.x = prev_exit_x - a_in
			pos.z = prev_pos.z - float(prev_d["l"]) * 0.5 - float(prev_d["depth"]) - float(dm["depth"]) - float(dm["l"]) * 0.5
		d["pos"] = pos
		var info := LabKit.new().build_room(root, d)
		info["chain_index"] = i
		rooms.append(info)
		if markers:
			_add_markers(root, info)
		# camera path for the flythrough: in through the S door, optional via point, out through the N door
		var s_door := pos + LabKit.door_local(d, "S")
		var n_door := pos + LabKit.door_local(d, "N")
		var focus = null
		if d.has("focus"):
			focus = pos + (d["focus"] as Vector3)
		var start := s_door + Vector3(0, LabKit.EYE, -2.0) if i == 0 else s_door + Vector3(0, LabKit.EYE, 0.6)
		path.append({"p": start, "room": i, "focus": focus})
		if d.has("via"):
			var v: Vector2 = d["via"]
			path.append({"p": pos + Vector3(v.x, LabKit.EYE, v.y), "room": i, "focus": focus})
		if not last:
			path.append({"p": n_door + Vector3(0, LabKit.EYE, 0.0), "room": i, "focus": focus})
		else:
			path.append({"p": pos + Vector3(float(LabKit.door_local(d, "S").x), LabKit.EYE, -float(dm["l"]) * 0.3), "room": i, "focus": focus})
		prev_pos = pos
		prev_d = dm
		prev_exit_x = pos.x + LabKit.door_local(d, "N").x
	return {"chain": chain, "rooms": rooms, "path": path}


static func _add_markers(root: Node3D, info: Dictionary) -> void:
	var n := 0
	for p in info["enemy_spawns"]:
		var heavy := (n % 4 == 3)
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.6 if heavy else 0.35
		cm.height = 2.4 if heavy else 1.9
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.25, 0.27, 0.30) if heavy else Color(0.60, 0.63, 0.68)
		m.roughness = 0.6
		mi.material_override = m
		mi.position = (p as Vector3) + Vector3(0, cm.height * 0.5, 0)
		root.add_child(mi)
		var visor := MeshInstance3D.new()
		var vb := BoxMesh.new()
		vb.size = Vector3(cm.radius * 1.2, 0.1, 0.1)
		visor.mesh = vb
		var vm := StandardMaterial3D.new()
		vm.albedo_color = Color(1.0, 0.2, 0.15)
		vm.emission_enabled = true
		vm.emission = Color(1.0, 0.2, 0.15)
		visor.material_override = vm
		visor.position = Vector3(0, cm.height * 0.3, cm.radius)
		mi.add_child(visor)
		n += 1
