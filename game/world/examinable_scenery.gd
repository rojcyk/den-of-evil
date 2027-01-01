extends "res://game/world/furnishing.gd"
## The map already blocks these tiles. Only the action needs a live target.

var definition: Placement.SceneryType
var discovery: Placement.Discovery
var discovered := false


func _init(p: Placement, walls: Dictionary, already_found := false) -> void:
	definition = p.scenery_definition
	discovery = p.key_discovery
	discovered = already_found
	super(p, walls, definition.name, false)


func actions() -> Array[StringName]:
	return [EXAMINE]


func _observation() -> String:
	return tr(definition.description)


func perform(action: StringName) -> Result:
	return perform_for(action, null)


func perform_for(action: StringName, bag: Inventory) -> Result:
	if action != EXAMINE or not discovery or discovered:
		return super.perform(action)
	if not bag:
		return Result.new(false, tr("Action unavailable"))
	if not bag.add(discovery.key_id, 1, _found):
		return Result.new(false, tr(discovery.no_room), &"InventoryFull")
	var result := Result.new(true, tr(discovery.found))
	result.pickup = Inventory.Catalog.items[discovery.key_id]
	return result


func _found() -> void:
	discovered = true
	state_changed.emit()
