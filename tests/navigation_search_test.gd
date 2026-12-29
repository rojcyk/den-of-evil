extends SceneTree
## Run with Godot --headless --path . --script res://tests/navigation_search_test.gd.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const Occupancy := preload("res://game/world/actor_occupancy.gd")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const Interactable := preload("res://game/world/interactable.gd")
const ItemSession := preload("res://game/items/item_session.gd")
const World := preload("res://game/world/world_simulation.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const STEP := 1.0 / 60.0
const STONE := Vector2i(1, -3)
const NEAR := Vector2i(1, -2)
const FRONT := Vector2i(0, -5)
const HOUSE := Vector2i(-3, 4)

class CountedGrid extends "res://game/world/grid_graph.gd":
	var filter_checks := 0
	var edge_costs := 0
	var path_requests := 0
	var reachability_scans := 0

	func _init(passages: Dictionary[Vector2i, Door], walls: Dictionary = {}, cells: Dictionary = {}) -> void:
		super(cells, passages, walls)

	func reachable_cells(start: Vector3i, footprint: ActorOccupancy.Footprint = null) -> Dictionary[Vector3i, bool]:
		reachability_scans += 1
		return super.reachable_cells(start, footprint)

	func path_cells(start: Vector3i, goal: Vector3i, operating: Door = null,
			through_locks := false, footprint: ActorOccupancy.Footprint = null) -> Array[Vector3i]:
		path_requests += 1
		return super.path_cells(start, goal, operating, through_locks, footprint)

	func _filter_neighbor(from_id: int, to_id: int) -> bool:
		filter_checks += 1
		return super._filter_neighbor(from_id, to_id)

	func _compute_cost(from_id: int, to_id: int) -> float:
		edge_costs += 1
		return get_point_position(from_id).distance_to(get_point_position(to_id))


class ExitRoom:
	var north := Door.new(Vector2i.ZERO, Vector2i.RIGHT, true)
	var south := Door.new(Vector2i.DOWN, Vector2i.RIGHT, true)
	var chest := Chest.new(Vector2i(2, 0), Vector2i.LEFT)
	var blocker := Chest.new(Vector2i.LEFT)
	var world: World

	func _init(block_south := false, lock_south := false, rear_wall := false) -> void:
		var walls := {
			north.tile: [Vector2i.UP],
			south.tile: [Vector2i.DOWN],
			Vector2i.LEFT: [Vector2i.UP, Vector2i.LEFT],
			Vector2i(-1, 1): [Vector2i.LEFT, Vector2i.DOWN],
		}
		var objects: Array[Interactable] = [chest]
		if rear_wall:
			walls[north.tile].append(Vector2i.LEFT)
		else:
			objects.append(blocker)
		if block_south:
			objects.append(Chest.new(Vector2i(-1, 1)))
		south.locked = lock_south
		world = World.new({}, {north.tile: north, south.tile: south}, walls, objects)


var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_check_unrelated_lock()
	_check_unrelated_door_changes()
	_check_route_lock_change()
	_check_route_change_history_wrap()
	_check_route_leaf_change()
	_check_locked_search_work()
	_check_shared_sealed_search()
	_check_yard_redirect()
	_check_solid_search_work()
	_check_equal_distance_across_rings()
	_check_unlock_during_fallback()
	_check_unusable_gate_search_work()
	_check_removed_bridge()
	_check_panel_connectivity()
	_check_alternate_exit()
	_check_detour_to_exit_approach()
	_check_detour_before_swing()
	_check_alternate_exit_for_interaction()
	_check_locked_alternate_exit()
	_check_unusable_exits_and_recovery()
	_check_actor_detour()
	_check_actor_blocks_exit()
	_check_actor_blocks_house_fallback()
	_check_actor_blocks_entering_house()
	_check_actor_blocked_entrance_search()
	print("Navigation search tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_unrelated_lock() -> void:
	var door := Door.new(Vector2i(0, -15))
	var grid := CountedGrid.new({door.tile: door})
	var start := Vector2i(-18, 0)
	var goal := Vector2i(18, 0)
	var clear := grid.path(start, goal)
	var locked := door.perform(&"Lock").success
	grid.filter_checks = 0
	var same_route := grid.path(start, goal) == clear
	_record(locked and clear.size() == 37 and same_route and grid.filter_checks == 0,
		"A distant lock does no scripted neighbor filtering on a clear shortest route")
	var detour := grid.path(door.tile + Vector2i.DOWN, door.tile + Vector2i.UP)
	_record(not detour.is_empty() and detour.back() == door.tile + Vector2i.UP and door.tile not in detour,
		"A lock on the shortest route still sends the route around its threshold")


func _check_unrelated_door_changes() -> void:
	var stone := Door.new(Vector2i(0, -22), Vector2i.RIGHT)
	var house := Door.new(Vector2i(0, 22), Vector2i.RIGHT, true)
	var grid := CountedGrid.new({stone.tile: stone, house.tile: house})
	var start := Vector2i(-12, 0)
	var goal := Vector2i(12, 0)
	var walk := GridWalk.new(grid, start)
	var planned := walk.move_to(goal)
	walk.advance(6 * STEP)
	var walking := walk.position != Vector2(start)

	grid.path_requests = 0
	var opened := stone.perform(&"Open").success
	stone.advance(Door.SWING_TIME)
	walk.advance(15 * STEP)
	var closed := stone.perform(&"Close").success
	stone.advance(Door.SWING_TIME)
	walk.advance(15 * STEP)
	_record(planned and walking and opened and closed and walk.destination == goal
		and walk.is_moving() and grid.path_requests == 0,
		"A distant stone door opens and closes without searching again for an active route")

	grid.path_requests = 0
	var locked := stone.perform(&"Lock").success
	walk.advance(15 * STEP)
	var unlocked := stone.perform(&"Unlock").success
	walk.advance(15 * STEP)
	_record(locked and unlocked and walk.destination == goal and walk.is_moving()
		and grid.path_requests == 0, "A distant lock and unlock leave the active route in place")

	grid.path_requests = 0
	var leaf_opened := house.perform(&"Open").success
	house.advance(Door.SWING_TIME)
	walk.advance(15 * STEP)
	var leaf_closed := house.perform(&"Close").success
	walk.advance(15 * STEP)
	house.advance(Door.SWING_TIME)
	walk.advance(15 * STEP)
	walk.advance(10.0)
	_record(leaf_opened and leaf_closed and grid.path_requests == 0 and not house.swinging()
		and walk.tile == goal and walk.position == Vector2(goal) and not walk.is_moving(),
		"A distant leaf swing leaves the active route intact through arrival")


func _check_route_lock_change() -> void:
	var gate := Door.new(Vector2i.ZERO, Vector2i.RIGHT)
	var distant := Door.new(Vector2i(0, 20), Vector2i.RIGHT, true)
	var grid := CountedGrid.new({gate.tile: gate, distant.tile: distant})
	var start := Vector2i(-4, 0)
	var goal := Vector2i(4, 0)
	var unaffected := GridWalk.new(grid, Vector2i(-4, -10))
	var unaffected_goal := Vector2i(4, -10)
	var affected := GridWalk.new(grid, start)
	var started := affected.move_to(goal) and unaffected.move_to(unaffected_goal)
	var crossed_gate := gate.tile in affected.remaining_route()
	affected.advance(6 * STEP)
	unaffected.advance(6 * STEP)
	var locked := gate.perform(&"Lock").success
	var opened := distant.perform(&"Open").success
	grid.path_requests = 0
	unaffected.advance(15 * STEP)
	var unaffected_searches := grid.path_requests
	var before := affected.position
	affected.advance(STEP)
	var continued := is_equal_approx(affected.position.x - before.x, STEP * GridWalk.SPEED) \
		and affected.position.y == before.y and grid.path_requests == unaffected_searches
	affected.advance(15 * STEP)
	var detoured := gate.tile not in affected.remaining_route() and grid.path_requests > unaffected_searches
	affected.advance(10.0)
	unaffected.advance(10.0)
	_record(started and crossed_gate and locked and opened and continued and detoured
		and unaffected_searches == 0 and affected.tile == goal and unaffected.tile == unaffected_goal,
		"A lock followed by a distant swing replans only the affected walker after its current step")

	var shortcut := GridWalk.new(grid, start)
	var planned := shortcut.move_to(goal) and gate.tile not in shortcut.remaining_route()
	var unlocked := gate.perform(&"Unlock").success
	grid.path_requests = 0
	shortcut.advance(STEP)
	_record(planned and unlocked and shortcut.destination == goal and gate.tile in shortcut.remaining_route()
		and grid.path_requests > 0, "Unlocking a door can shorten an already valid detour")


func _check_route_change_history_wrap() -> void:
	var gate := Door.new(Vector2i.ZERO, Vector2i.RIGHT)
	var distant := Door.new(Vector2i(0, 20), Vector2i.RIGHT)
	var grid := CountedGrid.new({gate.tile: gate, distant.tile: distant})
	var start := Vector2i(-4, 0)
	var goal := Vector2i(4, 0)
	var walk := GridWalk.new(grid, start)
	var crossed_gate := walk.move_to(goal) and gate.tile in walk.remaining_route()
	walk.advance(6 * STEP)
	var mid_step := walk.tile == start and walk.position != Vector2(start)
	var revision := grid.revision
	var changed := gate.perform(&"Lock").success
	for index in CountedGrid.CHANGE_HISTORY:
		var action := &"Lock" if index % 2 == 0 else &"Unlock"
		changed = distant.perform(action).success and changed
	var overwritten := grid.revision - revision > CountedGrid.CHANGE_HISTORY
	walk.advance(15 * STEP)
	var detoured := walk.destination == goal and walk.is_moving() and gate.tile not in walk.remaining_route()
	walk.advance(10.0)
	_record(crossed_gate and mid_step and changed and overwritten and detoured and gate.locked
		and not gate.is_open and walk.tile == goal and not walk.is_moving(),
		"An overwritten lock change still reroutes the walker to its original destination")


func _check_route_leaf_change() -> void:
	var door := Door.new(Vector2i.ZERO, Vector2i.RIGHT, true)
	var grid := CountedGrid.new({door.tile: door})
	# The open leaf blocks the diagonal between these cells without a gate crossing.
	var start := Vector2i.LEFT
	var goal := Vector2i.DOWN
	var walk := GridWalk.new(grid, start)
	var direct := walk.move_to(goal) and walk.remaining_route() == [goal]
	var opened := door.perform(&"Open").success
	grid.path_requests = 0
	walk.advance(STEP)
	var detoured := walk.destination == goal and walk.remaining_route().size() > 1 and grid.path_requests > 0
	walk.advance(10.0)
	_record(direct and opened and detoured and walk.tile == goal and not walk.is_moving(),
		"Opening a leaf invalidates an active route across its blocked diagonal")

	door.advance(Door.SWING_TIME)
	var returning := GridWalk.new(grid, start)
	var planned := returning.move_to(goal) and returning.remaining_route().size() > 1
	var closing := door.perform(&"Close").success
	var blocked_until_closed := not grid.connected(start, goal)
	door.advance(Door.SWING_TIME)
	grid.path_requests = 0
	returning.advance(STEP)
	_record(planned and closing and blocked_until_closed and returning.remaining_route() == [goal]
		and grid.path_requests > 0, "Finishing a leaf closure restores a shortcut for the active route")


func _check_locked_search_work() -> void:
	var door := Door.new(Vector2i(0, 1), Vector2i.DOWN, true)
	door.locked = true
	var walls := {
		Vector2i.ZERO: [Vector2i.UP, Vector2i.LEFT],
		Vector2i.RIGHT: [Vector2i.UP, Vector2i.RIGHT],
		door.tile: [Vector2i.LEFT],
		Vector2i.ONE: [Vector2i.RIGHT, Vector2i.DOWN],
	}
	var grid := CountedGrid.new({door.tile: door}, walls)
	var start := Vector2i(-2, 4)
	var walk := GridWalk.new(grid, start)
	walk.move_to(Vector2i(2, 4))
	walk.advance(6 * STEP)
	var before := walk.position
	var goals: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT]
	grid.edge_costs = 0
	var accepted := walk.follow(goals)
	var stop := door.tile + door.facing
	_record(accepted and walk.barrier == door and walk.destination == stop and walk.position == before
		and before != Vector2(start), "A mid-step two-approach command plans the first lock stop without snapping")
	# Both goals lie in a four-tile room. Work should not expand the exterior for
	# each combination of start and approach. The limit leaves room for detour work.
	_record(grid.edge_costs < grid.get_point_count(),
		"Proving two locked approaches from both step ends avoids repeated exterior searches")


func _check_shared_sealed_search() -> void:
	var door := Door.new(Vector2i(0, -15))
	door.locked = true
	var goal := Vector2i(2, 0)
	var walls := {goal: [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]}
	var grid := CountedGrid.new({door.tile: door}, walls)
	var sealed := grid.path(Vector2i.ZERO, goal).is_empty()
	grid.edge_costs = 0
	var still_sealed := grid.path(Vector2i.ZERO, goal, null, true).is_empty()
	_record(sealed and still_sealed and grid.edge_costs == 0,
		"Allowing a distant lock reuses the failed search for a walled-off tile")


func _check_yard_redirect() -> void:
	var yard := YardFixture.unkeyed_map()
	var door: Door = yard.doors[STONE]
	var chest := yard.chest
	door.locked = true
	var world := yard.create_simulation()
	var actor := world.add_actor()
	var messages: Array[String] = []
	var examined: Array[Interactable] = []
	actor.resolved.connect(func(target: Interactable, action: StringName, result: Interactable.Result) -> void:
		messages.append(result.message)
		if target == chest and action == &"Examine" and result.success:
			examined.append(target))

	actor.move_to(Vector2i(3, 0))
	_ticks(world, 6)
	var first := actor.interact(chest, &"Examine") and actor.walk.destination == NEAR
	var retry := actor.interact(chest, &"Examine") and actor.walk.destination == NEAR
	_ticks(world, 180)
	_record(first and retry and _resting(actor, NEAR) and messages == ["Door locked"] and examined.is_empty()
		and not chest.is_open, "Repeated Examine behind a lock reports one stop and grants no chest action")

	var unlocked := door.perform(&"Unlock").success
	var examine := actor.interact(chest, &"Examine")
	_ticks(world, 180)
	var reached := unlocked and examine and _resting(actor, FRONT) and examined == [chest] and not chest.is_open
	_record(reached, "Unlocking on the same graph restores the nearer of two Examine approaches")

	actor.move_to(Vector2i.ZERO)
	_ticks(world, 180)
	var closed := door.perform(&"Close").success
	var locked := door.perform(&"Lock").success
	var redirected := actor.interact(chest, &"Examine") and actor.walk.destination == NEAR
	_ticks(world, 180)
	_record(closed and locked and redirected and _resting(actor, NEAR) and examined == [chest]
		and messages == ["Door locked", "An iron-bound chest.", "Door locked"],
		"Relocking discards the old route and blocks a second Examine")
	yard.free()


func _check_solid_search_work() -> void:
	var rock := Vector2i(3, 0)
	var grid := CountedGrid.new({}, {}, {rock: true})
	var walk := GridWalk.new(grid, Vector2i.ZERO)
	var accepted := walk.move_to(rock)
	_record(accepted and walk.destination == Vector2i(2, 0) and grid.reachability_scans == 0,
		"A solid click selects the nearer side without enumerating all reachable floor")


func _check_equal_distance_across_rings() -> void:
	var cells := {}
	for x in range(-4, 5):
		for z in range(-4, 5):
			var tile := Vector2i(x, z)
			if tile.length_squared() < 25:
				cells[tile] = true
	var world := World.new(cells)
	var near := Vector2i(5, 0)
	var actor := world.add_actor(near)
	actor.move_to(Vector2i(5, 2))
	_ticks(world, 6)
	var before := actor.walk.position
	var redirected := actor.move_to(Vector2i.ZERO)
	var chose_near := actor.walk.destination == near and actor.walk.position == before
	_ticks(world, 30)
	_record(redirected and before.y > 0.0 and chose_near and _resting(actor, near),
		"Equally near floor in different rings still uses the shortest mid-step walk")


func _check_unlock_during_fallback() -> void:
	var door := Door.new(Vector2i.ZERO, Vector2i.RIGHT)
	door.locked = true
	var cells := {}
	for row in range(GridWalk.BOUNDS.position.y, GridWalk.BOUNDS.end.y):
		if row != door.tile.y:
			cells[Vector2i(door.tile.x, row)] = true
	# The spur makes the near-side walk longer than the future route through the gate.
	for x in range(-10, 0):
		cells[Vector2i(x, 2)] = true
	var world := World.new(cells, {door.tile: door})
	var actor := world.add_actor(Vector2i(-1, -4))
	var near := Vector2i(-1, 4)
	var chose_near := actor.move_to(Vector2i(0, 4)) and actor.walk.destination == near
	_ticks(world, 6)
	var walking := actor.walk.is_moving() and actor.walk.position != Vector2(actor.walk.tile)
	var unlocked := door.perform(&"Unlock").success
	var kept_destination := true
	for tick in range(600):
		world.advance(STEP)
		kept_destination = kept_destination and actor.walk.destination == near
		if not actor.walk.is_moving():
			break
	_record(chose_near and walking and unlocked and kept_destination and _resting(actor, near)
		and not door.is_open, "Unlocking mid-walk keeps the original reachable side of a wall click")


func _check_unusable_gate_search_work() -> void:
	# A wall across the whole map has one gate. Its rear standing tile is blocked.
	var door := Door.new(Vector2i(-1, 0), Vector2i.RIGHT, true)
	var walls := {}
	for row in range(GridWalk.BOUNDS.position.y, GridWalk.BOUNDS.end.y):
		if row != door.tile.y:
			walls[Vector2i(door.tile.x, row)] = [door.facing]
	var grid := CountedGrid.new({door.tile: door}, walls, {door.tile - door.facing: true})
	var walk := GridWalk.new(grid, Vector2i(-4, 0))
	walk.move_to(Vector2i(20, 0))
	var requests := grid.path_requests
	var no_crossing := walk.destination.x < 0 and not door.is_open
	for tick in range(120):
		walk.advance(STEP)
		no_crossing = no_crossing and walk.position.x < 0.0 and not door.is_open
	_record(no_crossing and requests < 32,
		"An unusable thin gate stays closed without trying each floor beyond it (%d path requests)" % requests)

	grid.filter_checks = 0
	walk.move_to(Vector2i(20, 1))
	var retry_checks := grid.filter_checks
	# A second destination beyond the same gate should not expand the exterior
	# half of the grid again. This leaves ample room for local searches.
	_record(walk.destination.x < 0 and retry_checks < 256,
		"A second outward command avoids another full search (%d neighbor checks)" % retry_checks)

	var outside := door.tile + door.facing
	_record(grid.path(outside, door.tile) == [outside, door.tile],
		"The same gate still permits entry after repeated outward commands")


func _check_removed_bridge() -> void:
	var plug := Chest.new(Vector2i.RIGHT)
	var cells := {Vector2i.LEFT: true, Vector2i(4, 0): true}
	for x in range(4):
		cells[Vector2i(x, -1)] = true
		cells[Vector2i(x, 1)] = true
	var world := World.new(cells, {}, {}, [plug])
	var graph := world.grid
	var actor := world.add_actor()
	var goal := Vector2i(3, 0)
	var sealed := graph.path(Vector2i.ZERO, goal).is_empty() and graph.path(goal, Vector2i.ZERO).is_empty()
	actor.move_to(goal)
	var nearest := _resting(actor, Vector2i.ZERO)
	world.remove_target(plug)
	var accepted := actor.move_to(goal)
	_ticks(world, 100)
	_record(sealed and nearest and accepted and _resting(actor, goal) and world.grid == graph
		and graph.path(goal, Vector2i.ZERO).size() == 4,
		"Removing the only bridge blocker restores both directions after failed searches")


func _check_panel_connectivity() -> void:
	var door := Door.new(Vector2i.ZERO, Vector2i.RIGHT, true)
	var start := Vector2i.LEFT
	var corner := Vector2i.DOWN
	var cells := {Vector2i(-1, 1): true}
	var walls := {corner: [Vector2i.RIGHT, Vector2i.DOWN]}
	var world := World.new(cells, {door.tile: door}, walls)
	var graph := world.grid
	var closed_route := graph.path(start, corner)
	var opened := door.perform(&"Open").success
	_ticks(world, 15)
	var blocked := graph.path(start, corner).is_empty() and graph.path(start, corner, null, true).is_empty()
	var closing := door.perform(&"Close").success
	_ticks(world, 6)
	var mid_swing := door.swinging() and graph.path(start, corner).is_empty()
	_ticks(world, 9)
	_record(closed_route.size() == 3 and opened and blocked and closing and mid_swing
		and graph.path(start, corner) == closed_route,
		"The leaf closes a cached route, stays blocking through its closing swing and restores the route")


func _check_alternate_exit() -> void:
	for rear_wall: bool in [false, true]:
		var room := ExitRoom.new(false, false, rear_wall)
		var actor := room.world.add_actor(room.north.tile)
		var outside := room.north.tile + room.north.facing
		var planned := actor.move_to(outside) and actor.walk.destination == outside
		_ticks(room.world, 180)
		_record(planned and _resting(actor, outside) and room.south.is_open and not room.north.is_open,
			"Walking outside uses the alternate door when %s blocks the inside swing approach"
			% ("a wall" if rear_wall else "a solid object"))

		if not rear_wall:
			var entering := actor.move_to(room.north.tile)
			_ticks(room.world, 120)
			_record(entering and _resting(actor, room.north.tile) and room.north.is_open,
				"The same door still opens from outside after the outward detour")


func _check_detour_to_exit_approach() -> void:
	for blocked: bool in [true, false]:
		var outer := Door.new(Vector2i.ZERO, Vector2i.RIGHT, true)
		var inner := Door.new(Vector2i(-1, 1), Vector2i.UP, true)
		# The direct walk to the outer door's operator passes through the
		# inner gate while the actor still stands in the inner doorway.
		var walls := {
			outer.tile: [Vector2i.UP],
			Vector2i.LEFT: [Vector2i.LEFT, Vector2i.UP],
			inner.tile: [Vector2i.LEFT],
			Vector2i.DOWN: [Vector2i.DOWN, Vector2i.RIGHT],
		}
		var cells := {inner.tile - inner.facing: true} if blocked else {}
		var world := World.new(cells, {outer.tile: outer, inner.tile: inner}, walls)
		var actor := world.add_actor(inner.tile)
		var outside := outer.tile + outer.facing
		var planned := actor.move_to(outside) and actor.walk.destination == outside
		_ticks(world, 240)
		_record(planned and _resting(actor, outside) and outer.is_open and (not blocked or not inner.is_open),
			"The actor reaches the outer exit with the inner door's operating tile %s"
			% ("blocked" if blocked else "clear"))


func _check_detour_before_swing() -> void:
	var first := Door.new(Vector2i.ZERO, Vector2i.RIGHT, true)
	var second := Door.new(Vector2i.RIGHT, Vector2i.UP, true)
	var walls := {
		first.tile: [Vector2i.UP],
		second.tile: [Vector2i.DOWN, Vector2i.RIGHT],
		Vector2i.LEFT: [Vector2i.LEFT, Vector2i.UP],
	}
	# Swinging the first door covers the only way around the blocked second door.
	var world := World.new({Vector2i(-1, 1): true, Vector2i(1, 1): true},
		{first.tile: first, second.tile: second}, walls)
	var actor := world.add_actor(first.tile)
	var outside := Vector2i(1, -1)
	var planned := actor.move_to(outside) and actor.walk.destination == outside
	_ticks(world, 240)
	_record(planned and _resting(actor, outside) and not first.is_open and not second.is_open,
		"The actor takes the detour before either door swings across the escape route")


func _check_alternate_exit_for_interaction() -> void:
	var room := ExitRoom.new()
	var actor := room.world.add_actor(room.north.tile)
	var items := ItemSession.new(actor)
	var chest := room.chest
	var outside := chest.action_cells(&"Open")[0]
	var actor_ref: WeakRef = weakref(actor)
	var opened_at: Array[Vector2i] = []
	actor.resolved.connect(func(target: Interactable, action: StringName, result: Interactable.Result) -> void:
		var observed: Actor = actor_ref.get_ref()
		if observed and target == chest and action == &"Open" and result.success:
			opened_at.append(observed.walk.tile))
	var planned := actor.interact(chest, &"Open") and actor.walk.destination == outside
	_ticks(room.world, 180)
	_record(planned and _resting(actor, outside) and room.south.is_open and not room.north.is_open
		and chest.is_open and items.container == chest and opened_at == [outside],
		"A chest command uses the alternate exit and opens once on arrival")


func _check_locked_alternate_exit() -> void:
	var room := ExitRoom.new(false, true)
	var actor := room.world.add_actor(room.north.tile)
	var items := ItemSession.new(actor)
	var targets: Array[Interactable] = []
	var messages: Array[String] = []
	actor.resolved.connect(func(target: Interactable, _action: StringName, result: Interactable.Result) -> void:
		targets.append(target)
		messages.append(result.message))
	var planned := actor.interact(room.chest, &"Open") and actor.walk.destination == room.south.tile
	_ticks(room.world, 180)
	_record(planned and _resting(actor, room.south.tile) and room.south.locked and not room.south.is_open
		and not room.north.is_open and not room.chest.is_open and items.container == null
		and targets == [room.south] and messages == ["Door locked"],
		"A locked alternate exit reports its lock once and does not open the chest")


func _check_unusable_exits_and_recovery() -> void:
	var room := ExitRoom.new(true)
	var actor := room.world.add_actor(room.north.tile)
	var outside := room.chest.action_cells(&"Open")[0]
	var messages: Array[String] = []
	actor.resolved.connect(func(_target: Interactable, _action: StringName, result: Interactable.Result) -> void:
		messages.append(result.message))
	var refused := not actor.interact(room.chest, &"Open")
	_ticks(room.world, 120)
	_record(refused and _resting(actor, room.north.tile) and not room.north.is_open
		and not room.south.is_open and not room.chest.is_open and messages == ["Can't reach it"],
		"Two obstructed exits leave the actor inside and refuse the chest action once")

	room.world.remove_target(room.blocker)
	var accepted := actor.interact(room.chest, &"Open")
	_ticks(room.world, 180)
	_record(accepted and _resting(actor, outside) and room.north.is_open and room.chest.is_open
		and not room.south.is_open, "Clearing an operating tile makes that exit usable on the next command")


func _check_actor_detour() -> void:
	var world := World.new()
	var graph := world.grid
	var revision := graph.revision
	var blocker := world.add_actor(Vector2i.RIGHT)
	var actor := world.add_actor()
	var goal := Vector2i.ONE
	var requested := actor.move_to(goal)
	var detour := actor.walk.remaining_route()
	_ticks(world, 55)
	_record(requested and detour == [Vector2i.DOWN, goal] and _resting(actor, goal)
		and _resting(blocker, Vector2i.RIGHT) and graph.path(Vector2i.ZERO, goal) == [Vector2i.ZERO, goal],
		"An occupied diagonal flank forces a detour while the terrain path stays direct")

	world.remove_actor(blocker)
	var accepted := actor.move_to(Vector2i.ZERO)
	var shortcut := actor.walk.remaining_route() == [Vector2i.ZERO]
	_ticks(world, 40)
	_record(accepted and shortcut and _resting(actor, Vector2i.ZERO)
		and world.grid == graph and graph.revision == revision,
		"Removing the actor restores the diagonal shortcut without a navigation revision")


func _check_actor_blocks_exit() -> void:
	for alternate in ["free", "blocked", "locked"]:
		var room := ExitRoom.new(alternate == "blocked", alternate == "locked")
		room.world.remove_target(room.blocker)
		var actor := room.world.add_actor(room.north.tile)
		var blocker := room.world.add_actor(room.north.tile - room.north.facing)
		var outside := room.chest.action_cells(&"Open")[0]
		var results: Array[bool] = []
		var messages: Array[String] = []
		actor.resolved.connect(func(_target: Interactable, _action: StringName, result: Interactable.Result) -> void:
			results.append(result.success)
			messages.append(result.message))
		var accepted := actor.interact(room.chest, &"Open")
		_ticks(room.world, 180)
		if alternate == "free":
			_record(accepted and _resting(actor, outside) and room.south.is_open and not room.north.is_open
				and room.chest.is_open and results == [true],
				"An occupied door operating tile redirects a chest approach through the alternate exit")
		else:
			_record(not accepted and _resting(actor, room.north.tile) and not room.north.is_open
				and not room.south.is_open and not room.chest.is_open and results == [false]
				and messages == ["Can't reach it"],
				"An occupied exit with a %s alternative reports one unreachable action" % alternate)
			room.world.remove_actor(blocker)
			actor.interact(room.chest, &"Open")
			_ticks(room.world, 180)
			_record(_resting(actor, outside) and room.north.is_open and not room.south.is_open
				and room.chest.is_open and results == [false, true],
				"Freeing the operating tile restores the route with a %s alternative" % alternate)


func _check_actor_blocks_house_fallback() -> void:
	var yard := YardFixture.unkeyed_map()
	var door: Door = yard.doors[HOUSE]
	var world := yard.create_simulation()
	yard.free()
	var blocker := world.add_actor(Vector2i(-4, 4))
	var actor := world.add_actor(Vector2i(-4, 5))
	var accepted := actor.move_to(Vector2i(-1, 4)) and actor.walk.destination == HOUSE
	_ticks(world, 90)
	_record(accepted and _resting(actor, HOUSE) and _resting(blocker, Vector2i(-4, 4)) and not door.is_open,
		"An occupied house operator tile leaves the closed threshold as the closest reachable destination")


func _check_actor_blocks_entering_house() -> void:
	var yard := YardFixture.unkeyed_map()
	var door: Door = yard.doors[HOUSE]
	var world := yard.create_simulation()
	yard.free()
	# The actors block two exits from the threshold. The open leaf blocks the third.
	var rear := Vector2i(-4, 4)
	var upper := Vector2i(-3, 3)
	var blocker := world.add_actor(rear)
	var other := world.add_actor(upper)
	var actor := world.add_actor(Vector2i(-1, 4))
	var accepted := not door.is_open and actor.move_to(Vector2i(-5, 4)) and actor.walk.destination == HOUSE
	_ticks(world, 90)
	_record(accepted and _resting(actor, HOUSE) and door.is_open and not door.swinging()
		and _resting(blocker, rear) and _resting(other, upper),
		"Entering a house blocked by actors and the projected open leaf stops at the opened threshold")


func _check_actor_blocked_entrance_search() -> void:
	var yard := YardFixture.unkeyed_map()
	var cells := yard.cells.duplicate()
	cells[yard.chest.tile] = &"chest"
	var graph := CountedGrid.new(yard.doors, yard.walls, cells)
	yard.free()
	var occupancy := Occupancy.new()
	var blocker := occupancy.place(STONE)
	var walk := GridWalk.new(graph, Vector2i.ZERO, occupancy)
	var accepted := walk.move_to(Vector2i(1, -5))
	var checks := graph.filter_checks
	walk.advance(2.0)
	_record(accepted and walk.tile == NEAR and not walk.is_moving() and blocker.occupies(STONE)
		and checks < graph.get_point_count(),
		"Fallback from an occupied stone entry keeps neighbor checks local (%d checks)" % checks)

	var walls := {}
	var opening := Vector2i.LEFT
	for y in range(GridWalk.BOUNDS.position.y, GridWalk.BOUNDS.end.y):
		if y != opening.y:
			walls[Vector2i(opening.x, y)] = [Vector2i.RIGHT]
	graph = CountedGrid.new({}, walls)
	occupancy = Occupancy.new()
	blocker = occupancy.place(opening)
	walk = GridWalk.new(graph, Vector2i(-6, 0), occupancy)
	var goal := Vector2i(14, 0)
	accepted = walk.move_to(goal)
	checks = graph.filter_checks
	walk.advance(2.0)
	_record(accepted and walk.tile.x == -1 and absi(walk.tile.y) == 1 and not walk.is_moving()
		and checks <= graph.get_point_count() * 8,
		"An occupied opening in a long wall avoids repeated full searches (%d neighbor checks)" % checks)

	var goal_blocker := occupancy.place(goal)
	var leaving := walk.move_to(Vector2i(-6, 0))
	walk.advance(6 * STEP)
	var between := walk.position != Vector2(walk.tile)
	graph.filter_checks = 0
	var redirected := walk.move_to(goal)
	checks = graph.filter_checks
	walk.advance(2.0)
	_record(leaving and between and redirected and walk.tile.x == -1 and absi(walk.tile.y) == 1
		and not walk.is_moving() and checks <= graph.get_point_count() * 8,
		"A mid-step redirect to an occupied goal beyond the wall avoids repeated full searches (%d neighbor checks)" % checks)
	goal_blocker.detach()

	blocker.detach()
	var retried := walk.move_to(goal)
	walk.advance(6.0)
	_record(retried and walk.tile == goal and not walk.is_moving(),
		"Releasing the occupied opening permits a fresh route across the long wall")


func _ticks(world: World, count: int) -> void:
	for index in count:
		world.advance(STEP)


func _resting(actor: Actor, tile: Vector2i) -> bool:
	return actor.walk.tile == tile and actor.walk.position == Vector2(tile) and not actor.walk.is_moving()


func _record(passed: bool, description: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", description)
	else:
		_failed += 1
		printerr("FAIL ", description)
