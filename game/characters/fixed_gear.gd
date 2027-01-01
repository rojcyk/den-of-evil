extends RefCounted
## A slot refers to one owned instance. Effects and hand reservations are
## derived from trusted definitions, never copied from a checkpoint.

const Item := preload("res://game/items/item_definition.gd")
const Definition := preload("res://game/characters/character_definition.gd")

var records: Dictionary[StringName, Array] = {}
var active: Dictionary[StringName, Item.Effects] = {}
var slots: Dictionary[StringName, StringName] = {}
var weapon: Item
var _effects: Dictionary[StringName, Item.Effects] = {}
var _missing := {}


## Decode into a fresh candidate. A failed candidate never reaches the player.
func decode(data: Variant, items: Dictionary, other_sources: Dictionary, require_slots: bool) -> bool:
	var slotted := data is Dictionary
	if (slotted or require_slots) and data.size() > Item.EQUIPMENT_SLOTS.size():
		return false
	for key in data:
		var copy: Variant = data[key] if slotted else key
		if not copy is Array or copy.size() != 3 or not copy[0] is StringName \
				or not copy[1] is int or copy[1] != 1 or not copy[2] is Dictionary:
			return false
		var details: Dictionary = copy[2]
		if not details.get("identified") is bool or not details.identified:
			return false
		var item := items.get(copy[0]) as Item
		if not item or item.id != copy[0]:
			return false
		var slot: Variant = &""
		if slotted or require_slots:
			var choices := item.equipment_slots()
			# The original fixed sword record has one unambiguous owner.
			if not slotted and choices.size() != 1:
				return false
			slot = key if slotted else choices[0]
			if not slot is StringName or slot not in choices or slots.has(slot):
				return false
			if slot == &"main_hand":
				weapon = item
		var effects := item.resolve(details)
		if not effects or records.has(details.instance_id) or other_sources.has(details.instance_id):
			return false
		if item.armor:
			effects.bonuses[&"armor"] = effects.bonuses.get(&"armor", 0) + item.armor
		records[details.instance_id] = copy.duplicate(true)
		_effects[details.instance_id] = effects
		if not slot.is_empty():
			slots[slot] = details.instance_id
	return not (two_handed() and slots.has(&"off_hand"))


func two_handed() -> bool:
	return weapon and weapon.equip_kind == &"two_handed"


func owner(slot: StringName) -> StringName:
	return &"main_hand" if slot == &"off_hand" and two_handed() else slot


func loadout() -> Dictionary:
	var result := {}
	for slot in slots:
		result[slot] = records[slots[slot]].duplicate(true)
	return result


func missing(id: StringName) -> Dictionary:
	return _missing.get(id, {}).duplicate(true)


## Only positive grants come from resolved items. Start without any of them
## so a copy can never enable itself, directly or through a dependency cycle.
func rebuild(available: Dictionary) -> void:
	active.clear()
	_missing.clear()
	var waiting := _effects.duplicate()
	var previous := -1
	while not waiting.is_empty() and previous != waiting.size():
		previous = waiting.size()
		for id in waiting.keys():
			var effects: Item.Effects = waiting[id]
			if _qualifies(effects.requirements, available):
				active[id] = effects
				waiting.erase(id)
				for attribute: StringName in Definition.ATTRIBUTES:
					available[attribute] += effects.bonuses.get(attribute, 0)
	for id in waiting:
		var required: Dictionary = waiting[id].requirements
		_missing[id] = {}
		for attribute in required:
			if available[attribute] < required[attribute]:
				_missing[id][attribute] = {"required": required[attribute], "available": available[attribute]}


func _qualifies(minimums: Dictionary, available: Dictionary) -> bool:
	for key in minimums:
		if available[key] < minimums[key]:
			return false
	return true
