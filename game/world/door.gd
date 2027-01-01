extends "res://game/world/interactable.gd"
## A door either fills a passage tile or sits on one edge of a usable floor tile.

signal topology_changed
signal lock_resisted
const ItemDefinition := preload("res://game/items/item_definition.gd")
const SWING_TIME := 0.20

var required_key: ItemDefinition
var is_edge: bool
var approaches: Array[Vector2i]
var occupied: Callable
var locked: bool:
	get: return _locked
	set(value):
		if value != _locked:
			perform(&"Lock" if value else &"Unlock")
var is_open := false
var progress := 0.0

var _locked := false


func _init(cell: Vector2i, axis := Vector2i.DOWN, on_edge := false,
		key: ItemDefinition = null, initially_locked := false) -> void:
	super(cell, axis, "Locked door" if initially_locked else "Door")
	required_key = key
	_locked = initially_locked
	is_edge = on_edge
	if is_edge:
		center += Vector2(axis) * 0.5
	approaches = [tile + axis, tile if is_edge else tile - axis]


func action_cells(action: StringName) -> Array[Vector2i]:
	# Opening or closing from inside needs room for the leaf to sweep over the floor.
	if is_edge and not locked and action in [&"Open", &"Close"]:
		return [tile + facing, tile - facing]
	return approaches


func extra_context_cells() -> Array[Vector2i]:
	if is_edge:
		return [tile + facing]
	return NO_CONTEXT


func claims_floor() -> bool:
	return not is_edge and not is_open


func face_from(cell: Vector2i) -> Vector2i:
	return -facing if cell == approaches[0] else facing


func swinging() -> bool:
	return progress != (1.0 if is_open else 0.0)


func actions() -> Array[StringName]:
	return with_attack(_ordinary_actions())


func _ordinary_actions() -> Array[StringName]:
	if locked:
		return [&"Unlock"]
	if is_open:
		return [&"Close"]
	return [&"Open", &"Lock"]


func primary_action() -> StringName:
	if locked and required_key:
		return &"Unlock"
	return &"Close" if is_open else &"Open"


func hint() -> String:
	if locked and required_key:
		return tr("Unlock with {key}").format({"key": in_sentence(tr(required_key.name))})
	return tr("Door locked") if locked else super()


func locked_message() -> String:
	return tr("Door locked") if not required_key else tr("Door locked · Use {key}").format({"key": in_sentence(tr(required_key.name))})


func locked_result(message := "") -> Result:
	lock_resisted.emit()
	return Result.new(false, locked_message() if message.is_empty() else message, &"Locked")


func allows(action: StringName) -> bool:
	return action == primary_action() or super(action)


func perform(action: StringName) -> Result:
	return perform_for(action, null)


func perform_for(action: StringName, bag: Inventory) -> Result:
	if locked and action == &"Open":
		return locked_result()
	if action == ATTACK or not allows(action):
		return Result.new(false, tr("Action unavailable"))
	if required_key and action in [&"Lock", &"Unlock"] and (not bag or not bag.has_item(required_key.id)):
		var missing := tr("You need the {key}.").format({"key": in_sentence(tr(required_key.name))})
		return locked_result(missing) if locked else Result.new(false, missing)
	# An edge lock is operated from either adjoining floor without moving the leaf.
	var needs_clearance := action in [&"Open", &"Close"] or (action == &"Lock" and not is_edge)
	if needs_clearance and occupied.is_valid() and occupied.call(tile):
		return Result.new(false, tr("Doorway occupied"))
	match action:
		&"Open", &"Close":
			is_open = action == &"Open"
		&"Lock", &"Unlock":
			_locked = action == &"Lock"
			title = "Locked door" if locked else "Door"
	state_changed.emit()
	# An unlocked stone door can always be crossed. Its swing only affects
	# the wait at the threshold. An edge door also changes the route.
	if is_edge or action in [&"Lock", &"Unlock"]:
		topology_changed.emit()
	actions_changed.emit()
	changed.emit()
	if required_key and action in [&"Lock", &"Unlock"]:
		return Result.new(true, tr("Door locked") if locked else tr("Door unlocked"))
	return Result.new(true)


func advance(delta: float) -> bool:
	var target := 1.0 if is_open else 0.0
	if progress != target:
		progress = move_toward(progress, target, delta / SWING_TIME)
		if progress == 0.0 and is_edge:
			topology_changed.emit()
		changed.emit()
	return progress != target
