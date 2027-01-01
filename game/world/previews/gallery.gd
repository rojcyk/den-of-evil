@tool
extends "res://game/world/map_definition.gd"
## Keep each wing authored once. The assembled examples reuse the corresponding
## Asset Map floor at its world coordinates, reached through the Rows entrance.

const Equipment := preload("res://game/world/previews/equipment.gd")
const Definition := preload("res://game/world/map_definition.gd")
const AISLES := {
	&"east_wing": Vector2i(63, 0),
	&"massacre_wing": Vector2i(110, 0),
	&"crypt_wing": Vector2i(-70, 2),
	&"cave_wing": Vector2i(1, 50),
}

@export var wing: StringName:
	set(value):
		wing = value
		_compose()

@export var authored_regions: Array[Region] = []:
	set(value):
		authored_regions = value
		_compose()

@export var authored_placements: Array[Placement] = []:
	set(value):
		authored_placements = value
		_compose()

# A derived preview can supply a shared floor plan once in its constructor.
var _layout: Array[Placement] = []


func _validate_property(property: Dictionary) -> void:
	if property.name in [&"regions", &"placements"]:
		property.usage = PROPERTY_USAGE_NONE


func _compose() -> void:
	regions = authored_regions.duplicate()
	placements = _layout + authored_placements
	if wing.is_empty() or regions.is_empty() or placements.is_empty():
		return
	if wing == &"equipment_wing":
		Equipment.add_rows(self)
		return

	var gallery := load("res://game/world/asset_map.tres") as Definition
	for region in gallery.regions:
		if region.id != wing:
			continue
		regions.append(region)
		for sample in gallery.placements:
			if region.bounds.has_point(sample.tile):
				# The scene can contain a door or prop named after the same
				# model. Keep its saved state separate from the comparison row.
				var copy := sample.duplicate() as Placement
				copy.id = "row_" + sample.id
				if not sample.roof_id.is_empty():
					copy.roof_id = "row_" + sample.roof_id
				placements.append(copy)
		var entry := Placement.new()
		entry.id = &"rows"
		entry.kind = Placement.Kind.ENTRANCE
		entry.tile = AISLES[wing]
		placements.append(entry)
		return
	push_error("Missing exhibition wing '%s'." % wing)
