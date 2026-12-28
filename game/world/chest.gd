extends "res://game/world/interactable.gd"
## Only the front gives access to the lid and contents.

const Inventory := preload("res://game/items/inventory.gd")
const LID_TIME := 0.30

var contents := Inventory.new(8)
var is_open := false
var progress := 0.0


func _init(cell: Vector2i, axis := Vector2i.DOWN) -> void:
	super(cell, axis, "Chest")
	solid = true


func actions() -> Array[StringName]:
	if is_open:
		return [&"Close", &"Search", &"Examine"]
	return [&"Open", &"Examine"]


func action_cells(action: StringName) -> Array[Vector2i]:
	if action == &"Examine":
		return [tile + facing, tile + Vector2i(facing.y, -facing.x)]
	return [tile + facing]


func perform(action: StringName) -> Result:
	if not allows(action):
		return Result.new(false, "Action unavailable")
	if action == &"Search":
		return Result.new(true)
	if action == &"Examine":
		if not is_open:
			return Result.new(true, "An iron-bound chest.")
		return Result.new(true, "There are items inside." if contents.used() else "The chest is empty.")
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
