extends RefCounted
## The player's statistics, bag, stash and result listeners outlive map controllers.

const Actor := preload("res://game/world/interaction_controller.gd")
const Interactable := preload("res://game/world/interactable.gd")
const ItemSession := preload("res://game/items/item_session.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Pools := preload("res://game/characters/resource_pools.gd")
const CombatRolls := preload("res://game/combat/combat_rolls.gd")

signal resolved(target: Interactable, action: StringName, result: Interactable.Result)

var items := ItemSession.new()
var combat := CombatRolls.new()
var pools := Pools.character(Stats.create())
var stats: Stats:
	get: return pools.stats if pools else null
var actor: Actor


func attach(player: Actor, restored: Pools = null) -> void:
	assert(not actor)
	if restored:
		pools = restored
	actor = player
	actor.pools = pools
	actor.removed.connect(_detach, CONNECT_ONE_SHOT)
	items.attach(actor)
	actor.resolved.connect(resolved.emit)


func _detach() -> void:
	actor.resolved.disconnect(resolved.emit)
	actor = null


## Plan with detached records. There is no yield or notification between
## checking the selected instance and committing both sides of the exchange.
func _exchange_equipment(index: int, slot: StringName, expected_id: StringName) -> String:
	var bag := items.bag
	var worn := stats.loadout()
	var owner := stats.owning_slot(slot)
	var contents := bag.snapshot()
	var incoming: Array = []
	var displaced := [owner]
	if index == Inventory.AUTO:
		if not worn.has(owner) or worn[owner][2].instance_id != expected_id:
			return tr("That item is no longer equipped.")
	else:
		var details := bag.instance_at(index)
		if details.is_empty() or details.instance_id != expected_id:
			return tr("That item is no longer there.")
		if not details.identified:
			return tr("Identify this item before equipping it.")
		var item := bag.definition_at(index)
		if not item or slot not in item.equipment_slots():
			return tr("That item does not fit this slot.")
		if item.equip_kind == &"two_handed":
			displaced.append(&"off_hand")
		incoming = contents[index]
		contents[index] = null

	# Return the first displaced piece to the vacated slot. A sword and
	# shield need a second free space before a two-hander can replace them.
	var destination := index
	for previous in displaced:
		if not worn.has(previous):
			continue
		if destination == Inventory.AUTO:
			destination = contents.find(null)
		if destination == -1:
			return tr("Not enough space in Bag.")
		contents[destination] = worn[previous]
		worn.erase(previous)
		destination = Inventory.AUTO
	if not incoming.is_empty():
		worn[slot] = incoming

	var candidate := stats._prepare_loadout(worn, bag._items)
	if not candidate:
		return tr("Cannot equip this combination.")
	var ownership := Inventory.Ownership.new()
	var external := items.active_storage
	if not stats._claim_equipment(ownership, candidate) or not items.stash.claim_instances(ownership) \
			or (external and external != items.stash and not external.claim_instances(ownership)) \
			or not Inventory.valid_slots(contents, bag.capacity, bag._items, ownership):
		return tr("Item ownership changed.")
	if not incoming.is_empty() and not candidate.active.has(expected_id):
		return Stats.requirement_message(self, candidate.missing(expected_id))
	bag._exchange_equipment(contents, stats._commit_loadout.bind(candidate))
	return ""
