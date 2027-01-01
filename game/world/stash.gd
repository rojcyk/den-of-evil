extends "res://game/world/lidded_container.gd"
## The village chest grants access to the user's stash. A display chest
## owns local slots so real items left in a preview remain retrievable.

const Placement := preload("res://game/world/map_placement.gd")
const SLOTS := 16

var preview: bool
var _browsers := 0
var _approaches: Array[Vector2i]


func _init(p: Placement, walls: Dictionary) -> void:
	preview = p.kind == Placement.Kind.STASH_PREVIEW
	super(p.tile, Placement.DIRECTIONS[p.facing], "Display" if preview else "Stash",
		SLOTS if preview else 0, &"Open", &"", p.local_footprint())
	center = p.footprint_center()
	_approaches = p.furnishing_approaches(footprint_cells(), walls)
	removable = false
	if preview:
		contents.committed.connect(state_changed.emit)


# ItemSession pairs each grant with a release, even on departure or detachment.
# Multiple actors can use the same access point with their own inventories.
func _set_browsing(browsing: bool) -> void:
	_browsers += 1 if browsing else -1
	var occupied := _browsers > 0
	if is_open == occupied:
		return
	is_open = occupied
	actions_changed.emit()
	changed.emit()


func actions() -> Array[StringName]:
	return [access_action, EXAMINE]


func action_cells(_action: StringName) -> Array[Vector2i]:
	return _approaches


func claims_floor() -> bool:
	return true


func hint() -> String:
	return tr("Open display chest") if preview else tr("Open personal stash")


func _observation() -> String:
	if preview:
		return tr("Items left here stay on this map.\nYour stash is in Ashwick.")
	return tr("The brass pull is worn smooth.\nItems stored here stay safe.")


func perform(action: StringName) -> Result:
	return Result.new(true) if action == access_action else super(action)
