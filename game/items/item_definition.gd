extends "res://game/entity_definition.gd"
## Shared item data. Each inventory owns the values of any individual copies.

const Property := preload("res://game/items/item_property.gd")
const Stats := preload("res://game/characters/character_definition.gd")
const MAX_MAGICAL := 6
const MAX_RESISTANCE := 30
const EQUIPMENT_SLOTS := [
	&"head", &"body", &"pants", &"gloves", &"shoes", &"amulet",
	&"ring_1", &"ring_2", &"main_hand", &"off_hand",
]

enum Rarity { NONE, NORMAL, MAGIC, RARE, UNIQUE }


class Effects:
	var bonuses: Dictionary[StringName, int] = {}
	var requirements: Dictionary[StringName, int] = {}
	var ability_ranks: Dictionary[StringName, int] = {}
	var family_damage: Dictionary[StringName, int] = {}

	func apply(property: Property, roll: Dictionary) -> bool:
		if not property.accepts(roll):
			return false
		var amount: int = roll.value
		var attribute := property.reduces_requirement
		if not attribute.is_empty():
			requirements[attribute] = maxi(0, requirements[attribute] - amount)
		if not property.ability.is_empty():
			return _add(ability_ranks, property.ability, amount)
		if not property.family.is_empty():
			return _add(family_damage, property.family, amount)
		for stat in property.stats:
			var limit := MAX_RESISTANCE if stat in Stats.PLAYER_RESISTANCES else Stats.MAX_VALUE
			if not _add(bonuses, stat, amount, limit):
				return false
		return true

	func _add(values: Dictionary, key: StringName, amount: int, limit := Stats.MAX_VALUE) -> bool:
		var total: int = values.get(key, 0) + amount
		if total > limit:
			return false
		values[key] = total
		return true


@export var icon: Texture2D
@export var item_category: String
## Keep the path, not a loaded scene, while the item is in storage.
@export_file("*.glb") var ground_model: String
## Placement relative to the anchor on the floor. Long models can also
## specify their endpoints along local +Y to follow the terrain.
@export var ground_transform := Transform3D.IDENTITY
@export var ground_span := Vector2.ZERO
@export_range(1, 9999, 1, "or_greater") var stack_limit := 1
## Keys always occupy one slot each, including on restore.
@export var is_key := false
## An individual requires its own identity and resolved values, even at quantity one.
@export var individual := false

@export_group("Equipment")
## Rings have a choice of slots. A two-handed weapon has one owner in main_hand.
@export var equip_kind: StringName
## An authored garment or grip scene, loaded only when the traveller wears it.
@export_file("*.glb", "*.tscn") var fitted_model: String
## The catalog ID selects this variant. These values never scale with level.
@export var damage := Vector2i.ZERO
@export var armor := 0
## Attacks per second.
@export var attack_speed := 1.0
@export var requirements: Dictionary[StringName, int] = {}
@export var inherent_property: Property
@export var magical_properties: Array[Property] = []
## Exact property IDs for each Unique, independent of the ordinary count cap.
@export var unique_properties: Dictionary[StringName, PackedStringArray] = {}


func category() -> Category:
	return Category.ITEM


func equipment_slots() -> Array:
	match equip_kind:
		&"ring":
			return [&"ring_1", &"ring_2"]
		&"two_handed":
			return [&"main_hand"]
	if equip_kind in EQUIPMENT_SLOTS and equip_kind not in [&"ring_1", &"ring_2"]:
		return [equip_kind]
	return []


func valid_equipment() -> bool:
	if not individual or is_key or String(id).strip_edges().is_empty() \
			or (not equip_kind.is_empty() and equipment_slots().is_empty()) \
			or damage.x < 0 or damage.y < damage.x or armor < 0 or armor > Stats.MAX_VALUE \
			or not is_finite(attack_speed) or attack_speed <= 0.0:
		return false
	for stat in requirements:
		if stat not in Stats.ATTRIBUTES or requirements[stat] <= 0 or requirements[stat] > Stats.MAX_VALUE:
			return false
	if inherent_property and not inherent_property.valid(requirements):
		return false
	var pool := {}
	for property in magical_properties:
		if not property or not property.valid(requirements) or pool.has(property.id):
			return false
		pool[property.id] = true
	for unique_id in unique_properties:
		var required := unique_properties[unique_id]
		if String(unique_id).strip_edges().is_empty() or required.is_empty():
			return false
		for key in required:
			if not pool.has(StringName(key)) or required.count(key) != 1:
				return false
	return true


func _magical_property(key: StringName) -> Property:
	for property in magical_properties:
		if property.id == key:
			return property
	return null


## Simulation only. Reject the entire copy before an inventory accepts it.
## Never write derived bonuses or adjusted requirements to its saved record.
func resolve(details: Variant) -> Effects:
	if not details is Dictionary or not details.get("instance_id") is StringName \
			or String(details.instance_id).strip_edges().is_empty() or not details.get("level") is int \
			or details.level <= 0 or not details.get("identified") is bool \
			or not details.get("inherent") is Dictionary or not details.get("magical") is Array \
			or not valid_equipment():
		return null
	var magical: Array = details.magical
	var required := PackedStringArray()
	if details.has("unique_id"):
		if details.size() != 6 or not details.unique_id is StringName or not unique_properties.has(details.unique_id):
			return null
		required = unique_properties[details.unique_id]
		if magical.size() != required.size():
			return null
	elif details.size() != 5 or magical.size() > MAX_MAGICAL:
		return null

	var effects := Effects.new()
	effects.requirements.assign(requirements)
	if inherent_property:
		if not effects.apply(inherent_property, details.inherent):
			return null
	elif not details.inherent.is_empty():
		return null
	var seen := {}
	for roll in magical:
		if not roll is Dictionary or not roll.get("id") is StringName or seen.has(roll.id):
			return null
		if not required.is_empty() and String(roll.id) not in required:
			return null
		var property := _magical_property(roll.id)
		if not property or not effects.apply(property, roll):
			return null
		seen[roll.id] = true
	return effects


## Rarity is public even when the name and rolls are hidden.
func rarity(details: Dictionary) -> Rarity:
	if details.is_empty():
		return Rarity.NONE
	if details.has("unique_id"):
		return Rarity.UNIQUE
	var count: int = details.magical.size()
	if count == 0:
		return Rarity.NORMAL
	return Rarity.MAGIC if count <= 2 else Rarity.RARE


func display_name(details: Dictionary) -> String:
	if details.is_empty():
		return name
	if not details.identified:
		return "%s · Unidentified" % name
	return String(details.unique_id).capitalize() if details.has("unique_id") else name


func localized_name(details: Dictionary) -> String:
	if not details.is_empty() and not details.identified:
		return unidentified_name()
	return tr(display_name(details))


func unidentified_name() -> String:
	return tr("{item} · {status}").format({"item": tr(name), "status": tr("Unidentified")})


## A short comparison for occupied ring slots.
func magical_summary(details: Dictionary) -> String:
	var bonuses := PackedStringArray()
	if details.identified:
		for roll in details.magical:
			bonuses.append(_magical_property(roll.id).describe(roll.value))
	return tr(", ").join(bonuses) if not bonuses.is_empty() else localized_name(details)


func inventory_text(quantity: int, details: Dictionary) -> String:
	if details.is_empty():
		return tr("{item}  × {count}\n{description}").format({
			"item": tr(name), "count": quantity, "description": tr(description)})
	var base := tr(name)
	if not item_category.is_empty():
		base = tr("{item} · {category}").format({"item": base, "category": tr(item_category)})
	var lines := PackedStringArray([base])
	if details.identified:
		if details.has("unique_id"):
			lines.insert(0, tr(display_name(details)))
		if inherent_property:
			_append_roll(lines, tr("Inherent · {property}"), inherent_property, details.inherent)
		for roll in details.magical:
			_append_roll(lines, tr("Magical · {property}"), _magical_property(roll.id), roll)
	else:
		lines.append(tr("Unidentified"))
	if not description.is_empty():
		lines.append(tr(description))
	return "\n".join(lines)


func _append_roll(lines: PackedStringArray, template: String, property: Property, roll: Dictionary) -> void:
	var text := property.describe(roll.value)
	if not text.is_empty():
		lines.append(template.format({"property": text}))
