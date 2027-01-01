extends "res://game/world/door.gd"
## Once released this door stays in the navigation graph with its leaf open.

const Placement := preload("res://game/world/map_placement.gd")
var _bolted: String


func _init(p: Placement, opened: bool) -> void:
	super(p.tile, Placement.DIRECTIONS[p.facing], true, null, not opened)
	title = p.lever.gate_name
	_bolted = p.lever.bolted
	removable = false
	is_open = opened
	progress = 1.0 if opened else 0.0


func actions() -> Array[StringName]:
	if is_open:
		return []
	return [EXAMINE]


func primary_action() -> StringName:
	return &"" if is_open else EXAMINE


func allows(action: StringName) -> bool:
	return not is_open and action == EXAMINE


func hint() -> String:
	return action_caption(EXAMINE, true)


func locked_message() -> String:
	return tr(_bolted)


func perform_for(action: StringName, _bag: Inventory) -> Result:
	if allows(action):
		return Result.new(true, tr(_bolted))
	return Result.new(false, tr("Action unavailable"))


# The map has checked clearance and committed the permanent opening.
func _release() -> void:
	_locked = false
	is_open = true
	topology_changed.emit()
	state_changed.emit()
	actions_changed.emit()
	changed.emit()
