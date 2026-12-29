extends SceneTree
## Run with Godot --headless --path . --script res://tests/door_test.gd.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const MainScene := preload("res://game/main.tscn")
const YardFixture := preload("res://tests/yard_fixture.gd")
const Walk := preload("res://game/world/grid_walk.gd")
const World := preload("res://game/world/world_simulation.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Graph := preload("res://game/world/grid_graph.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")
const RouteLine := preload("res://game/world/route_line.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")
const STANDARD_WALL := "res://game/world/obstacles/wall.glb"
const SPAWN := Vector2i.ZERO
const THRESHOLD := Vector2i(1, -3)
const NEAR := Vector2i(1, -2)
const FAR := Vector2i(1, -4)
const INTERIOR := Vector2i(1, -5)
const RETREAT := Vector2i(0, 4)
const CLOSED_FACE := Vector3(1, 0.8, -2.58)
const CLEAR_FLOOR := Vector3(1, 0, -3)
const VISIBLE_INTERIOR := Vector3(1.3, 0, -5)
const HOUSE := Rect2i(-6, 2, 4, 4)
const HOUSE_INSIDE := Vector2i(-3, 4)
const HOUSE_OUTSIDE := Vector2i(-2, 4)
const HOUSE_SAFE := Vector2i(-4, 4)
const HOUSE_SOUTH := Vector2i(-3, 5)
const ROPE_TILE := Vector2i(-5, 2)
const STEP := 1.0 / 60.0

var _game: Game
var _settings_path: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	var directory := OS.get_environment("TEMP")
	if directory.is_empty():
		directory = "user://"
	_settings_path = directory.path_join("den-of-evil-door-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	root.size = Vector2i(1280, 720)
	_check_wall_fallbacks()
	_check_stale_action()
	_check_house_boundaries()
	_check_house_locks()
	_check_swung_leaf_links()
	_check_house_swing_walk()
	await _check_door_geometry()
	await _check_static_obstacle_picking()
	await _check_viewport_door()
	await _check_redirect_and_pause()
	await _check_touch()
	await _check_house_viewport()
	await _check_house_reversal()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	print("Door tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_wall_fallbacks() -> void:
	var yard := YardFixture.unkeyed_map()
	var door: Door = yard.doors[THRESHOLD]
	var world := World.new(yard.cells, yard.doors, yard.walls, [],
		yard.ground.bounds, yard.surface, yard.ground.coverage)
	var actor := world.add_actor()
	var walk := actor.walk
	actor.move_to(NEAR)
	world.advance(2.0)
	actor.interact(door, &"Lock")
	world.advance(STEP)
	var notices: Array[Door] = []
	actor.resolved.connect(func(gate: Interactable, _action: StringName, result: Interactable.Result) -> void:
		if gate is Door and result.message == "Door locked":
			notices.append(gate))
	var exterior_goals := {Vector2i(1, -7): Vector2i(1, -8), Vector2i(3, -5): Vector2i(4, -5)}
	for target in exterior_goals:
		var goal: Vector2i = exterior_goals[target]
		actor.move_to(target)
		world.advance(10.0)
		_record(_at_rest(walk, goal) and door.locked and notices.is_empty(),
			"Locked door allows a wall click at %s to select exterior floor %s" % [target, goal])
		actor.move_to(NEAR)
		world.advance(10.0)
	actor.interact(door, &"Unlock")
	world.advance(STEP)
	var adjacent_wall := Vector2i(2, -3)
	actor.move_to(adjacent_wall)
	world.advance(2.0)
	_record(_at_rest(walk, Vector2i(2, -2)) and not door.locked and not door.is_open,
		"Adjacent wall click chooses ground without opening a closed door")

	actor.interact(door, &"Open")
	world.advance(2.0)
	world.advance(Door.SWING_TIME)
	actor.move_to(THRESHOLD)
	world.advance(2.0)
	actor.move_to(adjacent_wall)
	_record(_at_rest(walk, THRESHOLD) and door.is_open,
		"Adjacent wall click keeps the player on the open threshold")
	actor.interact(door, &"Close")
	world.advance(STEP)
	var open_until_clear := walk.is_moving() and door.is_open
	world.advance(2.0)
	_record(open_until_clear and not door.is_open and walk.tile in door.approaches,
		"Close requested from the threshold first moves clear of the door")

	actor.move_to(INTERIOR)
	for tick in range(120):
		world.advance(STEP)
	if door.is_open:
		actor.interact(door, &"Close")
		_finish_sim_walk(world, walk)
	actor.interact(door, &"Lock")
	_finish_sim_walk(world, walk)
	actor.move_to(SPAWN)
	world.advance(2.0)
	_record(door.locked and not door.is_open and _at_rest(walk, FAR) and notices == [door],
		"Locked passage from the courtyard stops at the far approach and reports the door")
	yard.free()


func _check_stale_action() -> void:
	var yard := YardFixture.unkeyed_map()
	var door: Door = yard.doors[THRESHOLD]
	var world := World.new(yard.cells, yard.doors, yard.walls, [],
		yard.ground.bounds, yard.surface, yard.ground.coverage)
	var actor := world.add_actor()
	var walk := actor.walk
	var refused: Array[String] = []
	actor.resolved.connect(func(_target: Interactable, _action: StringName, result: Interactable.Result) -> void:
		if not result.success:
			refused.append(result.message))
	actor.interact(door, &"Lock")
	world.advance(0.10)
	var approaching := walk.is_moving() and not door.locked
	var next := walk.remaining_route()[0]
	door.perform(&"Open")
	world.advance(2.0)
	world.advance(2.0)
	_record(approaching and _at_rest(walk, next) and door.is_open and not door.locked and refused == ["Action unavailable"],
		"Pending Lock is discarded after an external Open and stops at the current step's center")
	yard.free()


func _check_house_boundaries() -> void:
	var yard := YardFixture.unkeyed_map()
	var door: Door = yard.doors[HOUSE_INSIDE]
	var graph := Graph.new(yard.cells, yard.doors, yard.walls)
	var all_paths_use_the_gate := true
	for x in range(HOUSE.position.x, HOUSE.end.x):
		for z in range(HOUSE.position.y, HOUSE.end.y):
			var room_tile := Vector2i(x, z)
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var neighbor := room_tile + Vector2i(dx, dz)
					if HOUSE.has_point(neighbor) or yard.cells.has(neighbor):
						continue
					var path := graph.path(neighbor, room_tile)
					all_paths_use_the_gate = _house_crossings(path) == 1 and all_paths_use_the_gate
	_record(door.is_edge and door.center == Vector2(-2.5, 4) and all_paths_use_the_gate,
		"Every cardinal and diagonal approach across the house boundary routes through its one doorway")

	door.perform(&"Lock")
	var inside := graph.reachable(HOUSE_INSIDE)
	var outside := graph.reachable(HOUSE_OUTSIDE)
	var all_room_tiles_walkable := inside.size() == HOUSE.get_area()
	for x in range(HOUSE.position.x, HOUSE.end.x):
		for z in range(HOUSE.position.y, HOUSE.end.y):
			var room_tile := Vector2i(x, z)
			all_room_tiles_walkable = all_room_tiles_walkable and inside.has(room_tile) and not outside.has(room_tile)
	_record(all_room_tiles_walkable and outside.has(HOUSE_OUTSIDE),
		"Lock isolates the room without taking away any of its sixteen floor tiles or the outside approach")
	yard.free()


func _house_crossings(route: Array[Vector2i]) -> int:
	var count := 0
	for i in range(1, route.size()):
		var before := route[i - 1]
		var after := route[i]
		if HOUSE.has_point(before) == HOUSE.has_point(after):
			continue
		if (before != HOUSE_INSIDE or after != HOUSE_OUTSIDE) and (before != HOUSE_OUTSIDE or after != HOUSE_INSIDE):
			return -1
		count += 1
	return count


func _check_house_locks() -> void:
	var yard := YardFixture.unkeyed_map()
	var original: Door = yard.doors[THRESHOLD]
	var house: Door = yard.doors[HOUSE_INSIDE]
	var world := World.new(yard.cells, yard.doors, yard.walls, [],
		yard.ground.bounds, yard.surface, yard.ground.coverage)
	var actor := world.add_actor()
	var walk := actor.walk
	var notices: Array[Door] = []
	actor.resolved.connect(func(gate: Interactable, _action: StringName, result: Interactable.Result) -> void:
		if gate is Door and result.message == "Door locked":
			notices.append(gate))
	actor.interact(original, &"Lock")
	_finish_sim_walk(world, walk)
	actor.interact(house, &"Lock")
	_finish_sim_walk(world, walk)

	actor.move_to(HOUSE_OUTSIDE + Vector2i.DOWN)
	_finish_sim_walk(world, walk)
	actor.move_to(HOUSE_OUTSIDE)
	_finish_sim_walk(world, walk)
	var exterior_floor := _at_rest(walk, HOUSE_OUTSIDE) and notices.is_empty()
	actor.move_to(ROPE_TILE)
	_finish_sim_walk(world, walk)
	_record(exterior_floor and _at_rest(walk, HOUSE_OUTSIDE) and notices == [house]
		and house.locked and original.locked, "Locked thin door stops entry while the outside approach stays walkable")

	actor.interact(house, &"Unlock")
	_finish_sim_walk(world, walk)
	actor.move_to(ROPE_TILE)
	_finish_sim_walk(world, walk)
	var reached_room := _at_rest(walk, ROPE_TILE) and house.is_open and original.locked
	actor.interact(house, &"Close")
	_finish_sim_walk(world, walk)
	actor.interact(house, &"Lock")
	_finish_sim_walk(world, walk)
	actor.move_to(HOUSE_INSIDE + Vector2i.LEFT)
	_finish_sim_walk(world, walk)
	actor.move_to(HOUSE_INSIDE)
	_finish_sim_walk(world, walk)
	var interior_floor := _at_rest(walk, HOUSE_INSIDE) and notices == [house]
	actor.move_to(SPAWN)
	_finish_sim_walk(world, walk)
	_record(reached_room and interior_floor and _at_rest(walk, HOUSE_INSIDE) and notices == [house, house]
		and house.locked, "Locked thin door stops exit while the inside approach stays walkable")

	actor.interact(original, &"Unlock")
	_finish_sim_walk(world, walk)
	var stopped_at_first_lock := _at_rest(walk, HOUSE_INSIDE) and original.locked and notices == [house, house, house]
	actor.interact(house, &"Unlock")
	_finish_sim_walk(world, walk)
	var no_remote_unlock := original.locked and _at_rest(walk, HOUSE_INSIDE)
	actor.interact(original, &"Unlock")
	_finish_sim_walk(world, walk)
	_record(stopped_at_first_lock and no_remote_unlock and _at_rest(walk, NEAR) and not original.locked
		and house.is_open, "Two locks stop the remote action at the first door until the player unlocks and reissues")
	yard.free()


func _finish_sim_walk(world: World, walk: Walk) -> void:
	for tick in range(360):
		world.advance(STEP)
		if not walk.is_moving():
			break


func _check_swung_leaf_links() -> void:
	var yard := YardFixture.unkeyed_map()
	var house: Door = yard.doors[HOUSE_INSIDE]
	var graph := Graph.new(yard.cells, yard.doors, yard.walls)
	var links := [[HOUSE_INSIDE, HOUSE_SOUTH], [HOUSE_INSIDE, HOUSE_SOUTH + Vector2i.LEFT], [HOUSE_SAFE, HOUSE_SOUTH]]
	var clear_initially := _leaf_links_match(graph, links, true)
	house.perform(&"Open")
	house.advance(STEP)
	var blocked_opening := _leaf_links_match(graph, links, false)
	house.advance(Door.SWING_TIME)
	var blocked_open := _leaf_links_match(graph, links, false)
	house.perform(&"Close")
	house.advance(STEP)
	var blocked_closing := _leaf_links_match(graph, links, false)
	house.advance(Door.SWING_TIME)
	_record(clear_initially and blocked_opening and blocked_open and blocked_closing
		and _leaf_links_match(graph, links, true),
		"The open leaf blocks its cardinal edge and both diagonals until the swing closes")
	yard.free()


func _leaf_links_match(graph: Graph, links: Array, direct: bool) -> bool:
	for link in links:
		var route := graph.path(link[0], link[1])
		if route.is_empty() or (route.size() == 2) != direct:
			return false
	return true


func _check_house_swing_walk() -> void:
	var yard := YardFixture.unkeyed_map()
	var house: Door = yard.doors[HOUSE_INSIDE]
	var world := World.new(yard.cells, yard.doors, yard.walls, [],
		yard.ground.bounds, yard.surface, yard.ground.coverage)
	var actor := world.add_actor()
	var walk := actor.walk
	actor.move_to(HOUSE_SOUTH)
	var planned := walk.remaining_route()
	var gate_step := planned.find(HOUSE_INSIDE)
	var detour := gate_step >= 0 and planned.find(HOUSE_SAFE) > gate_step
	var waited_outside := _wait_through_swing(world, walk, house, HOUSE_OUTSIDE)
	_record(detour and waited_outside and _at_rest(walk, HOUSE_SOUTH) and house.is_open,
		"Auto-entry waits outside and routes around the open leaf to reach the south tile")

	actor.move_to(HOUSE_INSIDE)
	_finish_sim_walk(world, walk)
	actor.interact(house, &"Close")
	world.advance(STEP)
	var first_steps_clear := walk.is_moving() and walk.destination == HOUSE_SAFE and house.is_open
	_finish_sim_walk(world, walk)
	_record(first_steps_clear and _at_rest(walk, HOUSE_SAFE) and not house.is_open,
		"Direct Close from the threshold steps clear of the sweep first")

	actor.move_to(HOUSE_INSIDE)
	_finish_sim_walk(world, walk)
	actor.interact(house, &"Open")
	world.advance(0.08)
	var approached := walk.is_moving() and walk.destination == HOUSE_SAFE and not house.is_open
	actor.move_to(ROPE_TILE)
	_finish_sim_walk(world, walk)
	_record(approached and _at_rest(walk, ROPE_TILE) and not house.is_open,
		"Redirect cancels the queued inside Open while approaching")

	actor.move_to(HOUSE_SAFE)
	_finish_sim_walk(world, walk)
	actor.move_to(SPAWN)
	for tick in range(90):
		world.advance(STEP)
		if house.progress > 0.0:
			break
	var started_swing := house.is_open and house.swinging() and walk.position == Vector2(HOUSE_SAFE)
	var diagonal := HOUSE_INSIDE + Vector2i.UP
	actor.move_to(diagonal)
	var waited_inside := _wait_through_swing(world, walk, house, HOUSE_SAFE)
	_record(started_swing and waited_inside and _at_rest(walk, diagonal),
		"Auto-exit starts from clear floor and a diagonal redirect waits until the sweep clears")
	yard.free()


func _wait_through_swing(world: World, walk: Walk, house: Door, safe: Vector2i) -> bool:
	var observed := false
	var stayed_clear := true
	for tick in range(240):
		world.advance(STEP)
		if house.is_open and house.swinging():
			observed = true
			stayed_clear = stayed_clear and walk.position.is_equal_approx(Vector2(safe))
		if not walk.is_moving():
			break
	return observed and stayed_clear


func _check_door_geometry() -> void:
	await _mount_game()
	var standard_neighbors: Array[Vector2i] = []
	for node in _game.yard.find_children("*", "Node3D", true, false):
		if node is Node3D and node.scene_file_path == STANDARD_WALL:
			var tile := Vector2i(roundi(node.position.x), roundi(node.position.z))
			if tile == THRESHOLD + Vector2i.LEFT or tile == THRESHOLD + Vector2i.RIGHT:
				standard_neighbors.append(tile)
	_record(standard_neighbors.size() == 2 and THRESHOLD + Vector2i.LEFT in standard_neighbors
		and THRESHOLD + Vector2i.RIGHT in standard_neighbors, "Both stone door neighbors use the standard wall model")
	var stone_view := _view_for(_door())
	var house_view := _view_for(_game.yard.doors[HOUSE_INSIDE])
	if not stone_view or not house_view:
		_record(false, "Both door views exist")
		return

	var stone_depth := _measure_door(stone_view)
	var house_depth := _measure_door(house_view)
	_record(stone_depth.is_equal_approx(house_depth) and stone_depth.x > stone_depth.y and stone_depth.y > 0.0,
		"Both closed leaves match in crown and trim depth, measured %s and %s" % [stone_depth, house_depth])
	_check_shared_door_leaf(stone_view)
	_check_shared_door_leaf(house_view)


func _check_shared_door_leaf(view: DoorView) -> void:
	var original := view.target as Door
	var model := load(view.model.scene_file_path) as PackedScene
	var other := DoorView.new(Door.new(original.tile + Vector2i(12, 0), original.facing, original.is_edge), model)
	_game.yard.add_child(other)
	var first := view._shapes[view.model.get_node("Leaf") as MeshInstance3D]
	var second := other._shapes[other.model.get_node("Leaf") as MeshInstance3D]
	var initial := first.transform
	var fixed := second.transform
	original.perform(&"Open")
	original.advance(1.0)
	_record(first != second and first.shape == second.shape and first.shape != null
		and not first.transform.is_equal_approx(initial) and second.transform.is_equal_approx(fixed),
		"Each %s leaf shares the imported shape but follows only its own animation" % [
			"house door" if original.is_edge else "stone door"])
	original.perform(&"Close")
	original.advance(1.0)
	other.queue_free()


func _measure_door(view: DoorView) -> Vector2:
	var door := view.target as Door
	var leaf := view.find_child("Leaf", true, false) as MeshInstance3D
	var lock := view.find_child("Lock", true, false) as MeshInstance3D
	var animation := view.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var duration := animation.get_animation("Open").length
	const SAMPLE_INTERVALS := 480
	const TILE_FOOTPRINT := Rect2(-0.5, -0.5, 1.0, 1.0)
	const HOUSE_SWEEP := Rect2(-0.5, -1.0, 1.0, 1.0)
	animation.seek(0.0, true)
	var hinge := leaf.position
	var closed_faces := _faces_in(view, leaf)
	var upper := _span_at_heights(closed_faces, 1.2, INF, Vector3.AXIS_Z)
	var trim := _span_at_heights(closed_faces, 1.0, 1.0, Vector3.AXIS_Z)
	var inside := true
	var mid_swing := Rect2()
	for sample in range(SAMPLE_INTERVALS + 1):
		animation.seek(duration * sample / SAMPLE_INTERVALS, true)
		if door.is_edge:
			inside = inside and leaf.position.is_equal_approx(hinge)
			if sample == SAMPLE_INTERVALS / 2:
				mid_swing = _xz_rect(_faces_in(view, leaf))
		else:
			inside = inside and TILE_FOOTPRINT.encloses(_xz_rect(_faces_in(view, leaf))) \
				and TILE_FOOTPRINT.encloses(_xz_rect(_faces_in(view, lock)))
	var open_faces := _faces_in(view, leaf)
	if door.is_edge:
		var folded := _xz_rect(open_faces)
		_record(inside and mid_swing.position.y < -0.5 and HOUSE_SWEEP.encloses(folded)
			and folded.size.y > 0.9 and folded.size.x < 0.1,
			"House leaf keeps a fixed hinge and swings inward along the edge of its own floor tile")
	else:
		_record(inside, "Stone leaf and lock fit their own tile across 481 poses from closed to open")

	var clearance := _centered_clearance(view, open_faces)
	_record(is_finite(clearance) and clearance > 0.0,
		"Open leaf at %s clears the centered traveller in either direction by %.5f tile" % [view.target.tile, clearance])
	animation.seek(0.0, true)
	return Vector2(upper.y - upper.x, trim.y - trim.x)


func _centered_clearance(view: DoorView, open_faces: PackedVector3Array) -> float:
	var clearance := INF
	var height_offset := _game.ground.height_at(Vector2(view.target.tile)) - view.global_position.y
	for node in _game.figure.find_children("*", "MeshInstance3D", true, false):
		var part := _faces_in(_game.figure, node as MeshInstance3D)
		var heights: Dictionary[float, bool] = {}
		var low := INF
		var high := -INF
		for vertex in part:
			heights[vertex.y] = true
			low = minf(low, vertex.y)
			high = maxf(high, vertex.y)
		for vertex in open_faces:
			var body_height := vertex.y - height_offset
			if body_height >= low and body_height <= high:
				heights[body_height] = true
		# Triangle edges vary linearly between their vertex heights. Test both
		# meshes' breakpoints and mirror the player width for the two headings.
		for height in heights:
			var door_span := _span_at_heights(open_faces, height + height_offset, height + height_offset, Vector3.AXIS_X)
			if door_span.y == -INF:
				continue
			var body_span := _span_at_heights(part, height, height, Vector3.AXIS_X)
			var body_radius := maxf(absf(body_span.x), absf(body_span.y))
			clearance = minf(clearance, -body_radius - door_span.y)
	return clearance


func _faces_in(origin: Node3D, visual: MeshInstance3D) -> PackedVector3Array:
	var faces := visual.mesh.get_faces()
	var relative := origin.global_transform.affine_inverse() * visual.global_transform
	for i in faces.size():
		faces[i] = relative * faces[i]
	return faces


func _xz_rect(faces: PackedVector3Array) -> Rect2:
	var bounds := Rect2(Vector2(faces[0].x, faces[0].z), Vector2.ZERO)
	for vertex in faces:
		bounds = bounds.expand(Vector2(vertex.x, vertex.z))
	return bounds


func _span_at_heights(faces: PackedVector3Array, low: float, high: float, axis: int) -> Vector2:
	var span := Vector2(INF, -INF)
	for index in range(0, faces.size(), 3):
		for edge in range(3):
			var a := faces[index + edge]
			var b := faces[index + (edge + 1) % 3]
			if a.y >= low and a.y <= high:
				span = Vector2(minf(span.x, a[axis]), maxf(span.y, a[axis]))
			for height: float in [low, high]:
				if (a.y < height and height < b.y) or (b.y < height and height < a.y):
					var value := lerpf(a[axis], b[axis], (height - a.y) / (b.y - a.y))
					span = Vector2(minf(span.x, value), maxf(span.y, value))
	return span


func _check_static_obstacle_picking() -> void:
	await _mount_game()
	var center := root.get_visible_rect().get_center()
	ViewportInput.mouse_button(root, center, MOUSE_BUTTON_MIDDLE, true)
	var tilt := InputEventMouseMotion.new()
	tilt.position = center
	tilt.relative = Vector2(0, 1000)
	root.push_input(tilt, true)
	ViewportInput.mouse_button(root, center, MOUSE_BUTTON_MIDDLE, false)
	ViewportInput.mouse_button(root, center, MOUSE_BUTTON_WHEEL_DOWN, true, 16.0)

	var obstacles := {
		"stone wall": Vector3(-7.03, 0, -0.97),
		"pillar": Vector3(-1.03, 0, 3.03),
		"rock": Vector3(3.03, 0, -1.03),
		"house wall": Vector3(-2.51, 0, 3.03),
	}
	for label: String in obstacles:
		var point: Vector3 = obstacles[label]
		# Compare the visible obstacle with the actual collision hit. On the
		# house side, the edge occupies a ray without taking away the floor.
		var screen := _game.camera.unproject_position(point)
		var origin := _game.camera.project_ray_origin(screen)
		var ray := _game.camera.project_ray_normal(screen)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + ray * _game.camera.far)
		var hit := _game.get_world_3d().direct_space_state.intersect_ray(query)
		var height: float = hit.position.y if not hit.is_empty() else -1.0
		var selection := _game._pick(screen)
		var tile := Vector2i((Vector2(point.x, point.z) + 0.5 * Vector2.ONE).floor())
		var on_edge := label == "house wall"
		_record(height > _game.ground.height_at(Vector2(point.x, point.z)) + 0.2
			and root.get_visible_rect().has_point(screen) and selection != null
			and (selection.tile == tile or (on_edge and selection.tile == tile + Vector2i.RIGHT))
			and selection.primary == null and selection.ground == on_edge,
			"Picking the %s hits solid geometry and preserves its floor rules" % label)


func _check_viewport_door() -> void:
	await _mount_game()
	var door := _door()
	_click_world(CLOSED_FACE)
	var approach := _game.walk.is_moving() and _game.walk.destination == NEAR and not door.is_open
	await _wait_for_walk()
	await _ticks(14)
	_record(approach and _at_rest(_game.walk, NEAR) and _game.walk.direction == Vector2i.UP
		and door.is_open and is_equal_approx(door.progress, 1.0),
		"Direct click approaches, faces the door, opens it, and stays on the near side")

	_click_world(CLEAR_FLOOR, MOUSE_BUTTON_RIGHT)
	var open_menu := _game.hud.action_menu.visible and not paused and _at_rest(_game.walk, NEAR)
	var close_chosen := await _choose_action("Close")
	await _ticks(14)
	_record(open_menu and close_chosen and not _game.hud.action_menu.visible and not door.is_open
		and is_zero_approx(door.progress) and _at_rest(_game.walk, NEAR),
		"Right-click menu and Close consume their clicks without walking through the door")

	_click_world(CLOSED_FACE, MOUSE_BUTTON_RIGHT)
	var lock_chosen := await _choose_action("Lock")
	await _wait_for_walk()
	_click_tile(SPAWN)
	await _wait_for_walk()
	_click_world(VISIBLE_INTERIOR)
	var near_destination := _game.walk.destination == NEAR and THRESHOLD not in _game.walk.remaining_route()
	await _wait_for_walk()
	_record(lock_chosen and near_destination and _at_rest(_game.walk, NEAR) and door.locked and not door.is_open
		and _game.hud.action_hint.visible and _game.hud.action_hint.text == "Door locked",
		"Locked ground route stops outside the door and shows locked feedback")

	_click_world(CLOSED_FACE, MOUSE_BUTTON_RIGHT)
	var unlock_chosen := await _choose_action("Unlock")
	await _wait_for_walk()
	_record(unlock_chosen and not door.locked and not door.is_open and _at_rest(_game.walk, NEAR),
		"Unlock clears the lock and waits for a new movement command")
	_click_tile(SPAWN)
	await _wait_for_walk()
	var visible_floor := _picks_floor(_game.camera.unproject_position(VISIBLE_INTERIOR), INTERIOR)
	_click_world(VISIBLE_INTERIOR)
	var passed_in := await _observe_crossing(NEAR, FAR, INTERIOR)
	_record(visible_floor and passed_in, "Clicking visible courtyard floor opens the door before crossing inward")

	var inside_close := _click_leaf(door)
	await _wait_for_walk()
	await _ticks(14)
	var closed_inside := inside_close and not door.is_open and _at_rest(_game.walk, FAR)
	_click_tile(SPAWN)
	var passed_out := await _observe_crossing(FAR, NEAR, SPAWN)
	_record(closed_inside and passed_out, "Clicking the open leaf from inside closes it before the return crossing")


func _observe_crossing(approach: Vector2i, exit: Vector2i, target: Vector2i) -> bool:
	var start := _game.walk.tile
	var route: Array[Vector2i] = [start]
	route.append_array(_game.walk.remaining_route())
	var gate_step := route.find(THRESHOLD)
	var cardinal := gate_step >= 1 and gate_step + 1 < route.size() \
		and route[gate_step - 1] == approach and route[gate_step + 1] == exit
	var door := _door()
	var waited_for_leaf := false
	for tick in range(180):
		await physics_frame
		if door.is_open and door.progress > 0.0 and door.progress < 1.0:
			if not _game.walk.position.is_equal_approx(Vector2(approach)):
				return false
			waited_for_leaf = true
		if not _game.walk.is_moving():
			break
	await _settle()
	return cardinal and waited_for_leaf and _at_rest(_game.walk, target) and door.is_open


func _check_redirect_and_pause() -> void:
	await _mount_game()
	var door := _door()
	_click_world(CLOSED_FACE)
	await _ticks(6)
	_click_control(_game.hud.gear)
	var stopped := _game.walk.position
	await _ticks(12)
	var held := paused and _game.walk.is_moving() and _game.walk.position == stopped and not door.is_open
	_click_control(_game.hud.gear)
	await _wait_for_walk()
	_record(held and not paused and _at_rest(_game.walk, NEAR) and door.is_open,
		"Settings suspends the pending approach and opening resumes after Settings closes")

	await _mount_game()
	door = _door()
	_click_world(CLOSED_FACE)
	await _ticks(6)
	var between := _game.walk.position.distance_to(Vector2(SPAWN)) > 0.0 and _game.walk.tile == SPAWN
	_click_tile(RETREAT)
	await _wait_for_walk()
	_record(between and _at_rest(_game.walk, RETREAT) and not door.is_open,
		"Mid-step replacement cancels the queued door action")


func _check_touch() -> void:
	await _mount_game()
	var door := _door()
	var point := _game.camera.unproject_position(CLOSED_FACE)
	_touch(point, true)
	await _ticks(4)
	var no_press_action := _at_rest(_game.walk, SPAWN) and not _game.hud.action_menu.visible
	_touch(point, false)
	await _wait_for_walk()
	_record(no_press_action and _at_rest(_game.walk, NEAR) and door.is_open,
		"Short touch tap opens on release through the viewport")

	await _mount_game()
	door = _door()
	point = _game.camera.unproject_position(CLOSED_FACE)
	_click_tile(RETREAT)
	var started := _game.walk.is_moving() and _picks_target(point, door)
	_touch(point, true)
	await _ticks(34)
	var fixed_target := _game.hud.action_menu.visible and not paused and not _picks_target(point, door)
	_touch(point, false)
	await _wait_for_walk()
	_record(started and fixed_target and _game.hud.action_menu.visible and _at_rest(_game.walk, RETREAT)
		and not door.is_open, "Moving-camera hold keeps its initial target and release issues no walk or door action")

	await _mount_game()
	door = _door()
	point = _game.camera.unproject_position(CLOSED_FACE)
	_touch(point, true)
	var drag := InputEventScreenDrag.new()
	drag.position = point + Vector2(30, 0)
	drag.relative = Vector2(30, 0)
	root.push_input(drag, true)
	await _ticks(32)
	_touch(point, false)
	var canceled_swipe := _at_rest(_game.walk, SPAWN) and not door.is_open and not _game.hud.action_menu.visible
	_touch(point, true)
	_touch(point + Vector2(40, 0), true, 1)
	await _ticks(32)
	_touch(point + Vector2(40, 0), false, 1)
	_touch(point, false)
	_record(canceled_swipe and _at_rest(_game.walk, SPAWN) and not door.is_open
		and not _game.hud.action_menu.visible, "Swipe and second contact cancel the pending door gesture")


func _check_house_viewport() -> void:
	await _mount_game()
	var house: Door = _game.yard.doors[HOUSE_INSIDE]
	var original := _door()
	var cell := Vector3i(ROPE_TILE.x, ROPE_TILE.y, 0)
	var rope: Node3D = _game.yard.ground_items[cell]
	var rope_point := rope.global_position + Vector3.UP * 0.02
	var camera_point := _game.camera.unproject_position(rope_point)
	var pick := _game._pick(camera_point)
	_click_world(rope_point, MOUSE_BUTTON_RIGHT)
	var chose_floor := await _choose_action("Walk here")
	var route: Array[Vector2i] = [SPAWN]
	route.append_array(_game.walk.remaining_route())
	await _wait_for_walk()
	_record(pick and pick.primary and pick.primary.title == "Rope" and pick.ground and chose_floor
		and _house_crossings(route) == 1 and _at_rest(_game.walk, ROPE_TILE)
		and house.is_open and not original.is_open and rope.is_visible_in_tree(),
		"Walk here at the coil keeps it on the floor and automatically opens only the house door en route")

	var courtyard := Rect2i(0, -6, 3, 3)
	var level := _level_room(HOUSE) and _level_room(courtyard)
	_record(level and is_equal_approx(_game.player.position.y, _game.ground.height_at(Vector2(ROPE_TILE))),
		"The authored terrain keeps both enclosures level")

	var click_close := _click_leaf(house)
	await _wait_for_walk()
	await _ticks(14)
	var closed_inside := click_close and _at_rest(_game.walk, HOUSE_SAFE) and not house.is_open

	var desktop_size := root.size
	var desktop_min := root.min_size
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(320, 568)
	await _settle()
	var clicked_context := _click_leaf(house, MOUSE_BUTTON_RIGHT)
	await _settle()
	var menu := _game.hud.action_menu
	_record(clicked_context and menu.visible and root.get_visible_rect().encloses(menu.get_global_rect())
		and not paused and _at_rest(_game.walk, HOUSE_SAFE),
		"House context fits a portrait viewport without issuing a walk")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	root.size = desktop_size
	root.min_size = desktop_min
	await _settle()

	var click_open := _click_leaf(house)
	await _wait_for_walk()
	_record(closed_inside and click_open and house.is_open and not original.is_open
		and _at_rest(_game.walk, HOUSE_SAFE), "Direct house clicks close and reopen the same edge door independently")


func _check_house_reversal() -> void:
	await _mount_game()
	var house: Door = _game.yard.doors[HOUSE_INSIDE]
	_game.actor.move_to(HOUSE_SAFE)
	await _wait_for_walk()
	_game.actor.interact(house, &"Close")
	await _wait_for_walk()
	await _ticks(14)
	_game.actor.move_to(HOUSE_INSIDE)
	await _wait_for_walk()
	var stood_inside := _at_rest(_game.walk, HOUSE_INSIDE) and not house.is_open and not house.locked
	_click_tile(HOUSE_OUTSIDE)
	var route := _game.walk.remaining_route()
	var expected: Array[Vector2i] = [HOUSE_SAFE, HOUSE_INSIDE, HOUSE_OUTSIDE]
	var pairs: Array[Vector2] = []
	if _game.route.mesh.get_surface_count() == 1:
		var vertices: PackedVector3Array = _game.route.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, vertices.size(), 2):
			var a := Vector2(vertices[i].x, vertices[i].z)
			var b := Vector2(vertices[i + 1].x, vertices[i + 1].z)
			if a.lerp(b, 0.5).is_equal_approx(Vector2(HOUSE_SAFE)):
				pairs.append(a - b)
	_record(stood_inside and route == expected and pairs.size() == 2
		and is_equal_approx(pairs[0].length(), RouteLine.HALF_WIDTH * 2.0) and pairs[0].is_equal_approx(-pairs[1]),
		"Clicking outside from the closed threshold draws a full-width route back to the safe turning tile")


func _level_room(room: Rect2i) -> bool:
	var level := _game.ground.height_at(Vector2(room.position))
	for x in range(room.position.x * 2 - 1, room.end.x * 2):
		for z in range(room.position.y * 2 - 1, room.end.y * 2):
			if not is_equal_approx(_game.ground.height_at(Vector2(x, z) * 0.5), level):
				return false
	return true


func _view_for(door: Door) -> DoorView:
	for node in _game.yard.find_children("*", "Node3D", true, false):
		if node is DoorView and node.target == door:
			return node
	return null


func _click_leaf(door: Door, button := MOUSE_BUTTON_LEFT) -> bool:
	var view := _view_for(door)
	if not view:
		return false
	var leaf := view.find_child("Leaf", true, false) as MeshInstance3D
	if not leaf:
		return false
	var center := leaf.to_global(leaf.get_aabb().get_center())
	for height: float in [0.0, 0.3, 0.5]:
		var point := center + Vector3.UP * height
		var screen := _game.camera.unproject_position(point)
		if root.get_visible_rect().has_point(screen) and _picks_target(screen, door):
			_click_world(point, button)
			return true
	return false


func _picks_target(point: Vector2, target: Interactable) -> bool:
	var selection := _game._pick(point)
	return selection != null and selection.primary == target


func _picks_floor(point: Vector2, tile: Vector2i) -> bool:
	var selection := _game._pick(point)
	return selection != null and selection.tile == tile and selection.ground and not selection.primary

func _mount_game() -> void:
	if is_instance_valid(_game):
		current_scene = null
		_game.queue_free()
		await process_frame
	_game = MainScene.instantiate() as Game
	YardFixture.add_unkeyed_yard(_game)
	_game.get_node("HUD").settings_path = _settings_path
	root.add_child(_game)
	current_scene = _game
	await physics_frame
	await _settle()


func _door() -> Door:
	return _game.yard.doors[THRESHOLD]


func _choose_action(label: String) -> bool:
	await _settle()
	var button := _game.hud.action_menu.find_child(label, true, false) as Button
	if not button or not button.is_visible_in_tree():
		return false
	_click_control(button)
	return true


func _click_control(control: Control) -> void:
	_click(control.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)


func _click_tile(tile: Vector2i) -> void:
	var y := _game.ground.height_at(Vector2(tile))
	_click_world(Vector3(tile.x, y, tile.y))


func _click_world(point: Vector3, button := MOUSE_BUTTON_LEFT) -> void:
	_click(_game.camera.unproject_position(point), button)


func _click(point: Vector2, button: MouseButton) -> void:
	ViewportInput.click(root, point, button)


func _touch(point: Vector2, down: bool, index := 0) -> void:
	ViewportInput.touch(root, point, down, index)


func _wait_for_walk() -> void:
	# Even a command at the current tile resolves on a physics tick.
	await _ticks(2)
	for tick in range(240):
		if not _game.walk.is_moving():
			break
		await physics_frame
	await _settle()


func _ticks(count: int) -> void:
	for tick in range(count):
		await physics_frame


func _settle() -> void:
	await process_frame
	await process_frame


func _at_rest(walk: Walk, tile: Vector2i) -> bool:
	return walk.tile == tile and walk.position == Vector2(tile) and not walk.is_moving()


func _record(passed: bool, label: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
