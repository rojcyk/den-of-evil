extends "res://game/world/interactable.gd"
## An empty chest. Only its front gives access to the lid.

const LID_TIME := 0.30

var is_open := false
var progress := 0.0


func _init(cell: Vector2i, axis := Vector2i.DOWN) -> void:
	super(cell, axis, "Chest")
	solid = true


func actions() -> Array[StringName]:
	return [&"Close" if is_open else &"Open", &"Examine"]


func action_cells(action: StringName) -> Array[Vector2i]:
	if action == &"Examine":
		return [tile + facing, tile + Vector2i(facing.y, -facing.x)]
	return [tile + facing]


func perform(action: StringName) -> Result:
	if not allows(action):
		return Result.new(false, "Action unavailable")
	if action == &"Examine":
		return Result.new(true, "The chest is empty." if is_open else "An iron-bound chest.")
	is_open = action == &"Open"
	actions_changed.emit()
	changed.emit()
	return Result.new(true)


func advance(delta: float) -> bool:
	var target := 1.0 if is_open else 0.0
	if progress != target:
		progress = move_toward(progress, target, delta / LID_TIME)
		changed.emit()
	return progress != target
