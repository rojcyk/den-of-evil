@tool
extends "res://game/world/village/village_plan.gd"
## The fitting bench and working forge face the southern entrance. The clear
## aisle just to the east also leads north from the main Asset Map.

const Catalog := preload("res://game/world/previews/equipment_catalog.gd")
const Definition := preload("res://game/world/map_definition.gd")
const MANNEQUIN := "res://game/characters/mannequin.glb"


func _init() -> void:
	_place(&"scene", Placement.Kind.ENTRANCE, 0, -48)
	_place(&"rows", Placement.Kind.ENTRANCE, 2, -54)
	_place(&"fitting_station", Placement.Kind.FITTING_STATION, 0, -50, SOUTH, "anvil")
	_prop("forge", -1, -53, SOUTH, 2)
	_prop("crates", -3, -52)
	_prop("cask", 3, -53)
	_place(&"left_form", Placement.Kind.SCENERY, -2, -50).model_path = MANNEQUIN
	add_rows(self)
	_name_scenery()


static func add_rows(map: Definition) -> void:
	var floor_plan := Region.new()
	floor_plan.id = &"equipment_wing"
	floor_plan.bounds = Rect2i(-30, -174, 61, 130)
	floor_plan.terrain_path = "res://game/world/previews/gallery_equipment.glb"
	map.regions.append(floor_plan)
	var mannequin := Placement.new()
	mannequin.id = &"mannequin"
	mannequin.model_path = MANNEQUIN
	mannequin.kind = Placement.Kind.SCENERY
	mannequin.tile = Vector2i(3, -50)
	map.placements.append(mannequin)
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
