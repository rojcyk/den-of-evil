extends RefCounted
## The player's statistics, bag, stash and result listeners outlive map controllers.

const Actor := preload("res://game/world/interaction_controller.gd")
const Interactable := preload("res://game/world/interactable.gd")
const ItemSession := preload("res://game/items/item_session.gd")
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
