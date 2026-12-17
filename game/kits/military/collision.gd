extends RefCounted
## The Military Base kit is visual only. This adds the physics so a character can live in it:
##  - a floor slab under every room and door tunnel (the kit's floor tiles are zero-thickness planes),
##  - solid boxes for every piece marked "solid" (walls, door jambs, closed blast doors, pillars, crates, columns),
##  - solid boxes for large floor-standing box props (desks, lift stations, presses, lockers ...).
## Call once, after Military.build(root) and with root in the scene tree.

const Mil = preload("res://kits/military/military.gd")

const FLOOR_DEPTH := 0.5


static func add(root: Node3D) -> Dictionary:
	var body := StaticBody3D.new()
	body.name = "MilitaryCollision"
	root.add_child(body)
	var stats := {"floors": 0, "solid": 0, "props": 0}
	var L := Mil.layout()
	for id in L:
		var r: Dictionary = L[id]
		_floor(body, r.x0, r.x0 + r.nx * Mil.T, r.z0, r.z0 + r.nz * Mil.T)
		stats["floors"] += 1
	var rooms := ["hall", "corr", "bay", "refl", "range", "arena"]
	for i in range(rooms.size() - 1):
		var a: Dictionary = L[rooms[i]]
		_floor(body, -2.1, 2.1, a.z0 - Mil.GAP - 0.05, a.z0 + 0.05)
		stats["floors"] += 1
	var c: Dictionary = L.corr
	var t: Dictionary = L.term
	_floor(body, t.x0 + t.nx * Mil.T - 0.05, c.x0 + 0.05, c.z0 + 7.9, c.z0 + 12.1)   # corridor -> files terminal tunnel
	stats["floors"] += 1
	_walk(root, body, stats)
	print("SEREN: military collision floors=%d solid=%d props=%d" % [stats["floors"], stats["solid"], stats["props"]])
	return stats


static func _floor(body: StaticBody3D, x0: float, x1: float, z0: float, z1: float) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(x1 - x0, FLOOR_DEPTH, z1 - z0)
	cs.shape = bs
	cs.position = Vector3((x0 + x1) * 0.5, -FLOOR_DEPTH * 0.5, (z0 + z1) * 0.5)
	body.add_child(cs)


static func _walk(n: Node, body: StaticBody3D, stats: Dictionary) -> void:
	for ch in n.get_children():
		if ch == body:
			continue
		if ch.has_meta("solid"):
			var bb := _aabb(ch)
			if bb.size.length() > 0.01:
				_box(body, bb)
				stats["solid"] += 1
			continue
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is BoxMesh and not ch.has_meta("nosolid"):
			var bb2 := _aabb(ch)
			# floor-standing, person-sized-or-smaller boxes = furniture; thin trims, ceilings, signs and wall panels are not
			if bb2.position.y < 0.45 and bb2.size.y >= 0.45 and bb2.size.y <= 2.6 \
					and minf(bb2.size.x, bb2.size.z) >= 0.28 and maxf(bb2.size.x, bb2.size.z) <= 6.0:   # long rails / counters across a lane are not furniture (they would seal a door)
				_box(body, bb2)
				stats["props"] += 1
		_walk(ch, body, stats)


static func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		for k in x.get_children():
			stack.append(k)
		if x is MeshInstance3D and (x as MeshInstance3D).mesh != null:
			var mi := x as MeshInstance3D
			var a: AABB = mi.global_transform * mi.get_aabb()
			if first:
				out = a
				first = false
			else:
				out = out.merge(a)
	return out


static func _box(body: StaticBody3D, bb: AABB) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(bb.size.x, 0.05), maxf(bb.size.y, 0.05), maxf(bb.size.z, 0.05))
	cs.shape = bs
	cs.position = bb.get_center()
	body.add_child(cs)
