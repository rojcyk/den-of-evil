extends "res://game/entity_definition.gd"
## Shared item data. Each inventory owns the values of any individual copies.

@export var icon: Texture2D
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
@export var property_ids: Array[StringName] = []
@export var unique_ids: Array[StringName] = []


func category() -> Category:
	return Category.ITEM


func display_name(details: Dictionary) -> String:
	if details.is_empty():
		return name
	if not details.identified:
		return "%s · Unidentified" % name
	return String(details.unique_id).capitalize() if details.has("unique_id") else name


func inventory_text(quantity: int, details: Dictionary) -> String:
	if details.is_empty():
		return "%s  × %d\n%s" % [name, quantity, description]
	if not details.identified:
		return "%s\nUnidentified" % name
	var lines := PackedStringArray([display_name(details)])
	if details.has("unique_id"):
		lines.append(name)
	lines.append("Level %d" % details.level)
	for id: StringName in details.properties:
		lines.append("%+d %s" % [details.properties[id], String(id).capitalize()])
	return "\n".join(lines)
