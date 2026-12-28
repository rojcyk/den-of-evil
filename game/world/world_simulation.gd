extends RefCounted
## One fixed-step clock and one map shared by all actors. No scene dependencies.

const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const InteractionController := preload("res://game/world/interaction_controller.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const WorldPick := preload("res://game/world/world_pick.gd")

var grid: GridGraph
var _actors: Array[InteractionController] = []
var _targets: Dictionary[Interactable, bool] = {}
var _active: Dictionary[Interactable, bool] = {}
var _at: Dictionary[Vector2i, Array] = {}
var _doors: Dictionary[Vector2i, Door]
var _walls: Dictionary
var _cells: Dictionary


func _init(cells: Dictionary = {}, doors: Dictionary[Vector2i, Door] = {}, walls: Dictionary = {},
		targets: Array[Interactable] = []) -> void:
	_cells = cells
	_doors = doors.duplicate()
	_walls = walls
	for tile in _doors:
		_doors[tile].occupied = _occupied
		_register(_doors[tile])
	for target in targets:
		_register(target)
	_build_grid()


func _register(target: Interactable) -> void:
	if _targets.has(target):
		return
	_targets[target] = true
	target.actions_changed.connect(_wake.bind(target))
	_wake(target)
	for tile in target.context_cells():
		if not _at.has(tile):
			_at[tile] = []
		_at[tile].append(target)


func _wake(target: Interactable) -> void:
	_active[target] = true


func _occupied(cell: Vector2i) -> bool:
	for actor in _actors:
		if actor.walk.occupies(cell):
			return true
	return false


func _build_grid() -> void:
	var blockers := {}
	blockers.merge(_cells)
	for target in _targets:
		if target.solid:
			blockers[target.tile] = &"solid"
	grid = GridGraph.new(blockers, _doors, _walls)
	for actor in _actors:
		actor.walk.grid = grid


func remove_target(target: Interactable) -> void:
	if not _targets.erase(target):
		return
	target.actions_changed.disconnect(_wake)
	_active.erase(target)
	for tile in target.context_cells():
		_at[tile].erase(target)
	if target is Door:
		target.occupied = Callable()
		_doors.erase(target.tile)
	if target.solid or target is Door:
		_build_grid()
	target.removed.emit()


func add_actor(start := Vector2i.ZERO) -> InteractionController:
	var actor := InteractionController.new(GridWalk.new(grid, start), _targets)
	_actors.append(actor)
	return actor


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
	if not _active.is_empty():
		for target: Interactable in _active.keys():
			if not target.advance(delta):
				_active.erase(target)
	for actor in _actors:
		actor.advance(delta)
