extends RefCounted
## An actor can manage their own bag anywhere. Access to external storage
## starts with a resolved interaction and expires on departure or closure.

const Inventory := preload("res://game/items/inventory.gd")
const Interactable := preload("res://game/world/interactable.gd")
const ItemContainer := preload("res://game/world/item_container.gd")
const Stash := preload("res://game/world/stash.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const STARTER_SLOTS := 20

signal container_changed
## One outcome per withdrawal. A mixed Take All has no single material.
signal withdrawn(item: ItemDefinition, quantity: int, slots: PackedInt32Array)

var bag := Inventory.new(STARTER_SLOTS)
var stash: Inventory
var container: ItemContainer:
	get: return _container
## Resolve against this character. A retired locker never holds their inventory.
var active_storage: Inventory:
	get:
		if _container is Stash and not _container.preview:
			return stash
		return _container.contents if _container else null

var _container: ItemContainer
var _actor: Actor


func _init(actor: Actor = null, stash_slots := Stash.SLOTS) -> void:
	stash = Inventory.new(maxi(1, stash_slots))
	if actor:
		attach(actor)


func attach(actor: Actor) -> void:
	assert(not _actor, "Remove the previous actor before attaching another.")
	_actor = actor
	_actor.inventory = bag
	_actor.active_access = _held_container
	_actor.resolved.connect(_on_result)
	_actor.removed.connect(_detach, CONNECT_ONE_SHOT)


func _detach() -> void:
	_actor.resolved.disconnect(_on_result)
	_actor = null
	_set_container(null)


func _on_result(target: Interactable, action: StringName, result: Interactable.Result) -> void:
	var storage := target as ItemContainer
	if not result.success or not storage or not storage.grants_access(action):
		return
	if _actor and _actor.in_reach(storage, storage.access_action):
		_set_container(storage)


func _set_container(target: ItemContainer) -> void:
	if target == _container:
		return
	var previous := _container
	if previous:
		previous.actions_changed.disconnect(check_access)
		previous.removed.disconnect(check_access)
	_container = target
	if _container:
		_container.actions_changed.connect(check_access)
		_container.removed.connect(check_access)
	if _container is Stash:
		_container._set_browsing(true)
	if previous is Stash:
		previous._set_browsing(false)
	container_changed.emit()


func _held_container() -> ItemContainer:
	# A departure can be redirected before the next access check. Pin the
	# target until that check actually revokes the session's access.
	return _container


func check_access() -> ItemContainer:
	if _container and not _actor.in_reach(_container, _container.access_action):
		_set_container(null)
		return null
	return _container


func close() -> void:
	var target := check_access()
	if not target:
		return
	_set_container(null)
	# A listener can issue a new command or remove the actor during dismissal.
	if _actor and not _container and not target.close_action.is_empty() \
			and _actor.in_reach(target, target.close_action):
		_actor.interact(target, target.close_action)


func transfer(source: Inventory, index: int, destination: Inventory, slot := Inventory.AUTO) -> int:
	check_access()
	if not _available(source) or not _available(destination):
		return 0
	if destination == bag and source != bag and source.quantity_at(index):
		return _withdraw(source, index, slot)
	return source.transfer_to(index, destination, slot)


func take_all() -> int:
	if not check_access() or not active_storage.used():
		return 0
	return _withdraw(active_storage, Inventory.AUTO, Inventory.AUTO)


func _withdraw(source: Inventory, index: int, slot: int) -> int:
	# The last transfer can retire a bag and close both panels synchronously.
	var actor := _actor
	var before := bag.snapshot()
	var count := source.transfer_all_to(bag) if index == Inventory.AUTO else source.transfer_to(index, bag, slot)
	if _actor != actor:
		return count
	var received := PackedInt32Array()
	var item: ItemDefinition
	for i in bag.capacity:
		if bag.quantity_at(i) > (before[i][1] if before[i] else 0):
			if received.is_empty():
				item = bag.definition_at(i)
			elif item != bag.definition_at(i):
				item = null
			received.append(i)
	withdrawn.emit(item, count, received)
	return count


func drop(index: int) -> bool:
	if not _actor or not _actor.place_drop.is_valid():
		return false
	return bag.drop_stack(index, _actor.place_drop.bind(_actor.location))


func _available(storage: Inventory) -> bool:
	return storage == bag or (storage and storage == active_storage)
