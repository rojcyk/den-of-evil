extends RefCounted
## Slot-independent fixed copies. Save the original records and reconstruct
## their resolved effects against trusted definitions on every restore.

const Item := preload("res://game/items/item_definition.gd")
const Definition := preload("res://game/characters/character_definition.gd")

var records: Dictionary[StringName, Array] = {}
var active: Dictionary[StringName, Item.Effects] = {}
var _effects: Dictionary[StringName, Item.Effects] = {}


## Decode into a fresh candidate. A failed candidate never reaches the player.
func decode(copies: Array, items: Dictionary, other_sources: Dictionary) -> bool:
	for copy in copies:
		if not copy is Array or copy.size() != 3 or not copy[0] is StringName \
				or not copy[1] is int or copy[1] != 1 or not copy[2] is Dictionary:
			return false
		var details: Dictionary = copy[2]
		if not details.get("identified") is bool or not details.identified:
			return false
		var item := items.get(copy[0]) as Item
		if not item or item.id != copy[0]:
			return false
		var effects := item.resolve(details)
		if not effects or records.has(details.instance_id) or other_sources.has(details.instance_id):
			return false
		if item.armor:
			effects.bonuses[&"armor"] = effects.bonuses.get(&"armor", 0) + item.armor
		records[details.instance_id] = copy.duplicate(true)
		_effects[details.instance_id] = effects
	return true


## Only positive grants come from resolved items. Start without any of them
## so a copy can never enable itself, directly or through a dependency cycle.
func rebuild(available: Dictionary) -> void:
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


func _qualifies(minimums: Dictionary, available: Dictionary) -> bool:
	for key in minimums:
		if available[key] < minimums[key]:
			return false
	return true
