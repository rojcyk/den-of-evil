extends AStar2D
## Fixed obstacles omit points. Removable solids temporarily disable them.

const Door := preload("res://game/world/door.gd")
const BOUNDS := Rect2i(-32, -32, 65, 65)

var _ids: Dictionary[Vector2i, int] = {}
# A cardinal edge has a unique doubled midpoint (the sum of its endpoints).
# It is the same from both sides, and no diagonal shares that midpoint.
var _gates: Dictionary[Vector2i, bool] = {}
var _walls: Dictionary[Vector2i, bool] = {}
var doors: Dictionary[Vector2i, Door]
var revision := 0
var _locks: Dictionary[Vector2i, bool] = {}
var _panels: Dictionary[Vector2i, bool] = {}
var _query: Dictionary[Vector2i, bool] = {}
var _regions: Dictionary[int, Dictionary] = {}
var _unlocked_regions: Dictionary[int, Dictionary] = {}
var _detours: Dictionary[Vector2i, bool] = {}


func _init(blockers: Dictionary, passages: Dictionary[Vector2i, Door], walls: Dictionary,
		solids: Dictionary[Vector2i, int] = {}) -> void:
	doors = passages.duplicate()
	for tile: Vector2i in walls:
		for facing: Vector2i in walls[tile]:
			_walls[tile * 2 + facing] = true
	for tile in doors:
		var door := doors[tile]
		door.topology_changed.connect(_refresh)
		for approach in door.approaches:
			_register_gate(door, approach)

	reserve_space(BOUNDS.get_area())
	for x in range(BOUNDS.position.x, BOUNDS.end.x):
		for z in range(BOUNDS.position.y, BOUNDS.end.y):
			var cell := Vector2i(x, z)
			if blockers.has(cell):
				continue
			_ids[cell] = _ids.size()
			add_point(_ids[cell], Vector2(cell))
			if solids.has(cell):
				set_point_disabled(_ids[cell])
	for cell in _ids:
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var neighbor := cell + step
			if _ids.has(neighbor) and _plain_side(cell, neighbor):
				connect_points(_ids[cell], _ids[neighbor])
	for cell in _ids:
		_link_diagonals(cell)
	for tile in doors:
		for approach in doors[tile].approaches:
			if _gates.has(tile + approach) and _ids.has(tile) and _ids.has(approach):
				connect_points(_ids[tile], _ids[approach])
	_refresh()


func _register_gate(door: Door, approach: Vector2i) -> void:
	var tile := door.tile
	if tile == approach:
		return
	# An approach must also be legal from the other end. A thick threshold
	# cannot be entered sideways, even from a door facing directly at it.
	var other: Door = doors.get(approach)
	if other and not other.is_edge and tile not in other.approaches:
		return
	_gates[tile + approach] = true


func _plain_side(a: Vector2i, b: Vector2i) -> bool:
	return not _walls.has(a + b) and not _gates.has(a + b) \
		and (not doors.has(a) or doors[a].is_edge) and (not doors.has(b) or doors[b].is_edge)


func _link_diagonals(cell: Vector2i) -> void:
	# All four sides must be ordinary floor. A gate is always crossed head-on.
	# Swing and lock masks apply later, so a temporary pose cannot erase links.
	var right := cell + Vector2i.RIGHT
	var down := cell + Vector2i.DOWN
	var corner := cell + Vector2i.ONE
	if (has_floor(cell) and has_floor(right) and has_floor(down) and has_floor(corner)
			and _plain_side(cell, right) and _plain_side(cell, down)
			and _plain_side(right, corner) and _plain_side(down, corner)):
		connect_points(_ids[cell], _ids[corner])
		connect_points(_ids[right], _ids[down])


func _restore_corners(tile: Vector2i) -> void:
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		_link_diagonals(tile - offset)


func clear_solid(tile: Vector2i) -> void:
	if not _ids.has(tile) or not is_point_disabled(_ids[tile]):
		return
	set_point_disabled(_ids[tile], false)
	_restore_corners(tile)
	_invalidate()


func remove_door(door: Door) -> void:
	var tile := door.tile
	if doors.get(tile) != door:
		return
	door.topology_changed.disconnect(_refresh)
	doors.erase(tile)
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var neighbor := tile + step
		_gates.erase(tile + neighbor)
		# The remaining gate may have been blocked by the removed threshold.
		var adjacent: Door = doors.get(neighbor)
		if adjacent and tile in adjacent.approaches:
			_register_gate(adjacent, tile)
		if not _ids.has(tile) or not _ids.has(neighbor):
			continue
		if _gates.has(tile + neighbor) or _plain_side(tile, neighbor):
			connect_points(_ids[tile], _ids[neighbor])
		elif are_points_connected(_ids[tile], _ids[neighbor]):
			disconnect_points(_ids[tile], _ids[neighbor])
	_restore_corners(tile)
	_refresh()


func has_floor(cell: Vector2i) -> bool:
	return _ids.has(cell) and not is_point_disabled(_ids[cell])


func gate(a: Vector2i, b: Vector2i) -> Door:
	if not _gates.has(a + b) or not has_floor(a) or not has_floor(b):
		return null
	var leaving: Door = doors.get(a)
	var entering: Door = doors.get(b)
	if not leaving or b not in leaving.approaches:
		return entering
	if not entering or a not in entering.approaches or leaving.locked:
		return leaving
	# Both doors share this crossing. After locks, open an outgoing edge from
	# one tile back. Its swing triggers a replan to operate the incoming door.
	if not entering.locked and leaving.is_edge and not leaving.is_open:
		return leaving
	return entering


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
	_locks.clear()
	_panels.clear()
	for cell in doors:
		var door := doors[cell]
		if door.locked:
			for approach in door.approaches:
				_block(_locks, cell, approach)
		if door.is_edge and (door.is_open or door.progress > 0.0):
			_block_leaf(_panels, door)
	_invalidate()


func _invalidate() -> void:
	_regions.clear()
	_unlocked_regions.clear()
	_detours.clear()
	revision += 1


func has_locks() -> bool:
	return not _locks.is_empty()


func connected(a: Vector2i, b: Vector2i) -> bool:
	if not has_floor(a) or not has_floor(b) or not are_points_connected(_ids[a], _ids[b]):
		return false
	return not _blocked(_link(_ids[a], _ids[b]), false)


func _blocked(link: Vector2i, through_locks: bool) -> bool:
	return _panels.has(link) or (not through_locks and _locks.has(link))


func reachable(start: Vector2i) -> Dictionary[Vector2i, bool]:
	if not has_floor(start):
		return {}
	var id := _ids[start]
	_map_region(id, false)
	return _regions[id]


# Only complete components can rule out a route. A split even with locks
# ignored also rules out every stricter route.
func known_separate(start: Vector2i, goal: Vector2i, through_locks := false) -> bool:
	var a := _ids[start]
	var b := _ids[goal]
	return (not through_locks and not is_same(_regions.get(a), _regions.get(b))) \
		or not is_same(_unlocked_regions.get(a), _unlocked_regions.get(b))


# Start on both sides of a blocked crossing so we finish the smaller
# component first, whether entering or leaving a room. A single seed
# requests its complete region. Return true when the searches meet.
func _map_region(seed: int, through_locks: bool, other := -1) -> bool:
	var regions := _unlocked_regions if through_locks else _regions
	if regions.has(seed):
		return is_same(regions[seed], regions.get(other))
	var masked := not _panels.is_empty() or (not through_locks and has_locks())
	var queues: Array[Array] = [[seed]]
	var owner := PackedByteArray()
	owner.resize(_ids.size()) # Dense point IDs. Zero means unvisited.
	owner[seed] = 1
	if other >= 0:
		queues.append([other])
		owner[other] = 2
	var head := 0
	while true:
		for side in queues.size():
			var queue := queues[side]
			if head == queue.size():
				# Every tile in a finished component shares this read-only set.
				var cells: Dictionary[Vector2i, bool] = {}
				for id: int in queue:
					cells[Vector2i(get_point_position(id))] = true
					regions[id] = cells
				cells.make_read_only()
				return false
			var current: int = queue[head]
			for next in get_point_connections(current):
				if owner[next] == side + 1 or is_point_disabled(next):
					continue
				if masked and _blocked(_link(current, next), through_locks):
					continue
				if owner[next] != 0:
					return true
				owner[next] = side + 1
				queue.append(next)
		head += 1
	return false


func _filter_neighbor(from_id: int, to_id: int) -> bool:
	return _query.has(_link(from_id, to_id))


func _route(start: Vector2i, goal: Vector2i, mask: Dictionary[Vector2i, bool], through_locks: bool) -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	if not has_floor(start) or not has_floor(goal):
		return route
	if known_separate(start, goal, through_locks):
		return route
	var a := _ids[start]
	var b := _ids[goal]
	var regions := _unlocked_regions if through_locks else _regions

	# A shortest native path is also optimal under the restrictions if it
	# crosses none of them. A distant lock should not filter every neighbor.
	var ids := get_id_path(a, b)
	if ids.is_empty():
		_map_region(a, has_locks(), b)
		return route
	if not mask.is_empty():
		for i in range(1, ids.size()):
			var link := _link(ids[i - 1], ids[i])
			if not mask.has(link):
				continue
			if _blocked(link, through_locks) and not regions.has(a):
				# A thick lock blocks both sides of its threshold. Probe
				# this crossing without spanning unrelated doors farther on.
				var j := i
				while j + 1 < ids.size() and _blocked(_link(ids[j], ids[j + 1]), through_locks):
					j += 1
				# Cache only the endpoints of actual blocked crossings, never
				# actor/goal pairs or links from a projected door swing.
				var crossing := _link(ids[j], ids[i - 1])
				if not _detours.has(crossing) and _map_region(ids[j], through_locks, ids[i - 1]):
					if not through_locks:
						_detours[crossing] = true
				if not is_same(regions.get(a), regions.get(b)):
					return route
			_query = mask
			neighbor_filter_enabled = true
			ids = get_id_path(a, b)
			neighbor_filter_enabled = false
			# With several locks, the first probe can finish a middle room
			# without identifying either endpoint. Resolve that ambiguity
			# under actual links only, independent of the query mask.
			if ids.is_empty() and _blocked(link, through_locks) and not regions.has(a):
				_map_region(a, through_locks, b)
			break
	for id in ids:
		route.append(Vector2i(get_point_position(id)))
	return route


func path(start: Vector2i, goal: Vector2i, operating: Door = null, through_locks := false) -> Array[Vector2i]:
	through_locks = through_locks and has_locks()
	var mask := _panels.duplicate()
	if not through_locks:
		mask.merge(_locks)
	if operating and operating.is_edge:
		_block(mask, operating.tile, operating.approaches[0])

	# Project a swing only after reaching its operator. Search the remaining
	# distance again for each door, keeping earlier panels in their open poses.
	var route := _route(start, goal, mask, through_locks)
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
				var clear := _route(route[0], door.tile - door.facing, mask, through_locks)
				if clear.is_empty():
					return []
				result.append_array(clear)
				result.append(door.tile)
				# Facing edge doors swing on both sides of the same crossing.
				var incoming: Door = doors.get(route[i])
				if incoming and incoming.is_edge and incoming.approaches[0] == door.tile:
					opened[incoming] = true
					_block_leaf(mask, incoming)
			opened[door] = true
			_block_leaf(mask, door)
			route = _route(route[i], goal, mask, through_locks)
			crossing = true
			break
		if not crossing:
			result.append_array(route)
			return result
	return []
