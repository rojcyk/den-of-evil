extends "res://game/world/interactable.gd"
## A door either fills a passage tile or sits on one edge of a usable floor tile.

signal topology_changed
const SWING_TIME := 0.20

var is_edge: bool
var approaches: Array[Vector2i]
var occupied: Callable
var locked: bool:
	get: return _locked
	set(value):
		if value != _locked:
			perform(&"Lock" if value else &"Unlock")
var is_open := false
var progress := 0.0

var _locked := false


func _init(cell: Vector2i, axis := Vector2i.DOWN, on_edge := false) -> void:
	super(cell, axis, "Door")
	is_edge = on_edge
	if is_edge:
		center += Vector2(axis) * 0.5
	approaches = [tile + axis, tile if is_edge else tile - axis]


func action_cells(action: StringName) -> Array[Vector2i]:
	# Opening or closing from inside needs room for the leaf to sweep over the floor.
	if is_edge and not locked and action in [&"Open", &"Close"]:
		return [tile + facing, tile - facing]
	return approaches


func extra_context_cells() -> Array[Vector2i]:
	if is_edge:
		return [tile + facing]
	return NO_CONTEXT


func claims_floor() -> bool:
	return not is_edge and not is_open


func face_from(cell: Vector2i) -> Vector2i:
	return -facing if cell == approaches[0] else facing


func swinging() -> bool:
	return progress != (1.0 if is_open else 0.0)


func actions() -> Array[StringName]:
	if locked:
		return [&"Unlock"]
	if is_open:
		return [&"Close"]
	return [&"Open", &"Lock"]


func primary_action() -> StringName:
	return &"Close" if is_open else &"Open"


func hint() -> String:
	return "Door locked" if locked else super()


func allows(action: StringName) -> bool:
	return action == primary_action() or super(action)


func perform(action: StringName) -> Result:
	if locked and action == &"Open":
		return Result.new(false, "Door locked")
	if not allows(action):
		return Result.new(false, "Action unavailable")
	# An edge lock is operated from either adjoining floor without moving the leaf.
	var needs_clearance := action in [&"Open", &"Close"] or (action == &"Lock" and not is_edge)
	if needs_clearance and occupied.is_valid() and occupied.call(tile):
		return Result.new(false, "Doorway occupied")
	match action:
		&"Open", &"Close":
			is_open = action == &"Open"
		&"Lock", &"Unlock":
			_locked = action == &"Lock"
			title = "Locked door" if locked else "Door"
	state_changed.emit()
	# An unlocked stone door can always be crossed. Its swing only affects
	# the wait at the threshold. An edge door also changes the route.
	if is_edge or action in [&"Lock", &"Unlock"]:
		topology_changed.emit()
	actions_changed.emit()
	changed.emit()
	return Result.new(true)


func advance(delta: float) -> bool:
	var target := 1.0 if is_open else 0.0
	if progress != target:
		progress = move_toward(progress, target, delta / SWING_TIME)
		if progress == 0.0 and is_edge:
			topology_changed.emit()
		changed.emit()
	return progress != target
