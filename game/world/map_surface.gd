class_name MapSurface
extends Resource
## An additional walkable floor streamed with its owning region. Tile coordinates
## are in world X/Z. Only explicit joins lead to and from the base floor.

@export var id: StringName
@export var bounds: Rect2i
@export_file("*.glb") var terrain_path: String
## Keys are edge tiles of this floor. Values are adjacent ground landings.
@export var joins: Dictionary[Vector2i, Vector2i] = {}
## Tiles occupied on the ground by ramps, foundations or other supports.
@export var supports: Array[Vector2i] = []


func validation_error(region: Rect2i) -> String:
	if String(id).strip_edges().is_empty() or not bounds.has_area() or not region.encloses(bounds):
		return "A surface needs an ID and positive bounds within its region."
	if joins.is_empty():
		return "Surface '%s' needs a join to the ground." % id
	for edge in joins:
		var landing := joins[edge]
		if not bounds.has_point(edge) or bounds.has_point(landing) or not region.has_point(landing) \
				or (edge - landing).length_squared() != 1:
			return "Surface '%s' needs cardinal joins at its edge within its region." % id
	for tile in supports:
		if not bounds.has_point(tile):
			return "Surface '%s' has a support outside its bounds." % id
	return ""
