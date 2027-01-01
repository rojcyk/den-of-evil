extends "res://game/world/item_container.gd"
## The village locker grants access to the user's stash. A display locker
## instead owns local slots so real items left in a preview remain retrievable.

const Placement := preload("res://game/world/map_placement.gd")
const SLOTS := 16

var preview: bool


func _init(p: Placement) -> void:
	preview = p.kind == Placement.Kind.STASH_PREVIEW
	super(p.tile, Placement.DIRECTIONS[p.facing], "Display" if preview else "Stash",
		SLOTS if preview else 0, &"Open")
	solid = true
	removable = false
	if preview:
		contents.committed.connect(state_changed.emit)


func actions() -> Array[StringName]:
	return [access_action, EXAMINE]


func action_cells(_action: StringName) -> Array[Vector2i]:
	return [tile + facing]


func claims_floor() -> bool:
	return true


func hint() -> String:
	return "Open display locker" if preview else "Open personal stash"


func _observation() -> String:
	if preview:
		return "Items left here stay on this map.\nYour stash is in Ashwick."
	return "Your mark is on the brass pull.\nItems stored here stay safe."


func perform(action: StringName) -> Result:
	return Result.new(true) if action == access_action else super(action)
