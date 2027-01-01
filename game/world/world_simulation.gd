extends RefCounted
## One map instance. Walkable surfaces share a clock and a navigation graph.

const Location := preload("res://game/world/world_location.gd")
const Door := preload("res://game/world/door.gd")
const Passage := preload("res://game/world/passage.gd")
const Interactable := preload("res://game/world/interactable.gd")
const InteractionController := preload("res://game/world/interaction_controller.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const Region := preload("res://game/world/map_region.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const ActorOccupancy := preload("res://game/world/actor_occupancy.gd")
const WorldPick := preload("res://game/world/world_pick.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Cell := preload("res://game/world/nav_cell.gd")
const Mobile := preload("res://game/combat/melee_target.gd")
const PracticeTarget := preload("res://game/combat/practice_target.gd")
const NO_ACTORS: Array[InteractionController] = []

signal region_detached(rect: Rect2i)
signal ground_spawned(target: GroundItem)

var grid: GridGraph
var surface: Location.Surface:
	get: return _surface
var _surface: Location.Surface
var surfaces: Location.Surfaces
var placement_error := ""
var _actors: Dictionary[InteractionController, bool] = {}
var _mobiles: Dictionary[InteractionController, Mobile] = {}
var _closed := false
var _busy := false
var _occupancy := ActorOccupancy.new()
var _stationary: Dictionary[Interactable, ActorOccupancy.Footprint] = {}
var _tick_order: Array[InteractionController] = NO_ACTORS
# Retain the exact context tiles and blockers indexed at registration.
var _targets: Dictionary[Interactable, Dictionary] = {}
var _active: Dictionary[Interactable, bool] = {}
var _at: Dictionary[Vector2i, Array] = {}
var _ground: Dictionary[Vector3i, GroundItem] = {}
var _solids: Dictionary[Vector2i, int] = {}
var _resident: Dictionary = {}
var _coverage: Region.Index
var _batch_id: StringName
var _adding := false


func _init(cells: Dictionary = {}, doors: Dictionary[Vector2i, Door] = {}, walls: Dictionary = {},
		targets: Array[Interactable] = [], bounds := GridGraph.BOUNDS,
		scope := Location.Surface.new(&"standalone", Location.fresh_instance_id(), &"ground"),
		coverage: Region.Index = null, resident: Array = [], floors: Location.Surfaces = null,
		staged_capacity := 0) -> void:
	if not scope or not scope.is_valid():
		placement_error = "A simulation needs map, instance and surface IDs."
		return
	_surface = scope
	if not coverage:
		coverage = Region.Index.new(bounds)
	_coverage = coverage
	surfaces = floors if floors else Location.Surfaces.new(scope, coverage.floors)
	var passages: Dictionary[Vector2i, Door] = {}
	for tile in doors:
		var door := doors[tile]
		if tile != door.tile:
			placement_error = "Door at %s is indexed at %s." % [door.tile, tile]
			continue
		if _register(door, coverage):
			door.occupied = _occupancy.occupied
			passages[tile] = door
	for target in targets:
		_register(target, coverage)
	for id in resident:
		_resident[id] = true
	grid = GridGraph.new(cells, passages, walls, _solids, bounds, coverage, resident, staged_capacity)


func _register(target: Interactable, coverage: Region.Index) -> bool:
	if _targets.has(target):
		return false
	if target.facing.length_squared() != 1 or not coverage.has_point(target.tile):
		placement_error = "%s needs an in-bounds anchor and cardinal facing, got %s facing %s." % [
			target.title, target.tile, target.facing]
		return false
	var cells := target.footprint_cells()
	for tile in cells:
		if not coverage.has_point(tile):
			placement_error = "%s at %s covers %s outside the map." % [target.title, target.tile, tile]
			return false
	# An edge door also offers actions on the other side of the boundary.
	for tile in target.extra_context_cells():
		if not cells.has(tile) and coverage.has_point(tile):
			if cells.is_read_only():
				cells = cells.duplicate()
			cells[tile] = false
	cells.make_read_only()
	_targets[target] = cells
	if target is PracticeTarget:
		# A stationary NPC occupies its cell only while its region is
		# resident. It does not own a route that would pin the region.
		_stationary[target] = _occupancy.place(target.tile, target.layer)
	if target is GroundItem:
		if not coverage.on_layer(target.tile, target.layer) or _ground.has(target.cell):
			_targets.erase(target)
			placement_error = "Invalid or occupied ground slot at %s." % target.cell
			return false
		_ground[target.cell] = target
		target.state_changed.connect(_check_ground, CONNECT_APPEND_SOURCE_OBJECT)
		return true
	for tile in cells:
		if cells[tile]:
			_solids[tile] = _solids.get(tile, 0) + 1
		if not _at.has(tile):
			_at[tile] = []
		_at[tile].append(target)
	target.actions_changed.connect(_wake, CONNECT_APPEND_SOURCE_OBJECT)
	_wake(target)
	return true


func _wake(target: Interactable) -> void:
	_active[target] = true


func _check_ground(target: GroundItem) -> void:
	if not target.contents.used() and not _retiring_tile(target.tile):
		remove_target(target)


# A player drops one stack. A loot source supplies up to eight stacks in
# inventory slot format. A rejected placement leaves the source untouched.
func _place_stack(item: StringName, quantity: int, origin: Location) -> bool:
	return _place_slot([item, quantity], origin)


func _place_slot(slot: Array, origin: Location) -> bool:
	return _spawn_ground(origin, [slot]) != null


func spawn_loot(origin: Location, slots: Array) -> GroundItem:
	if slots.size() > GroundItem.BAG_SLOTS:
		return null
	var bag := slots.duplicate(true)
	bag.resize(GroundItem.BAG_SLOTS)
	return _spawn_ground(origin, bag)


func _spawn_ground(origin: Location, slots: Array) -> GroundItem:
	var layer := surfaces.layer_for(origin, true)
	if _closed or layer < 0 or not grid or not grid.has_floor(origin.tile, layer) \
			or not Inventory.valid_slots(slots, slots.size()) or slots.count(null) == slots.size():
		return null
	var cell := _nearest_slot(Cell.at(origin.tile, layer))
	if cell == Vector3i.MAX:
		return null
	var data := GroundItem.Entry.new(origin.surface.surface_id, Cell.tile(cell), slots)
	var target := GroundItem.new(data, layer)
	if not _register(target, _coverage):
		return null
	ground_spawned.emit(target)
	return target


# Dijkstra over open links, stopping at the first free slot. Keep negative
# costs sorted so popping the shortest route doesn't shift the whole frontier.
func _nearest_slot(start: Vector3i) -> Vector3i:
	var frontier: Array[Vector3i] = [start]
	var costs: Array[float] = [0.0]
	var shortest: Dictionary[Vector3i, float] = {start: 0.0}
	while not frontier.is_empty():
		var cell: Vector3i = frontier.pop_back()
		var distance: float = -costs.pop_back()
		if distance > shortest[cell]:
			continue
		var door: Door = grid.doors.get(Cell.tile(cell)) if cell.z == 0 else null
		if not _ground.has(cell) and (not door or door.is_edge):
			return cell
		for next in grid.open_neighbors(cell):
			var cost := distance + cell.distance_to(next)
			if cost >= shortest.get(next, INF):
				continue
			shortest[next] = cost
			var index := costs.bsearch(-cost)
			costs.insert(index, -cost)
			frontier.insert(index, next)
	return Vector3i.MAX


func _actor_snapshot() -> Array[InteractionController]:
	if _tick_order.is_empty() and not _actors.is_empty():
		_tick_order = _actors.keys()
	return _tick_order


# Navigation residency is local to this simulation. Detaching preserves
# registered objects, their current state, and their observers.
func attach_region(id: StringName) -> bool:
	if not _batch_id.is_empty() or (not _resident.is_empty() and not _resident.has(id)):
		return false
	if _busy or _closed or not grid or grid.is_region_loaded(id) or not grid.region_bounds(id).has_area():
		return false
	grid._attach_region(id)
	return true


func detach_region(id: StringName) -> bool:
	return _detach(id, false)


func _detach(id: StringName, staged: bool) -> bool:
	if _busy or _closed or not grid or not _batch_id.is_empty() or not grid.is_region_loaded(id):
		return false
	var rect := grid.region_bounds(id)
	_busy = true
	for actor in _actor_snapshot():
		if actor.uses_region(rect):
			_busy = false
			return false
	if staged:
		_batch_id = id
		_adding = false
		_resident.erase(id)
	grid._detach_region(id, staged)
	region_detached.emit(rect)
	_busy = false
	return true


func _begin_stream(id: StringName, adding: bool) -> bool:
	if _busy or _closed or not grid or not _batch_id.is_empty() or not grid.region_bounds(id).has_area():
		return false
	if not adding and grid.is_region_loaded(id):
		return _detach(id, true)
	# A region can still own assets after a navigation-only detach.
	if _resident.has(id) == adding:
		return false
	_batch_id = id
	_adding = adding
	_resident.erase(id)
	grid._begin_batch(id)
	return true


func _stage_target(target: Interactable) -> void:
	if _register(target, _coverage):
		if target is Door:
			target.occupied = _occupancy.occupied
			grid._stage_door(target)
		else:
			grid._stage_solids(_targets[target])


func _step_stream(limit: int) -> bool:
	return grid._step_batch(_adding, limit)


func _retiring_tile(tile: Vector2i) -> bool:
	return not _adding and not _batch_id.is_empty() and _coverage.by_id[_batch_id].has_point(tile)


func _cancel_stream() -> void:
	_adding = false
	grid._begin_batch(_batch_id)


func _finish_stream() -> void:
	grid._finish_batch(_batch_id, _adding)
	if _adding:
		_resident[_batch_id] = true
	_batch_id = &""


func remove_target(target: Interactable) -> void:
	if target and target.removable:
		_unregister(target)


func _unregister(target: Interactable) -> void:
	if not _targets.has(target):
		return
	var cells := _targets[target]
	_targets.erase(target)
	if _stationary.has(target):
		_stationary[target].detach()
		_stationary.erase(target)
	if target is GroundItem:
		_ground.erase(target.cell)
		target.state_changed.disconnect(_check_ground)
		target.removed.emit()
		return
	target.actions_changed.disconnect(_wake)
	_active.erase(target)
	for tile: Vector2i in cells:
		_at[tile].erase(target)
		if _at[tile].is_empty():
			_at.erase(tile)
		if cells[tile]:
			_solids[tile] -= 1
			if _solids[tile] == 0:
				_solids.erase(tile)
				grid.clear_solid(tile)
	if target is Door:
		target.occupied = Callable()
		grid.remove_door(target)
	target.removed.emit()


func add_actor_at(start: Location, allow_overlap := false) -> InteractionController:
	var layer := surfaces.layer_for(start) if surfaces else -1
	if layer < 0:
		return null
	return _place_actor(start.tile, allow_overlap, layer)


func add_actor(start := Vector2i.ZERO, allow_overlap := false) -> InteractionController:
	return _place_actor(start, allow_overlap, 0)


func _place_actor(start: Vector2i, allow_overlap: bool, layer: int) -> InteractionController:
	if _closed or not grid or not grid.has_floor(start, layer) or (not allow_overlap and _occupancy.occupied(start, layer)):
		return null
	var actor := InteractionController.new(GridWalk.new(grid, start, _occupancy, layer), _targets, surface, surfaces)
	actor.place_drop = _place_slot
	_actors[actor] = true
	_tick_order = NO_ACTORS
	return actor


func bind_mobile(actor: InteractionController, proxy: Mobile) -> bool:
	if not has_actor(actor) or _mobiles.has(actor) or not proxy or proxy.damage_owner != actor.pools:
		return false
	proxy.relocate(actor.walk.tile, actor.walk.layer)
	if not _register(proxy, _coverage):
		return false
	_mobiles[actor] = proxy
	return true


func _sync_mobile(actor: InteractionController) -> void:
	var proxy := _mobiles[actor]
	var walk := actor.walk
	proxy.center = walk.position
	if not has_target(proxy) or (proxy.tile == walk.tile and proxy.layer == walk.layer):
		return
	_at[proxy.tile].erase(proxy)
	if _at[proxy.tile].is_empty():
		_at.erase(proxy.tile)
	proxy.relocate(walk.tile, walk.layer)
	proxy.center = walk.position
	var cells := proxy.footprint_cells()
	cells.make_read_only()
	_targets[proxy as Interactable] = cells
	_at.get_or_add(proxy.tile, []).append(proxy)


func remove_actor(actor: InteractionController) -> void:
	if not _actors.erase(actor):
		return
	if _mobiles.has(actor):
		_unregister(_mobiles[actor])
		_mobiles.erase(actor)
	_tick_order = NO_ACTORS
	actor._detach()


func shutdown() -> void:
	_closed = true
	for actor in _actor_snapshot():
		remove_actor(actor)
	for body in _stationary.values():
		body.detach()
	_stationary.clear()
	# Release the whole grid together instead of repairing it per removed target.
	for target in _targets:
		if target is GroundItem:
			target.state_changed.disconnect(_check_ground)
			continue
		target.actions_changed.disconnect(_wake)
		if target is Door:
			target.occupied = Callable()
	_targets.clear()
	_active.clear()
	_at.clear()
	_ground.clear()
	_solids.clear()
	grid = null


func has_actor(actor: InteractionController) -> bool:
	return _actors.has(actor)


func has_target(target: Interactable) -> bool:
	return _targets.has(target)


func pick_at(location: Location) -> WorldPick:
	var layer := surfaces.layer_for(location) if surfaces else -1
	if not grid or layer < 0 or not grid.is_loaded(location.tile, layer):
		return null
	if layer > 0:
		return WorldPick.new(surfaces.surface_at(layer), location.tile, grid.has_floor(location.tile, layer),
			_ground.get(Cell.at(location.tile, layer)))
	return pick(location.tile)


func pick(tile: Vector2i, hit: Interactable = null) -> WorldPick:
	if _closed or not grid:
		return null
	if hit:
		if not has_target(hit):
			return null
		if hit.layer != 0:
			return pick_at(surfaces.at(hit.layer, hit.tile)) if hit is GroundItem else null
		# An overhanging model can be hit beyond its owning region.
		# A released gate no longer redirects a stale mesh hit to its anchor.
		if hit.primary_action().is_empty():
			hit = null
		else:
			tile = hit.nearest_cell(tile)
		if not grid.is_loaded(tile):
			return null
	elif grid.tile_state(tile) == GridGraph.TileState.UNLOADED:
		return null
	var selection := WorldPick.new(surface, tile, grid.has_floor(tile), hit)
	var item := _ground.get(Cell.at(tile)) as GroundItem
	if item and item != hit:
		selection.targets.append(item)
		if not hit:
			selection.primary = item
	for candidate: Interactable in _at.get(tile, []):
		if not grid.is_target_loaded(candidate):
			continue
		if (candidate is Door or candidate is Passage) and candidate.primary_action().is_empty():
			continue
		if candidate != hit:
			selection.targets.append(candidate)
		if candidate.claims_floor():
			selection.ground = false
			if not hit:
				selection.primary = candidate
	return selection


func advance(delta: float) -> void:
	if _closed or _busy:
		return
	_busy = true
	# Signals can change membership during either phase. Keep this tick's
	# order stable while door checks see changes to occupancy immediately.
	var actors := _actor_snapshot()
	if not _active.is_empty():
		for target: Interactable in _active.keys():
			if not target.advance(delta):
				_active.erase(target)
	for actor in actors:
		actor.advance(delta)
	for actor in _mobiles:
		_sync_mobile(actor)
	for actor in actors:
		if has_actor(actor):
			actor.finish_mobile_action()
	# Contact sees every actor's committed cell, independent of turn order.
	for actor in actors:
		if has_actor(actor):
			actor.melee.advance(delta, actor.pools)
	_busy = false
