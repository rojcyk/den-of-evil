extends "res://game/world/item_container.gd"
## Only the front gives access to the lid and contents.

const ItemDefinition := preload("res://game/items/item_definition.gd")
const LID_TIME := 0.30
const SLOTS := 8

var required_key: ItemDefinition
var is_open := false
var progress := 0.0
var _locked := false
var locked: bool:
	get: return _locked
	set(value):
		if value != _locked:
			perform(&"Lock" if value else &"Unlock")


func _init(cell: Vector2i, axis := Vector2i.DOWN, key: ItemDefinition = null, initially_locked := false) -> void:
	super(cell, axis, "Locked chest" if initially_locked else "Chest", SLOTS, &"Search", &"Close")
	required_key = key
	_locked = initially_locked
	contents.committed.connect(state_changed.emit)
	solid = true


func grants_access(action: StringName) -> bool:
	return action == &"Open" or super(action)


func actions() -> Array[StringName]:
	if locked:
		if required_key:
			return [&"Unlock", &"Examine"]
		return [&"Examine", &"Unlock"]
	if is_open:
		return [&"Close", &"Search", &"Examine"]
	return [&"Open", &"Lock", &"Examine"]


func hint() -> String:
	if locked and required_key:
		return "Unlock with %s" % required_key.name.to_lower()
	return "Chest locked" if locked else super()


func action_cells(action: StringName) -> Array[Vector2i]:
	if action == &"Examine":
		return world_cells([Vector2i.DOWN, Vector2i.RIGHT])
	return [world_cell(Vector2i.DOWN)]


func perform(action: StringName) -> Result:
	return perform_for(action, null)


func perform_for(action: StringName, bag: Inventory) -> Result:
	if not allows(action):
		return Result.new(false, "Action unavailable")
	if action in [&"Lock", &"Unlock"]:
		if required_key and (not bag or not bag.has_item(required_key.id)):
			var missing := "You need the %s." % required_key.name.to_lower()
			return Result.new(false, missing, &"Locked" if locked else &"")
		_locked = action == &"Lock"
		title = "Locked chest" if locked else "Chest"
		state_changed.emit()
		actions_changed.emit()
		changed.emit()
		return Result.new(true, "Chest locked" if locked else "Chest unlocked")
	if action == &"Search":
		return Result.new(true)
	if action == &"Examine":
		if locked:
			if required_key:
				return Result.new(true, "This lock takes the %s." % required_key.name.to_lower())
			return Result.new(true, "The chest is locked.")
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
