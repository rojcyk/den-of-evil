extends AStar2D
## Fixed obstacles omit points. Removable solids temporarily disable them.

const ActorOccupancy := preload("res://game/world/actor_occupancy.gd")
const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Region := preload("res://game/world/map_region.gd")
const Cell := preload("res://game/world/nav_cell.gd")
const BOUNDS := Rect2i(-32, -32, 65, 65)  # Default for standalone simulations.
const CHANGE_HISTORY := 64
const ACTOR_PROBE_LIMIT := 16  # Tiles per side before deferring to AStar2D.
const DIAGONAL := sqrt(2.0)

enum TileState { OUTSIDE, UNLOADED, BLOCKED, OPEN }

var bounds: Rect2i
var _coverage: Region.Index
var _loaded: Dictionary[StringName, bool] = {}
# A staged rectangle has no edges into the live graph. Its interior can
# be built or erased a few hundred points at a time between searches.
var _staging: Rect2i
var _batch_layers: Array = []
var _batch_index := 0
var _cursor := 0
var _fixed: Dictionary
var _solids: Dictionary[Vector2i, int]
var _ids: Dictionary[Vector2i, int] = {}
var _upper: Dictionary[Vector3i, int] = {}
var _point_layers: Dictionary[int, int] = {}
# Recycle holes so the visited buffer is bounded by peak resident points.
var _free_ids: Array[int] = []
# A cardinal edge has a unique doubled midpoint (the sum of its endpoints).
# It is the same from both sides, and no diagonal shares that midpoint.
var _gates: Dictionary[Vector2i, bool] = {}
var _walls: Dictionary[Vector2i, bool] = {}
var doors: Dictionary[Vector2i, Door]
var revision := 0
var _changes: Array[Rect2i] = []
var _locks: Dictionary[Vector2i, bool] = {}
var _panels: Dictionary[Vector2i, bool] = {}
var _project_swings := false
var _query: Dictionary[Vector2i, bool] = {}
var _query_actor: ActorOccupancy.Footprint
var _regions: Dictionary[int, Dictionary] = {}
var _unlocked_regions: Dictionary[int, Dictionary] = {}
var _detours: Dictionary[Vector2i, bool] = {}
var _bridges: Dictionary[Vector2i, bool] = {}


func _init(blockers: Dictionary, passages: Dictionary[Vector2i, Door], walls: Dictionary,
		solids: Dictionary[Vector2i, int] = {}, map_bounds := BOUNDS, coverage: Region.Index = null,
		resident: Array = [], staged_capacity := 0) -> void:
	_coverage = coverage if coverage else Region.Index.new(map_bounds)
	bounds = _coverage.bounds
	_fixed = blockers.duplicate()
	_solids = solids.duplicate()
	_changes.resize(CHANGE_HISTORY)
	doors = passages.duplicate()
	for tile: Vector2i in walls:
		for facing: Vector2i in walls[tile]:
			_walls[tile * 2 + facing] = true
	for tile in doors:
		var door := doors[tile]
		door.topology_changed.connect(_refresh.bind(tile))
		for approach in door.approaches:
			_register_gate(door, approach)

	if staged_capacity > 0:
		# Off-tree arrivals add all visible points with the region batches.
		reserve_space(staged_capacity)
		return
	if resident.is_empty():
		resident = _coverage.by_id.keys()
	var count := 0
	for id: StringName in resident:
		count += _coverage.nav_tiles[id]
	reserve_space(count)
	for id: StringName in resident:
		_add_points(id)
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
	_update_masks()


func _add_points(id: StringName) -> void:
	_loaded[id] = true
	var rect := _coverage.by_id[id]
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			var cell := Vector2i(x, z)
			_add_cell(cell)
	# All landings belong to this region and now have native point IDs.
	for layer: int in _coverage.layers.get(id, []):
		var bounds := _coverage.floors[layer].bounds
		for z in range(bounds.position.y, bounds.end.y):
			for x in range(bounds.position.x, bounds.end.x):
				_add_upper(Vector2i(x, z), layer)


func _add_upper(tile: Vector2i, layer: int) -> void:
	var upper := _coverage.floors[layer]
	var cell := Cell.at(tile, layer)
	var point: int = get_point_count() if _free_ids.is_empty() else _free_ids.pop_back()
	_upper[cell] = point
	_point_layers[point] = layer
	add_point(point, Vector2(tile))
	# Each raised rectangle is continuous. Add only links to earlier cells
	# in row-major order. No diagonal may cross a surface boundary.
	var left := cell - Vector3i(1, 0, 0)
	var up := cell - Vector3i(0, 1, 0)
	if _upper.has(left):
		connect_points(point, _upper[left])
	if _upper.has(up):
		connect_points(point, _upper[up])
		if _upper.has(left):
			connect_points(point, _upper[up - Vector3i(1, 0, 0)])
			connect_points(_upper[up], _upper[left])
	if upper.joins.has(tile):
		var landing := upper.joins[tile]
		if _ids.has(landing):
			connect_points(point, _ids[landing])


func _remove_upper(tile: Vector2i, layer: int) -> void:
	var cell := Cell.at(tile, layer)
	if _upper.has(cell):
		var point := _upper[cell]
		_upper.erase(cell)
		_point_layers.erase(point)
		remove_point(point)
		_free_ids.append(point)


func _id(cell: Vector3i) -> int:
	return _ids.get(Cell.tile(cell), -1) if cell.z == 0 else _upper.get(cell, -1)


func _cell(point: int) -> Vector3i:
	return Cell.at(Vector2i(get_point_position(point)), _point_layers.get(point, 0))


func _add_cell(cell: Vector2i) -> void:
	if _fixed.has(cell):
		return
	var point: int = get_point_count() if _free_ids.is_empty() else _free_ids.pop_back()
	_ids[cell] = point
	add_point(point, Vector2(cell))
	if _solids.has(cell):
		set_point_disabled(point)


func _remove_cell(cell: Vector2i) -> void:
	if _ids.has(cell):
		var point := _ids[cell]
		_ids.erase(cell)
		remove_point(point)
		_free_ids.append(point)


func region_bounds(id: StringName) -> Rect2i:
	return _coverage.by_id.get(id, Rect2i())


func is_region_loaded(id: StringName) -> bool:
	return _loaded.has(id)


# WorldSimulation owns residency changes and checks for active users first.
func _attach_region(id: StringName) -> void:
	_add_points(id)
	var rect := _coverage.by_id[id]
	# Each 2x2 square touching this region has its top left corner here.
	# Only rebuild cardinal links with at least one newly added endpoint.
	for x in range(rect.position.x - 1, rect.end.x):
		for z in range(rect.position.y - 1, rect.end.y):
			var cell := Vector2i(x, z)
			if not _ids.has(cell):
				continue
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var neighbor := cell + step
				if not _ids.has(neighbor) or not (rect.has_point(cell) or rect.has_point(neighbor)):
					continue
				if _gates.has(cell + neighbor) or _plain_side(cell, neighbor):
					connect_points(_ids[cell], _ids[neighbor])
			_link_diagonals(cell)
	_update_masks()
	_invalidate(rect)


func _detach_region(id: StringName, staged := false) -> void:
	_loaded.erase(id)
	var rect := _coverage.by_id[id]
	if staged:
		_begin_batch(id)
		# Removing the rim severs every link to a surviving neighbor.
		for x in range(rect.position.x, rect.end.x):
			_remove_cell(Vector2i(x, rect.position.y))
			_remove_cell(Vector2i(x, rect.end.y - 1))
		for z in range(rect.position.y + 1, rect.end.y - 1):
			_remove_cell(Vector2i(rect.position.x, z))
			_remove_cell(Vector2i(rect.end.x - 1, z))
	else:
		for x in range(rect.position.x, rect.end.x):
			for z in range(rect.position.y, rect.end.y):
				_remove_cell(Vector2i(x, z))
		for layer: int in _coverage.layers.get(id, []):
			var bounds := _coverage.floors[layer].bounds
			for z in range(bounds.position.y, bounds.end.y):
				for x in range(bounds.position.x, bounds.end.x):
					_remove_upper(Vector2i(x, z), layer)
	# remove_point disconnects all incident links. At each corner a diagonal
	# between surviving neighbors can also depend on a removed flank.
	for dx: int in [-1, 1]:
		for dy: int in [-1, 1]:
			var corner := Vector2i(rect.position.x if dx < 0 else rect.end.x - 1,
				rect.position.y if dy < 0 else rect.end.y - 1)
			var a := corner + Vector2i(dx, 0)
			var b := corner + Vector2i(0, dy)
			if _ids.has(a) and _ids.has(b) and are_points_connected(_ids[a], _ids[b]):
				disconnect_points(_ids[a], _ids[b])
	_update_masks()
	_invalidate(rect)


func _begin_batch(id: StringName) -> void:
	_staging = _coverage.by_id[id]
	_batch_layers = _coverage.layers.get(id, [])
	_batch_index = 0
	_cursor = 0


func _stage_solids(cells: Dictionary) -> void:
	for tile: Vector2i in cells:
		if cells[tile]:
			_solids[tile] = 1  # WorldSimulation owns the overlap counts.


func _stage_door(door: Door) -> void:
	doors[door.tile] = door
	door.topology_changed.connect(_refresh.bind(door.tile))
	for approach in door.approaches:
		_register_gate(door, approach)
	# Two adjacent thresholds can be registered in either order.
	if not door.is_edge:
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if door.tile + side not in door.approaches:
				_gates.erase(door.tile * 2 + side)


func _step_batch(adding: bool, limit: int) -> bool:
	# Stage the base first, then each additional floor. All links to the
	# outside remain cut until every cell in the region is ready.
	while limit > 0:
		var layer: int = 0 if _batch_index == 0 else _batch_layers[_batch_index - 1]
		var rect := _staging if layer == 0 else _coverage.floors[layer].bounds
		var count := mini(limit, rect.get_area() - _cursor)
		_stage_tiles(adding, layer, rect, _cursor + count)
		limit -= count
		if _cursor < rect.get_area():
			return false
		if _batch_index == _batch_layers.size():
			return true
		_batch_index += 1
		_cursor = 0
	return false


func _stage_tiles(adding: bool, layer: int, rect: Rect2i, stop: int) -> void:
	while _cursor < stop:
		@warning_ignore("integer_division")
		var cell := rect.position + Vector2i(_cursor % rect.size.x, _cursor / rect.size.x)
		_cursor += 1
		if layer != 0:
			if adding:
				_add_upper(cell, layer)
			else:
				_remove_upper(cell, layer)
			continue
		if not adding:
			_remove_cell(cell)
			continue
		_add_cell(cell)
		if not _ids.has(cell):
			continue
		if cell.x > _staging.position.x:
			_join(cell, cell + Vector2i.LEFT)
		if cell.y > _staging.position.y:
			_join(cell, cell + Vector2i.UP)
			if cell.x > _staging.position.x:
				_link_diagonals(cell - Vector2i.ONE, true)


func _join(a: Vector2i, b: Vector2i) -> void:
	if _ids.has(a) and _ids.has(b) and (_gates.has(a + b) or _plain_side(a, b)):
		connect_points(_ids[a], _ids[b])


func _finish_batch(id: StringName, adding: bool) -> void:
	var rect := _staging
	_staging = Rect2i()
	_batch_layers = []
	if not adding:
		return
	_loaded[id] = true
	# Publish only the border. Internal links are already complete.
	for x in range(rect.position.x - 1, rect.end.x):
		for z: int in [rect.position.y - 1, rect.end.y - 1]:
			var top := Vector2i(x, z)
			if x >= rect.position.x:
				_join(top, top + Vector2i.DOWN)
			_link_diagonals(top)
	for z in range(rect.position.y, rect.end.y):
		for x: int in [rect.position.x - 1, rect.end.x - 1]:
			var left := Vector2i(x, z)
			_join(left, left + Vector2i.RIGHT)
			if z < rect.end.y - 1:
				_link_diagonals(left)
	_update_masks()
	_invalidate(rect)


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


func _link_diagonals(cell: Vector2i, internal := false) -> void:
	# All four sides must be ordinary floor. A gate is always crossed head-on.
	# Swing and lock masks apply later, so a temporary pose cannot erase links.
	var right := cell + Vector2i.RIGHT
	var down := cell + Vector2i.DOWN
	var corner := cell + Vector2i.ONE
	if (_open(cell) and _open(right) and _open(down) and _open(corner)
			and (internal or not _staging.has_area() or not _staging.intersects(Rect2i(cell, Vector2i(2, 2))))
			and _plain_side(cell, right) and _plain_side(cell, down)
			and _plain_side(right, corner) and _plain_side(down, corner)):
		connect_points(_ids[cell], _ids[corner])
		connect_points(_ids[right], _ids[down])


func _restore_corners(tile: Vector2i) -> void:
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		var cell := tile - offset
		_link_diagonals(cell, _staging.encloses(Rect2i(cell, Vector2i(2, 2))))


func clear_solid(tile: Vector2i) -> void:
	_solids.erase(tile)
	if not _ids.has(tile) or not is_point_disabled(_ids[tile]):
		return
	set_point_disabled(_ids[tile], false)
	_restore_corners(tile)
	if is_loaded(tile):
		_invalidate(Rect2i(tile, Vector2i.ONE))


func remove_door(door: Door) -> void:
	var tile := door.tile
	if doors.get(tile) != door:
		return
	door.topology_changed.disconnect(_refresh.bind(tile))
	doors.erase(tile)
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var neighbor := tile + step
		_gates.erase(tile + neighbor)
		# The remaining gate may have been blocked by the removed threshold.
		var adjacent: Door = doors.get(neighbor)
		if adjacent and tile in adjacent.approaches:
			_register_gate(adjacent, tile)
		if not _ids.has(tile) or not _ids.has(neighbor) or _staging.has_point(tile) != _staging.has_point(neighbor):
			continue
		if _gates.has(tile + neighbor) or _plain_side(tile, neighbor):
			connect_points(_ids[tile], _ids[neighbor])
		elif are_points_connected(_ids[tile], _ids[neighbor]):
			disconnect_points(_ids[tile], _ids[neighbor])
	_restore_corners(tile)
	_refresh(tile)


func contains(cell: Vector2i) -> bool:
	return _coverage.has_point(cell)


func is_loaded(cell: Vector2i, layer := 0) -> bool:
	return _loaded.has(_coverage.at(cell)) and (layer == 0 or _coverage.on_layer(cell, layer))


func is_target_loaded(target: Interactable) -> bool:
	if _loaded.size() == _coverage.by_id.size():
		return true  # Registered targets already passed footprint validation.
	# A spanning target remains usable from either resident side. A placement
	# anchor can be a hole and does not establish ownership on its own.
	for cell in target.footprint_cells():
		if is_loaded(cell, target.layer):
			return true
	return false


func tile_state(cell: Vector2i) -> TileState:
	var region := _coverage.at(cell)
	if region.is_empty():
		return TileState.OUTSIDE
	if not is_region_loaded(region):
		return TileState.UNLOADED
	return TileState.OPEN if has_floor(cell) else TileState.BLOCKED


func has_floor(cell: Vector2i, layer := 0) -> bool:
	if _staging.has_point(cell):
		return false
	return _open(cell) if layer == 0 else _upper.has(Cell.at(cell, layer))


func _available(cell: Vector3i) -> bool:
	return has_floor(Cell.tile(cell), cell.z)


func gate_between(a: Vector3i, b: Vector3i) -> Door:
	return gate(Cell.tile(a), Cell.tile(b)) if a.z == 0 and b.z == 0 else null


func _open(cell: Vector2i) -> bool:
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
		# Physical obstructions block both directions. An unusable inside
		# approach can still be entered from outside in the same search.
		mask[Vector2i(_ids[a], _ids[b])] = true
		mask[Vector2i(_ids[b], _ids[a])] = true


func _block_leaf(mask: Dictionary, door: Door) -> void:
	var a := door.tile
	var b := a + Vector2i(-door.facing.y, door.facing.x)
	_block(mask, a, b)
	_block(mask, a, b - door.facing)
	_block(mask, b, a - door.facing)


func _update_masks() -> void:
	_locks.clear()
	_panels.clear()
	_project_swings = false
	for cell in doors:
		if not _ids.has(cell) or _staging.has_point(cell):
			continue
		var door := doors[cell]
		if door.locked:
			for approach in door.approaches:
				_block(_locks, cell, approach)
		if door.is_edge and (door.is_open or door.progress > 0.0):
			_block_leaf(_panels, door)
		if door.is_edge and not door.locked and not door.is_open:
			_project_swings = true


func _refresh(tile: Vector2i) -> void:
	if not is_loaded(tile):
		return
	_update_masks()
	_invalidate(Rect2i(tile, Vector2i.ONE))


func _invalidate(rect: Rect2i) -> void:
	_regions.clear()
	_unlocked_regions.clear()
	_detours.clear()
	_bridges.clear()
	_changes[revision % CHANGE_HISTORY] = rect
	revision += 1


func _octile(a: Vector2i, b: Vector2i) -> float:
	var d := (a - b).abs()
	return maxi(d.x, d.y) + (DIAGONAL - 1.0) * mini(d.x, d.y)


func affects_route(since: int, start: Vector2i, goals: Array[Vector2i], remaining: float) -> bool:
	if revision - since > CHANGE_HISTORY:
		return true  # A burst overwrote some changes. Recheck once at this center.
	# A changed link either touches the tile or cuts its corner. Replacing
	# that diagonal with two cardinal steps adds at most 2 - sqrt(2).
	# Even a newly available shortcut must fit this budget without walls.
	var budget := remaining + (2.0 - DIAGONAL)
	for index in range(since, revision):
		var rect := _changes[index % CHANGE_HISTORY]
		var last := rect.end - Vector2i.ONE
		# Distances to the closest points bound any path via the rectangle.
		var approach := _octile(start, start.clamp(rect.position, last))
		for goal in goals:
			var via := approach + _octile(goal, goal.clamp(rect.position, last))
			if via <= budget or is_equal_approx(via, budget):
				return true
	return false


func has_locks() -> bool:
	return not _locks.is_empty()


func connected(a: Vector2i, b: Vector2i) -> bool:
	return linked(Cell.at(a), Cell.at(b))


func linked(a: Vector3i, b: Vector3i) -> bool:
	if not _available(a) or not _available(b):
		return false
	var from_id := _id(a)
	var to_id := _id(b)
	return are_points_connected(from_id, to_id) and not _blocked(_link(from_id, to_id), false)


# The leaf itself is a target from either operating side. A lock blocks
# traversal through the doorway, never an attack against that same door.
func reaches_door(cell: Vector2i, door: Door) -> bool:
	if doors.get(door.tile) != door or cell not in door.approaches or not has_floor(cell):
		return false
	if cell == door.tile:
		return door.is_edge
	return has_floor(door.tile) and _gates.has(cell + door.tile) \
		and not _panels.has(_link(_ids[cell], _ids[door.tile]))


# Contact uses the same sides, gates and leaf masks as a step, but a solid
# target may occupy its own endpoint. Neither diagonal flank gets that waiver.
func melee_link(a: Vector2i, b: Vector2i, layer: int, solid: bool) -> bool:
	var offset := b - a
	if offset.length_squared() not in [1, 2] or not has_floor(a, layer) or not is_loaded(b, layer):
		return false
	var start := Cell.at(a, layer)
	var end := Cell.at(b, layer)
	if not solid or layer != 0 or has_floor(b):
		var door := gate_between(start, end)
		return (not door or (door.is_open and not door.swinging())) and linked(start, end)
	if not _ids.has(b) or _blocked(_link(_ids[a], _ids[b]), false):
		return false
	if offset.length_squared() == 1:
		return _plain_side(a, b)
	var left := Vector2i(a.x, b.y)
	var right := Vector2i(b.x, a.y)
	return has_floor(left) and has_floor(right) and _plain_side(a, left) and _plain_side(a, right) \
		and _plain_side(left, b) and _plain_side(right, b)


# A drop may spread over open links, without operating doors or changing floors.
func open_neighbors(cell: Vector3i) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for neighbor in get_point_connections(_id(cell)):
		var next := _cell(neighbor)
		if next.z != cell.z or not linked(cell, next):
			continue
		var door := gate_between(cell, next)
		if not door or door.is_open:
			result.append(next)
	return result


func _blocked(link: Vector2i, through_locks: bool) -> bool:
	return _panels.has(link) or (not through_locks and _locks.has(link))


func reachable(start: Vector2i, footprint: ActorOccupancy.Footprint = null) -> Dictionary[Vector2i, bool]:
	var tiles: Dictionary[Vector2i, bool] = {}
	for cell in reachable_cells(Cell.at(start), footprint):
		if cell.z == 0:
			tiles[Cell.tile(cell)] = true
	return tiles


func reachable_cells(start: Vector3i, footprint: ActorOccupancy.Footprint = null) -> Dictionary[Vector3i, bool]:
	if not _available(start):
		return {}
	var id := _id(start)
	if footprint and not footprint.active():
		footprint = null
	if footprint or _project_swings:
		# Both actor reservations and future door swings can split the
		# physical region. Only this command can use these fallback tiles.
		var cells: Dictionary[Vector3i, bool] = {}
		_map_region(id, false, -1, footprint, cells, _project_swings)
		return cells
	_map_region(id, false)
	return _regions[id]


# Only complete components can rule out a route. A split even with locks
# ignored also rules out every stricter route.
func known_separate(start: Vector3i, goal: Vector3i, through_locks := false) -> bool:
	var a := _id(start)
	var b := _id(goal)
	if a < 0 or b < 0:
		return true
	return (not through_locks and not is_same(_regions.get(a), _regions.get(b))) \
		or not is_same(_unlocked_regions.get(a), _unlocked_regions.get(b))


# Start on both sides of a blocked crossing so we finish the smaller
# component first, whether entering or leaving a room. A single seed
# requests its complete region. An actor probe only rules out short splits.
func _map_region(seed: int, through_locks: bool, other := -1, footprint: ActorOccupancy.Footprint = null,
		cells: Dictionary[Vector3i, bool] = {}, project := false) -> bool:
	var regions := _unlocked_regions if through_locks else _regions
	var shared := not footprint and not project
	if shared and regions.has(seed):
		return is_same(regions[seed], regions.get(other))
	var probing := footprint != null and other >= 0
	var pending: Array[Door] = []
	var panels := _panels.duplicate() if project else _panels
	var masked := not _panels.is_empty() or (not through_locks and has_locks())
	var queues: Array[Array] = [[seed]]
	var owner := PackedByteArray()
	owner.resize(get_point_count() + _free_ids.size()) # Zero means unvisited.
	owner[seed] = 1
	if other >= 0:
		queues.append([other])
		owner[other] = 2
	var head := 0
	while true:
		for side in queues.size():
			var queue := queues[side]
			# Explore the current floor before swinging a leaf across it.
			# A threshold already reached from inside needs no projection.
			while head == queue.size() and not pending.is_empty():
				var entry: Door = pending.pop_back()
				var threshold := _ids[entry.tile]
				if owner[threshold] == 0:
					_block_leaf(panels, entry)
					masked = true
					owner[threshold] = 1
					queue.append(threshold)
			if head == queue.size():
				if probing:
					return false
				# Only physical components are safe to share across walkers.
				for id: int in queue:
					cells[_cell(id)] = true
					if shared:
						regions[id] = cells
				cells.make_read_only()
				return false
			if probing and head == ACTOR_PROBE_LIMIT:
				return true
			var current: int = queue[head]
			var unusable_exit := -1
			if project and not _point_layers.has(current):
				# A blocked inside operator only prevents leaving the house.
				var door: Door = doors.get(Vector2i(get_point_position(current)))
				if door and door.is_edge and not door.is_open \
						and _blocked_operator(door, _cell(seed), panels, footprint):
					unusable_exit = _ids.get(door.approaches[0], -1)
			for next in get_point_connections(current):
				if owner[next] == side + 1 or next == unusable_exit or is_point_disabled(next):
					continue
				if masked:
					var link := _link(current, next)
					if panels.has(link) or (not through_locks and _locks.has(link)):
						continue
				if footprint and _step_blocked(footprint, current, next):
					continue
				if project and not _point_layers.has(next):
					var entry: Door = doors.get(Vector2i(get_point_position(next)))
					if entry and entry.is_edge and not entry.is_open and _ids.get(entry.approaches[0]) == current:
						pending.append(entry)
						continue
				if owner[next] != 0:
					return true
				owner[next] = side + 1
				queue.append(next)
		head += 1
	return false


func _step_blocked(footprint: ActorOccupancy.Footprint, from_id: int, to_id: int) -> bool:
	return footprint.blocks_step(_cell(from_id), _cell(to_id))


func _filter_neighbor(from_id: int, to_id: int) -> bool:
	return _query.has(Vector2i(from_id, to_id)) or (_query_actor and _step_blocked(_query_actor, from_id, to_id))


func _route(start: Vector3i, goal: Vector3i, mask: Dictionary[Vector2i, bool], through_locks: bool,
		footprint: ActorOccupancy.Footprint) -> Array[Vector3i]:
	var route: Array[Vector3i] = []
	if not _available(start) or not _available(goal):
		return route
	if footprint and start != goal and footprint.blocked(goal):
		return route
	if known_separate(start, goal, through_locks):
		return route
	var a := _id(start)
	var b := _id(goal)
	var regions := _unlocked_regions if through_locks else _regions

	# A shortest native path is also optimal under the restrictions if it
	# crosses none of them. A distant lock should not filter every neighbor.
	var ids := get_id_path(a, b)
	if ids.is_empty():
		_map_region(a, has_locks(), b)
		return route
	if not mask.is_empty() or footprint:
		for i in range(1, ids.size()):
			var link := Vector2i(ids[i - 1], ids[i])
			if not mask.has(link) and not (footprint and _step_blocked(footprint, link.x, link.y)):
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
			# Avoid a filtered search across the entire exterior when an
			# actor seals a small room. Never cache a temporary split.
			if footprint and not _map_region(a, through_locks, b, footprint):
				return route
			_query = mask
			_query_actor = footprint
			neighbor_filter_enabled = true
			ids = get_id_path(a, b)
			neighbor_filter_enabled = false
			_query_actor = null
			if footprint and ids.is_empty():
				# A filtered search already exhausted its component. Let the
				# walker switch to one flood instead of repeating it per goal.
				footprint.exhausted = true
			# With several locks, the first probe can finish a middle room
			# without identifying either endpoint. Resolve that ambiguity
			# under actual links only, independent of the query mask.
			if ids.is_empty() and _blocked(link, through_locks) and not regions.has(a):
				_map_region(a, through_locks, b)
			break
	for id in ids:
		route.append(_cell(id))
	return route


func _blocked_operator(door: Door, start: Vector3i, mask: Dictionary[Vector2i, bool],
		footprint: ActorOccupancy.Footprint) -> bool:
	var rear := door.tile - door.facing
	if not has_floor(rear):
		return true
	# After moving clear, the actor needs to reenter the threshold.
	if footprint and (footprint.blocked(Cell.at(door.tile)) or (start != Cell.at(rear) and footprint.blocked(Cell.at(rear)))):
		return true
	var step := Vector2i(_ids[rear], _ids[door.tile])
	return not are_points_connected(step.x, step.y) or mask.has(step)


func _blocked_exit(route: Array[Vector3i], mask: Dictionary[Vector2i, bool],
		opened: Dictionary, approaching: bool, footprint: ActorOccupancy.Footprint) -> Door:
	# Check the whole leg before an earlier swing can cut off a bypass.
	for i in range(1, route.size()):
		var door := gate_between(route[i - 1], route[i])
		if not door:
			continue
		if door.locked:
			break
		if not door.is_edge or door.is_open or opened.has(door) or route[i] == Cell.at(door.tile):
			continue
		var rear := door.tile - door.facing
		# An operator leg is appended as-is. Any intervening outward
		# crossing must already include the step that triggers its swing.
		if approaching and (i < 2 or route[i - 2] != Cell.at(rear)):
			return door
		if _blocked_operator(door, route[0], mask, footprint):
			return door
	return null


func _leg(start: Vector3i, goal: Vector3i, mask: Dictionary[Vector2i, bool],
		through_locks: bool, opened: Dictionary, footprint: ActorOccupancy.Footprint,
		physical_only := false, approaching := false) -> Array[Vector3i]:
	var route := _route(start, goal, mask, through_locks, footprint)
	var blocked := _blocked_exit(route, mask, opened, approaching, footprint)
	if not blocked:
		return route
	# Each retry excludes one new direction. Restrictions on the walk to
	# an operator must not carry over once that door has opened.
	var restricted := mask.duplicate()
	while blocked:
		var outward := Vector2i(_ids[blocked.tile], _ids[blocked.approaches[0]])
		if physical_only and _bridges.has(outward):
			return []
		restricted[outward] = true
		route = _route(start, goal, restricted, through_locks, footprint)
		# Only a single exclusion from the original physical route proves
		# this crossing has no bypass in the shared graph.
		if physical_only and not footprint and route.is_empty():
			_bridges[outward] = true
		physical_only = false
		blocked = _blocked_exit(route, restricted, opened, approaching, footprint)
	return route


# Ground endpoints, projected onto X/Z for existing planar callers.
func path(start: Vector2i, goal: Vector2i, operating: Door = null, through_locks := false,
		footprint: ActorOccupancy.Footprint = null) -> Array[Vector2i]:
	return Cell.tiles(path_cells(Cell.at(start), Cell.at(goal), operating, through_locks, footprint))


func path_cells(start: Vector3i, goal: Vector3i, operating: Door = null, through_locks := false,
		footprint: ActorOccupancy.Footprint = null) -> Array[Vector3i]:
	if footprint and not footprint.active():
		footprint = null
	through_locks = through_locks and has_locks()
	var mask := _panels.duplicate()
	if not through_locks:
		mask.merge(_locks)
	if operating and operating.is_edge:
		_block(mask, operating.tile, operating.approaches[0])

	# Project a swing only after reaching its operator. Search the remaining
	# distance again for each door, keeping earlier panels in their open poses.
	var result: Array[Vector3i] = []
	var opened := {}
	var physical_only := not through_locks and not operating
	var route := _leg(start, goal, mask, through_locks, opened, footprint, physical_only)
	while not route.is_empty():
		var crossing := false
		for i in range(1, route.size()):
			var door := gate_between(route[i - 1], route[i])
			if not door:
				continue
			if door.locked:
				break
			if not door.is_edge or door.is_open or opened.has(door):
				continue
			if route[i] == Cell.at(door.tile):
				result.append_array(route.slice(0, i))
			else:
				# Never cross this door to reach its own operator. On failure,
				# keep that direction excluded and retry only the unplanned leg.
				var outward := Vector2i(_ids[door.tile], _ids[door.approaches[0]])
				mask[outward] = true
				var clear := _leg(route[0], Cell.at(door.tile - door.facing), mask, through_locks, opened, footprint, false, true)
				if clear.is_empty():
					route = _leg(route[0], goal, mask, through_locks, opened, footprint)
					crossing = true
					break
				mask.erase(outward)
				result.append_array(clear)
				result.append(Cell.at(door.tile))
				# Facing edge doors swing on both sides of the same crossing.
				var incoming: Door = doors.get(Cell.tile(route[i]))
				if incoming and incoming.is_edge and incoming.approaches[0] == door.tile:
					opened[incoming] = true
					_block_leaf(mask, incoming)
			opened[door] = true
			_block_leaf(mask, door)
			route = _leg(route[i], goal, mask, through_locks, opened, footprint)
			crossing = true
			break
		if not crossing:
			result.append_array(route)
			return result
	return []
