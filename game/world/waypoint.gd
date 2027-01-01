extends "res://game/world/interactable.gd"
## A walkable preview. Activation belongs only to this resident waypoint.

const Placement := preload("res://game/world/map_placement.gd")
const ACTIVATE := &"Activate"
const DEACTIVATE := &"Deactivate"

signal activation_changed(active: bool)

var active := false
var _tiles: Array[Vector2i]


func _init(p: Placement) -> void:
	super(p.tile, Placement.DIRECTIONS[p.facing], "Waypoint", p.local_footprint(false))
	center = p.footprint_center()
	removable = false
	_tiles = footprint_cells().keys()
	_tiles.make_read_only()


func actions() -> Array[StringName]:
	return [DEACTIVATE if active else ACTIVATE]


# Only the context menu offers this action. Taps and clicks still walk.
func primary_action() -> StringName:
	return &""


func hint() -> String:
	return ""


func action_cells(_action: StringName) -> Array[Vector2i]:
	return _tiles


func perform(action: StringName) -> Result:
	if not allows(action):
		return Result.new(false, tr("Action unavailable"))
	active = action == ACTIVATE
	activation_changed.emit(active)
	actions_changed.emit()
	return Result.new(true)
