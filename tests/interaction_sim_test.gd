extends SceneTree
## Run with Godot --headless --path . --script res://tests/interaction_sim_test.gd.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const LightFixture := preload("res://game/world/light_fixture.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Items := preload("res://game/items/catalog.gd")
const World := preload("res://game/world/world_simulation.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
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
const HEARTH_START := Vector2i(0, 5)
const HEARTH_LIT := "The hearth is warm."
const HEARTH_OUT := "The hearth is cold."

class Results:
	var events: Array = []

	func observe(actor: Actor) -> void:
		actor.resolved.connect(_receive)

	func _receive(target: Interactable, action: StringName, result: Interactable.Result) -> void:
		var target_id := target.get_instance_id() if target else 0
		events.append([target_id, action, result.success, result.message])

	func count(target: Interactable, action: StringName, success: bool) -> int:
		var matches := 0
		for event in events:
			if event[0] == target.get_instance_id() and event[1] == action and event[2] == success:
				matches += 1
		return matches

	func messages() -> Array:
		return events.map(func(event: Array) -> String: return event[3])

var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_check_chest_approaches()
	_check_keyed_chest_examination()
	_check_examine_live_state()
	_check_examine_interruption()
	_check_replaced_commands()
	_check_blocked_approach()
	_check_isolated_corner()
	_check_two_rooms()
	_check_world_clock()
	_check_changed_lock()
	_check_lock_updates_live_route()
	_check_occupied_passage()
	_check_lock_write_clearance()
	_check_removed_solids()
	_check_removed_doors()
	_check_shared_gate_removal()
	_check_shared_gate_swing()
	_check_facing_gate_projection()
	_check_perpendicular_door_removal()
	_check_operated_door_lifetime()
	_check_pending_door_removal()
	_check_actor_removal_in_doorway()
	_check_removed_actor_reservations()
	_check_removed_actor_lock_stop()
	_check_actor_removal_during_tick()
	_check_actor_step_contention()
	_check_actor_ground_fallback()
	_check_actor_blocks_interaction()
	_check_actor_reservation_lifetime()
	_check_actor_collision_override()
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


func _check_keyed_chest_examination() -> void:
	var chest := Chest.new(CHEST_TILE, Vector2i.DOWN, Items.CHEST_KEY, true)
	chest.contents.add(&"coins", 7)
	var world := World.new({}, {}, {}, [chest])
	var actor := world.add_actor(SIDE)
	var results := Results.new()
	results.observe(actor)
	var requested := actor.interact(chest, &"Examine")
	_ticks(world, 3)
	_record(requested and _resting(actor, SIDE) and results.count(chest, &"Examine", true) == 1
		and results.messages() == ["This lock takes the chest key."] and chest.locked and not chest.is_open
		and chest.contents.quantity_at(0) == 7 and chest.primary_action() == &"Unlock",
		"Side Examine describes the matching key without unlocking, opening or taking stock")
	world.shutdown()


func _check_examine_live_state() -> void:
	for initially_lit: bool in [true, false]:
		var hearth := _test_hearth(initially_lit)
		var world := World.new({}, {}, {}, [hearth])
		var actor := world.add_actor(HEARTH_START)
		var attendant := world.add_actor(Vector2i.ONE)
		var results := Results.new()
		results.observe(actor)
		var requested := actor.interact(hearth, &"Examine")
		_ticks(world, 6)
		var still_approaching := actor.walk.is_moving() and results.events.is_empty()
		var operation := &"Extinguish" if initially_lit else &"Light"
		var changed := attendant.interact(hearth, operation)
		_ticks(world, 1)
		changed = changed and hearth.lit != initially_lit and actor.walk.is_moving() and results.events.is_empty()
		_finish(world, actor)
		_ticks(world, 15)
		var expected := HEARTH_OUT if initially_lit else HEARTH_LIT
		var approaches := hearth.action_cells(&"Examine")
		var front: Array[Vector2i] = [Vector2i.DOWN, Vector2i.ONE]
		var same_front := approaches.size() == front.size() and front.all(approaches.has)
		_record(requested and still_approaching and changed and same_front
			and actor.walk.tile in front and _resting(actor, actor.walk.tile) and actor.walk.direction == Vector2i.UP
			and results.count(hearth, &"Examine", true) == 1 and results.messages() == [expected]
			and hearth.lit != initially_lit and hearth.primary_action() == (&"Light" if initially_lit else &"Extinguish"),
			"%s during the approach gives one current observation at a front tile" % operation)
		world.shutdown()


func _check_examine_interruption() -> void:
	for blocked: bool in [false, true]:
		var hearth := _test_hearth(true)
		var world := World.new({}, {}, {}, [hearth])
		var actor := world.add_actor(HEARTH_START)
		var left := world.add_actor(Vector2i(-1, 1))
		var right := world.add_actor(Vector2i(2, 1))
		var results := Results.new()
		results.observe(actor)
		var queued := actor.interact(hearth, &"Examine")
		_ticks(world, 6)
		var started := queued and actor.walk.is_moving() and results.events.is_empty()
		var retreat := Vector2i(4, 5)
		var interrupted := left.move_to(Vector2i.DOWN) and right.move_to(Vector2i.ONE) if blocked else actor.move_to(retreat)
		_finish(world, actor)
		_ticks(world, 90)
		var outcome := "Both front tiles become occupied" if blocked else "A replacement walking command"
		var safe := not actor.walk.is_moving() and actor.walk.tile not in hearth.action_cells(&"Examine")
		if blocked:
			safe = safe and _resting(left, Vector2i.DOWN) and _resting(right, Vector2i.ONE) \
				and results.count(hearth, &"Examine", false) == 1 and results.messages() == ["Can't reach it"]
		else:
			safe = safe and _resting(actor, retreat) and results.events.is_empty()
		_record(started and interrupted and safe and hearth.lit, outcome + " stops Examine without an observation")
		world.remove_actor(left)
		world.remove_actor(right)
		results.events.clear()
		var retried := actor.interact(hearth, &"Examine")
		_finish(world, actor)
		_record(retried and results.count(hearth, &"Examine", true) == 1 and results.messages() == [HEARTH_LIT],
			"A fresh Examine succeeds once after %s" % ("the approach clears" if blocked else "redirection"))
		world.shutdown()


func _test_hearth(lit: bool) -> LightFixture:
	var placement := Placement.new()
	placement.kind = Placement.Kind.HEARTH
	placement.size = Vector2i(2, 1)
	var observations := Placement.Observations.new()
	observations.lit = HEARTH_LIT
	observations.extinguished = HEARTH_OUT
	placement.light_observations = observations
	return LightFixture.new(placement, {}, lit)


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
	var yard := YardFixture.unkeyed_map()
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
	var yard := YardFixture.unkeyed_map()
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
		var yard := YardFixture.unkeyed_map()
		var door: Door = yard.doors[STONE]
		var chest: Chest = yard.chest
		door.locked = true
		var world := yard.create_simulation()
		yard.free()
		var actor := world.add_actor()
		var results := Results.new()
		results.observe(actor)
		actor.interact(chest, &"Open")
		var planned_stop := actor.walk.destination == NEAR
		_ticks(world, 3)
		if change == "unlock":
			door.perform(&"Unlock")
		elif change == "remove":
			var removed_door: WeakRef = weakref(door)
			world.remove_target(door)
			door = null
			_record(removed_door.get_ref() == null and actor.walk.is_moving(),
				"A removed lock is released while the actor still approaches the original stop")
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


func _check_lock_updates_live_route() -> void:
	for direct: bool in [true, false]:
		var door := Door.new(SPAWN)
		var world := World.new({}, {SPAWN: door})
		var graph := world.grid
		var start := Vector2i(0, 3)
		var goal := Vector2i(0, -3)
		var actor := world.add_actor(start)
		var signals := _count_door_signals(door)
		var revision := graph.revision
		var through := actor.move_to(goal) and SPAWN in actor.walk.remaining_route()
		_ticks(world, 6)
		var position := actor.walk.position
		if direct:
			door.locked = true
		else:
			door.perform(&"Lock")
		var locked := door.locked and door.title == "Locked door" \
			and not graph.connected(SPAWN, Vector2i.DOWN) and graph.revision == revision + 1 \
			and signals == [1, 1, 1] and actor.walk.position == position and position != Vector2(start)
		door.locked = true
		locked = locked and signals == [1, 1, 1] and graph.revision == revision + 1
		_ticks(world, 12)
		var detoured := actor.walk.is_moving() and SPAWN not in actor.walk.remaining_route()
		_finish(world, actor)
		var method := "property write" if direct else "menu action"
		_record(through and locked and detoured and _resting(actor, goal) and not door.is_open,
			"Lock by %s updates navigation once and detours a walk already underway" % method)

		world.remove_actor(actor)
		actor = world.add_actor(start)
		var avoiding := actor.move_to(goal) and SPAWN not in actor.walk.remaining_route()
		if direct:
			door.locked = false
		else:
			door.perform(&"Unlock")
		door.locked = false
		var unlocked := not door.locked and door.title == "Door" \
			and graph.connected(SPAWN, Vector2i.DOWN) and graph.revision == revision + 2 \
			and signals == [2, 2, 2]
		_ticks(world, 1)
		var shortcut := SPAWN in actor.walk.remaining_route()
		_finish(world, actor)
		_record(avoiding and unlocked and shortcut and _resting(actor, goal) and door.is_open,
			"Unlock by %s updates navigation once and restores the shorter route" % method)


func _count_door_signals(door: Door) -> Array[int]:
	var counts: Array[int] = [0, 0, 0]
	door.topology_changed.connect(func() -> void: counts[0] += 1)
	door.actions_changed.connect(func() -> void: counts[1] += 1)
	door.changed.connect(func() -> void: counts[2] += 1)
	return counts


func _check_occupied_passage() -> void:
	for edge in [false, true]:
		var yard := YardFixture.unkeyed_map()
		var threshold := HOUSE if edge else STONE
		var outside := HOUSE_OUTSIDE if edge else NEAR
		var inside := HOUSE_SAFE if edge else FAR
		var door: Door = yard.doors[threshold]
		var world := yard.create_simulation()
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


func _check_lock_write_clearance() -> void:
	for edge: bool in [false, true]:
		var door := Door.new(SPAWN, Vector2i.DOWN, edge)
		var world := World.new({}, {SPAWN: door})
		world.add_actor(SPAWN)
		var signals := _count_door_signals(door)
		var revision := world.grid.revision
		door.locked = true
		var expected := 1 if edge else 0
		_record(door.locked == edge and door.title == ("Locked door" if edge else "Door")
			and not door.is_open and not door.swinging()
			and world.grid.connected(SPAWN, Vector2i.DOWN) != edge
			and world.grid.revision == revision + expected and signals == [expected, expected, expected],
			"A direct lock %s the occupied %s door without swinging it"
			% ["secures" if edge else "leaves unlocked", "edge" if edge else "stone"])

		var opened := Door.new(SPAWN, Vector2i.DOWN, edge)
		world = World.new({}, {SPAWN: opened})
		opened.perform(&"Open")
		_ticks(world, 14)
		signals = _count_door_signals(opened)
		revision = world.grid.revision
		opened.locked = true
		_record(opened.is_open and not opened.locked and opened.title == "Door"
			and world.grid.connected(SPAWN, Vector2i.DOWN) and world.grid.revision == revision
			and signals == [0, 0, 0], "A direct lock leaves the open %s door unlocked" % ("edge" if edge else "stone"))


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
	_record(world.pick(blocked).targets == [second] and not world._at.has(fixed),
		"Removing one overlapping target leaves the other selectable and prunes a vacant tile")
	_record(blocked_before and world.grid == graph and not graph.has_floor(blocked)
		and not graph.has_floor(fixed) and not graph.connected(SPAWN, goal)
		and graph.revision == original_revision,
		"Removing one overlapping object or an object over a rock leaves the occupied floor and corner blocked")

	world.remove_target(second)
	_record(world.pick(blocked).targets.is_empty() and not world._at.has(blocked),
		"Removing the last overlapping target prunes its context bucket")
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


func _check_operated_door_lifetime() -> void:
	for start: Vector2i in [NEAR, NEAR + Vector2i.DOWN * 3]:
		var door := Door.new(STONE)
		var world := World.new({}, {STONE: door})
		var actor := world.add_actor(start)
		var results := Results.new()
		results.observe(actor)
		var accepted := actor.interact(door, &"Open")
		_finish(world, actor)
		var opened := accepted and door.is_open and _resting(actor, NEAR) and results.count(door, &"Open", true) == 1
		var removed: WeakRef = weakref(door)
		world.remove_target(door)
		door = null
		_ticks(world, 200)
		_record(opened and removed.get_ref() == null and _resting(actor, NEAR) and results.events.size() == 1,
			"Removing a door operated from %s releases it while the actor stays idle" % start)


func _check_pending_door_removal() -> void:
	var door := Door.new(STONE)
	var world := World.new({}, {STONE: door})
	var start := NEAR + Vector2i.DOWN * 3
	var actor := world.add_actor(start)
	var results := Results.new()
	results.observe(actor)
	var accepted := actor.interact(door, &"Open")
	_ticks(world, 7)
	var committed := start + Vector2i.UP
	var mid_step := actor.walk.tile == start and actor.walk.position != Vector2(start) \
		and actor.walk.occupies(committed) and not door.is_open
	var target_id := door.get_instance_id()
	var removed: WeakRef = weakref(door)
	world.remove_target(door)
	door = null
	_ticks(world, 100)
	var refused := results.events == [[target_id, &"Open", false, "Action unavailable"]]
	_record(accepted and mid_step and refused and _resting(actor, committed) and removed.get_ref() == null,
		"Removing a pending door cancels Open once and releases it after the committed step")
	actor.move_to(STONE)
	_finish(world, actor)
	_record(_resting(actor, STONE) and refused and results.events.size() == 1,
		"A fresh command can walk through the former doorway without reviving Open")


func _check_actor_removal_in_doorway() -> void:
	var yard := YardFixture.unkeyed_map()
	var door: Door = yard.doors[STONE]
	var chest: Chest = yard.chest
	var world := yard.create_simulation()
	yard.free()
	var graph := world.grid
	door.perform(&"Open")
	_ticks(world, 14)

	var actor := world.add_actor(NEAR)
	var results := Results.new()
	results.observe(actor)
	var removals: Array[int] = [0]
	actor.removed.connect(func() -> void: removals[0] += 1)
	var listeners := chest.actions_changed.get_connections().size()
	var accepted := actor.interact(chest, &"Open")
	_ticks(world, 6)
	var crossing := actor.walk.tile == NEAR and actor.walk.position != Vector2(NEAR) \
		and not door.perform(&"Close").success and not chest.is_open
	var foreign_world := World.new()
	foreign_world.remove_actor(actor)
	_record(accepted and crossing and not door.perform(&"Close").success
		and chest.actions_changed.get_connections().size() == listeners + 1
		and world.has_actor(actor) and not foreign_world.has_actor(actor) and removals[0] == 0,
		"A foreign world cannot release the occupied doorway or cancel a pending Open")

	world.remove_actor(actor)
	world.remove_actor(actor)
	var closed := door.perform(&"Close").success
	var detached := not actor.walk.is_moving() and actor.walk.remaining_route().is_empty() \
		and chest.actions_changed.get_connections().size() == listeners \
		and not world.has_actor(actor) and removals[0] == 1
	var position := actor.walk.position
	var rejected := not actor.move_to(NEAR + Vector2i.DOWN) and not actor.interact(chest, &"Open") \
		and not actor.walk.move_to(NEAR + Vector2i.DOWN) and not actor.walk.follow([NEAR + Vector2i.DOWN])
	actor.advance(STEP)
	actor.walk.advance(STEP)
	_ticks(world, 150)
	_record(closed and detached and rejected and actor.walk.position == position and not chest.is_open
		and results.events.is_empty() and world.grid == graph and not door.is_open,
		"Removing an actor mid-crossing clears the doorway and silently cancels its pending action")

	var removed: WeakRef = weakref(actor)
	actor = null
	var next := world.add_actor(NEAR)
	results.observe(next)
	next.interact(chest, &"Open")
	_finish(world, next)
	_record(removed.get_ref() == null and world.has_actor(next) and _resting(next, FRONT) and chest.is_open
		and results.count(chest, &"Open", true) == 1,
		"The live world releases the removed actor and a replacement can traverse the same doorway")


func _check_removed_actor_reservations() -> void:
	var door := Door.new(STONE)
	var world := World.new({}, {STONE: door})
	var actor := world.add_actor()
	var cells := [SPAWN, Vector2i.ONE, Vector2i.DOWN, Vector2i.RIGHT]
	var accepted := actor.move_to(Vector2i.ONE)
	_ticks(world, 6)
	var reserved := true
	for cell: Vector2i in cells:
		reserved = reserved and door.occupied.call(cell)
	world.remove_actor(actor)
	var clear := true
	for cell: Vector2i in cells:
		clear = clear and not door.occupied.call(cell) and not actor.walk.occupies(cell)
	_record(accepted and reserved and clear,
		"Removing an actor immediately releases both ends and both corners of a diagonal step")


func _check_removed_actor_lock_stop() -> void:
	var yard := YardFixture.unkeyed_map()
	var door: Door = yard.doors[STONE]
	var chest: Chest = yard.chest
	door.locked = true
	var world := yard.create_simulation()
	yard.free()
	var actor := world.add_actor()
	var results := Results.new()
	results.observe(actor)
	var listeners := door.removed.get_connections().size()
	var accepted := actor.interact(chest, &"Open")
	_ticks(world, 6)
	var approaching := actor.walk.is_moving() and actor.walk.barrier == door
	world.remove_actor(actor)
	_ticks(world, 120)
	_record(accepted and approaching and not actor.walk.barrier and not actor.walk.is_moving()
		and door.removed.get_connections().size() == listeners and results.events.is_empty()
		and door.locked and not chest.is_open,
		"Removing an actor on the way to a lock discards the stop and its feedback")

	var refs := [weakref(world.grid), weakref(door), weakref(chest)]
	world = null
	door = null
	chest = null
	_record(not actor.walk.is_moving() and refs.all(func(ref: WeakRef) -> bool: return ref.get_ref() == null),
		"A retained removed actor does not keep its old navigation graph or targets alive")


func _check_actor_removal_during_tick() -> void:
	var chest := Chest.new(CHEST_TILE)
	var world := World.new({}, {}, {}, [chest])
	var first := world.add_actor(FRONT)
	var removed := world.add_actor(FRONT, true)
	var remaining := world.add_actor(FRONT, true)
	var results := Results.new()
	for actor: Actor in [first, removed, remaining]:
		results.observe(actor)
	first.resolved.connect(_remove_actors_on_result.bind(weakref(world), weakref(first), weakref(removed)))
	first.interact(chest, &"Examine")
	removed.interact(chest, &"Open")
	remaining.interact(chest, &"Examine")
	world.advance(STEP)
	_record(results.events.size() == 2 and results.count(chest, &"Examine", true) == 2 and not chest.is_open,
		"Removing the acting actor and the next actor during a result skips only the removed turn")


func _remove_actors_on_result(_target: Interactable, _action: StringName, _result: Interactable.Result,
		world_ref: WeakRef, first_ref: WeakRef, next_ref: WeakRef) -> void:
	var world := world_ref.get_ref() as World
	world.remove_actor(first_ref.get_ref() as Actor)
	world.remove_actor(next_ref.get_ref() as Actor)


func _check_actor_step_contention() -> void:
	var world := _lane(-1, 1)
	var first := world.add_actor(Vector2i.LEFT)
	var second := world.add_actor(Vector2i.RIGHT)
	var queued := second.move_to(SPAWN) and first.move_to(SPAWN)
	world.advance(STEP)
	var began := first.walk.position != Vector2(Vector2i.LEFT) and _resting(second, Vector2i.RIGHT)
	_ticks(world, 20)
	_record(queued and began and _resting(first, SPAWN) and _resting(second, Vector2i.RIGHT),
		"The first registered actor wins a contested step even when it receives its command second")

	first.move_to(Vector2i.RIGHT)
	second.move_to(SPAWN)
	world.advance(1.0)
	_record(_resting(first, SPAWN) and _resting(second, Vector2i.RIGHT),
		"Actors in adjacent corridor cells cannot swap places")

	world = _lane(-2, 4)
	first = world.add_actor(Vector2i(-2, 0))
	second = world.add_actor(Vector2i(4, 0))
	first.move_to(Vector2i(2, 0))
	second.move_to(Vector2i.RIGHT)
	world.advance(2.0)
	_record(_resting(first, Vector2i(2, 0)) and second.walk.tile.x > first.walk.tile.x,
		"A tick long enough for several steps cannot walk an actor through a new blocker")

	world = World.new()
	first = world.add_actor()
	second = world.add_actor(Vector2i(2, 1))
	var other_goal := Vector2i(1, 2)
	var diagonals := first.move_to(Vector2i.ONE) and second.move_to(other_goal) \
		and first.walk.remaining_route() == [Vector2i.ONE] and second.walk.remaining_route() == [other_goal]
	world.advance(STEP)
	var gave_way := second.walk.position.x == 2.0
	_ticks(world, 65)
	_record(diagonals and gave_way and _resting(first, Vector2i.ONE) and _resting(second, other_goal),
		"A second diagonal detours when the first move reserves its corner")


func _check_actor_ground_fallback() -> void:
	var world := _lane(-2, 3)
	var revision := world.grid.revision
	var blocker := world.add_actor()
	var actor := world.add_actor(Vector2i(-2, 0))
	var goal := Vector2i(3, 0)
	actor.move_to(goal)
	_ticks(world, 90)
	_record(_resting(actor, Vector2i.LEFT) and _resting(blocker, SPAWN),
		"A blocked corridor command stops at the closest reachable free tile")

	world.remove_actor(blocker)
	actor.move_to(goal)
	_ticks(world, 90)
	_record(_resting(actor, goal) and world.grid.revision == revision,
		"A fresh command uses the cleared corridor without changing terrain navigation")


func _check_actor_blocks_interaction() -> void:
	var chest := Chest.new(SPAWN)
	var world := World.new({}, {}, {}, [chest])
	var actor := world.add_actor(Vector2i(0, 5))
	var blocker := world.add_actor(Vector2i.ONE)
	var results := Results.new()
	results.observe(actor)
	var queued := actor.interact(chest, &"Open")
	blocker.move_to(Vector2i.DOWN)
	_ticks(world, 100)
	_record(queued and _resting(blocker, Vector2i.DOWN) and actor.walk.tile != Vector2i.DOWN
		and not actor.walk.is_moving() and not chest.is_open and results.messages() == ["Can't reach it"],
		"An actor taking the approach tile cancels a pending Open exactly once")

	var examined := actor.interact(chest, &"Examine")
	_ticks(world, 100)
	_record(examined and _resting(actor, Vector2i.RIGHT) and not chest.is_open
		and results.count(chest, &"Examine", true) == 1,
		"A chest interaction can use another legal approach while its front is occupied")

	world.remove_actor(blocker)
	actor.interact(chest, &"Open")
	_ticks(world, 55)
	_record(_resting(actor, Vector2i.DOWN) and chest.is_open and results.count(chest, &"Open", true) == 1
		and results.events.size() == 3, "A new Open succeeds once after the approach clears")


func _check_actor_reservation_lifetime() -> void:
	var probe := Door.new(STONE)
	var locked_chest := Chest.new(Vector2i(7, 7))
	locked_chest.locked = true
	var world := World.new({}, {probe.tile: probe}, {}, [locked_chest])
	var actor := world.add_actor()
	var occupied_rejected := world.add_actor() == null
	var shared := world.add_actor(SPAWN, true)
	actor.move_to(Vector2i.ONE)
	_ticks(world, 4)
	var position := actor.walk.position
	var committed: bool = position != Vector2.ZERO and world.add_actor(Vector2i.RIGHT) == null \
		and world.add_actor(Vector2i.ONE) == null and probe.occupied.call(Vector2i.DOWN)
	# Free the restart tile before asking to reverse, then verify the swept cells.
	world.remove_actor(shared)
	var reversed := actor.move_to(SPAWN) and actor.walk.position == position
	var held: bool = probe.occupied.call(SPAWN) and probe.occupied.call(Vector2i.ONE) \
		and probe.occupied.call(Vector2i.RIGHT) and probe.occupied.call(Vector2i.DOWN)
	_ticks(world, 24)
	_record(occupied_rejected and shared != null and committed and reversed and held and _resting(actor, SPAWN)
		and not probe.occupied.call(Vector2i.ONE) and not probe.occupied.call(Vector2i.RIGHT)
		and not probe.occupied.call(Vector2i.DOWN),
		"Shared spawns can separate and a reversed diagonal retains its reservation until arrival")

	actor.move_to(Vector2i(3, 3))
	_ticks(world, 4)
	var refused := not actor.interact(locked_chest, &"Open")
	var protected: bool = probe.occupied.call(SPAWN) and probe.occupied.call(Vector2i.ONE) \
		and probe.occupied.call(Vector2i.RIGHT) and probe.occupied.call(Vector2i.DOWN)
	_ticks(world, 30)
	_record(refused and protected and _resting(actor, Vector2i.ONE) and probe.occupied.call(Vector2i.ONE)
		and not probe.occupied.call(SPAWN) and not probe.occupied.call(Vector2i.RIGHT)
		and not probe.occupied.call(Vector2i.DOWN),
		"A rejected replacement releases only the completed diagonal step")

	var overlap := world.add_actor(Vector2i.ONE, true)
	world.remove_actor(actor)
	var retained: bool = overlap != null and probe.occupied.call(Vector2i.ONE)
	world.remove_actor(overlap)
	_record(retained and not probe.occupied.call(Vector2i.ONE),
		"Removing one shared occupant leaves the other indexed until it also departs")

	var walker := world.add_actor(Vector2i(2, 0))
	var goal := Vector2i(4, 0)
	walker.move_to(goal)
	world.advance(0.1)
	# A small positive time remainder can leave us at the center within precision.
	world.advance(0.15000000000000005)
	var at_center: bool = walker.walk.position == Vector2(3, 0) and not probe.occupied.call(goal)
	world.advance(STEP)
	_record(at_center and walker.walk.position != Vector2(3, 0) and probe.occupied.call(goal),
		"A step finishing on the tick boundary reserves the next tile only when movement starts")


func _check_actor_collision_override() -> void:
	var passage := Door.new(SPAWN, Vector2i.RIGHT)
	var locked := Door.new(Vector2i(3, 0), Vector2i.RIGHT)
	locked.locked = true
	var world := _lane(-2, 4, {passage.tile: passage, locked.tile: locked})
	passage.perform(&"Open")
	var blocker := world.add_actor(SPAWN)
	var actor := world.add_actor(Vector2i(-2, 0))
	_ticks(world, 14)

	actor.walk.block_actors = false
	var planned := actor.move_to(Vector2i(4, 0)) and actor.walk.destination == Vector2i(2, 0)
	actor.walk.block_actors = true
	_ticks(world, 90)
	_record(planned and actor.walk.tile.x < 0 and _resting(actor, actor.walk.tile)
		and not passage.perform(&"Close").success,
		"Restoring actor collision rechecks queued steps and preserves doorway clearance")

	actor.walk.block_actors = false
	actor.move_to(Vector2i(4, 0))
	_ticks(world, 90)
	_record(_resting(actor, Vector2i(2, 0)) and _resting(blocker, SPAWN)
		and locked.locked and not locked.is_open and not passage.perform(&"Close").success,
		"Collision override lets the walker pass an actor while doors still enforce locks and clearance")


func _lane(left: int, right: int, doors: Dictionary[Vector2i, Door] = {}) -> World:
	var walls := {}
	for x in range(left, right + 1):
		walls[Vector2i(x, 0)] = [Vector2i.UP, Vector2i.DOWN]
	walls[Vector2i(left, 0)].append(Vector2i.LEFT)
	walls[Vector2i(right, 0)].append(Vector2i.RIGHT)
	return World.new({}, doors, walls)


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
