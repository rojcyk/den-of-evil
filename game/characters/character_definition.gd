class_name CharacterDefinition
extends "res://game/entity_definition.gd"
## Shared starting values and tuning. A character's changes live in CharacterStats.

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

@export_group("Defenses")
@export var armor := 0
@export var fire_resistance := 0
@export var cold_resistance := 0
@export var lightning_resistance := 0
@export var poison_resistance := 0
@export var corruption_resistance := 0
@export var holy_resistance := 0


func category() -> Category:
	return Category.PLAYER if player else Category.NPC
