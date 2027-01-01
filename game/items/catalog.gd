extends RefCounted
## Register each definition once, keyed by its saved ID.

const ItemDefinition := preload("res://game/items/item_definition.gd")
const COINS := preload("res://game/items/coins.tres")
const ROPE := preload("res://game/items/rope.tres")
const CHEST_KEY := preload("res://game/items/chest_key.tres")
const HOUSE_KEY := preload("res://game/items/house_key.tres")
const CHURCH_KEY := preload("res://game/items/church_key.tres")
const IRON_SWORD := preload("res://game/items/iron_sword.tres")
const IRON_RING := preload("res://game/items/iron_ring.tres")
const IRON_BREASTPLATE := preload("res://game/items/iron_breastplate.tres")
const IRON_SHIELD := preload("res://game/items/iron_shield.tres")
const IRON_TWO_HANDED_SWORD := preload("res://game/items/iron_two_handed_sword.tres")

const DEFINITIONS: Array[ItemDefinition] = [
	COINS, ROPE, CHEST_KEY, HOUSE_KEY, CHURCH_KEY,
	IRON_SWORD, IRON_RING, IRON_BREASTPLATE, IRON_SHIELD, IRON_TWO_HANDED_SWORD,
]

static var items: Dictionary[StringName, ItemDefinition] = {}
static var load_error := ""


static func _static_init() -> void:
	load_error = validation_error(DEFINITIONS)
	if load_error.is_empty():
		for definition in DEFINITIONS:
			items[definition.id] = definition
	items.make_read_only()


static func validation_error(definitions: Array[ItemDefinition]) -> String:
	var ids: Dictionary[StringName, bool] = {}
	for definition in definitions:
		if not definition or String(definition.id).strip_edges().is_empty():
			return "Every item definition needs an ID."
		if ids.has(definition.id):
			return "Duplicate item definition ID '%s'." % definition.id
		if definition.individual and not definition.valid_equipment():
			return "Invalid equipment definition '%s'." % definition.id
		ids[definition.id] = true
	return ""
