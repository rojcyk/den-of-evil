extends RefCounted
## The graph includes doorways. Passage is checked before stepping into each one.

const GridGraph := preload("res://game/world/grid_graph.gd")
const Door := preload("res://game/world/door.gd")
signal door_locked(door: Door)

const BOUNDS := GridGraph.BOUNDS
const SPEED := 4.0

var tile := Vector2i.ZERO  # Last center reached, even when reversing mid-step.
var destination := Vector2i.ZERO
var position := Vector2.ZERO
var direction := Vector2i.ZERO

var _grid: GridGraph
var _reachable: Dictionary[Vector2i, bool]
var _without_locks: Dictionary[Vector2i, bool]
var _path: Array[Vector2i] = []
var _next := 1
var _traveled := 0.0
var _doors: Dictionary[Vector2i, Door]
var _pending_door: Door
var _pending_action: Door.Action


func _init(blockers: Dictionary = {}, doors: Dictionary[Vector2i, Door] = {}, walls: Dictionary = {}) -> void:
	_doors = doors
	_grid = GridGraph.new(blockers, doors, walls)
	_without_locks = _grid.reachable(tile)
	_reachable = _without_locks
	for cell in _doors:
		var door := _doors[cell]
		door.actions_changed.connect(_sync_lock.bind(door))
		_sync_lock(door)


func _sync_lock(door: Door) -> void:
	if _grid.set_locked(door, door.locked):
		_reachable = _grid.reachable(tile)


func is_moving() -> bool:
	return _next < _path.size()


func remaining_route() -> Array[Vector2i]:
	if not is_moving():
		return []
	return _path.slice(_next)


func move_to(target: Vector2i) -> bool:
	if not BOUNDS.has_point(target):
		return false
	if _without_locks.has(target) and not _reachable.has(target):
		_approach_lock([target])
	else:
		_follow(_closest_goals(target))
	return true


func interact(door: Door, action: Door.Action) -> bool:
	if _doors.get(door.tile) != door:
		return false
	var goals: Array[Vector2i] = []
	for cell in door.action_cells(action):
		if _reachable.has(cell):
			goals.append(cell)
	if not goals.is_empty():
		_follow(goals, door, action)
		return true
	for cell in door.action_cells(action):
		if _without_locks.has(cell):
			goals.append(cell)
	if goals.is_empty():
		return false
	_approach_lock(goals)
	return true


func _approach_lock(goals: Array[Vector2i]) -> void:
	# Find the first obstruction on the route to a floor or action beyond a lock.
	# _follow truncates before publishing, leaving the legal reachability map intact.
	for cell in _doors:
		_grid.set_locked(_doors[cell], false)
	_follow(goals)
	for cell in _doors:
		_grid.set_locked(_doors[cell], _doors[cell].locked)


func _follow(goals: Array[Vector2i], door: Door = null, action := Door.Action.OPEN) -> void:
	_pending_door = door
	_pending_action = action
	var between := _traveled > 0.0
	var forward := _path[_next] if between else tile
	var route := _best_path(forward, goals)
	if between:
		# Pay for the partial step in either direction before comparing legal walks.
		var back := _path[_next - 1]
		var remaining := back.distance_to(forward) - _traveled
		var reverse := _best_path(back, goals)
		var turn_back := _traveled + _length(reverse) < remaining + _length(route)
		if door and door.is_edge and _grid.gate(back, forward) == door:
			# Finish on the current side before stepping clear of the swing.
			turn_back = _traveled < remaining
		if turn_back:
			route = reverse
			route.push_front(forward)
			_traveled = remaining
		else:
			route.push_front(back)
	_path = route
	_next = 1
	# Truncate before publishing the route so even a distant click beyond a
	# locked door points at the approach on this side of the wall.
	for i in range(_next, _path.size()):
		var gate := _grid.gate(_path[i - 1], _path[i])
		if gate and gate.locked:
			_stop_at(gate, i)
			break
	destination = _path.back()


func _stop_at(door: Door, index: int) -> void:
	_path.resize(index)
	destination = _path.back()
	_pending_door = door
	_pending_action = Door.Action.OPEN


func _closest_goals(target: Vector2i) -> Array[Vector2i]:
	if _reachable.has(target):
		return [target]
	var goals: Array[Vector2i] = []
	var nearest := BOUNDS.size.length_squared()
	for cell in _reachable:
		# A closed threshold can be crossed en route, but is never a fallback destination.
		var door: Door = _doors.get(cell)
		if door and not door.is_edge and not door.is_open:
			continue
		var distance := cell.distance_squared_to(target)
		if distance < nearest:
			nearest = distance
			goals.clear()
		if distance == nearest:
			goals.append(cell)
	return goals


func _best_path(start: Vector2i, goals: Array[Vector2i]) -> Array[Vector2i]:
	# Only equally close candidates need a path search. Prefer a stable tile on ties.
	var best: Array[Vector2i] = []
	for goal in goals:
		var candidate := _grid.path(start, goal, _pending_door)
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


func advance(delta: float) -> void:
	for cell in _doors:
		_doors[cell].advance(delta)
	var distance := SPEED * delta
	while distance > 0.0 and is_moving():
		var start := _path[_next - 1]
		var end := _path[_next]
		direction = end - start
		# Check here, including when a single tick has distance left after a turn.
		if _traveled == 0.0 and not _can_step(start, end):
			break
		var length := direction.length()
		_traveled += distance
		if _traveled < length and not is_equal_approx(_traveled, length):
			position = Vector2(start).lerp(Vector2(end), _traveled / length)
			return

		# Carry unused distance through turns without slowing down.
		distance = _traveled - length
		tile = end
		position = Vector2(tile)
		_next += 1
		_traveled = 0.0

	if _pending_door and not is_moving():
		var door := _pending_door
		_pending_door = null
		if _doors.get(door.tile) != door or tile not in door.action_cells(_pending_action):
			return
		direction = -door.facing if tile == door.approaches[0] else door.facing
		if door.locked and _pending_action == Door.Action.OPEN:
			door_locked.emit(door)
		else:
			door.perform(_pending_action)


func _can_step(start: Vector2i, end: Vector2i) -> bool:
	var gate := _grid.gate(start, end)
	var floor_door: Door = _doors.get(end)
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
	if gate.locked:
		_stop_at(gate, _next)
		return false
	if not gate.is_open:
		gate.perform(Door.Action.OPEN)
	return not gate.swinging()


func _sweeping(cell: Vector2i) -> bool:
	var door: Door = _doors.get(cell)
	return door and door.is_edge and door.swinging()
