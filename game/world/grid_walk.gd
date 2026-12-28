extends RefCounted
## One actor's movement and passage checks on a shared grid.

const GridGraph := preload("res://game/world/grid_graph.gd")
const Door := preload("res://game/world/door.gd")
const BOUNDS := GridGraph.BOUNDS
const SPEED := 4.0

var tile: Vector2i
var destination: Vector2i
var position: Vector2
var direction := Vector2i.ZERO
var barrier: Door
var grid: GridGraph

var _path: Array[Vector2i] = []
var _next := 1
var _traveled := 0.0
var _goals: Array[Vector2i] = []
var _operating: Door
var _revision := 0


func _init(topology: GridGraph, start := Vector2i.ZERO) -> void:
	grid = topology
	tile = start
	destination = tile
	position = Vector2(tile)


func is_moving() -> bool:
	return _next < _path.size()


func remaining_route() -> Array[Vector2i]:
	if not is_moving():
		return []
	return _path.slice(_next)


func occupies(cell: Vector2i) -> bool:
	if _traveled == 0.0:
		return tile == cell
	# Reserve the started step, including the corners needed by a diagonal.
	var a := _path[_next - 1]
	var b := _path[_next]
	return cell in [a, b, Vector2i(a.x, b.y), Vector2i(b.x, a.y)]


func stop() -> void:
	# A rejected replacement still cancels the last command. Finish only the
	# step already underway so the actor comes to rest at a legal center.
	barrier = null
	_goals = []
	_operating = null
	if _traveled > 0.0:
		_path.resize(_next + 1)
		destination = _path[_next]
	else:
		_path = []
		destination = tile


func move_to(target: Vector2i) -> bool:
	if not BOUNDS.has_point(target):
		return false
	if follow([target]):
		return true

	# All cardinal neighbors tie for the minimum possible distance. Try
	# them together before asking for the entire reachable component.
	var goals: Array[Vector2i] = []
	for side: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
		var cell := target + side
		var door: Door = grid.doors.get(cell)
		if grid.has_floor(cell) and not (door and door.claims_floor()):
			goals.append(cell)
	if not goals.is_empty() and follow(goals, null, false):
		# A later unlock must not add another side of the obstacle to
		# this command. Keep ties rejected only by a projected swing.
		for i in range(_goals.size() - 1, -1, -1):
			if grid.known_separate(tile, _goals[i]):
				_goals.remove_at(i)
		return true

	goals.clear()
	var nearest := BOUNDS.size.length_squared()
	for cell in grid.reachable(tile):
		var distance := cell.distance_squared_to(target)
		if distance == 0 or distance > nearest:
			continue
		var door: Door = grid.doors.get(cell)
		if door and door.claims_floor():
			continue
		if distance == 1:
			# Already tried above. A projected swing can rule out every tie.
			return false
		if distance < nearest:
			nearest = distance
			goals.clear()
		goals.append(cell)
	return follow(goals, null, false)


func follow(goals: Array[Vector2i], operating: Door = null, approach_locks := true) -> bool:
	var between := _traveled > 0.0
	var forward := _path[_next] if between else tile
	var back := _path[_next - 1] if between else tile
	var route := _best_path(forward, goals, operating, false)
	var reverse: Array[Vector2i] = []
	if between:
		reverse = _best_path(back, goals, operating, false)
	if route.is_empty() and reverse.is_empty() and approach_locks and grid.has_locks():
		# Only consider a lock if there is no ordinary way to reach any goal.
		route = _best_path(forward, goals, operating, true)
		if between:
			reverse = _best_path(back, goals, operating, true)
	if route.is_empty() and reverse.is_empty():
		stop()
		return false
	if between:
		var remaining := back.distance_to(forward) - _traveled
		var turn_back := _traveled + _length(reverse) < remaining + _length(route)
		if operating and operating.is_edge and grid.gate(back, forward) == operating:
			turn_back = _traveled < remaining
		if route.is_empty() or (turn_back and not reverse.is_empty()):
			route = reverse
			route.push_front(forward)
			_traveled = remaining
		else:
			route.push_front(back)

	_goals = goals
	_operating = operating
	_revision = grid.revision
	barrier = null
	# Never truncate a step we already paid movement toward.
	for i in range(2 if between else 1, route.size()):
		var gate := grid.gate(route[i - 1], route[i])
		if gate and gate.locked:
			route.resize(i)
			barrier = gate
			_goals = [route.back()]
			_operating = null
			break
	_path = route
	_next = 1
	destination = route.back()
	return true


func _best_path(start: Vector2i, goals: Array[Vector2i], operating: Door, through_locks: bool) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	for goal in goals:
		var candidate := grid.path(start, goal, operating, through_locks)
		if candidate.is_empty():
			continue
		var difference := _length(candidate) - _length(best)
		if best.is_empty() or difference < 0 or (difference == 0 and goal < best.back()):
			best = candidate
	return best


func _length(route: Array[Vector2i]) -> float:
	var total := 0.0
	for i in range(1, route.size()):
		total += route[i - 1].distance_to(route[i])
	return total


func advance(delta: float) -> bool:
	var distance := SPEED * delta
	while distance > 0.0 and is_moving():
		if _traveled == 0.0 and _revision != grid.revision:
			var first_lock := barrier
			if not follow(_goals, _operating):
				return false
			if not barrier:
				barrier = first_lock
			if not is_moving():
				break
		var start := _path[_next - 1]
		var end := _path[_next]
		direction = end - start
		if _traveled == 0.0:
			if not grid.connected(start, end):
				stop()
				return false
			if not _can_step(start, end):
				return is_moving()  # Waiting on a swing, or stopped at an occupied gate.
		var length := direction.length()
		_traveled += distance
		if _traveled < length and not is_equal_approx(_traveled, length):
			position = Vector2(start).lerp(Vector2(end), _traveled / length)
			return true

		distance = _traveled - length
		tile = end
		position = Vector2(tile)
		_next += 1
		_traveled = 0.0
	return true


func _can_step(start: Vector2i, end: Vector2i) -> bool:
	var gate := grid.gate(start, end)
	var floor_door: Door = grid.doors.get(end)
	if floor_door and floor_door.is_edge and not gate:
		# Begin an outward crossing one step early so the player is clear of the swing.
		if (_next + 1 < _path.size() and _path[_next + 1] == floor_door.approaches[0]
				and start == end - floor_door.facing and not floor_door.locked):
			gate = floor_door
	if not gate:
		# A redirect may enter the swept tile or cut its corner during the animation.
		if direction.x != 0 and direction.y != 0:
			if _sweeping(Vector2i(start.x, end.y)) or _sweeping(Vector2i(end.x, start.y)):
				return false
		return not _sweeping(end)
	if not gate.is_open and not gate.perform(&"Open").success:
		stop()
		return false
	return not gate.swinging()


func _sweeping(cell: Vector2i) -> bool:
	var door: Door = grid.doors.get(cell)
	return door and door.is_edge and door.swinging()
