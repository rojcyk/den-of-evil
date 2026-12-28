extends RefCounted
## One fixed-step clock and one map shared by all actors. No scene dependencies.

const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const InteractionController := preload("res://game/world/interaction_controller.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const ActorOccupancy := preload("res://game/world/actor_occupancy.gd")
const WorldPick := preload("res://game/world/world_pick.gd")
const NO_ACTORS: Array[InteractionController] = []

var grid: GridGraph
var _actors: Dictionary[InteractionController, bool] = {}
var _occupancy := ActorOccupancy.new()
var _tick_order: Array[InteractionController] = NO_ACTORS
var _targets: Dictionary[Interactable, bool] = {}
var _active: Dictionary[Interactable, bool] = {}
var _at: Dictionary[Vector2i, Array] = {}
var _solids: Dictionary[Vector2i, int] = {}


func _init(cells: Dictionary = {}, doors: Dictionary[Vector2i, Door] = {}, walls: Dictionary = {},
		targets: Array[Interactable] = [], bounds := GridGraph.BOUNDS) -> void:
	for tile in doors:
		doors[tile].occupied = _occupancy.occupied
		_register(doors[tile])
	for target in targets:
		_register(target)
	grid = GridGraph.new(cells, doors, walls, _solids, bounds)


func _register(target: Interactable) -> void:
	if _targets.has(target):
		return
	_targets[target] = true
	if target.solid:
		_solids[target.tile] = _solids.get(target.tile, 0) + 1
	target.actions_changed.connect(_wake, CONNECT_APPEND_SOURCE_OBJECT)
	_wake(target)
	for tile in target.context_cells():
		if not _at.has(tile):
			_at[tile] = []
		_at[tile].append(target)


func _wake(target: Interactable) -> void:
	_active[target] = true


func _actor_snapshot() -> Array[InteractionController]:
	if _tick_order.is_empty() and not _actors.is_empty():
		_tick_order = _actors.keys()
	return _tick_order


func remove_target(target: Interactable) -> void:
	if not _targets.erase(target):
		return
	target.actions_changed.disconnect(_wake)
	_active.erase(target)
	for tile in target.context_cells():
		_at[tile].erase(target)
		if _at[tile].is_empty():
			_at.erase(tile)
	if target is Door:
		target.occupied = Callable()
		grid.remove_door(target)
	if target.solid:
		_solids[target.tile] -= 1
		if _solids[target.tile] == 0:
			_solids.erase(target.tile)
			grid.clear_solid(target.tile)
	target.removed.emit()


func add_actor(start := Vector2i.ZERO, allow_overlap := false) -> InteractionController:
	if not grid.bounds.has_point(start) or (not allow_overlap and _occupancy.occupied(start)):
		return null
	var actor := InteractionController.new(GridWalk.new(grid, start, _occupancy), _targets)
	_actors[actor] = true
	_tick_order = NO_ACTORS
	return actor


func remove_actor(actor: InteractionController) -> void:
	if not _actors.erase(actor):
		return
	_tick_order = NO_ACTORS
	actor._detach()


func has_actor(actor: InteractionController) -> bool:
	return _actors.has(actor)


func has_target(target: Interactable) -> bool:
	return _targets.has(target)


func pick(tile: Vector2i, hit: Interactable = null) -> WorldPick:
	if hit and (not has_target(hit) or hit.primary_action().is_empty()):
		hit = null
	var selection := WorldPick.new(tile, grid.has_floor(tile), hit)
	for candidate: Interactable in _at.get(tile, []):
		if candidate != hit:
			selection.targets.append(candidate)
		if candidate.claims_floor():
			selection.ground = false
			if not hit:
				selection.primary = candidate
	return selection


func advance(delta: float) -> void:
	# Signals can change membership during either phase. Keep this tick's
	# order stable while door checks see changes to occupancy immediately.
	var actors := _actor_snapshot()
	if not _active.is_empty():
		for target: Interactable in _active.keys():
			if not target.advance(delta):
				_active.erase(target)
	for actor in actors:
		actor.advance(delta)
