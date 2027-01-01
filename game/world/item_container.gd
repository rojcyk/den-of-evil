@abstract
extends "res://game/world/interactable.gd"
## An interactable granting inventory access. The access action must stay
## available and in reach for as long as the actor uses the contents.

var contents: Inventory
var access_action: StringName
var close_action: StringName


func _init(cell: Vector2i, axis: Vector2i, label: String, slots: int,
		access: StringName, close := &"", footprint: Dictionary[Vector2i, bool] = SINGLE_CELL) -> void:
	super(cell, axis, label, footprint)
	# A personal access point has no local slots. Its user supplies the storage.
	if slots > 0:
		contents = Inventory.new(slots)
	access_action = access
	close_action = close


# Override when another action can also start a session.
func grants_access(action: StringName) -> bool:
	return action == access_action
