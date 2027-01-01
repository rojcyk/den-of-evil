extends "res://game/world/item_container.gd"
## Only the front gives access to the lid and contents.

const ItemDefinition := preload("res://game/items/item_definition.gd")
const Placement := preload("res://game/world/map_placement.gd")
const LID_TIME := 0.30
const SLOTS := 8

var definition: Placement.ChestType
var display_name: String
var description: String
var letter: String
var required_key: ItemDefinition
## Commit the starting contents when first revealed. Lid pose stays temporary.
var record_first_open := false
var is_open := false
var progress := 0.0
var _locked := false
var locked: bool:
	get: return _locked
	set(value):
		if value != _locked:
			perform(&"Lock" if value else &"Unlock")


func _init(cell: Vector2i, axis := Vector2i.DOWN, key: ItemDefinition = null,
		initially_locked := false, placement: Placement = null) -> void:
	definition = placement.chest_type() if placement else Placement.DEFAULT_CHEST
	display_name = _display_text(placement.name_override if placement else "",
		definition.name, Placement.DEFAULT_CHEST.name)
	description = _display_text(placement.description_override if placement else "",
		definition.description, Placement.DEFAULT_CHEST.description)
	letter = placement.letter if placement else ""
	required_key = key
	_locked = initially_locked
	super(cell, axis, _title(), SLOTS, &"Search", &"Close")
	contents.committed.connect(state_changed.emit)
	solid = true


static func _display_text(override_text: String, shared_text: String, fallback: String) -> String:
	if not override_text.strip_edges().is_empty():
		return override_text
	return fallback if shared_text.strip_edges().is_empty() else shared_text


func _title() -> String:
	if not locked:
		return display_name
	var label := display_name.to_lower() if display_name == Placement.DEFAULT_CHEST.name else display_name
	return "Locked " + label


func grants_access(action: StringName) -> bool:
	return action == &"Open" or super(action)


func actions() -> Array[StringName]:
	return with_attack(_ordinary_actions())


func _ordinary_actions() -> Array[StringName]:
	if locked:
		if required_key:
			return [&"Unlock", EXAMINE]
		return [EXAMINE, &"Unlock"]
	if is_open:
		return [&"Close", &"Search", EXAMINE]
	return [&"Open", &"Lock", EXAMINE]


func hint() -> String:
	if locked and required_key:
		return "Unlock with %s" % required_key.name.to_lower()
	return "%s locked" % display_name if locked else super()


func action_cells(action: StringName) -> Array[Vector2i]:
	if action == EXAMINE:
		return world_cells([Vector2i.DOWN, Vector2i.RIGHT])
	return [world_cell(Vector2i.DOWN)]


func _observation() -> String:
	if locked:
		if required_key:
			return "This lock takes the %s." % required_key.name.to_lower()
		return "The chest is locked."
	if not is_open:
		return description
	if not letter.is_empty():
		return "A letter and other items\nlie inside." if contents.used() else "A letter lies inside."
	return "There are items inside." if contents.used() else "The chest is empty."


func perform(action: StringName) -> Result:
	return perform_for(action, null)


func perform_for(action: StringName, bag: Inventory) -> Result:
	if action == EXAMINE:
		return super.perform(action)
	if action == ATTACK or not allows(action):
		return Result.new(false, "Action unavailable")
	if action in [&"Lock", &"Unlock"]:
		if required_key and (not bag or not bag.has_item(required_key.id)):
			var missing := "You need the %s." % required_key.name.to_lower()
			return Result.new(false, missing, &"Locked" if locked else &"")
		_locked = action == &"Lock"
		title = _title()
		state_changed.emit()
		actions_changed.emit()
		changed.emit()
		return Result.new(true, display_name + (" locked" if locked else " unlocked"))
	if action == &"Search":
		return Result.new(true)
	is_open = action == &"Open"
	if is_open and record_first_open:
		record_first_open = false
		state_changed.emit()
	actions_changed.emit()
	changed.emit()
	return Result.new(true)


func advance(delta: float) -> bool:
	var target := 1.0 if is_open else 0.0
	if progress != target:
		progress = move_toward(progress, target, delta / LID_TIME)
		changed.emit()
	return progress != target
