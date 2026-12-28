extends RefCounted
## Register each definition once, keyed by its saved ID.

const ItemDefinition := preload("res://game/items/item_definition.gd")
const COINS := preload("res://game/items/coins.tres")

static var items: Dictionary[StringName, ItemDefinition] = {COINS.id: COINS}


static func _static_init() -> void:
	items.make_read_only()
