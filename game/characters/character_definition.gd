class_name CharacterDefinition
extends "res://game/entity_definition.gd"
## Shared starting values and tuning. A character's changes live in CharacterStats.

const MAX_VALUE := 1_000_000
const ATTRIBUTES := [&"strength", &"dexterity", &"vitality", &"intelligence", &"willpower"]
const PLAYER_RESISTANCES := [
	&"fire_resistance", &"cold_resistance", &"lightning_resistance",
	&"poison_resistance", &"corruption_resistance",
]
const HOLY := &"holy_resistance"
const VITALS := [&"max_health", &"max_mana", &"armor"]
const COMBAT := [&"accuracy", &"evasion", &"critical_chance"]
const EXPLORATION := [&"walking_speed", &"sight_distance", &"light_radius", &"light_duration"]
const LOOT := [&"magic_find", &"gold_find"]
const PLAYER_SECONDARY := VITALS + PLAYER_RESISTANCES + COMBAT + EXPLORATION + LOOT
const BASE_CRITICAL_CHANCE := 5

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

@export_group("Combat")
## Percentage points. Attack definitions can adjust these for a specific hit.
@export var accuracy := 0
@export var evasion := 0
@export var critical_chance := BASE_CRITICAL_CHANCE
## Provisional tuning. Start at the current practice values for a new traveller.
@export var dexterity_threshold := 10
@export var dexterity_per_accuracy := 5
@export var dexterity_per_evasion := 5
@export var dexterity_per_critical_chance := 10

@export_group("Exploration")
## Percent of the actor's normal speed. Sight is measured in tiles.
@export var walking_speed := 100
@export var sight_distance := 8
## Percentage bonuses to the carried light's own values.
@export var light_radius := 0
@export var light_duration := 0

@export_group("Loot")
@export var magic_find := 0
@export var gold_find := 0
## Internal bonus to ordinary draws. Never included in player-facing lists.
@export var item_quantity := 0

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
