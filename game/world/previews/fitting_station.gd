extends "res://game/world/furnishing.gd"
## An inspection only. No inventory or world state changes on use.

const PREVIEW := &"Preview equipment"


func _init(p: Placement, walls: Dictionary) -> void:
	super(p, walls, "Anvil")


func actions() -> Array[StringName]:
	return [PREVIEW]


func hint() -> String:
	return tr(PREVIEW)


func perform(action: StringName) -> Result:
	return Result.new(true) if action == PREVIEW else Result.new(false, tr("Action unavailable"))
