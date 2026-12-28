extends AStar2D
## A point for each usable tile center. Walls and locks remove links, not floors.

const Door := preload("res://game/world/door.gd")
const BOUNDS := Rect2i(-32, -32, 65, 65)

var _ids: Dictionary[Vector2i, int] = {}
# A cardinal edge has a unique doubled midpoint (the sum of its endpoints).
# It is the same from both sides, and no diagonal shares that midpoint.
var _gates: Dictionary[Vector2i, Door] = {}
var _leaf_links: Dictionary[Door, Array] = {}


func _init(blockers: Dictionary, doors: Dictionary[Vector2i, Door], walls: Dictionary) -> void:
	var barriers: Dictionary[Vector2i, bool] = {}
	for tile: Vector2i in walls:
		for facing: Vector2i in walls[tile]:
			barriers[tile * 2 + facing] = true
	for tile in doors:
		if doors[tile].is_edge:
			barriers[tile + doors[tile].approaches[0]] = true

	reserve_space(BOUNDS.get_area())
	for x in range(BOUNDS.position.x, BOUNDS.end.x):
		for z in range(BOUNDS.position.y, BOUNDS.end.y):
			var cell := Vector2i(x, z)
			if blockers.has(cell) or (doors.has(cell) and not doors[cell].is_edge):
				continue
			_add_cell(cell)
	for cell in _ids:
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var neighbor := cell + step
			if _ids.has(neighbor) and not barriers.has(cell + neighbor):
				connect_points(_ids[cell], _ids[neighbor])

	# Both diagonal shortcuts require all four sides of this square to be clear.
	# Add gates afterwards, so a door is always crossed head-on.
	for cell in _ids:
		var right := cell + Vector2i.RIGHT
		var down := cell + Vector2i.DOWN
		var corner := cell + Vector2i.ONE
		if (_connected(cell, right) and _connected(cell, down)
				and _connected(right, corner) and _connected(down, corner)):
			connect_points(_ids[cell], _ids[corner])
			connect_points(_ids[right], _ids[down])

	for tile in doors:
		var door := doors[tile]
		if door.is_edge:
			_track_leaf(door)
		else:
			_add_cell(tile)
		for approach in door.approaches:
			if tile != approach:
				_gates[tile + approach] = door
				connect_points(_ids[tile], _ids[approach])


func _track_leaf(door: Door) -> void:
	# A swung leaf blocks one side and the two shortcuts across its inside corner.
	# Remember only links that existed before the passage itself was added.
	var a := door.tile
	var b := a + Vector2i(-door.facing.y, door.facing.x)
	_leaf_links[door] = []
	_cache_link(door, a, b)
	_cache_link(door, a, b - door.facing)
	_cache_link(door, b, a - door.facing)
	door.changed.connect(_sync_leaf.bind(door))
	_sync_leaf(door)


func _cache_link(door: Door, a: Vector2i, b: Vector2i) -> void:
	if _ids.has(a) and _connected(a, b):
		_leaf_links[door].append(Vector2i(_ids[a], _ids[b]))


func _sync_leaf(door: Door) -> void:
	_set_leaf(door, door.is_open or door.progress > 0.0)


func _set_leaf(door: Door, blocked: bool) -> void:
	for link: Vector2i in _leaf_links[door]:
		if are_points_connected(link.x, link.y) == blocked:
			if blocked:
				disconnect_points(link.x, link.y)
			else:
				connect_points(link.x, link.y)


func _add_cell(cell: Vector2i) -> void:
	_ids[cell] = _ids.size()
	add_point(_ids[cell], Vector2(cell))


func _connected(a: Vector2i, b: Vector2i) -> bool:
	return _ids.has(b) and are_points_connected(_ids[a], _ids[b])


func gate(a: Vector2i, b: Vector2i) -> Door:
	return _gates.get(a + b)


func set_locked(door: Door, locked: bool) -> bool:
	if _connected(door.tile, door.approaches[0]) != locked:
		return false
	for approach in door.approaches:
		if door.tile == approach:
			continue
		if locked:
			disconnect_points(_ids[door.tile], _ids[approach])
		else:
			connect_points(_ids[door.tile], _ids[approach])
	return true


func reachable(start: Vector2i) -> Dictionary[Vector2i, bool]:
	var stack: Array[int] = [_ids[start]]
	var reached: Dictionary[Vector2i, bool] = {start: true}
	while not stack.is_empty():
		for neighbor in get_point_connections(stack.pop_back()):
			var cell := Vector2i(get_point_position(neighbor))
			if not reached.has(cell):
				reached[cell] = true
				stack.append(neighbor)
	return reached


func path(start: Vector2i, goal: Vector2i, operating: Door = null) -> Array[Vector2i]:
	var route := _route(start, goal)
	for i in range(1, route.size()):
		var door := gate(route[i - 1], route[i])
		if not door:
			continue
		if door.locked:
			break
		if not door.is_edge:
			continue
		if door == operating:
			return []  # Never cross the passage to operate it from the other side.
		if door.is_open:
			continue
		if route[i] == door.tile:
			# Entering: plan beyond the opening with the panel in its final position.
			_set_leaf(door, true)
			route.resize(i)
			route.append_array(_route(door.tile, goal))
			_sync_leaf(door)
		else:
			# Leaving: operate from clear floor, then walk through both gate cells.
			var exit := _route(start, door.tile - door.facing)
			exit.append_array(route.slice(i - 1))
			route = exit
		break
	return route


func _route(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	for point in get_point_path(_ids[start], _ids[goal]):
		route.append(Vector2i(point))
	return route
