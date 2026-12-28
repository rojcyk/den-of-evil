extends RefCounted
## A pending action belongs to one actor. Movement can stop it but never executes it.

const Interactable := preload("res://game/world/interactable.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const Door := preload("res://game/world/door.gd")

signal resolved(target: Interactable, action: StringName, result: Interactable.Result)
signal removed

var walk: GridWalk
var _targets: Dictionary[Interactable, Dictionary]
var _action: StringName
var _invalidated := false
var _target: Interactable:
	set(value):
		if _target:
			_target.actions_changed.disconnect(_check_pending)
		_target = value
		_invalidated = false
		if _target:
			_target.actions_changed.connect(_check_pending)


func _init(movement: GridWalk, registry: Dictionary[Interactable, Dictionary]) -> void:
	walk = movement
	_targets = registry


func _detach() -> void:
	_target = null
	_targets = {}
	walk._detach()
	removed.emit()


func move_to(tile: Vector2i) -> bool:
	if not walk.grid or not walk.grid.bounds.has_point(tile):
		return false
	_target = null
	return walk.move_to(tile)


func interact(target: Interactable, action: StringName) -> bool:
	if not walk.grid:
		return false
	_action = action
	_target = target
	if not _valid():
		return _refuse("Action unavailable")
	var passage := target as Door
	if not walk.follow(target.action_cells(action), passage):
		return _refuse("Can't reach it")
	if walk.barrier:
		_target = null
	return true


# A command that disappeared between ticks stays canceled even if it is
# available again before advance(). Only the simulation tick resolves it.
func _check_pending() -> void:
	if _target and not _target.allows(_action):
		_invalidated = true


func _valid() -> bool:
	return not _invalidated and _targets.has(_target) and _target.allows(_action)


# Continued access (for example to an open container) cannot outlive the
# interaction's target, allowed positions or a replacement command.
func in_reach(target: Interactable, action: StringName) -> bool:
	return not _target and not walk.is_moving() and _targets.has(target) \
		and target.allows(action) and walk.tile in target.action_cells(action)


func _refuse(message: String) -> bool:
	walk.stop()
	var target := _target
	_target = null
	resolved.emit(target, _action, Interactable.Result.new(false, message))
	return false


func advance(delta: float) -> void:
	if _target and not _valid():
		_refuse("Action unavailable")
	if not walk.advance(delta):
		# A blocked walk stops silently. Only a pending interaction needs
		# a refusal, and detaching an actor already cleared its command.
		if _target:
			_refuse("Can't reach it")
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
		resolved.emit(lock, &"Open", Interactable.Result.new(false, "Door locked"))
	elif _target:
		if not _valid() or walk.tile not in _target.action_cells(_action):
			_refuse("Action unavailable")
			return
		var target := _target
		var action := _action
		_target = null
		walk.direction = target.face_from(walk.tile)
		var result := target.perform(action)
		if walk.grid:
			resolved.emit(target, action, result)
