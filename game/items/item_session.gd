extends RefCounted
## An actor can manage their own bag anywhere. Access to external storage
## starts with a resolved interaction and expires on departure or closure.

const Inventory := preload("res://game/items/inventory.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Chest := preload("res://game/world/chest.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const STARTER_SLOTS := 20

signal container_changed

var bag := Inventory.new(STARTER_SLOTS)
var chest: Chest
var _actor: Actor


func _init(actor: Actor) -> void:
	_actor = actor
	_actor.resolved.connect(_on_result)


func _on_result(target: Interactable, action: StringName, result: Interactable.Result) -> void:
	if target is Chest and result.success and action in [&"Open", &"Search"]:
		if not _actor.in_reach(target, &"Search") or chest == target:
			return
		_release()
		chest = target
		chest.actions_changed.connect(check_access)
		chest.removed.connect(_release)
		container_changed.emit()


func check_access() -> void:
	if chest and not _actor.in_reach(chest, &"Search"):
		_release()


func _release() -> void:
	if chest:
		chest.actions_changed.disconnect(check_access)
		chest.removed.disconnect(_release)
		chest = null
		container_changed.emit()


func close() -> void:
	check_access()
	if chest:
		var target := chest
		_release()
		_actor.interact(target, &"Close")


func transfer(source: Inventory, index: int, destination: Inventory, slot := Inventory.AUTO) -> int:
	check_access()
	if not _available(source) or not _available(destination):
		return 0
	return source.transfer_to(index, destination, slot)


func take_all() -> int:
	check_access()
	return chest.contents.transfer_all_to(bag) if chest else 0


func _available(storage: Inventory) -> bool:
	return storage == bag or (chest and storage == chest.contents)
