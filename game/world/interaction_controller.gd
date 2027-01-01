extends RefCounted
## A pending action belongs to one actor. Movement can stop it but never executes it.

const Interactable := preload("res://game/world/interactable.gd")
const Location := preload("res://game/world/world_location.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const Door := preload("res://game/world/door.gd")
const Furniture := preload("res://game/world/furniture.gd")
const Passage := preload("res://game/world/passage.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Pools := preload("res://game/characters/resource_pools.gd")
const Melee := preload("res://game/combat/melee.gd")

signal resolved(target: Interactable, action: StringName, result: Interactable.Result)
signal removed

var walk: GridWalk
var melee: Melee
# The actor keeps the approach tile reserved for standing up and resuming a save.
var resting: Furniture
# A session can keep using a target after the action itself resolves.
var active_access: Callable
var inventory: Inventory
var pools: Pools:
	set(value):
		if pools:
			pools.depleted.disconnect(melee.cancel)
			if stats:
				stats.changed.disconnect(_update_walk_rate)
		pools = value
		if pools:
			pools.depleted.connect(melee.cancel)
			if stats:
				stats.changed.connect(_update_walk_rate)
		_update_walk_rate()
var stats: Stats:
	get: return pools.stats if pools else null
	set(source):
		if source != stats:
			pools = Pools.character(source)
var place_drop: Callable
# Only the player has a world manager to accept a trip.
var request_travel: Callable
var passage: Passage:
	get: return _target as Passage
var location: Location:
	get: return _surfaces.at(walk.layer, walk.tile)
var destination: Location:
	get: return _surfaces.at(walk.destination_layer, walk.destination)
var _walk_rate := 1.0
var _surface: Location.Surface
var _surfaces: Location.Surfaces
var _targets: Dictionary[Interactable, Dictionary]
var _action: StringName
var _approach_tile: Vector2i
var _invalidated := false
var _at_stairs := false
var _target: Interactable:
	set(value):
		_at_stairs = false
		if _target:
			_target.actions_changed.disconnect(_check_pending)
		_target = value
		_invalidated = false
		if _target:
			_target.actions_changed.connect(_check_pending)


func _init(movement: GridWalk, registry: Dictionary[Interactable, Dictionary], scope: Location.Surface,
		floors: Location.Surfaces = null) -> void:
	walk = movement
	melee = Melee.new(walk, registry)
	_targets = registry
	_surface = scope
	_surfaces = floors if floors else Location.Surfaces.new(scope)


func _detach() -> void:
	melee._detach()
	_target = null
	_stand_up()
	active_access = Callable()
	inventory = null
	pools = null
	place_drop = Callable()
	request_travel = Callable()
	_targets = {}
	walk._detach()
	removed.emit()


func uses_region(rect: Rect2i) -> bool:
	if melee.target and melee.target.uses_region(rect):
		return true
	if walk.uses_region(rect) or (_target and _target.uses_region(rect)):
		return true
	if resting and resting.uses_region(rect):
		return true
	if active_access.is_valid():
		var held: Interactable = active_access.call()
		return held and held.uses_region(rect)
	return false


func move_to_location(goal: Location) -> bool:
	var layer := _surfaces.layer_for(goal)
	if layer < 0 or not walk.grid or not walk.grid.is_loaded(goal.tile, layer):
		return false
	melee.cancel()
	_target = null
	_stand_up()
	return walk.move_to(goal.tile, layer)


func move_to(tile: Vector2i) -> bool:
	return move_to_location(_surface.at(tile))


func _stand_up() -> void:
	if resting:
		var seat := resting
		resting = null
		seat.perform(Furniture.STAND)


func accepts_interaction(target: Interactable, source: Location = null) -> bool:
	if not walk.grid:
		return false
	# A retained local tap still replaces the command if its target disappeared.
	# Without a pick, only a registered target establishes local ownership.
	if source:
		var layer := _surfaces.layer_for(source)
		if layer < 0 or (target and target.layer != layer) or not walk.grid.is_loaded(source.tile, layer):
			return false
	elif not _targets.has(target):
		return false
	return not target or walk.grid.is_target_loaded(target)


func interact(target: Interactable, action: StringName, source: Location = null) -> bool:
	if not accepts_interaction(target, source):
		return false
	if target is Passage and target == _target and action == _action and _valid():
		return true
	if target != resting:
		_stand_up()
	_action = action
	_target = target
	if action == Interactable.ATTACK and _valid() and melee.begin(target, pools):
		_target = null
		return true
	melee.cancel()
	if action == Interactable.ATTACK:
		return _refuse(tr("Can't attack"))
	if not _valid():
		return _refuse(tr("Action unavailable"))
	return _approach()


func _approach() -> bool:
	_approach_tile = _target.tile
	if not walk.follow(_target.action_cells(_action), _target as Door, true, GridWalk.Search.NORMAL, _target.layer):
		return _refuse(tr("Can't reach it"))
	if walk.barrier:
		_target = null
	return true


# Consume only the original command, after all actors have had their turn.
func take_passage(stairs: Passage) -> bool:
	if not _at_stairs or _target != stairs:
		return false
	_target = null
	return in_reach(stairs, stairs.action)


# A command that disappeared between ticks stays canceled even if it is
# available again before advance(). Only the simulation tick resolves it.
func _check_pending() -> void:
	if _target and not _target.allows(_action):
		_invalidated = true


func _valid() -> bool:
	if _target is Furniture and _target.occupied and resting != _target:
		return false
	return not _invalidated and _targets.has(_target) and _target.allows(_action)


# Continued access (for example to an open container) cannot outlive the
# interaction's target, allowed positions or a replacement command.
func in_reach(target: Interactable, action: StringName) -> bool:
	return not _target and not melee.target and not walk.is_moving() and _targets.has(target) and walk.layer == target.layer \
		and walk.grid.is_loaded(walk.tile, walk.layer) and walk.grid.is_target_loaded(target) \
		and target.allows(action) and walk.tile in target.action_cells(action)


func _refuse(message: String) -> bool:
	walk.stop()
	var target := _target
	_target = null
	resolved.emit(target, _action, Interactable.Result.new(false, message))
	return false


func _update_walk_rate() -> void:
	_walk_rate = stats.effective(&"walking_speed") / 100.0 if stats else 1.0


## Same-floor visibility is independent of targeting, Examine and light.
## Follow the straight line through the same walls and doors as melee contact.
func can_see(tile: Vector2i) -> bool:
	if not stats or not walk.grid or not walk.grid.has_floor(tile, walk.layer) \
			or walk.tile.distance_to(tile) > stats.effective(&"sight_distance"):
		return false
	var line := Geometry2D.bresenham_line(walk.tile, tile)
	for i in range(1, line.size()):
		if not walk.grid.melee_link(line[i - 1], line[i], walk.layer, false):
			return false
	return true


func advance(delta: float) -> void:
	if _target and not _valid():
		_refuse(tr("Action unavailable"))
	if _at_stairs:
		return
	if not walk.advance(delta * _walk_rate):
		melee.cancel()
		# A blocked walk stops silently. Only a pending interaction needs
		# a refusal, and detaching an actor already cleared its command.
		if _target:
			_refuse(tr("Can't reach it"))
		return
	if walk.barrier:
		_target = null
	if walk.is_moving():
		return
	if walk.barrier:
		var lock := walk.barrier
		walk.barrier = null
		if not _targets.has(lock) or not lock.locked:
			return  # The original command ended at this stop even if the lock changed.
		walk.direction = lock.face_from(walk.tile)
		resolved.emit(lock, &"Open", lock.locked_result())
	elif _target and not _target is Melee.Mobile:
		_resolve_pending()


# The simulation has published all mobile positions for this tick. Replan
# on a changed anchor only, including when we just reached the old approach.
func finish_mobile_action() -> void:
	if not _target is Melee.Mobile:
		return
	if not _valid():
		_refuse(tr("Action unavailable"))
		return
	if _target.tile != _approach_tile and not _approach():
		return
	if _target and not walk.is_moving():
		_resolve_pending()


func _resolve_pending() -> void:
	if not _valid() or walk.layer != _target.layer or walk.tile not in _target.action_cells(_action):
		_refuse(tr("Action unavailable"))
		return
	var target := _target
	var action := _action
	_target = null
	walk.direction = target.face_from(walk.tile)
	if target is Furniture:
		# Publish the actor and furniture together before notifying observers.
		resting = null if action == Furniture.STAND else target
	var result := target.perform_for(action, inventory)
	if target is Passage and result.success:
		if request_travel.is_valid() and request_travel.call(target):
			# Keep the command and its region pinned through the wait.
			_target = target
			_at_stairs = true
			return
		result = Interactable.Result.new(false, tr("Travel unavailable"))
	if walk.grid:
		resolved.emit(target, action, result)
