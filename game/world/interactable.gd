@abstract
extends RefCounted
## The simulation owns these objects. Views and menus observe their state.

signal changed
signal actions_changed
signal removed

class Result:
	var success: bool
	var message: String

	func _init(ok: bool, text := "") -> void:
		success = ok
		message = text

var tile: Vector2i
var facing: Vector2i
var center: Vector2
var title: String
var solid := false


func _init(cell: Vector2i, axis: Vector2i, label: String) -> void:
	tile = cell
	center = Vector2(cell)
	facing = axis
	title = label


@abstract func actions() -> Array[StringName]
@abstract func action_cells(action: StringName) -> Array[Vector2i]
@abstract func perform(action: StringName) -> Result


func primary_action() -> StringName:
	var choices := actions()
	return choices[0] if not choices.is_empty() else &""


func allows(action: StringName) -> bool:
	return action in actions()


func hint() -> String:
	return "%s %s" % [primary_action(), title.to_lower()]


func face_from(cell: Vector2i) -> Vector2i:
	return (tile - cell).sign()


func context_cells() -> Array[Vector2i]:
	return [tile]


func claims_floor() -> bool:
	return false


# Return true while the object needs another fixed step after a state change.
func advance(_delta: float) -> bool:
	return false
