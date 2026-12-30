@tool
extends "res://game/world/village/village_plan.gd"
## Both galleries share the fitted rows. Only the preview has a working anvil.

const Catalog := preload("res://game/world/previews/equipment_catalog.gd")
const Definition := preload("res://game/world/map_definition.gd")


func _init() -> void:
	_place(&"scene", Placement.Kind.ENTRANCE, 1, -48)
	_place(&"rows", Placement.Kind.ENTRANCE, 2, -54)
	_place(&"fitting_station", Placement.Kind.FITTING_STATION, 0, -50, SOUTH, "anvil")
	add_rows(self)


static func add_rows(map: Definition) -> void:
	var floor_plan := Region.new()
	floor_plan.id = &"equipment_wing"
	floor_plan.bounds = Rect2i(-30, -174, 61, 130)
	floor_plan.terrain_path = "res://game/world/previews/gallery_equipment.glb"
	map.regions.append(floor_plan)
	var z := -56
	for samples: Array in Catalog.display_rows():
		# Four tiles per figure leave the long weapons clear of their neighbours.
		var x := -4 * floori(samples.size() / 2.0)
		for path: String in samples:
			var figure := Placement.new()
			figure.id = StringName("gear_" + path.get_file().get_basename())
			figure.model_path = path
			figure.kind = Placement.Kind.SCENERY
			figure.facing = NORTH
			figure.tile = Vector2i(x, z)
			map.placements.append(figure)
			x += 4
		# Keep the old north aisle (Z -81 through -84) open for saved
		# positions and dropped items between the gloves and belts.
		z -= 6 if z == -80 else 3


func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == &"regions":
		property.usage = PROPERTY_USAGE_NONE
