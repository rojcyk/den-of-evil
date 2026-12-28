extends RefCounted
## Scene-independent slot storage. A transfer publishes changes only after
## both inventories agree on the quantity moved.

const Catalog := preload("res://game/items/catalog.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
const AUTO := -1

signal changed

class Stack:
	var item: StringName
	var quantity: int

	func _init(id: StringName, count: int) -> void:
		item = id
		quantity = count

var capacity: int:
	get: return _slots.size()

var _slots: Array[Stack] = []
var _items: Dictionary[StringName, ItemDefinition]


func _init(size: int, items := Catalog.items) -> void:
	_slots.resize(maxi(0, size))
	_items = items


func used() -> int:
	return capacity - _slots.count(null)


func item_at(index: int) -> StringName:
	if index < 0 or index >= capacity or not _slots[index]:
		return &""
	return _slots[index].item


func quantity_at(index: int) -> int:
	return _slots[index].quantity if item_at(index) != &"" else 0


func definition_at(index: int) -> ItemDefinition:
	return _items.get(item_at(index))


# Initial contents and later rewards use the same stacking rules as a transfer.
func add(item: StringName, quantity: int) -> int:
	var placed := _place(item, quantity, AUTO)
	if placed > 0:
		changed.emit()
	return placed


func transfer_to(index: int, destination, slot := AUTO) -> int:
	if not destination or (destination == self and slot in [index, AUTO]):
		return 0
	var moved := _move_stack(index, destination, slot)
	if moved > 0:
		_notify_transfer(destination)
	return moved


func transfer_all_to(destination) -> int:
	if not destination or destination == self:
		return 0
	var moved := 0
	for index in capacity:
		moved += _move_stack(index, destination, AUTO)
	if moved > 0:
		_notify_transfer(destination)
	return moved


func _move_stack(index: int, destination, slot: int) -> int:
	if item_at(index) == &"":
		return 0
	var source := _slots[index]
	var moved: int = destination._place(source.item, source.quantity, slot)
	if moved > 0:
		source.quantity -= moved
		if source.quantity == 0:
			_slots[index] = null
	return moved


func _notify_transfer(destination) -> void:
	changed.emit()
	if destination != self:
		destination.changed.emit()


func _place(item: StringName, quantity: int, slot: int) -> int:
	if quantity <= 0 or item == &"" or slot < AUTO or slot >= capacity:
		return 0
	var definition: ItemDefinition = _items.get(item)
	if not definition or definition.stack_limit <= 0:
		return 0
	var limit := definition.stack_limit
	if slot != AUTO:
		return _fill(slot, item, quantity, limit)

	# Fill existing stacks first, even if a lower-numbered slot is empty.
	var remaining := quantity
	for occupied: bool in [true, false]:
		for i in capacity:
			if (_slots[i] != null) == occupied:
				remaining -= _fill(i, item, remaining, limit)
				if remaining == 0:
					return quantity
	return quantity - remaining


func _fill(index: int, item: StringName, quantity: int, limit: int) -> int:
	var stack := _slots[index]
	if not stack:
		stack = Stack.new(item, 0)
		_slots[index] = stack
	if stack.item != item or stack.quantity >= limit:
		return 0
	var moved := mini(quantity, limit - stack.quantity)
	stack.quantity += moved
	return moved
