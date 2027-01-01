extends Resource
## A property rolls one positive magnitude. An all-attribute bonus grants
## that magnitude to each listed stat, but occupies one magical property.

const Stats := preload("res://game/characters/character_stats.gd")
const DAMAGE_BONUSES := {
	&"damage_percent": "Damage",
	&"single_target_damage_percent": "Single-target damage",
	&"area_damage_percent": "Area damage",
}

@export var id: StringName
## Inclusive ranges by tier. A fixed amount uses equal endpoints.
@export var tiers: Dictionary[StringName, Vector2i] = {}
@export var stats: Array[StringName] = []
## An alternative to stats. Reduce only this item's requirement.
@export var reduces_requirement: StringName


func valid(requirements: Dictionary) -> bool:
	if String(id).strip_edges().is_empty() or tiers.is_empty():
		return false
	for tier in tiers:
		var span := tiers[tier]
		if String(tier).strip_edges().is_empty() or span.x <= 0 or span.y < span.x or span.y > Stats.MAX_VALUE:
			return false
	if not reduces_requirement.is_empty():
		return stats.is_empty() and requirements.has(reduces_requirement)
	for stat in stats:
		if stats.count(stat) != 1 or (stat not in Stats.ATTRIBUTES and stat not in Stats.PLAYER_SECONDARY \
				and stat not in DAMAGE_BONUSES):
			return false
	return not stats.is_empty()


func accepts(roll: Dictionary) -> bool:
	if roll.size() != 3 or not roll.get("id") is StringName or roll.id != id \
			or not roll.get("tier") is StringName or not tiers.has(roll.tier) or not roll.get("value") is int:
		return false
	var span := tiers[roll.tier]
	return roll.value >= span.x and roll.value <= span.y


func describe(value: int) -> String:
	if not reduces_requirement.is_empty():
		return "-%d %s required" % [value, String(reduces_requirement).capitalize()]
	if stats.size() == Stats.ATTRIBUTES.size() and Stats.ATTRIBUTES.all(
			func(attribute: StringName) -> bool: return attribute in stats):
		return "+%d All attributes" % value
	var parts := PackedStringArray()
	for stat in stats:
		if stat in DAMAGE_BONUSES:
			parts.append("+%d%% %s" % [value, DAMAGE_BONUSES[stat]])
		elif stat in Stats.PLAYER_RESISTANCES:
			parts.append("+%d%% %s Res." % [value, String(stat).trim_suffix("_resistance").capitalize()])
		else:
			parts.append("+%d %s" % [value, String(stat).capitalize()])
	return ", ".join(parts)
