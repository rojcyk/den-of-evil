class_name CharacterStats
extends RefCounted
## One character's sources. Calculate from them on demand so neither attachment
## nor loading a checkpoint can reapply an already counted bonus.

const StatLabels := preload("res://game/characters/stat_labels.gd")
const Definition := preload("res://game/characters/character_definition.gd")
const Gear := preload("res://game/characters/fixed_gear.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Item := preload("res://game/items/item_definition.gd")
const Catalog := preload("res://game/items/catalog.gd")
const PLAYER := preload("res://game/characters/traveller.tres")
const ATTRIBUTES := Definition.ATTRIBUTES
const PLAYER_RESISTANCES := Definition.PLAYER_RESISTANCES
const PLAYER_SECONDARY := Definition.PLAYER_SECONDARY
const _ALL_PLAYER_STATS := PLAYER_SECONDARY + [&"item_quantity"]
const RESISTANCES := PLAYER_RESISTANCES + [Definition.HOLY]
const SECONDARY := _ALL_PLAYER_STATS + [Definition.HOLY]
const PERMANENT := &"permanent"
const EQUIPMENT := &"equipment"
const TEMPORARY := &"temporary"
const KINDS := [PERMANENT, EQUIPMENT, TEMPORARY]
# Keep even a full set of signed modifiers multiplied by the largest
# coefficient within a 64-bit integer, including when reading untrusted saves.
const MAX_VALUE := Definition.MAX_VALUE
const MAX_SOURCES_PER_KIND := 4096

signal changed

var definition: Definition:
	get: return _definition

var _definition: Definition
var _base: Dictionary[StringName, int] = {}
var _gear := Gear.new()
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
	for step: int in [authored.dexterity_per_accuracy, authored.dexterity_per_evasion, authored.dexterity_per_critical_chance]:
		if step < 1 or step > MAX_VALUE:
			return null
	var tuning := [&"health_per_vitality", &"mana_per_intelligence", &"dexterity_threshold"]
	for stat: StringName in ATTRIBUTES + stats._secondary() + tuning:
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
	return _ALL_PLAYER_STATS if _definition.player else SECONDARY


func base(stat: StringName) -> int:
	if stat in _secondary():
		return _definition.get(stat)
	return _base.get(stat, 0)


func set_base(attribute: StringName, value: int) -> bool:
	if attribute not in ATTRIBUTES or value < 0 or value > MAX_VALUE:
		return false
	if _base[attribute] != value:
		_base[attribute] = value
		_publish()
	return true


## A source owns its entire bundle. Replacing it removes any prior properties
## omitted from the new bundle. Use an item's instance ID for equipment.
func set_modifier(kind: StringName, id: StringName, values: Dictionary) -> bool:
	if kind not in KINDS or not _valid_modifier(kind, id, values):
		return false
	var group: Dictionary = _sources[kind]
	if kind == EQUIPMENT and _gear.records.has(id):
		return false
	var count := group.size() + (_gear.records.size() if kind == EQUIPMENT else 0)
	if not group.has(id) and count >= MAX_SOURCES_PER_KIND:
		return false
	if group.get(id) != values:
		group[id] = values.duplicate()
		_publish()
	return true


func remove_modifier(kind: StringName, id: StringName) -> bool:
	if kind not in KINDS or not _sources[kind].erase(id):
		return false
	_publish()
	return true


## Replace the entire fixed set in one publication. This is a projection of
## owned records, including dormant copies, not a command to equip from a bag.
func set_gear(copies: Array, items: Dictionary = Catalog.items) -> bool:
	if not _gear.slots.is_empty():
		return false
	var candidate := _decode_gear(copies, items, _sources[EQUIPMENT])
	if not candidate:
		return false
	if _gear.records != candidate.records:
		_gear = candidate
		_publish()
	return true


func _decode_gear(copies: Variant, items: Dictionary, other: Dictionary, require_slots := false) -> Gear:
	if not (copies is Array or copies is Dictionary) or copies.size() + other.size() > MAX_SOURCES_PER_KIND \
			or (not _definition.player and not copies.is_empty()):
		return null
	var candidate := Gear.new()
	return candidate if candidate.decode(copies, items, other, require_slots) else null


func _prepare_loadout(slots: Dictionary, items: Dictionary) -> Gear:
	if not definition.player or _gear.records.size() != _gear.slots.size():
		return null
	var candidate := _decode_gear(slots, items, _sources[EQUIPMENT])
	if candidate:
		_rebuild(candidate)
	return candidate


## Both direct sources and worn copies reserve IDs, including dormant pieces.
func _claim_equipment(ownership: Inventory.Ownership, candidate: Gear, direct: Dictionary = _sources[EQUIPMENT]) -> bool:
	for id in direct:
		if not ownership.claim(id):
			return false
	for id in candidate.records:
		if not ownership.claim(id):
			return false
	return true


## The player session installs the matching bag before this first notification.
func _commit_loadout(candidate: Gear) -> void:
	_gear = candidate
	changed.emit()


func _publish() -> void:
	if not _gear.records.is_empty():
		_rebuild(_gear)
	changed.emit()


func _rebuild(candidate: Gear) -> void:
	# Never use the prior active set to qualify even a retained piece.
	var available := {}
	for stat: StringName in ATTRIBUTES:
		available[stat] = base(stat) + contribution(PERMANENT, stat) + _direct(EQUIPMENT, stat)
	candidate.rebuild(available)


## One entry per owned item. Only main_hand owns a two-handed weapon.
func loadout() -> Dictionary:
	return _gear.loadout()


func owning_slot(slot: StringName) -> StringName:
	return _gear.owner(slot)


## Either reserved hand resolves to the same copy, including when inactive.
func equipped(slot: StringName) -> Array:
	var id: StringName = _gear.slots.get(_gear.owner(slot), &"")
	return _gear.records.get(id, []).duplicate(true)


func missing_requirements(slot: StringName) -> Dictionary:
	return _gear.missing(_gear.slots.get(_gear.owner(slot), &""))


static func requirement_message(source: Object, missing: Dictionary) -> String:
	var reasons := PackedStringArray()
	for attribute in missing:
		var values: Dictionary = missing[attribute]
		reasons.append(source.tr("{stat} required {required}, available {available}").format({
			"stat": StatLabels.title(source, attribute),
			"required": values.required, "available": values.available}))
	return "\n".join(reasons)


## Read damage and attack_speed from the authored base, without scaling by level.
func active_weapon() -> Item:
	return _gear.weapon if gear_active(_gear.slots.get(&"main_hand", &"")) else null


func gear_active(id: StringName) -> bool:
	return _gear.active.has(id)


func ability_ranks(ability: StringName) -> int:
	var ranks := 0
	for id in _gear.active:
		ranks += _gear.active[id].ability_ranks.get(ability, 0)
	return ranks


## For an eligible equipped attack component only. Practice has no equipped
## weapon. Its hit definition must not inherit these weapon bonuses.
func attack_bonus(area: bool, family: StringName = &"") -> int:
	var shape := &"area_damage_percent" if area else &"single_target_damage_percent"
	var points := 0
	for id in _gear.active:
		var effect := _gear.active[id]
		points += effect.bonuses.get(&"damage_percent", 0) + effect.bonuses.get(shape, 0)
		points += effect.family_damage.get(family, 0)
	return points


func _direct(kind: StringName, stat: StringName, reductions_only := false) -> int:
	var total := 0
	if kind in KINDS:
		for id in _sources[kind]:
			var amount: int = _sources[kind][id].get(stat, 0)
			total += mini(0, amount) if reductions_only else amount
	return total


func contribution(kind: StringName, stat: StringName, reductions_only := false) -> int:
	var total := _direct(kind, stat, reductions_only)
	if kind == EQUIPMENT and not reductions_only and (stat in ATTRIBUTES or stat in _ALL_PLAYER_STATS):
		for id in _gear.active:
			total += _gear.active[id].bonuses.get(stat, 0)
	return total


func qualifying(attribute: StringName, candidate_id: StringName = &"") -> int:
	if attribute not in ATTRIBUTES:
		return 0
	var gear := contribution(EQUIPMENT, attribute)
	if _sources[EQUIPMENT].has(candidate_id):
		gear -= _sources[EQUIPMENT][candidate_id].get(attribute, 0)
	if _gear.active.has(candidate_id):
		gear -= _gear.active[candidate_id].bonuses.get(attribute, 0)
	return base(attribute) + contribution(PERMANENT, attribute) + gear


func meets_requirements(minimums: Dictionary, candidate_id: StringName = &"") -> bool:
	for key in minimums:
		if not key is StringName or key not in ATTRIBUTES or not minimums[key] is int \
				or minimums[key] < 0 or qualifying(key, candidate_id) < minimums[key]:
			return false
	return true


func effective(stat: StringName) -> int:
	match stat:
		&"accuracy":
			return int(accuracy())
		&"evasion":
			return int(evasion())
		&"critical_chance":
			return int(critical_chance(Definition.BASE_CRITICAL_CHANCE))
	return _total(stat)


## A penalty can offset the attack or contact's own points before the floor.
func accuracy(attack_points := 0.0) -> float:
	return maxf(0.0, attack_points + _total(&"accuracy"))


func evasion(contact_points := 0.0) -> float:
	return maxf(0.0, contact_points + _total(&"evasion"))


## Replace the common base with an attack's local chance before the final cap.
func critical_chance(attack_base: float) -> float:
	return clampf(attack_base + _total(&"critical_chance") - Definition.BASE_CRITICAL_CHANCE, 0.0, 100.0)


func _total(stat: StringName) -> int:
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
		&"accuracy", &"evasion", &"critical_chance":
			var excess := maxi(0, effective(&"dexterity") - definition.dexterity_threshold)
			var step: int = definition.get("dexterity_per_" + String(stat))
			@warning_ignore("integer_division")
			return total + excess / step
		&"walking_speed":
			return maxi(1, total)
	return maxi(0, total)


func snapshot() -> Dictionary:
	var data := _sources.duplicate(true)
	data[&"base"] = {}
	data.base.merge(_base)
	if not _gear.slots.is_empty():
		data[&"gear"] = loadout()
	elif not _gear.records.is_empty():
		data[&"gear"] = _gear.records.values().duplicate(true)
	return data


func restore(data: Variant, items: Dictionary = Catalog.items) -> bool:
	return _load_sources(data, false, items)


## Only the versioned checkpoint reader may retire a legacy player defense.
func _load_sources(data: Variant, retire_holy: bool, items: Dictionary = Catalog.items,
		ownership: Inventory.Ownership = null) -> bool:
	if retire_holy and not _definition.player:
		return false
	if not data is Dictionary or not data.get(&"base") is Dictionary \
			or data.size() != KINDS.size() + 1 + int(data.has(&"gear")):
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
	# World checkpoints require slots and claim even a legacy source retired above.
	var gear := _decode_gear(data.get(&"gear", []), items, groups[EQUIPMENT], ownership != null)
	if not gear or (ownership and not _claim_equipment(ownership, gear, data[EQUIPMENT])):
		return false
	if _base != data.base or _sources != groups or _gear.records != gear.records or _gear.slots != gear.slots:
		_base.assign(data.base)
		_sources = groups
		_gear = gear
		_publish()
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
