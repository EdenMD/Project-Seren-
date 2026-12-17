extends RefCounted
## Plays the Lab Kit and the Military Base Kit (res://kits/...) inside the first-person level (main.gd).
## A level name comes from the chapter data ({"kind":"play","level":"lab_genesis"}) or from Game.dev_level
## (Settings -> About -> LEVEL TEST buttons).
##
##   var k := KitLevels.build(self, "lab_genesis")
##   k.spawn   Vector3 feet position where the player starts (facing -Z)
##   k.goal    Vector3 centre of the last room (reaching it completes the level)
##   k.path    Array[Vector3] feet-level waypoints through the whole level (used by the test bot)
##   k.rooms   Array of {id, rect(Rect2 xz incl. door tunnels), mood, sky}
##   k.title   display name

const Lab = preload("res://kits/lab/lab.gd")
const LabKit = preload("res://kits/lab/lab_kit.gd")
const Mil = preload("res://kits/military/military.gd")
const MilCollision = preload("res://kits/military/collision.gd")

const LEVELS := {
	"lab_genesis": {"title": "Lab - Project Genesis", "kind": "lab", "chain": "genesis"},
	"lab_awakening": {"title": "Lab - The Awakening", "kind": "lab", "chain": "awakening"},
	"lab_combat": {"title": "Lab - Combat Wing", "kind": "lab", "chain": "combat"},
	"military_base": {"title": "Military Base", "kind": "military"},
}


static func has(level_name: String) -> bool:
	return LEVELS.has(level_name)


static func title(level_name: String) -> String:
	return str(LEVELS.get(level_name, {}).get("title", level_name))


static func build(root: Node3D, level_name: String) -> Dictionary:
	var def: Dictionary = LEVELS[level_name]
	if str(def["kind"]) == "lab":
		return _build_lab(root, str(def["chain"]), str(def["title"]))
	return _build_military(root, str(def["title"]))


static func _build_lab(root: Node3D, chain: String, title_text: String) -> Dictionary:
	var level: Dictionary = Lab.build(root, chain, false, false)
	var rooms: Array = []
	var infos: Array = level["rooms"]
	for info in infos:
		var b: AABB = info["bounds"]
		var mood := str(info["mood"])
		# a little slack so the door tunnel between two rooms belongs to the room being left
		rooms.append({"id": str(info["id"]), "rect": Rect2(b.position.x - 0.5, b.position.z - 1.6, b.size.x + 1.0, b.size.z + 3.2),
			"mood": mood, "sky": mood == "bright"})
	var first: Dictionary = infos[0]
	var last: Dictionary = infos[infos.size() - 1]
	var path: Array = []
	for p in level["path"]:
		var v: Vector3 = p["p"]
		path.append(Vector3(v.x, 0.0, v.z))
	var lroot: Node3D = last["root"]
	var spawns: Array = []
	var combat_spawn := Vector3.ZERO
	for info in infos:
		var es: Array = info.get("enemy_spawns", [])
		if not es.is_empty() and combat_spawn == Vector3.ZERO:
			combat_spawn = info["player_spawn"]
		for p in es:
			spawns.append(Vector3((p as Vector3).x, 0.0, (p as Vector3).z))
	if spawns.is_empty():                 # story rooms without markers: two Sentries guard the last room
		var lb: AABB = last["bounds"]
		var c := lb.get_center()
		spawns = [Vector3(c.x - 3.0, 0.0, c.z - lb.size.z * 0.15), Vector3(c.x + 3.0, 0.0, c.z - lb.size.z * 0.15)]
		combat_spawn = last["player_spawn"]
	return {"spawn": first["player_spawn"], "goal": Vector3(lroot.global_position.x, 0.0, lroot.global_position.z), "path": path,
		"rooms": rooms, "title": title_text, "kind": "lab", "enemy_spawns": spawns, "combat_spawn": combat_spawn}


static func _build_military(root: Node3D, title_text: String) -> Dictionary:
	Mil.build(root)
	MilCollision.add(root)
	var L: Dictionary = Mil.layout()
	var path: Array = []
	for w in Mil.path():
		var v: Vector3 = w[0]
		path.append(Vector3(v.x, 0.0, v.z))
	var ids := ["hall", "corr", "bay", "refl", "range", "arena", "term"]
	var rooms: Array = []
	for id in ids:
		var r: Dictionary = L[id]
		rooms.append({"id": id, "rect": Rect2(r.x0 - 0.6, r.z0 - 0.6, r.nx * Mil.T + 1.2, r.nz * Mil.T + 1.2), "mood": "military", "sky": false})
	var hall: Dictionary = L.hall
	var arena: Dictionary = L.arena
	var spawns: Array = []
	for x in [-8.0, -3.0, 3.0, 8.0]:
		spawns.append(Vector3(x, 0.0, arena.z0 + 6.0))
	return {"spawn": Vector3(0.0, 0.0, hall.z0 + 13.5), "goal": Vector3(0.0, 0.0, arena.z0 + 14.0), "path": path,
		"rooms": rooms, "title": title_text, "kind": "military", "enemy_spawns": spawns,
		"combat_spawn": Vector3(0.0, 0.0, arena.z0 + arena.nz * Mil.T - 3.0)}


## Lab rooms have their own mood (lighting); call when the player moves into another room.
static func apply_room_env(cam: Camera3D, room: Dictionary) -> void:
	if str(room.get("mood", "")) == "military":
		return
	cam.environment = LabKit.make_env(str(room["mood"]), bool(room.get("sky", false)))
