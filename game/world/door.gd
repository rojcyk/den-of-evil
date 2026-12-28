extends RefCounted
## A door either fills a passage tile or sits on one edge of a usable floor tile.

signal changed
signal actions_changed

enum Action { OPEN, CLOSE, LOCK, UNLOCK }
const SWING_TIME := 0.20

var tile: Vector2i
var facing: Vector2i
var is_edge: bool
var center: Vector2
var approaches: Array[Vector2i]
var locked := false
var is_open := false
var progress := 0.0


func _init(cell: Vector2i, axis := Vector2i.DOWN, on_edge := false) -> void:
	tile = cell
	facing = axis
	is_edge = on_edge
	center = Vector2(cell) + Vector2(axis) * 0.5 if is_edge else Vector2(cell)
	approaches = [tile + axis, tile if is_edge else tile - axis]


func action_cells(action: Action) -> Array[Vector2i]:
	# Opening or closing from inside needs room for the leaf to sweep over the floor.
	if is_edge and not locked and action in [Action.OPEN, Action.CLOSE]:
		return [tile + facing, tile - facing]
	return approaches


func swinging() -> bool:
	return progress != (1.0 if is_open else 0.0)


func actions() -> Array[Action]:
	if locked:
		return [Action.UNLOCK]
	if is_open:
		return [Action.CLOSE]
	return [Action.OPEN, Action.LOCK]


func perform(action: Action) -> void:
	if action not in actions():
		return
	match action:
		Action.OPEN, Action.CLOSE:
			is_open = action == Action.OPEN
		Action.LOCK, Action.UNLOCK:
			locked = action == Action.LOCK
	actions_changed.emit()
	changed.emit()


func advance(delta: float) -> void:
	var target := 1.0 if is_open else 0.0
	if progress != target:
		progress = move_toward(progress, target, delta / SWING_TIME)
		changed.emit()
