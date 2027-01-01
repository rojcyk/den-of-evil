extends "res://game/world/item_container.gd"
## A loose stack is taken directly. A loot bag opens like other containers.
## Both can be picked on their mesh or floor without blocking walkers.

const Catalog := preload("res://game/items/catalog.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
const Cell := preload("res://game/world/nav_cell.gd")
const BAG_MODEL := "res://game/world/obstacles/loot_bag.glb"
const BAG_SLOTS := 8
const DROP_OFFSET := Vector2(-0.29, 0.29)

# Only these values survive retirement. The address uses a stable surface ID.
class Entry:
	var address: Array
	var slots: Array

	func _init(floor_id: StringName, tile: Vector2i, stacks: Array) -> void:
		address = [floor_id, tile]
		address.make_read_only()
		slots = stacks

	func model() -> String:
		return BAG_MODEL if slots.size() > 1 else Catalog.items[slots[0][0]].ground_model

## Keep the identity of a loose stack through its last transfer and removal.
var item: ItemDefinition
var entry: Entry
var _unidentified := false
var cell: Vector3i:
	get: return Cell.at(tile, layer)


func _init(data: Entry, floor_index: int, offset := DROP_OFFSET) -> void:
	super(data.address[1], Vector2i.DOWN, "Loot bag", data.slots.size(), &"Open")
	entry = data
	layer = floor_index
	center += offset
	contents.restore(data.slots)
	if contents.capacity == 1:
		item = contents.definition_at(0)
		var details := contents.instance_at(0)
		title = item.display_name(details)
		_unidentified = not details.is_empty() and not details.identified
	contents.committed.connect(state_changed.emit)


func display_title() -> String:
	return item.unidentified_name() if _unidentified else super()


func actions() -> Array[StringName]:
	if contents.capacity == 1:
		return [&"Take", EXAMINE]
	return [&"Open", EXAMINE]


func action_cells(_action: StringName) -> Array[Vector2i]:
	return [tile]


func _observation() -> String:
	if contents.capacity > 1:
		return tr("A tied bag of loot.")
	var current := contents.definition_at(0)
	if not current:
		return ""
	if current.individual:
		return tr("{item}\n{description}").format({
			"item": display_title(), "description": tr(current.description)})
	return tr("{item} × {count}\n{description}").format({
		"item": display_title(), "count": contents.quantity_at(0), "description": tr(current.description)})


func perform(action: StringName) -> Result:
	if action == EXAMINE:
		return super(action)
	return Result.new(action == &"Open" and contents.capacity > 1)


func perform_for(action: StringName, bag: Inventory) -> Result:
	if action != &"Take":
		return perform(action)
	if not bag or contents.capacity != 1:
		return Result.new(false, tr("Action unavailable"))
	var count := contents.transfer_to(0, bag)
	if not count:
		return Result.new(false, tr("Bag full"), &"InventoryFull")
	var args := {"item": sentence_title(), "count": count, "left": contents.quantity_at(0)}
	if contents.used():
		return Result.new(true, tr("Took {item} × {count} · {left} left\nBag full").format(args))
	if count > 1:
		return Result.new(true, tr("Took {item} × {count}").format(args))
	return Result.new(true, tr("Took {item}").format(args))
