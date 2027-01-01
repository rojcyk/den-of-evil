extends RefCounted
## Fixed, already resolved copies. Each source reserves its ID here once.
## Reopening storage or restoring a checkpoint never allocates another ID.

const Catalog := preload("res://game/items/catalog.gd")
const IRON_SWORD := Catalog.IRON_SWORD
static var items := Catalog.items

const KNOWN := {
	"instance_id": &"sample_iron_sword_1", "level": 3,
	"identified": true,
	"inherent": {"id": &"edge", "tier": &"base", "value": 5},
	"magical": [{"id": &"strength", "tier": &"minor", "value": 2}],
}
const UNIDENTIFIED := {
	"instance_id": &"sample_iron_sword_2", "level": 7,
	"identified": false, "unique_id": &"oathkeeper",
	"inherent": {"id": &"edge", "tier": &"base", "value": 7},
	"magical": [
		{"id": &"strength", "tier": &"greater", "value": 4},
		{"id": &"dexterity", "tier": &"minor", "value": 1},
	],
}
