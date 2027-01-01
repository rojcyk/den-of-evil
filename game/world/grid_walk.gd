extends RefCounted
## One actor's movement and passage checks on a shared grid.

const Cell := preload("res://game/world/nav_cell.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const ActorOccupancy := preload("res://game/world/actor_occupancy.gd")
const Door := preload("res://game/world/door.gd")
const BOUNDS := GridGraph.BOUNDS
const SPEED := 4.0
const NO_GOALS: Array[Vector3i] = []
const LOCAL_RADIUS := 3

enum Search { NORMAL, GROUND_PROBE, TOPOLOGY_RECHECK }

## Automatic passage bypasses the controller's explicit interaction result.
signal opened_door(door: Door)

static var _offsets_by_distance := _group_offsets()

var tile: Vector2i:
	get: return Cell.tile(_cell)
var layer: int:
	get: return _cell.z
var destination: Vector2i:
	get: return Cell.tile(_destination)
var destination_layer: int:
	get: return _destination.z
var _cell: Vector3i
var _destination: Vector3i
var position: Vector2
var direction := Vector2i.ZERO
var speed := SPEED
# A plan changes on replacement or truncation. Taking a step only advances its cursor.
var route_revision := 0
# The route already ends before the lock. Only arrival feedback needs its identity.
var barrier: Door:
	set(value):
		if barrier:
			barrier.removed.disconnect(_clear_barrier)
		barrier = value
		if barrier:
			barrier.removed.connect(_clear_barrier)
var grid: GridGraph
var block_actors: bool:
	get: return _footprint.block_actors
	set(value):
		if _footprint.block_actors != value:
			_footprint.block_actors = value
			_recheck = is_moving()

var _footprint: ActorOccupancy.Footprint
var _recheck := false
var _path: Array[Vector3i] = []
var _next := 1
var _traveled := 0.0
var _goals: Array[Vector3i] = NO_GOALS
var _operating: Door
var _approach_locks := true
var _revision := 0
var _remaining := 0.0


func _init(topology: GridGraph, start := Vector2i.ZERO, occupancy: ActorOccupancy = null, start_layer := 0) -> void:
	grid = topology
	if not occupancy:
		occupancy = ActorOccupancy.new()
	_footprint = occupancy.place(start, start_layer)
	_cell = Cell.at(start, start_layer)
	_destination = _cell
	position = Vector2(tile)


func is_moving() -> bool:
	return _next < _path.size()


func step_distance() -> float:
	return _traveled


func steps_left() -> int:
	return maxi(0, _path.size() - _next)


func remaining_route(include_start := false) -> Array[Vector2i]:
	return Cell.tiles(remaining_cells(include_start))


func remaining_cells(include_start := false) -> Array[Vector3i]:
	if not is_moving():
		return []
	return _path.slice(_next - 1 if include_start else _next)


func occupies(cell: Vector2i, on_layer := 0) -> bool:
	return _footprint.occupies(cell, on_layer)


# Return the raised end of a ground-to-surface step in either direction.
func upper_step_layer() -> int:
	if _traveled > 0.0:
		return maxi(_path[_next - 1].z, _path[_next].z)
	return layer


# The visual position crosses a surface seam halfway between the centers.
# A reversal swaps the route ends but leaves the committed cell untouched.
func layer_at(point: Vector2) -> int:
	if _traveled > 0.0:
		var a := _path[_next - 1]
		var b := _path[_next]
		if a.z != b.z:
			return a.z if point.distance_squared_to(Vector2(Cell.tile(a))) < 0.25 else b.z
	return layer


func uses_region(rect: Rect2i) -> bool:
	if rect.has_point(tile) or (barrier and rect.has_point(barrier.tile)):
		return true
	# Include the paid part of a reversed step and both diagonal flanks,
	# even when actor collision checks have been disabled.
	for i in range(_next, _path.size()):
		var a := Cell.tile(_path[i - 1])
		var b := Cell.tile(_path[i])
		var step := Rect2i(a, Vector2i.ONE).merge(Rect2i(b, Vector2i.ONE))
		if rect.intersects(step):
			return true
	return false


func _clear_barrier() -> void:
	barrier = null


func _detach() -> void:
	# Removal releases even the step in progress. Keep the last position for readers.
	_footprint.detach()
	_traveled = 0.0
	stop()
	grid = null


func stop() -> void:
	barrier = null
	_end_route()


func _end_route() -> void:
	# Arrival and cancellation both end replanning.
	_goals = NO_GOALS
	_operating = null
	_recheck = false
	if _traveled > 0.0:
		# A rejected replacement still needs to finish the step underway.
		if _path.size() > _next + 1:
			_path.resize(_next + 1)
			route_revision += 1
		_destination = _path[_next]
	else:
		if not _path.is_empty():
			_path.clear()
			route_revision += 1
		_remaining = 0.0
		_destination = _cell


static func _group_offsets() -> Array[Array]:
	var groups: Array[Array] = []
	for i in LOCAL_RADIUS * LOCAL_RADIUS + 1:
		groups.append([])
	for x in range(-LOCAL_RADIUS, LOCAL_RADIUS + 1):
		for y in range(-LOCAL_RADIUS, LOCAL_RADIUS + 1):
			var offset := Vector2i(x, y)
			var distance := offset.length_squared()
			if distance < groups.size():
				groups[distance].append(offset)
	return groups


func move_to(target: Vector2i, goal_layer := 0) -> bool:
	if not grid or not grid.is_loaded(target, goal_layer):
		return false
	_footprint.exhausted = false
	if _follow([Cell.at(target, goal_layer)], null, true, Search.GROUND_PROBE):
		return true

	# Terrain regions are cached. Actor-specific regions are not, so try
	# nearby ties before mapping the entire floor around a crowded doorway.
	var local_limit := LOCAL_RADIUS * LOCAL_RADIUS if _footprint.active() else 1
	var tried := -1 if _footprint.exhausted and _traveled > 0.0 else 0
	var goals: Array[Vector3i] = []
	for distance in range(1, local_limit + 1):
		if _footprint.exhausted:
			break
		goals.clear()
		for offset: Vector2i in _offsets_by_distance[distance]:
			var cell := target + offset
			var door: Door = grid.doors.get(cell) if goal_layer == 0 else null
			if grid.has_floor(cell, goal_layer) and not (door and door.claims_floor()):
				goals.append(Cell.at(cell, goal_layer))
		if goals.is_empty() or not _follow(goals, null, false, Search.GROUND_PROBE):
			# The flood still needs to compare untried ties at this distance.
			if _footprint.exhausted:
				break
			tried = distance
			continue
		# A later unlock must not add another side of the obstacle to
		# this command. Keep ties rejected only by a projected swing.
		for i in range(_goals.size() - 1, -1, -1):
			if grid.known_separate(_cell, _goals[i]):
				_goals.remove_at(i)
		return true

	var reachable := grid.reachable_cells(_cell, _footprint)
	if _follow_nearest(reachable, target, goal_layer, tried, true):
		return true
	# All landings may be blocked, or an intervening region unloaded.
	# Only then consider other floors, including the exact X/Z below a deck.
	return _follow_nearest(reachable, target, goal_layer, -1, false)


func _follow_nearest(reachable: Dictionary[Vector3i, bool], target: Vector2i, goal_layer: int,
		tried: int, same_floor: bool) -> bool:
	# A projected swing can invalidate every tie in the nearest group.
	# Try the next group once without repeating the flood or testing every tile.
	var goals: Array[Vector3i] = []
	for attempt in 2:
		goals.clear()
		var nearest := grid.bounds.size.length_squared()
		for cell in reachable:
			if (cell.z == goal_layer) != same_floor:
				continue
			var distance := Cell.tile(cell).distance_squared_to(target)
			if distance <= tried or distance > nearest:
				continue
			var door: Door = grid.doors.get(Cell.tile(cell)) if cell.z == 0 else null
			if (distance > 0 or not same_floor) and door and door.claims_floor():
				continue
			if distance < nearest:
				nearest = distance
				goals.clear()
			goals.append(cell)
		if goals.is_empty():
			break
		if _follow(goals, null, false):
			return true
		tried = nearest
	return false


func follow(goals: Array[Vector2i], operating: Door = null, approach_locks := true,
		search := Search.NORMAL, goal_layer := 0) -> bool:
	var cells: Array[Vector3i] = []
	for goal in goals:
		cells.append(Cell.at(goal, goal_layer))
	return _follow(cells, operating, approach_locks, search)


func _follow(goals: Array[Vector3i], operating: Door = null, approach_locks := true,
		search := Search.NORMAL) -> bool:
	if not grid:
		return false
	var between := _traveled > 0.0
	var forward := _path[_next] if between else _cell
	var back := _path[_next - 1] if between else _cell
	var probing := search == Search.GROUND_PROBE
	var route := _best_path(forward, goals, operating, false, _footprint, probing)
	var reverse: Array[Vector3i] = []
	if between and not (probing and _footprint.exhausted):
		reverse = _best_path(back, goals, operating, false, _footprint, probing)
	if probing and _footprint.exhausted and not approach_locks:
		# An incomplete group cannot decide which tied approach is shorter.
		stop()
		return false
	if route.is_empty() and reverse.is_empty():
		var topology_recheck := search == Search.TOPOLOGY_RECHECK
		var try_locks := approach_locks and grid.has_locks()
		if (try_locks or topology_recheck) and _footprint.active():
			# An actor temporarily blocking the ordinary route doesn't make
			# an unrelated lock the destination of this command.
			var physical := _best_path(forward, goals, operating, false, null)
			if not physical.is_empty() or (between and not _best_path(back, goals, operating, false, null).is_empty()):
				try_locks = false
			# A topology change can force a new plan while a distant goal
			# is occupied. Keep moving only while the next step stays free.
			if topology_recheck and physical.size() > 1 and not _footprint.blocks_step(forward, physical[1]):
				route = physical
		if try_locks:
			route = _best_path(forward, goals, operating, true, _footprint)
			if between:
				reverse = _best_path(back, goals, operating, true, _footprint)
	if route.is_empty() and reverse.is_empty():
		stop()
		return false
	if between:
		var remaining := Cell.tile(back).distance_to(Cell.tile(forward)) - _traveled
		var turn_back := _traveled + _length(reverse) < remaining + _length(route)
		if operating and operating.is_edge and grid.gate_between(back, forward) == operating:
			turn_back = _traveled < remaining
		if route.is_empty() or (turn_back and not reverse.is_empty()):
			route = reverse
			route.push_front(forward)
			_traveled = remaining
		else:
			route.push_front(back)

	_goals = goals
	_operating = operating
	_approach_locks = approach_locks
	_recheck = false
	_revision = grid.revision
	barrier = null
	# Never truncate a step we already paid movement toward.
	for i in range(2 if between else 1, route.size()):
		var gate := grid.gate_between(route[i - 1], route[i])
		if gate and gate.locked:
			route.resize(i)
			barrier = gate
			_goals = [route.back()]
			_operating = null
			break
	_path = route
	route_revision += 1
	_next = 1
	_remaining = _length(route)
	_destination = route.back()
	if not is_moving():
		_end_route()
	return true


func _best_path(start: Vector3i, goals: Array[Vector3i], operating: Door, through_locks: bool,
		footprint: ActorOccupancy.Footprint, probing := false) -> Array[Vector3i]:
	var best: Array[Vector3i] = []
	for goal in goals:
		var candidate := grid.path_cells(start, goal, operating, through_locks, footprint)
		if candidate.is_empty():
			if probing and footprint.exhausted:
				break
			continue
		if best.is_empty():
			best = candidate
			continue
		var difference := _length(candidate) - _length(best)
		if difference < 0 or (difference == 0 and goal < best.back()):
			best = candidate
	return best


func _length(route: Array[Vector3i]) -> float:
	var total := 0.0
	for i in range(1, route.size()):
		total += Cell.tile(route[i - 1]).distance_to(Cell.tile(route[i]))
	return total


func advance(delta: float) -> bool:
	return _advance_distance(speed * delta)


# Rebuild a paid step from its exact distance. Converting to elapsed time
# and back loses precision. Both ends were already reserved at save time,
# even if another actor used the debug collision override to overlap them.
func resume_step(end: Vector2i, distance: float) -> bool:
	if not grid or is_moving() or not is_finite(distance) or distance <= 0.0 \
			or distance >= tile.distance_to(end) or not grid.linked(_cell, Cell.at(end, layer)):
		return false
	var collision := block_actors
	block_actors = false
	var resumed := follow([end], null, false, Search.NORMAL, layer) and steps_left() == 1 \
		and _advance_distance(distance) and _traveled == distance
	block_actors = collision
	return resumed


func _advance_distance(distance: float) -> bool:
	if not grid:
		return false
	while distance > 0.0 and is_moving():
		if _traveled == 0.0:
			# Earlier actors may have claimed this step. Only a conflict on
			# the next step requires a new route, never distant movement.
			var changed := _revision != grid.revision and grid.affects_route(_revision, tile, Cell.tiles(_goals), _remaining)
			_revision = grid.revision
			if changed or _recheck or _footprint.blocks_step(_cell, _path[_next]):
				var first_lock := barrier
				var search := Search.TOPOLOGY_RECHECK if changed and not _recheck else Search.NORMAL
				if not _follow(_goals, _operating, _approach_locks, search):
					return false
				if not barrier:
					barrier = first_lock
				if not is_moving():
					break
		var start := _path[_next - 1]
		var end := _path[_next]
		direction = Cell.tile(end) - Cell.tile(start)
		if _traveled == 0.0:
			if not grid.linked(start, end):
				stop()
				return false
			if not _can_step(start, end):
				return is_moving()  # Waiting on a swing, or stopped at an occupied gate.
			_footprint.begin_step(start, end)
		var length := direction.length()
		_traveled += distance
		var at_center := is_equal_approx(_traveled, length)
		if _traveled < length and not at_center:
			position = Vector2(Cell.tile(start)).lerp(Vector2(Cell.tile(end)), _traveled / length)
			return true

		# Roundoff at a center must not claim the next step a tick early.
		distance = 0.0 if at_center else _traveled - length
		_remaining -= length
		_cell = end
		_footprint.arrive(_cell)
		position = Vector2(tile)
		_next += 1
		_traveled = 0.0
		if not is_moving():
			_end_route()
	return true


func _can_step(a: Vector3i, b: Vector3i) -> bool:
	if a.z != 0 or b.z != 0:
		return true  # Doors and their swings belong to the base surface.
	var start := Cell.tile(a)
	var end := Cell.tile(b)
	var gate := grid.gate(start, end)
	var floor_door: Door = grid.doors.get(end)
	if floor_door and floor_door.is_edge and not gate:
		# Begin an outward crossing one step early so the player is clear of the swing.
		if (_next + 1 < _path.size() and _path[_next + 1] == Cell.at(floor_door.approaches[0])
				and start == end - floor_door.facing and not floor_door.locked):
			gate = floor_door
	if not gate:
		# A redirect may enter the swept tile or cut its corner during the animation.
		if direction.x != 0 and direction.y != 0:
			if _sweeping(Vector2i(start.x, end.y)) or _sweeping(Vector2i(end.x, start.y)):
				return false
		return not _sweeping(end)
	if not gate.is_open:
		if not gate.perform(&"Open").success:
			stop()
		else:
			opened_door.emit(gate)
		# A swing can trigger callbacks that change the route or occupancy.
		# Recheck the step after opening before claiming its cells.
		return false
	return not gate.swinging()


func _sweeping(cell: Vector2i) -> bool:
	var door: Door = grid.doors.get(cell)
	return door and door.is_edge and door.swinging()
