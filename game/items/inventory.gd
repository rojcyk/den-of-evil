extends RefCounted
## Scene-independent slot storage. A transfer publishes changes only after
## both inventories agree on the quantity moved.

const Catalog := preload("res://game/items/catalog.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
const AUTO := -1

signal changed
## Internal state owners commit both endpoints before a changed listener
## can request a save or leave the map during a deposit.
signal committed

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


func has_item(item: StringName) -> bool:
	for stack in _slots:
		if stack and stack.item == item:
			return true
	return false


func item_at(index: int) -> StringName:
	if index < 0 or index >= capacity or not _slots[index]:
		return &""
	return _slots[index].item


func quantity_at(index: int) -> int:
	return _slots[index].quantity if item_at(index) != &"" else 0


func definition_at(index: int) -> ItemDefinition:
	return _items.get(item_at(index))


func snapshot() -> Array:
	var slots := []
	slots.resize(capacity)
	for i in capacity:
		if _slots[i]:
			slots[i] = [_slots[i].item, _slots[i].quantity]
	return slots


static func valid_slots(slots: Variant, size: int, items := Catalog.items) -> bool:
	if not slots is Array or slots.size() != size:
		return false
	for slot in slots:
		if slot == null:
			continue
		if not slot is Array or slot.size() != 2 or not slot[0] is StringName \
				or not items.has(slot[0]) or not slot[1] is int or slot[1] <= 0:
			return false
		if items[slot[0]].is_key and slot[1] != 1:
			return false
	return true


func restore(slots: Array, before_changed := Callable()) -> bool:
	if not valid_slots(slots, capacity, _items):
		return false
	# Preserve exact slots and previously legal quantities after a limit change.
	for i in capacity:
		_slots[i] = Stack.new(slots[i][0], slots[i][1]) if slots[i] != null else null
	committed.emit()
	if before_changed.is_valid():
		before_changed.call()
	changed.emit()
	return true


# Initial contents and later rewards use the same stacking rules as a transfer.
func add(item: StringName, quantity: int) -> int:
	var placed := _place(item, quantity, AUTO)
	if placed > 0:
		committed.emit()
		changed.emit()
	return placed


func transfer_to(index: int, destination, slot := AUTO) -> int:
	if not destination or (destination == self and slot in [index, AUTO]):
		return 0
	var moved := _move_stack(index, destination, slot)
	if moved > 0:
		_notify_transfer(destination)
	return moved


# A ground drop moves an intact stack, even after a stack limit reduction.
# Publish the ground object before observers can save or change maps.
func drop_stack(index: int, place: Callable) -> bool:
	if not quantity_at(index) or not place.is_valid():
		return false
	var stack := _slots[index]
	_slots[index] = null
	if not place.call(stack.item, stack.quantity):
		_slots[index] = stack
		return false
	committed.emit()
	changed.emit()
	return true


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
	committed.emit()
	if destination != self:
		destination.committed.emit()
	changed.emit()
	if destination != self:
		destination.changed.emit()


func _place(item: StringName, quantity: int, slot: int) -> int:
	if quantity <= 0 or item == &"" or slot < AUTO or slot >= capacity:
		return 0
	var definition: ItemDefinition = _items.get(item)
	if not definition or definition.stack_limit <= 0:
		return 0
	var limit := 1 if definition.is_key else definition.stack_limit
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
