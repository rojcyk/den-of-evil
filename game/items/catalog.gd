extends RefCounted
## Register each definition once, keyed by its saved ID.

const ItemDefinition := preload("res://game/items/item_definition.gd")
const COINS := preload("res://game/items/coins.tres")
const ROPE := preload("res://game/items/rope.tres")
const CHEST_KEY := preload("res://game/items/chest_key.tres")
const HOUSE_KEY := preload("res://game/items/house_key.tres")

static var items: Dictionary[StringName, ItemDefinition] = {
	COINS.id: COINS, ROPE.id: ROPE, CHEST_KEY.id: CHEST_KEY, HOUSE_KEY.id: HOUSE_KEY,
}


static func _static_init() -> void:
	items.make_read_only()
