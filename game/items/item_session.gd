extends RefCounted
## An actor can manage their own bag anywhere. Access to external storage
## starts with a resolved interaction and expires on departure or closure.

const Inventory := preload("res://game/items/inventory.gd")
const Interactable := preload("res://game/world/interactable.gd")
const ItemContainer := preload("res://game/world/item_container.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const STARTER_SLOTS := 20

signal container_changed

var bag := Inventory.new(STARTER_SLOTS)
var container: ItemContainer:
	get: return _container

var _container: ItemContainer
var _actor: Actor


func _init(actor: Actor = null) -> void:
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
	if _container:
		_container.actions_changed.disconnect(check_access)
		_container.removed.disconnect(check_access)
	_container = target
	if _container:
		_container.actions_changed.connect(check_access)
		_container.removed.connect(check_access)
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
	return source.transfer_to(index, destination, slot)


func take_all() -> int:
	var target := check_access()
	return target.contents.transfer_all_to(bag) if target else 0


func drop(index: int) -> bool:
	if not _actor or not _actor.place_drop.is_valid():
		return false
	return bag.drop_stack(index, _actor.place_drop.bind(_actor.location))


func _available(storage: Inventory) -> bool:
	return storage == bag or (_container and storage == _container.contents)
