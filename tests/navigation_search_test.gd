extends SceneTree
## Run with Godot --headless --path . --script res://tests/navigation_search_test.gd.

const Actor := preload("res://game/world/interaction_controller.gd")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const Interactable := preload("res://game/world/interactable.gd")
const World := preload("res://game/world/world_simulation.gd")
const Yard := preload("res://game/world/test_yard.gd")
const STEP := 1.0 / 60.0
const STONE := Vector2i(1, -3)
const NEAR := Vector2i(1, -2)
const FRONT := Vector2i(0, -5)

class CountedGrid extends "res://game/world/grid_graph.gd":
	var filter_checks := 0
	var edge_costs := 0
	var path_requests := 0
	var reachability_scans := 0

	func _init(passages: Dictionary[Vector2i, Door], walls: Dictionary = {}, cells: Dictionary = {}) -> void:
		super(cells, passages, walls)

	func reachable(start: Vector2i) -> Dictionary[Vector2i, bool]:
		reachability_scans += 1
		return super.reachable(start)

	func path(start: Vector2i, goal: Vector2i, operating: Door = null,
			through_locks := false) -> Array[Vector2i]:
		path_requests += 1
		return super.path(start, goal, operating, through_locks)

	func _filter_neighbor(from_id: int, to_id: int) -> bool:
		filter_checks += 1
		return super._filter_neighbor(from_id, to_id)

	func _compute_cost(from_id: int, to_id: int) -> float:
		edge_costs += 1
		return get_point_position(from_id).distance_to(get_point_position(to_id))

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_check_unrelated_lock()
	_check_locked_search_work()
	_check_shared_sealed_search()
	_check_yard_redirect()
	_check_solid_search_work()
	_check_equal_distance_across_rings()
	_check_unlock_during_fallback()
	_check_unusable_gate_search_work()
	_check_removed_bridge()
	_check_panel_connectivity()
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
	var yard := Yard.new()
	var door: Door = yard.doors[STONE]
	var chest := yard.chest
	door.locked = true
	var world := World.new(yard.cells, yard.doors, yard.walls, yard.targets)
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
