@tool
extends "res://game/world/map_definition.gd"
## Sketch each fixed building in its own coordinates. These are ordinary
## MapPlacements by the time the map is loaded, without loading any models.

const NORTH := Placement.Facing.NORTH
const EAST := Placement.Facing.EAST
const SOUTH := Placement.Facing.SOUTH
const WEST := Placement.Facing.WEST
const KIT := "res://game/world/village/%s.glb"


func _validate_property(property: Dictionary) -> void:
	# The plan is the editable source. Don't bake a second list on resave.
	if property.name == &"placements":
		property.usage = PROPERTY_USAGE_NONE


func _place(id: StringName, kind: Placement.Kind, x: int, z: int,
		facing: Placement.Facing = SOUTH, model := "") -> Placement:
	var p := Placement.new()
	p.id = id
	p.kind = kind
	p.tile = Vector2i(x, z)
	p.facing = facing
	if not model.is_empty():
		p.model_path = KIT % model
	placements.append(p)
	return p


## Width is across the model's front. Tile is always the northwest corner.
func _prop(model: String, x: int, z: int, facing: Placement.Facing = SOUTH,
		width := 1, depth := 1) -> Placement:
	var p := _place(&"", Placement.Kind.SCENERY, x, z, facing, model)
	p.size = Vector2i(depth, width) if facing in [EAST, WEST] else Vector2i(width, depth)
	return p


func _wall(roof: StringName, model: String, x: int, z: int,
		facing: Placement.Facing, width := 1, thin := false) -> Placement:
	var p := _prop(model, x, z, facing, width)
	p.roof_id = roof
	if thin:
		p.kind = Placement.Kind.EDGE_WALL
	return p


func _name_scenery() -> void:
	# No ordinal counters that change when a different tree or chair is added.
	for p in placements:
		if p.id.is_empty():
			p.id = "%s_%d_%d_%d" % [p.model_path.get_file().get_basename(), p.tile.x, p.tile.y, p.facing]
