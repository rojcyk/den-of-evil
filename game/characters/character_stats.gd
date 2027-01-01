class_name CharacterStats
extends RefCounted
## One character's sources. Calculate from them on demand so neither attachment
## nor loading a checkpoint can reapply an already counted bonus.

const Definition := preload("res://game/characters/character_definition.gd")
const PLAYER := preload("res://game/characters/traveller.tres")
const ATTRIBUTES := [&"strength", &"dexterity", &"vitality", &"intelligence", &"willpower"]
const PLAYER_RESISTANCES := Definition.PLAYER_RESISTANCES
const PLAYER_SECONDARY := [&"max_health", &"max_mana", &"armor"] + PLAYER_RESISTANCES
const RESISTANCES := PLAYER_RESISTANCES + [Definition.HOLY]
const SECONDARY := PLAYER_SECONDARY + [Definition.HOLY]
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
	if not valid_immunities(authored.damage_immunities):
		return null
	if authored.player and (authored.holy_resistance != 0 or Definition.HOLY in authored.damage_immunities):
		return null
	for start: float in [authored.starting_health, authored.starting_mana]:
		if not is_finite(start) or (start < 0.0 and start != -1.0):
			return null
	var stats := CharacterStats.new()
	stats._definition = authored
	for stat: StringName in ATTRIBUTES + stats._secondary() + [&"health_per_vitality", &"mana_per_intelligence"]:
		var value: int = authored.get(stat)
		var minimum := -MAX_VALUE if stat in RESISTANCES else 0
		if value < minimum or value > MAX_VALUE:
			return null
		if stat in ATTRIBUTES:
			stats._base[stat] = value
	return stats


static func valid_immunities(ids: Array[StringName]) -> bool:
	for id in ids:
		if id not in RESISTANCES or ids.count(id) != 1:
			return false
	return true


## Exceptional protection replaces ordinary positive points. Negative points
## still reduce it, including a weakness authored on the target itself.
static func resistance(authored: int, immune: bool, modifiers := 0) -> int:
	if immune:
		return 90 + mini(0, authored) + mini(0, modifiers)
	return mini(75, authored + modifiers)


func _secondary() -> Array:
	return PLAYER_SECONDARY if _definition.player else SECONDARY


func base(stat: StringName) -> int:
	if stat in _secondary():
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


func contribution(kind: StringName, stat: StringName, reductions_only := false) -> int:
	var total := 0
	if kind in KINDS:
		for id in _sources[kind]:
			var amount: int = _sources[kind][id].get(stat, 0)
			total += mini(0, amount) if reductions_only else amount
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
	if stat not in _secondary():
		return 0
	var immune := stat in definition.damage_immunities
	var modifiers := 0
	for kind: StringName in KINDS:
		modifiers += contribution(kind, stat, immune)
	if stat in RESISTANCES:
		return resistance(base(stat), immune, modifiers)
	var total := base(stat) + modifiers
	match stat:
		&"max_health":
			return maxi(1, total + effective(&"vitality") * _definition.health_per_vitality)
		&"max_mana":
			return maxi(1, total + effective(&"intelligence") * _definition.mana_per_intelligence)
		&"armor":
			return maxi(0, total)
	return 0


func snapshot() -> Dictionary:
	var data := _sources.duplicate(true)
	data[&"base"] = {}
	data.base.merge(_base)
	return data


func restore(data: Variant) -> bool:
	return _load_sources(data, false)


## Only the versioned checkpoint reader may retire a legacy player defense.
func _load_sources(data: Variant, retire_holy: bool) -> bool:
	if retire_holy and not _definition.player:
		return false
	if not data is Dictionary or data.size() != KINDS.size() + 1 or not data.get(&"base") is Dictionary:
		return false
	for key in data:
		if not key is StringName:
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
			if not _valid_modifier(kind, id, group[id], retire_holy):
				return false
			var values: Dictionary = group[id].duplicate()
			if retire_holy:
				values.erase(Definition.HOLY)
				if values.is_empty():
					continue
			groups[kind][id] = values
	if _base != data.base or _sources != groups:
		_base.assign(data.base)
		_sources = groups
		changed.emit()
	return true


func _valid_modifier(kind: StringName, id: Variant, values: Variant, retire_holy := false) -> bool:
	if kind == EQUIPMENT and not _definition.player:
		return false
	if not id is StringName or String(id).strip_edges().is_empty() or not values is Dictionary or values.is_empty():
		return false
	var allowed := SECONDARY if retire_holy else _secondary()
	for key in values:
		if not key is StringName or (key not in ATTRIBUTES and key not in allowed) \
				or not values[key] is int or values[key] < -MAX_VALUE or values[key] > MAX_VALUE:
			return false
	return true
