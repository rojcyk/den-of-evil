extends RefCounted
## The player's statistics, bag and result listeners outlive map controllers.

const Actor := preload("res://game/world/interaction_controller.gd")
const Interactable := preload("res://game/world/interactable.gd")
const ItemSession := preload("res://game/items/item_session.gd")
const Stats := preload("res://game/characters/character_stats.gd")

signal resolved(target: Interactable, action: StringName, result: Interactable.Result)

var items := ItemSession.new()
var stats := Stats.create()
var actor: Actor


func attach(player: Actor, restored_stats: Stats = null) -> void:
	assert(not actor)
	if restored_stats:
		stats = restored_stats
	actor = player
	actor.stats = stats
	actor.removed.connect(_detach, CONNECT_ONE_SHOT)
	items.attach(actor)
	actor.resolved.connect(resolved.emit)


func _detach() -> void:
	actor.resolved.disconnect(resolved.emit)
	actor = null
