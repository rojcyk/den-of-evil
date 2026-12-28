extends "res://game/world/item_container.gd"
## An external inventory with its own interaction and no lid.

var available := true:
	set(value):
		available = value
		actions_changed.emit()
var browse_succeeds := true


func _init(cell: Vector2i, slots := 4) -> void:
	super(cell, Vector2i.DOWN, "Supply crate", slots, &"Browse")


func actions() -> Array[StringName]:
	return [&"Browse", &"Examine"] if available else [&"Examine"]


func action_cells(_action: StringName) -> Array[Vector2i]:
	return [tile + facing]


func perform(action: StringName) -> Result:
	if action == &"Browse":
		return Result.new(available and browse_succeeds)
	return Result.new(action == &"Examine")
