extends RefCounted
## Fixed, already resolved copies. Each source reserves its ID here once.
## Reopening storage or restoring a checkpoint never allocates another ID.

const Catalog := preload("res://game/items/catalog.gd")
const IRON_SWORD := Catalog.IRON_SWORD
static var items := Catalog.items

const KNOWN := {
	"instance_id": &"sample_iron_sword_1", "level": 3,
	"properties": {&"strength": 2}, "identified": true,
}
const UNIDENTIFIED := {
	"instance_id": &"sample_iron_sword_2", "level": 7,
	"properties": {&"strength": 4, &"dexterity": 1}, "identified": false,
	"unique_id": &"oathkeeper",
}
