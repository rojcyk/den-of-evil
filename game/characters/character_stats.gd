class_name CharacterStats
extends RefCounted
## One character's sources. Calculate from them on demand so neither attachment
## nor loading a checkpoint can reapply an already counted bonus.

const Definition := preload("res://game/characters/character_definition.gd")
const PLAYER := preload("res://game/characters/traveller.tres")
const ATTRIBUTES := [&"strength", &"dexterity", &"vitality", &"intelligence", &"willpower"]
const RESISTANCES := [
	&"fire_resistance", &"cold_resistance", &"lightning_resistance",
	&"poison_resistance", &"corruption_resistance", &"holy_resistance",
]
const SECONDARY := [&"max_health", &"max_mana", &"armor"] + RESISTANCES
const PERMANENT := &"permanent"
const EQUIPMENT := &"equipment"
const TEMPORARY := &"temporary"
const KINDS := [PERMANENT, EQUIPMENT, TEMPORARY]
# Keep even a full set of signed modifiers multiplied by the largest
# coefficient within a 64-bit integer, including when reading untrusted saves.
const MAX_VALUE := 1_000_000
const MAX_SOURCES_PER_KIND := 4096

signal changed

var definition: Definition:
	get: return _definition

var _definition: Definition
var _base: Dictionary[StringName, int] = {}
var _sources := {PERMANENT: {}, EQUIPMENT: {}, TEMPORARY: {}}


static func create(authored: Definition = PLAYER) -> CharacterStats:
	if not authored or String(authored.id).strip_edges().is_empty() or (authored == PLAYER and not authored.player):
		return null
	var stats := CharacterStats.new()
	stats._definition = authored
	for stat: StringName in ATTRIBUTES + SECONDARY + [&"health_per_vitality", &"mana_per_intelligence"]:
		var value: int = authored.get(stat)
		var minimum := -MAX_VALUE if stat in RESISTANCES else 0
		if value < minimum or value > MAX_VALUE:
			return null
		if stat in ATTRIBUTES:
			stats._base[stat] = value
	return stats


func base(stat: StringName) -> int:
	if stat in SECONDARY:
		return _definition.get(stat)
	return _base.get(stat, 0)


func set_base(attribute: StringName, value: int) -> bool:
	if attribute not in ATTRIBUTES or value < 0 or value > MAX_VALUE:
		return false
	if _base[attribute] != value:
		_base[attribute] = value
		changed.emit()
	return true


## A source owns its entire bundle. Replacing it removes any prior properties
## omitted from the new bundle. Use an item's instance ID for equipment.
func set_modifier(kind: StringName, id: StringName, values: Dictionary) -> bool:
	if kind not in KINDS or not _valid_modifier(kind, id, values):
		return false
	var group: Dictionary = _sources[kind]
	if not group.has(id) and group.size() >= MAX_SOURCES_PER_KIND:
		return false
	if group.get(id) != values:
		group[id] = values.duplicate()
		changed.emit()
	return true


func remove_modifier(kind: StringName, id: StringName) -> bool:
	if kind not in KINDS or not _sources[kind].erase(id):
		return false
	changed.emit()
	return true


func contribution(kind: StringName, stat: StringName) -> int:
	var total := 0
	if kind in KINDS:
		for id in _sources[kind]:
			total += _sources[kind][id].get(stat, 0)
	return total


func qualifying(attribute: StringName, candidate_id: StringName = &"") -> int:
	if attribute not in ATTRIBUTES:
		return 0
	var gear := contribution(EQUIPMENT, attribute)
	if _sources[EQUIPMENT].has(candidate_id):
		gear -= _sources[EQUIPMENT][candidate_id].get(attribute, 0)
	return base(attribute) + contribution(PERMANENT, attribute) + gear


func meets_requirements(minimums: Dictionary, candidate_id: StringName = &"") -> bool:
	for key in minimums:
		if not key is StringName or key not in ATTRIBUTES or not minimums[key] is int \
				or minimums[key] < 0 or qualifying(key, candidate_id) < minimums[key]:
			return false
	return true


func effective(stat: StringName) -> int:
	if stat in ATTRIBUTES:
		return qualifying(stat) + contribution(TEMPORARY, stat)
	var total := base(stat)
	for kind: StringName in KINDS:
		total += contribution(kind, stat)
	match stat:
		&"max_health":
			return maxi(1, total + effective(&"vitality") * _definition.health_per_vitality)
		&"max_mana":
			return maxi(1, total + effective(&"intelligence") * _definition.mana_per_intelligence)
		&"armor":
			return maxi(0, total)
	return mini(75, total) if stat in RESISTANCES else 0


func snapshot() -> Dictionary:
	var data := _sources.duplicate(true)
	data[&"base"] = {}
	data.base.merge(_base)
	return data


func restore(data: Variant) -> bool:
	if not data is Dictionary or data.size() != KINDS.size() + 1 or not data.get(&"base") is Dictionary:
		return false
	if data.base.size() != ATTRIBUTES.size():
		return false
	for key in data.base:
		if not key is StringName or key not in ATTRIBUTES or not data.base[key] is int \
				or data.base[key] < 0 or data.base[key] > MAX_VALUE:
			return false
	var groups := {}
	for kind: StringName in KINDS:
		var group: Variant = data.get(kind)
		if not group is Dictionary or group.size() > MAX_SOURCES_PER_KIND:
			return false
		groups[kind] = {}
		for id in group:
			if not _valid_modifier(kind, id, group[id]):
				return false
			groups[kind][id] = group[id].duplicate()
	if _base != data.base or _sources != groups:
		_base.assign(data.base)
		_sources = groups
		changed.emit()
	return true


func _valid_modifier(kind: StringName, id: Variant, values: Variant) -> bool:
	if kind == EQUIPMENT and not _definition.player:
		return false
	if not id is StringName or String(id).strip_edges().is_empty() or not values is Dictionary or values.is_empty():
		return false
	for key in values:
		if not key is StringName or (key not in ATTRIBUTES and key not in SECONDARY) \
				or not values[key] is int or values[key] < -MAX_VALUE or values[key] > MAX_VALUE:
			return false
	return true
