extends Node
## Test bot (only created when the environment variable SEREN_BOT=1, never on a phone):
## walks the player through a kit level with the REAL controls (hud.move + yaw) and the REAL physics,
## and reports whether the character can live there: stands on the floor, is stopped by walls, passes every door,
## never falls out, reaches the last room. Optional: SEREN_SHOTS=<dir> saves a first-person picture on entering each room.

var main: Node3D
var _wp := 0
var _t := 0.0
var _phase := "settle"          # settle -> walltest -> walk -> done
var _last_pos := Vector3.ZERO
var _stuck_t := 0.0
var _stuck_count := 0
var _shots_dir := ""
var _shot_room := -1
var _shot_wait := 0.0
var _wall_start := Vector3.ZERO
var _fell := false
var _path: Array = []
var _phase_t := 0.0
var _unreachable := 0
var _sidestep := 0.0
var _sidestep_t := 0.0
var _combat := false            # SEREN_BOT=2: fight the enemies instead of walking the level
var _dmg_taken := 0.0
var _enemy_total := 0
var _scan := 0.0
var _yaw_want_prev := 0.0


func _ready() -> void:
	main = get_parent()
	_shots_dir = OS.get_environment("SEREN_SHOTS")
	if _shots_dir != "":
		DirAccess.make_dir_recursive_absolute(_shots_dir)
	_path = main._kit["path"]
	_combat = OS.get_environment("SEREN_BOT") == "2"
	if _combat:
		main.player.damaged.connect(func(a: float) -> void: _dmg_taken += a)
	print("SEREN: bot start level=%s waypoints=%d" % [main._kit_name, _path.size()])


func _physics_process(delta: float) -> void:
	var pl: CharacterBody3D = main.player
	_t += delta
	_phase_t += delta
	main.hud.move = Vector2.ZERO
	# first-person stills when a new room is entered
	if _shots_dir != "" and main._kit_room != _shot_room:
		_shot_room = main._kit_room
		_shot_wait = 0.5
	if _shot_wait > 0.0:
		_shot_wait -= delta
		if _shot_wait <= 0.0:
			var img := get_viewport().get_texture().get_image()
			var fn := "%s/room_%02d_%s.png" % [_shots_dir, maxi(_shot_room, 0), str(main._kit["rooms"][maxi(_shot_room, 0)]["id"])]
			img.save_png(fn)
			print("SEREN: bot shot %s" % fn)
	if pl.position.y < -2.0 and not _fell:
		_fell = true
		print("SEREN: bot FAIL fell through the world at %s" % str(pl.position))
	match _phase:
		"settle":
			if _phase_t > 0.8:
				print("SEREN: bot spawn on_floor=%s feet_y=%.2f" % [str(pl.is_on_floor()), pl.position.y - 0.9])
				if _combat:
					var cs: Vector3 = main._kit["combat_spawn"]
					pl.position = cs + Vector3(0, 1.0, 0)
					pl.rotation.y = 0.0
					_enemy_total = _alive_enemies().size()
					print("SEREN: bot combat start enemies=%d at %s" % [_enemy_total, str(cs)])
					_phase = "combat"
					_phase_t = 0.0
				else:
					_phase = "walltest"
					_phase_t = 0.0
					_wall_start = pl.position
		"walltest":
			# strafe sideways for 5 s into the side wall: we must be stopped inside the first room
			main.hud.move = Vector2(1.0, 0)
			if _phase_t > 5.0:
				var r: Rect2 = main._kit["rooms"][0]["rect"]
				var inside := r.has_point(Vector2(pl.position.x, pl.position.z))
				print("SEREN: bot wall test stopped_inside_room=%s moved=%.2f m" % [str(inside), _wall_start.distance_to(pl.position)])
				_plan(pl)
				_phase = "walk"
				_phase_t = 0.0
				_last_pos = pl.position
		"combat":
			_combat_tick(pl, delta)
		"walk":
			_walk(pl, delta)
		"done":
			if _phase_t > 1.5:
				var ok: bool = (not _fell) and _stuck_count == 0 and _unreachable == 0 and bool(main._kit_done)
				print("SEREN: bot RESULT %s  stuck_events=%d unreachable=%d fell=%s reached_goal=%s time=%.1fs" % ["PASS" if ok else "FAIL", _stuck_count, _unreachable, str(_fell), str(main._kit_done), _t])
				get_tree().quit()


func _alive_enemies() -> Array:
	var out: Array = []
	for c in main.get_children():
		if c is CharacterBody3D and c.has_method("hurt") and not c.dead:
			out.append(c)
	return out


## Combat test: aim at the nearest enemy we can see, fire the game's real weapon, take real damage.
func _combat_tick(pl: CharacterBody3D, delta: float) -> void:
	var alive := _alive_enemies()
	if alive.is_empty() or _phase_t > 90.0:
		var ok: bool = alive.is_empty() and _dmg_taken > 0.0
		print("SEREN: bot COMBAT RESULT %s  kills=%d/%d damage_taken=%.0f time=%.1fs" % ["PASS" if ok else "FAIL", _enemy_total - alive.size(), _enemy_total, _dmg_taken, _phase_t])
		get_tree().quit()
		return
	var eye: Vector3 = main.cam.global_position
	var best: Node3D = null
	var best_d := 1e9
	for e in alive:
		var chest: Vector3 = (e as Node3D).global_position + Vector3(0, 1.0, 0)
		var q := PhysicsRayQueryParameters3D.create(eye, chest, 0xFFFFFFFF, [pl.get_rid()])
		var h := pl.get_world_3d().direct_space_state.intersect_ray(q)
		var d := eye.distance_to(chest)
		if (h.is_empty() or h["collider"] == e) and d < best_d:
			best_d = d
			best = e
	if best == null:
		pl.rotation.y += 0.9 * delta                  # scan for enemies
		return
	var c: Vector3 = best.global_position + Vector3(0, 1.0, 0)
	var dir := c - eye
	var want_yaw := atan2(-dir.x, -dir.z)
	var want_pitch := rad_to_deg(atan2(dir.y, Vector2(dir.x, dir.z).length()))
	pl.rotation.y = lerp_angle(pl.rotation.y, want_yaw, clampf(delta * 9.0, 0.0, 1.0))
	main._pitch = lerpf(main._pitch, want_pitch, clampf(delta * 9.0, 0.0, 1.0))
	main.head.rotation_degrees.x = main._pitch
	if absf(angle_difference(pl.rotation.y, want_yaw)) < 0.07:
		main._fire()


## Occupancy grid made with the REAL physics (a capsule the size of the player is tested in every 0.5 m cell,
## and the floor under it must exist), then A* from waypoint to waypoint. If a door can not be reached it says so.
func _plan(pl: CharacterBody3D) -> void:
	var rooms: Array = main._kit["rooms"]
	var bounds: Rect2 = rooms[0]["rect"]
	for r in rooms:
		bounds = bounds.merge(r["rect"])
	var cell := 0.5
	var nx := int(ceil(bounds.size.x / cell))
	var nz := int(ceil(bounds.size.y / cell))
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(0, 0, nx, nz)
	astar.cell_size = Vector2(cell, cell)
	astar.offset = bounds.position + Vector2(cell, cell) * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	var space := pl.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45
	shape.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.exclude = [pl.get_rid()]
	var free := 0
	for ix in range(nx):
		for iz in range(nz):
			var w := astar.offset + Vector2(ix, iz) * cell
			var inside := false
			for r in rooms:
				if (r["rect"] as Rect2).has_point(w):
					inside = true
					break
			var ok := false
			if inside:
				q.transform = Transform3D(Basis(), Vector3(w.x, 0.95, w.y))
				if space.intersect_shape(q, 1).is_empty():
					var rq := PhysicsRayQueryParameters3D.create(Vector3(w.x, 0.5, w.y), Vector3(w.x, -0.6, w.y))
					rq.exclude = [pl.get_rid()]
					ok = not space.intersect_ray(rq).is_empty()
			astar.set_point_solid(Vector2i(ix, iz), not ok)
			if ok:
				free += 1
	print("SEREN: bot grid %dx%d free=%d cells" % [nx, nz, free])
	var route: Array = []
	var cur := Vector2(pl.position.x, pl.position.z)
	var unreachable := 0
	for wp in main._kit["path"]:
		var tgt := Vector2((wp as Vector3).x, (wp as Vector3).z)
		var a := _nearest_free(astar, cur, cell)
		var b := _nearest_free(astar, tgt, cell)
		var pts := astar.get_point_path(a, b)
		if pts.is_empty():
			unreachable += 1
			print("SEREN: bot FAIL no walkable route from (%.1f, %.1f) to waypoint (%.1f, %.1f)" % [cur.x, cur.y, tgt.x, tgt.y])
			continue
		for i in range(0, pts.size(), 2):
			route.append(Vector3(pts[i].x, 0.0, pts[i].y))
		cur = pts[pts.size() - 1]
	_unreachable = unreachable
	_path = route
	print("SEREN: bot planned route %d points, unreachable_waypoints=%d" % [route.size(), unreachable])


func _nearest_free(astar: AStarGrid2D, w: Vector2, cell: float) -> Vector2i:
	var c := Vector2i(int(round((w.x - astar.offset.x) / cell)), int(round((w.y - astar.offset.y) / cell)))
	c = c.clamp(Vector2i.ZERO, astar.region.size - Vector2i.ONE)
	for r in range(0, 8):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var n := c + Vector2i(dx, dz)
				if astar.is_in_boundsv(n) and not astar.is_point_solid(n):
					return n
	return c


func _walk(pl: CharacterBody3D, delta: float) -> void:
	if _wp >= _path.size() or main._kit_done:
		_phase = "done"
		_phase_t = 0.0
		return
	var tgt: Vector3 = _path[_wp]
	if _sidestep != 0.0:
		_sidestep_t -= delta
		tgt.x += _sidestep
		if _sidestep_t <= 0.0:
			_sidestep = 0.0
	var to := Vector2(tgt.x - pl.position.x, tgt.z - pl.position.z)
	if to.length() < 0.7:
		_wp += 1
		return
	var want := atan2(-to.x, -to.y)
	var cur := pl.rotation.y
	var diff := wrapf(want - cur, -PI, PI)
	pl.rotation.y = cur + clampf(diff, -4.5 * delta, 4.5 * delta)
	main.hud.move = Vector2(0, -1.0) if absf(diff) < 0.6 else Vector2.ZERO
	# stuck detection: less than 0.25 m of progress in 2 s while trying to walk
	_stuck_t += delta
	if _stuck_t >= 2.0:
		if pl.position.distance_to(_last_pos) < 0.25:
			var fwd := -pl.global_transform.basis.z
			var q := PhysicsRayQueryParameters3D.create(pl.global_position, pl.global_position + fwd * 1.6)
			q.exclude = [pl.get_rid()]
			var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
			var what := "nothing" if hit.is_empty() else "%s at %s" % [str(hit["collider"].name), str((hit["position"] as Vector3).snapped(Vector3(0.1, 0.1, 0.1)))]
			if _sidestep == 0.0:
				_sidestep = 2.0 if (_stuck_count % 2 == 0) else -2.0
				_sidestep_t = 2.5
				print("SEREN: bot blocked at %s by %s - trying to walk around (%+.0f m)" % [str(pl.position.snapped(Vector3(0.1, 0.1, 0.1))), what, _sidestep])
			else:
				_stuck_count += 1
				_sidestep = 0.0
				print("SEREN: bot STUCK at %s heading to waypoint %d %s, blocked by %s" % [str(pl.position.snapped(Vector3(0.1, 0.1, 0.1))), _wp, str(tgt), what])
				_wp += 1                       # skip it so the run can continue and report everything
		_last_pos = pl.position
		_stuck_t = 0.0
