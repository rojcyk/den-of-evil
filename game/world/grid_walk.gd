extends RefCounted
## Movement on a static floor. One tile spans one world unit on each axis.

const BOUNDS := Rect2i(-32, -32, 65, 65)
const SPEED := 4.0

var tile := Vector2i.ZERO  # Last center reached, even when reversing mid-step.
var destination := Vector2i.ZERO
var position := Vector2.ZERO
var direction := Vector2i.ZERO

var _grid := AStarGrid2D.new()
var _reachable: Dictionary[Vector2i, bool] = {}
var _path: Array[Vector2i] = []
var _next := 1
var _traveled := 0.0


func _init(blockers: Dictionary = {}) -> void:
	_grid.region = BOUNDS
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for cell in blockers:
		_grid.set_point_solid(cell)
	_cache_reachable_tiles()


func _cache_reachable_tiles() -> void:
	# Without corner cutting, every legal diagonal also has a cardinal connection.
	var stack: Array[Vector2i] = [tile]
	_reachable[tile] = true
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var neighbor := cell + offset
			if BOUNDS.has_point(neighbor) and not _reachable.has(neighbor) and not _grid.is_point_solid(neighbor):
				_reachable[neighbor] = true
				stack.append(neighbor)


func is_moving() -> bool:
	return _next < _path.size()


func remaining_route() -> Array[Vector2i]:
	if not is_moving():
		return []
	return _path.slice(_next)


func move_to(target: Vector2i) -> bool:
	if not BOUNDS.has_point(target):
		return false
	var goals := _closest_goals(target)
	var between := _traveled > 0.0
	var forward := _path[_next] if between else tile
	var route := _best_path(forward, goals)
	if between:
		# Pay for the partial step in either direction before comparing legal walks.
		var back := _path[_next - 1]
		var remaining := back.distance_to(forward) - _traveled
		var reverse := _best_path(back, goals)
		if _traveled + _length(reverse) < remaining + _length(route):
			route = reverse
			route.push_front(forward)
			_traveled = remaining
		else:
			route.push_front(back)
	_path = route
	_next = 1
	destination = _path.back()
	return true


func _closest_goals(target: Vector2i) -> Array[Vector2i]:
	if _reachable.has(target):
		return [target]
	var goals: Array[Vector2i] = []
	var nearest := BOUNDS.size.length_squared()
	for cell in _reachable:
		var distance := cell.distance_squared_to(target)
		if distance < nearest:
			nearest = distance
			goals.clear()
		if distance == nearest:
			goals.append(cell)
	return goals


func _best_path(start: Vector2i, goals: Array[Vector2i]) -> Array[Vector2i]:
	# Only equally close candidates need a path search. Prefer a stable tile on ties.
	var best := _grid.get_id_path(start, goals[0])
	for i in range(1, goals.size()):
		var candidate := _grid.get_id_path(start, goals[i])
		var difference := _length(candidate) - _length(best)
		if difference < 0 or (difference == 0 and goals[i] < best.back()):
			best = candidate
	return best


func _length(route: Array[Vector2i]) -> float:
	var total := 0.0
	for i in range(1, route.size()):
		total += route[i - 1].distance_to(route[i])
	return total


func advance(delta: float) -> void:
	var distance := SPEED * delta
	while distance > 0.0 and is_moving():
		var start := _path[_next - 1]
		var end := _path[_next]
		direction = end - start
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
