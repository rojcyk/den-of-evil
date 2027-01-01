class_name CharacterDefinition
extends "res://game/entity_definition.gd"
## Shared starting values and tuning. A character's changes live in CharacterStats.

const PLAYER_RESISTANCES := [
	&"fire_resistance", &"cold_resistance", &"lightning_resistance",
	&"poison_resistance", &"corruption_resistance",
]
const HOLY := &"holy_resistance"

@export var player := false

@export_group("Attributes")
@export var strength := 10
@export var dexterity := 10
@export var vitality := 10
@export var intelligence := 10
@export var willpower := 10

@export_group("Resources")
@export var max_health := 50
@export var health_per_vitality := 5
@export var max_mana := 20
@export var mana_per_intelligence := 3
## -1 starts full. Explicit starting amounts are limited by the effective maxima.
@export var starting_health := -1.0
@export var starting_mana := -1.0

@export_group("Defenses")
@export var armor := 0
@export var fire_resistance := 0
@export var cold_resistance := 0
@export var lightning_resistance := 0
@export var poison_resistance := 0
@export var corruption_resistance := 0
## NPCs only. Players can deal Holy damage but have no Holy defense.
@export var holy_resistance := 0
## Resistance statistic IDs, e.g. fire_resistance. Separate from condition immunity.
@export var damage_immunities: Array[StringName] = []


func category() -> Category:
	return Category.PLAYER if player else Category.NPC
