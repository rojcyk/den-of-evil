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
