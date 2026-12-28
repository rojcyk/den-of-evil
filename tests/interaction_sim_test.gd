extends SceneTree
## Run with Godot --headless --path . --script res://tests/interaction_sim_test.gd.

const Actor := preload("res://game/world/interaction_controller.gd")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const World := preload("res://game/world/world_simulation.gd")
const Yard := preload("res://game/world/test_yard.gd")
const SPAWN := Vector2i.ZERO
const CHEST_TILE := Vector2i(0, -6)
const FRONT := Vector2i(0, -5)
const SIDE := Vector2i(1, -6)
const STONE := Vector2i(1, -3)
const NEAR := Vector2i(1, -2)
const FAR := Vector2i(1, -4)
const HOUSE := Vector2i(-3, 4)
const HOUSE_OUTSIDE := Vector2i(-2, 4)
const HOUSE_SAFE := Vector2i(-4, 4)
const CORNER := Vector2i(-3, 5)
const STEP := 1.0 / 60.0

class Results:
	var events: Array = []

	func observe(actor: Actor) -> void:
		actor.resolved.connect(_receive)

	func _receive(target: Interactable, action: StringName, result: Interactable.Result) -> void:
		events.append([target, action, result.success, result.message])

	func count(target: Interactable, action: StringName, success: bool) -> int:
		var matches := 0
		for event in events:
			if event[0] == target and event[1] == action and event[2] == success:
				matches += 1
		return matches

	func messages() -> Array:
		return events.map(func(event: Array) -> String: return event[3])

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_chest_approaches()
	_check_replaced_commands()
	_check_blocked_approach()
	_check_isolated_corner()
	_check_two_rooms()
	_check_world_clock()
	_check_changed_lock()
	_check_occupied_passage()
	_check_removed_solids()
	_check_removed_doors()
	_check_shared_gate_removal()
	_check_shared_gate_swing()
	_check_facing_gate_projection()
	_check_perpendicular_door_removal()
	_check_lifetime()
	print("Interaction simulation tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_chest_approaches() -> void:
	var chest := Chest.new(CHEST_TILE)
	var world := World.new({}, {}, {}, [chest])
	var actor := world.add_actor(SIDE)
	var results := Results.new()
	results.observe(actor)
	var examine := actor.interact(chest, &"Examine")
	_finish(world, actor)
	_record(examine and _resting(actor, SIDE) and results.count(chest, &"Examine", true) == 1
		and not chest.is_open and not world.grid.has_floor(CHEST_TILE),
		"Side Examine reports the closed chest without movement or removing its solid footprint")
	var open := actor.interact(chest, &"Open")
	_finish(world, actor)
	_record(open and _resting(actor, FRONT) and actor.walk.direction == Vector2i.UP and chest.is_open
		and results.count(chest, &"Open", true) == 1 and not world.grid.has_floor(CHEST_TILE),
		"Opening from the side first moves to the front and keeps the open chest solid")

	chest = Chest.new(CHEST_TILE)
	world = World.new({FRONT: &"wall"}, {}, {}, [chest])
	actor = world.add_actor(SIDE)
	results = Results.new()
	results.observe(actor)
	var refused := not actor.interact(chest, &"Open") and not chest.is_open
	chest.perform(&"Open")
	var refused_close := not actor.interact(chest, &"Close")
	_record(refused and refused_close and _resting(actor, SIDE) and chest.is_open
		and results.messages() == ["Can't reach it", "Can't reach it"],
		"A blocked front refuses Open and Close even from a legal Examine side")


func _check_replaced_commands() -> void:
	for replacement in ["walk", "changed", "removed", "blocked"]:
		var chest := Chest.new(CHEST_TILE)
		var other := Chest.new(Vector2i(4, -6))
		var world := World.new({Vector2i(4, -5): &"wall"}, {}, {}, [chest, other])
		var actor := world.add_actor()
		var results := Results.new()
		results.observe(actor)
		actor.interact(chest, &"Open")
		_ticks(world, 7)
		var committed := actor.walk.remaining_route()[0]
		var retreat := Vector2i(-2, 1)
		match replacement:
			"walk": actor.move_to(retreat)
			"changed": chest.perform(&"Open")
			"removed": world.remove_target(chest)
			"blocked": actor.interact(other, &"Open")
		_finish(world, actor)
		var cleared := _resting(actor, retreat if replacement == "walk" else committed)
		if replacement == "changed":
			cleared = cleared and chest.is_open and results.count(chest, &"Open", false) == 1
			chest.perform(&"Close")
		if replacement == "removed":
			cleared = cleared and not world.has_target(chest) and world.grid.has_floor(CHEST_TILE)
		if replacement == "blocked":
			cleared = cleared and results.count(other, &"Open", false) == 1
		_ticks(world, 140)
		_record(cleared and not chest.is_open and results.count(chest, &"Open", true) == 0,
			"Replacement %s cancels the queued chest action without a later ghost Open" % replacement)


func _check_blocked_approach() -> void:
	var yard := Yard.new()
	var door: Door = yard.doors[HOUSE]
	door.perform(&"Open")
	var blocked := yard.cells.duplicate()
	blocked[HOUSE_SAFE] = &"chest"
	var world := World.new(blocked, yard.doors, yard.walls)
	var actor := world.add_actor(HOUSE)
	var results := Results.new()
	results.observe(actor)
	var refused := not actor.interact(door, &"Close")
	_ticks(world, 60)
	_record(refused and door.is_open and _resting(actor, HOUSE) and results.messages() == ["Can't reach it"],
		"Blocked inside operator position refuses Close without crossing its own door")
	yard.free()


func _check_isolated_corner() -> void:
	var yard := Yard.new()
	var door: Door = yard.doors[HOUSE]
	var blocked := yard.cells.duplicate()
	blocked[Vector2i(-4, 5)] = &"chest"
	var world := World.new(blocked, yard.doors, yard.walls)
	var actor := world.add_actor()
	actor.move_to(CORNER)
	_finish(world, actor)
	var avoided := actor.walk.tile != CORNER
	actor.move_to(HOUSE)
	_finish(world, actor)
	var isolated := door.is_open and _resting(actor, HOUSE) and world.grid.has_floor(CORNER) \
		and not world.grid.reachable(HOUSE).has(CORNER)
	actor.move_to(CORNER)
	_finish(world, actor)
	_record(avoided and isolated and _resting(actor, HOUSE) and door.is_open,
		"The open leaf and solid prop isolate the corner without allowing an invalid step")
	yard.free()


func _check_two_rooms() -> void:
	var first := Door.new(SPAWN, Vector2i.RIGHT, true)
	var second := Door.new(Vector2i(3, 0), Vector2i.LEFT, true)
	var doors: Dictionary[Vector2i, Door] = {first.tile: first, second.tile: second}
	var walls := {}
	_add_room(walls, Rect2i(-3, -1, 4, 4), first)
	_add_room(walls, Rect2i(3, -2, 4, 4), second)
	var world := World.new({}, doors, walls)
	var actor := world.add_actor()
	var goal := Vector2i(3, -1)
	actor.move_to(goal)
	var stayed_legal := true
	for tick in range(260):
		var before := actor.walk.tile
		world.advance(STEP)
		if actor.walk.tile != before:
			stayed_legal = stayed_legal and world.grid.connected(before, actor.walk.tile)
		if not actor.walk.is_moving():
			break
	_record(stayed_legal and first.is_open and second.is_open and _resting(actor, goal),
		"Routing through two thin gates opens both and never crosses either panel or its blocked corner")


func _add_room(walls: Dictionary, room: Rect2i, door: Door) -> void:
	for x in range(room.position.x, room.end.x):
		for z in range(room.position.y, room.end.y):
			var tile := Vector2i(x, z)
			for axis: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				if room.has_point(tile + axis) or (tile == door.tile and axis == door.facing):
					continue
				if not walls.has(tile):
					walls[tile] = []
				walls[tile].append(axis)


func _check_world_clock() -> void:
	var one := _animation_ticks(1)
	var two := _animation_ticks(2)
	_record(one == Vector2i(12, 18) and two == one,
		"One world clock advances the door and lid once per tick with one or two actors")


func _animation_ticks(actors: int) -> Vector2i:
	var door := Door.new(STONE)
	var chest := Chest.new(CHEST_TILE)
	var world := World.new({}, {STONE: door}, {}, [chest])
	for i in actors:
		world.add_actor(Vector2i(i, 0))
	door.perform(&"Open")
	chest.perform(&"Open")
	var ticks := Vector2i.ZERO
	for tick in range(1, 30):
		world.advance(STEP)
		if ticks.x == 0 and not door.swinging():
			ticks.x = tick
		if ticks.y == 0 and is_equal_approx(chest.progress, 1.0):
			ticks.y = tick
		if ticks.x > 0 and ticks.y > 0:
			break
	return ticks


func _check_changed_lock() -> void:
	for change in ["none", "unlock", "remove"]:
		var yard := Yard.new()
		var door: Door = yard.doors[STONE]
		var chest: Chest = yard.chest
		door.locked = true
		var world := World.new(yard.cells, yard.doors, yard.walls, yard.targets)
		var actor := world.add_actor()
		var results := Results.new()
		results.observe(actor)
		actor.interact(chest, &"Open")
		var planned_stop := actor.walk.destination == NEAR
		_ticks(world, 3)
		if change == "unlock":
			door.perform(&"Unlock")
		elif change == "remove":
			world.remove_target(door)
		_finish(world, actor)
		var expected := ["Door locked"] if change == "none" else []
		var stopped := planned_stop and _resting(actor, NEAR) and not chest.is_open and results.messages() == expected
		if change == "none":
			actor.interact(door, &"Unlock")
			_finish(world, actor)
		_ticks(world, 30)
		var no_ghost := not chest.is_open and _resting(actor, NEAR)
		actor.interact(chest, &"Open")
		_finish(world, actor)
		_record(stopped and no_ghost and _resting(actor, FRONT) and chest.is_open
			and results.count(chest, &"Open", true) == 1,
			"Lock state %s preserves the original stop and requires a fresh chest command" % change)
		yard.free()


func _check_occupied_passage() -> void:
	for edge in [false, true]:
		var yard := Yard.new()
		var threshold := HOUSE if edge else STONE
		var outside := HOUSE_OUTSIDE if edge else NEAR
		var inside := HOUSE_SAFE if edge else FAR
		var door: Door = yard.doors[threshold]
		var world := World.new(yard.cells, yard.doors, yard.walls, yard.targets)
		var crossing := world.add_actor(outside)
		var operator := world.add_actor(inside)
		var results := Results.new()
		results.observe(operator)
		door.perform(&"Open")
		_ticks(world, 14)
		crossing.move_to(threshold)
		_ticks(world, 6)
		var mid_step := crossing.walk.position != Vector2(outside) and crossing.walk.tile == outside
		operator.interact(door, &"Close")
		_ticks(world, 1)
		var refused_mid := mid_step and door.is_open and results.messages() == ["Doorway occupied"]
		var before_redirect := crossing.walk.position
		crossing.move_to(outside)
		var continuous := crossing.walk.position == before_redirect
		_finish(world, crossing)
		var retreated := _resting(crossing, outside)
		crossing.move_to(threshold)
		_finish(world, crossing)
		operator.interact(door, &"Close")
		_ticks(world, 1)
		var refused_on_tile := _resting(crossing, threshold) and door.is_open \
			and results.messages() == ["Doorway occupied", "Doorway occupied"]
		crossing.move_to(outside)
		_finish(world, crossing)
		operator.interact(door, &"Close")
		_finish(world, operator)
		operator.interact(door, &"Lock")
		_finish(world, operator)
		_record(refused_mid and continuous and retreated and refused_on_tile and _resting(crossing, outside)
			and not door.is_open and door.locked and results.count(door, &"Close", true) == 1
			and results.count(door, &"Lock", true) == 1,
			"Two actors protect the %s threshold, including mid-step redirect, until clear" % ("edge" if edge else "stone"))
		yard.free()

	var closed := Door.new(STONE)
	var world := World.new({}, {STONE: closed})
	world.add_actor(STONE)
	var operator := world.add_actor(NEAR)
	var results := Results.new()
	results.observe(operator)
	operator.interact(closed, &"Lock")
	_finish(world, operator)
	_record(not closed.locked and results.messages() == ["Doorway occupied"],
		"Lock refuses to secure a closed stone threshold occupied by a second actor")


func _check_removed_solids() -> void:
	var blocked := Vector2i.RIGHT
	var fixed := Vector2i(2, 1)
	var goal := Vector2i.ONE
	var first := Chest.new(blocked)
	var second := Chest.new(blocked)
	var on_rock := Chest.new(fixed)
	var world := World.new({fixed: &"rock"}, {}, {}, [first, second, on_rock])
	var graph := world.grid
	var actor := world.add_actor()
	var original_revision := graph.revision
	actor.move_to(goal)
	var blocked_before := (not graph.has_floor(blocked) and not graph.reachable(SPAWN).has(blocked)
		and graph.path(SPAWN, blocked).is_empty() and not graph.connected(SPAWN, goal)
		and actor.walk.remaining_route() == [Vector2i.DOWN, goal])

	world.remove_target(first)
	world.remove_target(on_rock)
	_record(blocked_before and world.grid == graph and not graph.has_floor(blocked)
		and not graph.has_floor(fixed) and not graph.connected(SPAWN, goal)
		and graph.revision == original_revision,
		"Removing one overlapping object or an object over a rock leaves the occupied floor and corner blocked")

	world.remove_target(second)
	var floors := (world.grid == graph and actor.walk.grid == graph and graph.has_floor(blocked)
		and graph.reachable(SPAWN).has(blocked) and graph.path(SPAWN, blocked) == [SPAWN, blocked]
		and not graph.has_floor(fixed))
	world.advance(STEP)
	var replanned := actor.walk.remaining_route() == [goal] and graph.revision > original_revision
	_finish(world, actor)
	_record(floors and graph.connected(SPAWN, goal) and replanned and _resting(actor, goal),
		"Removing the last solid restores floor and diagonals and replans the existing walk on the same graph")


func _check_removed_doors() -> void:
	var edge := Door.new(SPAWN, Vector2i.RIGHT, true)
	var thick := Door.new(Vector2i(5, 0))
	thick.locked = true
	var doors: Dictionary[Vector2i, Door] = {edge.tile: edge, thick.tile: thick}
	var walls := {Vector2i.RIGHT: [Vector2i.DOWN]}
	var world := World.new({}, doors, walls)
	var graph := world.grid
	var swung := edge.perform(&"Open").success and not graph.connected(SPAWN, Vector2i.DOWN)
	var threshold := thick.tile
	var edges_before := (graph.gate(SPAWN, Vector2i.RIGHT) == edge
		and not graph.connected(SPAWN, Vector2i(1, -1))
		and graph.gate(threshold, threshold + Vector2i.DOWN) == thick
		and not graph.connected(threshold, threshold + Vector2i.RIGHT))
	var revision := graph.revision
	world.remove_target(edge)
	var restored := (graph.revision > revision and graph.gate(SPAWN, Vector2i.RIGHT) == null
		and graph.connected(SPAWN, Vector2i.DOWN) and graph.connected(SPAWN, Vector2i.RIGHT)
		and graph.connected(SPAWN, Vector2i(1, -1)) and not graph.connected(SPAWN, Vector2i.ONE)
		and graph.gate(threshold, threshold + Vector2i.DOWN) == thick)
	_record(swung and edges_before and restored and world.grid == graph,
		"Removing an open edge door clears its leaf and gate while retaining the adjacent wall and other gates")

	revision = graph.revision
	world.remove_target(thick)
	var restored_threshold := (graph.revision > revision and graph.gate(threshold, threshold + Vector2i.DOWN) == null
		and graph.has_floor(threshold) and graph.connected(threshold, threshold + Vector2i.RIGHT)
		and graph.path(threshold + Vector2i.LEFT, threshold + Vector2i.RIGHT)
			== [threshold + Vector2i.LEFT, threshold, threshold + Vector2i.RIGHT])
	revision = graph.revision
	var changed_removed := edge.perform(&"Close").success and thick.perform(&"Unlock").success
	_record(restored_threshold and changed_removed and world.grid == graph and graph.revision == revision,
		"Removing a locked thick door restores its direct floor route and detached doors cannot change the graph")


func _check_shared_gate_removal() -> void:
	for near_first: bool in [true, false]:
		for remove_near: bool in [true, false]:
			var near := Door.new(SPAWN)
			var far := Door.new(Vector2i.DOWN)
			var removed := near if remove_near else far
			var remaining := far if remove_near else near
			remaining.locked = true
			var doors: Dictionary[Vector2i, Door] = {}
			for door: Door in [near, far] if near_first else [far, near]:
				doors[door.tile] = door
			var world := World.new({}, doors, {near.tile: [Vector2i.DOWN]})
			var graph := world.grid
			var gate_locked := (graph.gate(near.tile, far.tile) == remaining
				and graph.gate(far.tile, near.tile) == remaining and not graph.connected(near.tile, far.tile))
			var actor := world.add_actor(removed.tile * 2 - remaining.tile)
			var results := Results.new()
			results.observe(actor)
			actor.move_to(remaining.tile)
			_finish(world, actor)
			var first_tile := near.tile if near_first else far.tile
			_record(gate_locked and _resting(actor, removed.tile)
				and results.count(remaining, &"Open", false) == 1 and results.messages() == ["Door locked"],
				"With %s registered first, the player stops at the locked door at %s on a shared edge"
				% [first_tile, remaining.tile])

			world.remove_target(removed)
			var kept_lock := graph.gate(near.tile, far.tile) == remaining and not graph.connected(near.tile, far.tile)
			var unlocked := remaining.perform(&"Unlock").success
			var open_approach := graph.connected(near.tile, far.tile)
			world.remove_target(remaining)
			_record(world.grid == graph and kept_lock and unlocked and open_approach
				and not graph.connected(near.tile, far.tile) and graph.gate(near.tile, far.tile) == null,
				"With %s registered first, removing %s keeps the other gate until only the wall remains"
				% [first_tile, removed.tile])


func _check_shared_gate_swing() -> void:
	var rear := Vector2i.LEFT
	var entry := Vector2i.RIGHT
	for facing_edge: bool in [false, true]:
		for start: Vector2i in [SPAWN, Vector2i.DOWN]:
			var outgoing := Door.new(SPAWN, Vector2i.RIGHT, true)
			var incoming := Door.new(entry, Vector2i.LEFT, facing_edge)
			var blockers := {entry + Vector2i.DOWN: &"rock"}
			var world := World.new(blockers, {outgoing.tile: outgoing, incoming.tile: incoming})
			var actor := world.add_actor(start)
			actor.move_to(entry)
			var cleared := false
			var safe_swing := true
			var safe_crossing := false
			for tick in range(120):
				world.advance(STEP)
				cleared = cleared or actor.walk.tile == rear
				safe_swing = safe_swing and (not outgoing.is_open or cleared)
				if actor.walk.occupies(entry):
					safe_crossing = (outgoing.is_open and incoming.is_open
						and not outgoing.swinging() and not incoming.swinging())
					break
				if not actor.walk.is_moving():
					break
			_finish(world, actor)
			_record(cleared and safe_swing and safe_crossing and _resting(actor, entry),
				"From %s the player clears the swing before crossing into a shared %s doorway"
				% [start, "edge" if facing_edge else "thick"])


func _check_facing_gate_projection() -> void:
	var entry := Vector2i.RIGHT
	var goal := entry + Vector2i.UP
	var outgoing := Door.new(SPAWN, Vector2i.RIGHT, true)
	var incoming := Door.new(entry, Vector2i.LEFT, true)
	var walls := {}
	_add_room(walls, Rect2i(goal, Vector2i(1, 2)), incoming)
	var world := World.new({}, {outgoing.tile: outgoing, incoming.tile: incoming}, walls)
	var graph := world.grid
	_record(graph.connected(entry, goal) and graph.path(SPAWN, goal).is_empty()
		and not graph.path(SPAWN, entry).is_empty() and not outgoing.is_open and not incoming.is_open,
		"Planning through facing doors projects both swings and avoids floor sealed by the incoming leaf")


func _check_perpendicular_door_removal() -> void:
	for right_first: bool in [true, false]:
		for remove_right: bool in [true, false]:
			var right := Door.new(SPAWN, Vector2i.RIGHT)
			var down := Door.new(Vector2i.RIGHT, Vector2i.DOWN)
			down.locked = true
			var doors: Dictionary[Vector2i, Door] = {}
			for door: Door in [right, down] if right_first else [down, right]:
				doors[door.tile] = door
			var chest := Chest.new(down.tile + Vector2i.UP)
			var world := World.new({}, doors, {}, [chest])
			var actor := world.add_actor(Vector2i.LEFT)
			var results := Results.new()
			results.observe(actor)
			var graph := world.grid
			var no_side_entry := (graph.gate(right.tile, down.tile) == null
				and not graph.connected(right.tile, down.tile)
				and graph.path(actor.walk.tile, down.tile).is_empty())
			actor.interact(chest, &"Open")
			_finish(world, actor)
			var first_tile := right.tile if right_first else down.tile
			_record(no_side_entry and actor.walk.tile != down.tile and down.locked
				and not chest.is_open and results.count(chest, &"Open", true) == 0,
				"Perpendicular doors registered from %s block a sideways shortcut to the chest" % first_tile)

			var removed := right if remove_right else down
			world.remove_target(removed)
			var gate := graph.gate(right.tile, down.tile)
			var approach := graph.connected(right.tile, down.tile)
			var expected := gate == null and not approach if remove_right else gate == right and approach
			_record(world.grid == graph and expected,
				"Removing the perpendicular door at %s with %s registered first keeps only legal approaches"
				% [removed.tile, first_tile])


func _check_lifetime() -> void:
	var refs := _create_pending_world_refs()
	_record(refs.all(func(ref: WeakRef) -> bool: return ref.get_ref() == null),
		"Discarding a world with a pending action releases both actors, topology, door and chest")


func _create_pending_world_refs() -> Array[WeakRef]:
	var door := Door.new(STONE)
	var chest := Chest.new(CHEST_TILE)
	var world := World.new({}, {STONE: door}, {}, [chest])
	var actor := world.add_actor()
	var other := world.add_actor(Vector2i(2, 0))
	var idle: Array[Vector2i] = actor.walk.remaining_route()
	_record(idle.is_empty() and idle.is_typed(), "An idle actor reports an empty typed route")
	actor.interact(chest, &"Open")
	world.advance(STEP)
	return [weakref(world), weakref(actor), weakref(other), weakref(actor.walk), weakref(world.grid), weakref(door), weakref(chest)]


func _finish(world: World, actor: Actor) -> void:
	for tick in range(300):
		world.advance(STEP)
		if not actor.walk.is_moving():
			break


func _ticks(world: World, count: int) -> void:
	for tick in count:
		world.advance(STEP)


func _resting(actor: Actor, tile: Vector2i) -> bool:
	return actor.walk.tile == tile and actor.walk.position == Vector2(tile) and not actor.walk.is_moving()


func _record(passed: bool, label: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
