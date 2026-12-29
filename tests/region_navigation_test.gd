extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- region_navigation.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Chest := preload("res://game/world/chest.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const World := preload("res://game/world/world_simulation.gd")
const Graph := preload("res://game/world/grid_graph.gd")
const Region := preload("res://game/world/map_region.gd")
const Location := preload("res://game/world/world_location.gd")
const ItemSession := preload("res://game/items/item_session.gd")
const Fixture := preload("res://tests/footprint_test.gd").Fixture
const Inputs := preload("res://tests/viewport_input.gd")
const Pointer := preload("res://game/world/world_pointer.gd")
const A := Vector2i.ZERO
const B := Vector2i.RIGHT
const C := Vector2i.DOWN
const D := Vector2i.ONE
const TOLL_ROAD := &"toll_road"
const WEST := Vector2i(45, 9)
const EAST := Vector2i(52, 9)
const TICK := 1.0 / 60.0

var _game: Game
var _settings: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_settings = "user://region-navigation-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	_check_flanks_and_lifetime()
	_check_fallback_and_future_route()
	_check_container_pin()
	_check_hit_ownership()
	_check_door_masks()
	await _check_tollhouse()
	if FileAccess.file_exists(_settings):
		DirAccess.remove_absolute(_settings)
	print("Region navigation tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_flanks_and_lifetime() -> void:
	var index := Region.Index.new()
	for i in 4:
		index.add(StringName("ABCD".substr(i, 1)), Rect2i([A, B, C, D][i], Vector2i.ONE))
	var world := _world(index)
	var other := _world(index)
	var grid := world.grid
	var point := int(grid._ids[D])
	var connected := grid.connected(A, D) and grid.reachable(A).size() == 4
	var no_region := not world.detach_region(&"absent") and not world.attach_region(&"absent")
	var already_loaded := not world.attach_region(&"B")
	var busy_results: Array[bool] = []
	world.region_detached.connect(func(_bounds: Rect2i) -> void:
		busy_results.append(not world.attach_region(&"B") and not world.detach_region(&"C")), CONNECT_ONE_SHOT)
	var detached := world.detach_region(&"B")
	_record(no_region and already_loaded and detached and not world.detach_region(&"B") and busy_results == [true],
		"Reject unknown regions, repeated requests and reentrant mutation during a detach callback")
	_record(connected and grid.tile_state(B) == Graph.TileState.UNLOADED
		and grid.tile_state(Vector2i(-1, 0)) == Graph.TileState.OUTSIDE
		and grid.tile_state(D) == Graph.TileState.OPEN and grid._ids[D] == point and other.grid.connected(A, D),
		"Detaching one region keeps the other simulation and unrelated point IDs intact")
	_record(not grid.connected(A, D) and grid.path(A, D) == [A, C, D] and grid.reachable(A).size() == 3,
		"Removing a diagonal flank cuts the corner link and clears stale reachability without cutting the cardinal detour")
	_record(world.attach_region(&"B") and grid.path(A, D) == [A, D] and grid.reachable(A).size() == 4,
		"Reattaching the flank restores the direct diagonal and the reachable set")
	var actor := world.add_actor(A)
	actor.walk.block_actors = false
	var requested := actor.move_to(D)
	_record(requested and _all_pinned(world),
		"Both endpoints and diagonal flanks pin regions along a route even with actor collision off")
	_tick(world, 6)
	var between := actor.walk.position != Vector2(A) and actor.walk.position != Vector2(D)
	actor.move_to(A)
	actor.walk.stop()
	_record(between and _all_pinned(world), "The paid part of a reversed step still pins its diagonal flanks")
	_tick(world, 60)
	_record(actor.location.tile == A and not actor.walk.is_moving() and world.detach_region(&"D"),
		"The obsolete diagonal regions are releasable after returning to the tile center")
	world.remove_actor(actor)
	world.attach_region(&"D")
	var intact := true
	for cycle in 5:
		for id: StringName in [&"A", &"B", &"C", &"D"]:
			intact = world.detach_region(id) and intact
		for id: StringName in [&"D", &"C", &"B", &"A"]:
			intact = world.attach_region(id) and intact
	_record(intact and grid.get_point_count() == 4 and grid.connected(A, D) and grid.connected(B, C)
		and grid.reachable(A).size() == 4 and grid._free_ids.is_empty(),
		"Repeated detach and reattach restore all points and links without accumulating IDs")
	world.shutdown()
	other.shutdown()
	_record(not world.attach_region(&"A") and not world.detach_region(&"D"),
		"A shut-down world rejects further navigation mutations")


func _all_pinned(world: World) -> bool:
	return not world.detach_region(&"A") and not world.detach_region(&"B") \
		and not world.detach_region(&"C") and not world.detach_region(&"D")


func _check_fallback_and_future_route() -> void:
	var index := Region.Index.new()
	index.add(&"left", Rect2i(0, 0, 2, 1))
	index.add(&"middle", Rect2i(2, 0, 2, 1))
	index.add(&"right", Rect2i(4, 0, 3, 1))
	var blocker := Vector2i(6, 0)
	var goal := Vector2i(5, 0)
	var world := _world(index, [], {}, {blocker: true})
	var actor := world.add_actor(A)
	_record(actor.move_to(goal) and actor.walk.steps_left() == 5 and not world.detach_region(&"right"),
		"A distant future step pins its region before the actor starts crossing")
	actor.walk.stop()
	_record(world.detach_region(&"middle") and world.grid.tile_state(blocker) == Graph.TileState.BLOCKED
		and world.grid.tile_state(Vector2i(2, 0)) == Graph.TileState.UNLOADED,
		"A loaded solid blocker is distinct from an unloaded tile")
	var reject := not actor.move_to(Vector2i(2, 0))
	var accepted := actor.move_to(goal)
	_tick(world, 120)
	_record(reject and accepted and actor.location.tile == Vector2i(1, 0)
		and world.grid.path(A, goal).is_empty() and not actor.walk.is_moving(),
		"An unloaded command is ignored while a loaded unreachable goal stops at the closest reachable tile")
	_record(world.attach_region(&"middle") and actor.move_to(goal), "Reattaching the middle restores the missing links")
	_tick(world, 150)
	_record(actor.location.tile == goal, "Movement can continue across the previously absent region")
	world.shutdown()


func _edge_index() -> Region.Index:
	var index := Region.Index.new()
	index.add(&"left", Rect2i(25, 1, 8, 4))
	index.add(&"right", Rect2i(33, 1, 8, 4))
	index.add(&"other", Rect2i(41, 1, 8, 4))
	return index


func _check_container_pin() -> void:
	var outside := Vector2i(32, 2)
	var chest := Chest.new(Vector2i(33, 2), Vector2i.LEFT)
	chest.contents.add(&"coins", 13)
	var world := _world(_edge_index(), [chest])
	var actor := world.add_actor(outside)
	var session := ItemSession.new(actor)
	var callbacks: Array[bool] = []
	actor.resolved.connect(func(_target, _action, _result) -> void:
		callbacks.append(not world.detach_region(&"other") and not world.attach_region(&"absent")), CONNECT_ONE_SHOT)
	_record(actor.interact(chest, &"Open") and not world.detach_region(&"right"),
		"A pending approach from a loaded adjacent tile pins its target region")
	world.advance(TICK)
	_record(session.container == chest and callbacks == [true] and world.grid.is_region_loaded(&"other"),
		"A resolved interaction can't mutate navigation during a simulation tick")
	var left := Vector2i(31, 2)
	_record(actor.move_to(left) and not world.detach_region(&"right") and actor.move_to(outside)
		and session.container == chest,
		"Moving away and redirecting before access is checked never releases a live container pin")
	actor.move_to(left)
	session.check_access()
	_record(world.detach_region(&"right") and actor.move_to(outside) and not actor.in_reach(chest, &"Search")
		and session.take_all() == 0 and chest.contents.quantity_at(0) == 13,
		"Once access expires, detaching and redirecting cannot revive access or take unloaded loot")
	world.remove_target(chest)
	_record(world.attach_region(&"right") and world.grid.has_floor(chest.tile) and not world.has_target(chest)
		and world.pick(chest.tile).targets.is_empty(),
		"Removing a solid while detached restores open unclaimed floor when its region returns")
	world.shutdown()


func _check_hit_ownership() -> void:
	var left := Vector2i(32, 2)
	var right := Vector2i(33, 2)
	var gate := Door.new(left, Vector2i.RIGHT, true)
	var world := _world(_edge_index(), [], {left: gate})
	world.detach_region(&"right")
	var overhang := world.pick(right, gate)
	_record(world.pick(right) == null and overhang and overhang.tile == left and overhang.primary == gate,
		"A ray hitting an overhanging loaded door resolves to its owner before checking the hit tile")
	world.attach_region(&"right")
	world.detach_region(&"left")
	_record(not world.pick(right, gate) and world.pick(right).targets.is_empty(),
		"A door whose owning tile is unloaded cannot be selected through a loaded context tile")
	world.shutdown()

	var arch := Fixture.new(left, Vector2i.DOWN, {Vector2i(-2, 0): true, Vector2i(-1, 0): false,
		Vector2i(1, 0): false, Vector2i(2, 0): true}, [Vector2i(-1, 1), Vector2i(1, 1)])
	world = _world(_edge_index(), [arch])
	for region: StringName in [&"left", &"right"]:
		var x := 33 if region == &"left" else 31
		var cell := Vector2i(x, 2)
		var absent := Vector2i(64 - x, 2)
		var actor := world.add_actor(Vector2i(x, 4))
		_record(world.detach_region(region) and world.pick(cell, arch).primary == arch
			and world.pick(cell).targets.has(arch) and not world.pick(absent, arch)
			and actor.interact(arch, &"Examine") and actor.walk.destination == Vector2i(x, 3),
			"The shared target with an anchor hole still works from its loaded side when %s is detached" % region)
		_tick(world, 90)
		world.remove_actor(actor)
		world.attach_region(region)
	_record(arch.performed == 2, "Both sides invoke the same target exactly once")
	world.shutdown()


func _check_door_masks() -> void:
	var threshold := Vector2i(33, 2)
	var outside := Vector2i(32, 2)
	var leaf_side := Vector2i(33, 1)
	var gate := Door.new(threshold, Vector2i.LEFT, true)
	var world := _world(_edge_index(), [], {threshold: gate})
	_record(world.grid.connected(threshold, leaf_side) and world.detach_region(&"right")
		and gate.perform(&"Open").success, "A detached gate retains state and can change its pose")
	_tick(world, 20)
	_record(world.attach_region(&"right") and gate.is_open and not gate.swinging()
		and not world.grid.connected(threshold, leaf_side),
		"Reattachment reconstructs the open leaf's blocked links")
	gate.perform(&"Close")
	_tick(world, 20)
	world.detach_region(&"right")
	gate.locked = true
	_record(world.attach_region(&"right") and world.grid.has_floor(threshold)
		and not world.grid.connected(outside, threshold) and world.grid.connected(threshold, leaf_side),
		"Reattachment applies the changed lock without resurrecting the old swing mask or blocking the floor")
	world.shutdown()


func _check_tollhouse() -> void:
	_game = Main.instantiate() as Game
	# Explicit navigation attach/detach uses resident terrain as a control.
	YardFixture.add_unkeyed_yard(_game)
	_game.get_node("HUD").settings_path = _settings
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	current_scene = _game
	await _next_frames()
	if _record(_game.actor != null, "Mount the authored playable surface"):
		await _play_authored_tollhouse()
	current_scene = null
	_game.queue_free()
	await _next_frames()


func _play_authored_tollhouse() -> void:
	var world := _game.world
	var grid := world.grid
	var east := _game.yard.targets_by_id[&"tollhouse_east"] as Door
	var west := _game.yard.targets_by_id[&"tollhouse_west"] as Door
	if not _record(_game.actor.move_to(WEST) and _arrive(world, _game.actor, WEST),
			"Approach the tollhouse on the loaded surface"):
		return
	var started := _game.actor.move_to(EAST) and _game.walk.steps_left() == 7
	for tick in 100:
		_game.manager.advance(TICK)
		if _game.walk.position.x > 48.5:
			break
	_record(started and _game.walk.position.x > 48.5 and not world.detach_region(TOLL_ROAD)
		and _arrive(world, _game.actor, EAST) and east.is_open and west.is_open,
		"The seven-step crossing pins the seam during the paid step and opens both doors")
	var center := Vector2i(48, 9)
	if not _record(_game.actor.move_to(center) and _arrive(world, _game.actor, center),
			"Return to the west half of the same hall"):
		return
	_game.camera._orbit(Vector2(_game.camera._yaw - 1536.0, 230.0 - _game.camera._pitch))
	await _next_frames()
	var point := _door_point(east)
	if not _record(point != Vector2.INF, "The east door is selectable in a real viewport"):
		return
	var stale := _game._pick(point)
	Inputs.click(root, point, MOUSE_BUTTON_RIGHT)
	var opened := _game.hud.action_menu.visible
	var detached := world.detach_region(TOLL_ROAD)
	_record(opened and detached and not _game.hud.action_menu.visible and not _game._pick(point),
		"Detaching the selected door closes the real context menu and disables new picks")
	var before := _game.actor.destination.key()
	_game._select(stale, point, false)
	_record(_game.actor.destination.key() == before and not _game.walk.is_moving(),
		"A retained pick from an unloaded area cannot issue a command")

	world.attach_region(TOLL_ROAD)
	var pointer := _game.get_node("WorldPointer") as Pointer
	Inputs.touch(root, point, true)
	var holding: bool = pointer._target != null and pointer._target.primary == east
	var detached_while_held := world.detach_region(TOLL_ROAD)
	world.attach_region(TOLL_ROAD)
	Inputs.touch(root, point, false)
	await _next_frames()
	_record(holding and detached_while_held and not pointer._target and pointer.get_node("Hold").is_stopped()
		and not _game.walk.is_moving() and not _game.hud.action_menu.visible,
		"Detaching cancels a held touch even if navigation returns before release")

	if not _record(_game.actor.move_to(WEST) and _arrive(world, _game.actor, WEST) and world.detach_region(TOLL_ROAD),
			"Unload the east half from the west approach"):
		return
	east.perform(&"Close")
	east.locked = true
	var chest := _game.yard.chest
	var results: Array[bool] = []
	var watch := func(target: Interactable, action: StringName, result: Interactable.Result) -> void:
		if target == chest and action == &"Open":
			results.append(result.success)
	_game.actor.resolved.connect(watch)
	var pending := _game.actor.interact(chest, &"Open")
	var destination := _game.actor.destination.key()
	var unavailable := not _game.actor.move_to(EAST) and not _game.actor.interact(east, &"Unlock")
	_game._select(stale, point, true)
	_record(pending and unavailable and destination == _game.actor.destination.key()
		and not _game.hud.action_menu.visible, "Unavailable commands do not overwrite a queued approach")
	for tick in 1200:
		world.advance(TICK)
		if not results.is_empty() and not _game.walk.is_moving():
			break
	_tick(world, 4)
	_game.actor.resolved.disconnect(watch)
	_record(chest.is_open and results == [true] and _game.actor.location.tile == chest.tile + chest.facing,
		"The queued chest approach reaches the front and resolves exactly once (tile %s, results %s)" % [
			_game.actor.location.tile, results])
	if not _record(world.attach_region(TOLL_ROAD) and _game.actor.move_to(WEST) and _arrive(world, _game.actor, WEST),
			"Reattach and return to the crossing with the same doors"):
		return
	_record(east.locked and _game.actor.move_to(EAST) and _game.walk.steps_left() == 13
		and _arrive(world, _game.actor, EAST), "The east lock changed while detached forces the thirteen-step bypass")
	east.locked = false
	_record(_game.actor.move_to(WEST) and _game.walk.steps_left() == 7 and _arrive(world, _game.actor, WEST),
		"Unlocking restores the direct westbound crossing")

	var yard_tile := Vector2i(-15, 5)
	var local := world.add_actor(yard_tile)
	var requested := local.move_to(Vector2i(-15, 17))
	var original_id := int(grid._ids[yard_tile])
	var neighbors := grid.get_point_connections(original_id)
	var route_rev := local.walk.route_revision
	var original_count := grid.get_point_count()
	var removed := world.detach_region(&"east_road")
	var town_kept := grid.get_point_count() == original_count - 272 and grid._ids[yard_tile] == original_id
	var added := world.attach_region(&"east_road")
	_tick(world, 36)
	_record(requested and removed and town_kept and added and grid.get_point_count() == original_count
		and grid._ids[yard_tile] == original_id and grid.get_point_connections(original_id) == neighbors
		and local.walk.route_revision == route_rev and local.walk.is_moving(),
		"An east-road navigation update keeps unrelated west-yard point IDs, links and the active route")


func _door_point(door: Door) -> Vector2:
	var center := Vector3(door.center.x, _game.ground.height_at(door.center), door.center.y)
	for dx in [0.0, -0.22, -0.45, -0.7, -0.92]:
		for dz in [0.0, -0.48, 0.48, -0.52, 0.52]:
			for height in [0.4, 0.8, 1.1]:
				var point := _game.camera.unproject_position(center + Vector3(dx, height, dz))
				var picked := _game._pick(point)
				if root.get_visible_rect().has_point(point) and picked and picked.primary == door:
					return point
	return Vector2.INF


func _world(coverage: Region.Index, targets: Array[Interactable] = [],
		doors: Dictionary[Vector2i, Door] = {}, blockers: Dictionary = {}) -> World:
	var scope := Location.Surface.new(&"standalone", Location.fresh_instance_id(), &"ground")
	return World.new(blockers, doors, {}, targets, coverage.bounds, scope, coverage)


func _tick(world: World, count: int) -> void:
	for tick in count:
		world.advance(TICK)


func _arrive(world: World, actor: Actor, tile: Vector2i) -> bool:
	for tick in 780:
		if not actor.walk.is_moving():
			break
		world.advance(TICK)
	return actor.location.tile == tile and not actor.walk.is_moving()


func _next_frames() -> void:
	for frame in 6:
		await physics_frame
	await process_frame


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
