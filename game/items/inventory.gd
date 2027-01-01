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

## Use one set per decode across all owners, including unloaded storage.
class Ownership:
	var _claimed: Dictionary[StringName, bool] = {}

	func claim(id: StringName) -> bool:
		if _claimed.has(id):
			return false
		_claimed[id] = true
		return true


class Stack:
	var item: StringName
	var quantity: int

	func _init(id: StringName, count: int) -> void:
		item = id
		quantity = count

	func snapshot() -> Array:
		return [item, quantity]


class Individual extends Stack:
	var instance_id: StringName
	var level: int
	var properties: Dictionary[StringName, int] = {}
	var identified: bool
	var unique_id: StringName

	func _init(id: StringName, data: Dictionary) -> void:
		super(id, 1)
		instance_id = data.instance_id
		level = data.level
		properties.assign(data.properties)
		identified = data.identified
		unique_id = data.get("unique_id", &"")

	func details() -> Dictionary:
		var data := {
			"instance_id": instance_id, "level": level,
			"properties": {}, "identified": identified,
		}
		data.properties.merge(properties)
		if not unique_id.is_empty():
			data["unique_id"] = unique_id
		return data

	func snapshot() -> Array:
		return [item, 1, details()]

	static func valid(data: Variant, definition: ItemDefinition) -> bool:
		if not definition or String(definition.id).strip_edges().is_empty() \
				or not definition.individual or definition.is_key or not data is Dictionary:
			return false
		if not data.get("instance_id") is StringName or String(data.instance_id).strip_edges().is_empty() \
				or not data.get("level") is int or data.level <= 0 or not data.get("identified") is bool \
				or not data.get("properties") is Dictionary:
			return false
		for id in data.properties:
			if not id is StringName or String(id).strip_edges().is_empty() \
					or id not in definition.property_ids or not data.properties[id] is int:
				return false
		if data.has("unique_id"):
			return data.size() == 5 and data.unique_id is StringName \
				and not String(data.unique_id).strip_edges().is_empty() and data.unique_id in definition.unique_ids
		return data.size() == 4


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


## Simulation query including hidden rolls. The caller owns the returned values.
func instance_at(index: int) -> Dictionary:
	if index < 0 or index >= capacity or not _slots[index] is Individual:
		return {}
	return _slots[index].details()


func snapshot() -> Array:
	var slots := []
	slots.resize(capacity)
	for i in capacity:
		if _slots[i]:
			slots[i] = _slots[i].snapshot()
	return slots


static func valid_slots(slots: Variant, size: int, items := Catalog.items,
		ownership: Ownership = Ownership.new()) -> bool:
	if not slots is Array or slots.size() != size:
		return false
	for slot in slots:
		if slot == null:
			continue
		if not slot is Array or slot.size() < 2 or not slot[0] is StringName \
				or not slot[1] is int or slot[1] <= 0:
			return false
		var definition: ItemDefinition = items.get(slot[0])
		if not definition or definition.id != slot[0]:
			return false
		if definition.individual:
			if not ownership or slot.size() != 3 or slot[1] != 1 or not Individual.valid(slot[2], definition) \
					or not ownership.claim(slot[2].instance_id):
				return false
		elif slot.size() != 2 or (definition.is_key and slot[1] != 1):
			return false
	return true


func restore(slots: Array, before_changed := Callable()) -> bool:
	if not valid_slots(slots, capacity, _items):
		return false
	_replace_slots(slots)
	_notify_changes(self, before_changed)
	return true


# WorldSnapshot has already checked capacity, slot data and ownership across
# all inventories. Installation after map teardown must be indivisible.
func _restore_validated_pair(slots: Array, other, other_slots: Array, before_changed: Callable) -> void:
	_replace_slots(slots)
	other._replace_slots(other_slots)
	_notify_changes(other, before_changed)


func _replace_slots(slots: Array) -> void:
	# Preserve exact slots and previously legal quantities after a limit change.
	for i in capacity:
		var slot: Variant = slots[i]
		if slot == null:
			_slots[i] = null
		elif slot.size() == 3:
			_slots[i] = Individual.new(slot[0], slot[2])
		else:
			_slots[i] = Stack.new(slot[0], slot[1])


# Initial contents and later rewards use the same stacking rules as a transfer.
func add(item: StringName, quantity: int, before_commit := Callable()) -> int:
	var placed := _place(item, quantity, AUTO)
	if placed > 0:
		# A discovery must already be recorded if a listener saves the new bag.
		if before_commit.is_valid():
			before_commit.call()
		committed.emit()
		changed.emit()
	return placed


func add_instance(item: StringName, data: Dictionary) -> bool:
	if not _place_instance(item, data, AUTO):
		return false
	committed.emit()
	changed.emit()
	return true


func transfer_to(index: int, destination, slot := AUTO) -> int:
	if not destination or (destination == self and slot in [index, AUTO]):
		return 0
	var moved := _move_stack(index, destination, slot)
	if moved > 0:
		_notify_changes(destination)
	return moved


# A ground drop moves an intact stack, even after a stack limit reduction.
# Publish the ground object before observers can save or change maps.
func drop_stack(index: int, place: Callable) -> bool:
	if not quantity_at(index) or not place.is_valid():
		return false
	var stack := _slots[index]
	# Older placement callbacks accept only (item, quantity). Never hand
	# them an individual whose identity they cannot carry to the ground.
	var compact := place.get_argument_count() == 2
	if compact and stack is Individual:
		return false
	_slots[index] = null
	if not place.callv([stack.item, stack.quantity] if compact else [stack.snapshot()]):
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
		_notify_changes(destination)
	return moved


func _move_stack(index: int, destination, slot: int) -> int:
	if item_at(index) == &"":
		return 0
	var source := _slots[index]
	if source is Individual:
		if destination == self:
			if slot < 0 or slot >= capacity or _slots[slot]:
				return 0
			_slots[slot] = source
		elif not destination._place_instance(source.item, source.details(), slot):
			return 0
		_slots[index] = null
		return 1
	var moved: int = destination._place(source.item, source.quantity, slot)
	if moved > 0:
		source.quantity -= moved
		if source.quantity == 0:
			_slots[index] = null
	return moved


func _notify_changes(destination, before_changed := Callable()) -> void:
	committed.emit()
	if destination != self:
		destination.committed.emit()
	if before_changed.is_valid():
		before_changed.call()
	changed.emit()
	if destination != self:
		destination.changed.emit()


func _place_instance(item: StringName, data: Dictionary, slot: int) -> bool:
	if slot == AUTO:
		slot = _slots.find(null)
	if slot < 0 or slot >= capacity or _slots[slot]:
		return false
	var definition: ItemDefinition = _items.get(item)
	if not Individual.valid(data, definition) or definition.id != item:
		return false
	for stack in _slots:
		if stack is Individual and stack.instance_id == data.instance_id:
			return false
	_slots[slot] = Individual.new(item, data)
	return true


func _place(item: StringName, quantity: int, slot: int) -> int:
	if quantity <= 0 or item == &"" or slot < AUTO or slot >= capacity:
		return 0
	var definition: ItemDefinition = _items.get(item)
	if not definition or definition.individual or definition.stack_limit <= 0:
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
