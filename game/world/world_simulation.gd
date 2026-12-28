extends RefCounted
## One walkable surface of one map instance. All spatial indexes are local to it.

const Location := preload("res://game/world/world_location.gd")
const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const InteractionController := preload("res://game/world/interaction_controller.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const ActorOccupancy := preload("res://game/world/actor_occupancy.gd")
const WorldPick := preload("res://game/world/world_pick.gd")
const NO_ACTORS: Array[InteractionController] = []

var grid: GridGraph
var surface: Location.Surface:
	get: return _surface
var _surface: Location.Surface
var placement_error := ""
var _actors: Dictionary[InteractionController, bool] = {}
var _closed := false
var _occupancy := ActorOccupancy.new()
var _tick_order: Array[InteractionController] = NO_ACTORS
# Retain the exact context tiles and blockers indexed at registration.
var _targets: Dictionary[Interactable, Dictionary] = {}
var _active: Dictionary[Interactable, bool] = {}
var _at: Dictionary[Vector2i, Array] = {}
var _solids: Dictionary[Vector2i, int] = {}


func _init(cells: Dictionary = {}, doors: Dictionary[Vector2i, Door] = {}, walls: Dictionary = {},
		targets: Array[Interactable] = [], bounds := GridGraph.BOUNDS,
		scope := Location.Surface.new(&"standalone", Location.fresh_instance_id(), &"ground")) -> void:
	if not scope or not scope.is_valid():
		placement_error = "A simulation needs map, instance and surface IDs."
		return
	_surface = scope
	var passages: Dictionary[Vector2i, Door] = {}
	for tile in doors:
		var door := doors[tile]
		if tile != door.tile:
			placement_error = "Door at %s is indexed at %s." % [door.tile, tile]
			continue
		if _register(door, bounds):
			door.occupied = _occupancy.occupied
			passages[tile] = door
	for target in targets:
		_register(target, bounds)
	grid = GridGraph.new(cells, passages, walls, _solids, bounds)


func _register(target: Interactable, bounds: Rect2i) -> bool:
	if _targets.has(target):
		return false
	if target.facing.length_squared() != 1 or not bounds.has_point(target.tile):
		placement_error = "%s needs an in-bounds anchor and cardinal facing, got %s facing %s." % [
			target.title, target.tile, target.facing]
		return false
	var cells := target.footprint_cells()
	for tile in cells:
		if not bounds.has_point(tile):
			placement_error = "%s at %s covers %s outside the map." % [target.title, target.tile, tile]
			return false
	# An edge door also offers actions on the other side of the boundary.
	for tile in target.extra_context_cells():
		if not cells.has(tile) and bounds.has_point(tile):
			if cells.is_read_only():
				cells = cells.duplicate()
			cells[tile] = false
	cells.make_read_only()
	_targets[target] = cells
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


func _actor_snapshot() -> Array[InteractionController]:
	if _tick_order.is_empty() and not _actors.is_empty():
		_tick_order = _actors.keys()
	return _tick_order


func remove_target(target: Interactable) -> void:
	if not _targets.has(target):
		return
	var cells := _targets[target]
	_targets.erase(target)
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
	if not surface or not surface.contains(start):
		return null
	return add_actor(start.tile, allow_overlap)


func add_actor(start := Vector2i.ZERO, allow_overlap := false) -> InteractionController:
	if _closed or not grid or not grid.bounds.has_point(start) or (not allow_overlap and _occupancy.occupied(start)):
		return null
	var actor := InteractionController.new(GridWalk.new(grid, start, _occupancy), _targets, surface)
	_actors[actor] = true
	_tick_order = NO_ACTORS
	return actor


func remove_actor(actor: InteractionController) -> void:
	if not _actors.erase(actor):
		return
	_tick_order = NO_ACTORS
	actor._detach()


func shutdown() -> void:
	_closed = true
	for actor in _actor_snapshot():
		remove_actor(actor)
	# Release the whole grid together instead of repairing it per removed target.
	for target in _targets:
		target.actions_changed.disconnect(_wake)
		if target is Door:
			target.occupied = Callable()
	_targets.clear()
	_active.clear()
	_at.clear()
	_solids.clear()
	grid = null


func has_actor(actor: InteractionController) -> bool:
	return _actors.has(actor)


func has_target(target: Interactable) -> bool:
	return _targets.has(target)


func pick_at(location: Location) -> WorldPick:
	if not grid or not surface.contains(location) or not grid.bounds.has_point(location.tile):
		return null
	return pick(location.tile)


func pick(tile: Vector2i, hit: Interactable = null) -> WorldPick:
	if _closed or not grid or (hit and not has_target(hit)):
		return null
	if hit:
		tile = hit.nearest_cell(tile)
		if hit.primary_action().is_empty():
			hit = null
	var selection := WorldPick.new(surface, tile, grid.has_floor(tile), hit)
	for candidate: Interactable in _at.get(tile, []):
		if candidate != hit:
			selection.targets.append(candidate)
		if candidate.claims_floor():
			selection.ground = false
			if not hit:
				selection.primary = candidate
	return selection


func advance(delta: float) -> void:
	if _closed:
		return
	# Signals can change membership during either phase. Keep this tick's
	# order stable while door checks see changes to occupancy immediately.
	var actors := _actor_snapshot()
	if not _active.is_empty():
		for target: Interactable in _active.keys():
			if not target.advance(delta):
				_active.erase(target)
	for actor in actors:
		actor.advance(delta)
