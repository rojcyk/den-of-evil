extends RefCounted
## The player's bag and result listeners outlive individual map controllers.

const Actor := preload("res://game/world/interaction_controller.gd")
const Interactable := preload("res://game/world/interactable.gd")
const ItemSession := preload("res://game/items/item_session.gd")

signal resolved(target: Interactable, action: StringName, result: Interactable.Result)

var items := ItemSession.new()
var actor: Actor


func attach(player: Actor) -> void:
	assert(not actor)
	actor = player
	actor.removed.connect(_detach, CONNECT_ONE_SHOT)
	items.attach(actor)
	actor.resolved.connect(resolved.emit)


func _detach() -> void:
	actor.resolved.disconnect(resolved.emit)
	actor = null
