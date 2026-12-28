extends AStar2D
## A point for each usable tile center. Walls and locks remove links, not floors.

const Door := preload("res://game/world/door.gd")
const BOUNDS := Rect2i(-32, -32, 65, 65)

var _ids: Dictionary[Vector2i, int] = {}
# A cardinal edge has a unique doubled midpoint (the sum of its endpoints).
# It is the same from both sides, and no diagonal shares that midpoint.
var _gates: Dictionary[Vector2i, Door] = {}
var doors: Dictionary[Vector2i, Door]
var revision := 0
var _locks: Dictionary[Vector2i, bool] = {}
var _panels: Dictionary[Vector2i, bool] = {}
var _query: Dictionary[Vector2i, bool] = {}


func _init(blockers: Dictionary, passages: Dictionary[Vector2i, Door], walls: Dictionary) -> void:
	doors = passages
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
		if (connected(cell, right) and connected(cell, down)
				and connected(right, corner) and connected(down, corner)):
			connect_points(_ids[cell], _ids[corner])
			connect_points(_ids[right], _ids[down])

	for tile in doors:
		var door := doors[tile]
		door.topology_changed.connect(_refresh)
		if not door.is_edge:
			_add_cell(tile)
		for approach in door.approaches:
			if tile != approach and _ids.has(tile) and _ids.has(approach):
				_gates[tile + approach] = door
				connect_points(_ids[tile], _ids[approach])
	_refresh()


func _add_cell(cell: Vector2i) -> void:
	_ids[cell] = _ids.size()
	add_point(_ids[cell], Vector2(cell))


func has_floor(cell: Vector2i) -> bool:
	return _ids.has(cell)


func gate(a: Vector2i, b: Vector2i) -> Door:
	return _gates.get(a + b)


# Unlike the gate midpoints, these keys must distinguish the two diagonals.
func _link(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


func _block(mask: Dictionary, a: Vector2i, b: Vector2i) -> void:
	if _ids.has(a) and _ids.has(b):
		mask[_link(_ids[a], _ids[b])] = true


func _block_leaf(mask: Dictionary, door: Door) -> void:
	var a := door.tile
	var b := a + Vector2i(-door.facing.y, door.facing.x)
	_block(mask, a, b)
	_block(mask, a, b - door.facing)
	_block(mask, b, a - door.facing)


func _refresh() -> void:
	# Apply initial locks together. Reachability is queried only for ground fallback.
	_locks.clear()
	_panels.clear()
	for cell in doors:
		var door := doors[cell]
		if door.locked:
			for approach in door.approaches:
				_block(_locks, cell, approach)
		if door.is_edge and (door.is_open or door.progress > 0.0):
			_block_leaf(_panels, door)
	revision += 1


func connected(a: Vector2i, b: Vector2i) -> bool:
	if not _ids.has(a) or not _ids.has(b) or not are_points_connected(_ids[a], _ids[b]):
		return false
	var link := _link(_ids[a], _ids[b])
	return not _locks.has(link) and not _panels.has(link)


func reachable(start: Vector2i) -> Dictionary[Vector2i, bool]:
	if not has_floor(start):
		return {}
	var stack: Array[Vector2i] = [start]
	var reached: Dictionary[Vector2i, bool] = {start: true}
	while not stack.is_empty():
		var from: Vector2i = stack.pop_back()
		for neighbor in get_point_connections(_ids[from]):
			var cell := Vector2i(get_point_position(neighbor))
			if not reached.has(cell) and connected(from, cell):
				reached[cell] = true
				stack.append(cell)
	return reached


func _filter_neighbor(from_id: int, to_id: int) -> bool:
	return _query.has(_link(from_id, to_id))


func _route(start: Vector2i, goal: Vector2i, mask: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	if not has_floor(start) or not has_floor(goal):
		return route
	# AStar uses this mask only for the synchronous search. Actual links never change.
	_query = mask
	neighbor_filter_enabled = not mask.is_empty()
	for point in get_point_path(_ids[start], _ids[goal]):
		route.append(Vector2i(point))
	neighbor_filter_enabled = false
	return route


func path(start: Vector2i, goal: Vector2i, operating: Door = null, through_locks := false) -> Array[Vector2i]:
	var mask := _panels.duplicate()
	if not through_locks:
		mask.merge(_locks)
	if operating and operating.is_edge:
		_block(mask, operating.tile, operating.approaches[0])

	# Project a swing only after reaching its operator. Search the remaining
	# distance again for each door, keeping earlier panels in their open poses.
	var route := _route(start, goal, mask)
	var result: Array[Vector2i] = []
	var opened := {}
	while not route.is_empty():
		var crossing := false
		for i in range(1, route.size()):
			var door := gate(route[i - 1], route[i])
			if not door:
				continue
			if door.locked:
				break
			if not door.is_edge or door.is_open or opened.has(door):
				continue
			if route[i] == door.tile:
				result.append_array(route.slice(0, i))
			else:
				var clear := _route(route[0], door.tile - door.facing, mask)
				if clear.is_empty():
					return []
				result.append_array(clear)
				result.append(door.tile)
			opened[door] = true
			_block_leaf(mask, door)
			route = _route(route[i], goal, mask)
			crossing = true
			break
		if not crossing:
			result.append_array(route)
			return result
	return []
