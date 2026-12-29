class_name DungeonLink
extends Resource
## The catalog key is both the stair's surface placement ID and the
## persistent instance ID inside the destination dungeon.

const Definition := preload("res://game/world/map_definition.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Kind := Placement.Kind

@export var surface_map: StringName
@export var return_id: StringName
@export var dungeon_map: StringName
@export var title: String
@export_file("*.glb") var model_path: String


func return_point() -> Array:
	return [surface_map, return_id]


# A dungeon can be restored while its surface is entirely unloaded. Verify
# the named pair using authored values only. Actual exit also stages the
# full destination before replacing the active map.
func has_return(origin: Definition, instance: StringName) -> bool:
	if not origin or origin.kind != Definition.Kind.SURFACE or origin.map_id != surface_map:
		return false
	var stairs: Placement
	var marker: Placement
	for placement in origin.placements:
		if not placement:
			return false
		if placement.id == instance:
			if stairs or placement.kind != Kind.STAIRS:
				return false
			stairs = placement
		if placement.id == return_id:
			if marker or placement.kind != Kind.ENTRANCE:
				return false
			marker = placement
	if not stairs or not marker or stairs.facing < 0 or stairs.facing >= Placement.DIRECTIONS.size() \
			or stairs.tile + Placement.DIRECTIONS[stairs.facing] != marker.tile:
		return false
	var approaches := 0
	var entrances := 0
	for region in origin.regions:
		if not region:
			return false
		approaches += int(region.bounds.has_point(marker.tile))
		entrances += int(region.bounds.has_point(stairs.tile))
		for upper in region.surfaces:
			# The stairs are solid. They may not occupy a ground landing
			# reserved for another entrance or an upper floor's join.
			if not upper or marker.tile in upper.supports or stairs.tile in upper.supports \
					or upper.joins.find_key(stairs.tile) != null:
				return false
	if approaches != 1 or entrances != 1:
		return false
	for p in origin.placements:
		if p == stairs or p.kind == Kind.ROPE:
			continue
		if p.kind == Kind.ENTRANCE:
			if p.tile == stairs.tile:
				return false
		elif p.kind in [Kind.HOUSE, Kind.WALL]:
			var bounds := Rect2i(p.tile, p.size)
			var inside := bounds.has_point(marker.tile)
			# A house only blocks the edge. A solid wall fills its rectangle.
			if inside != bounds.has_point(stairs.tile) or (inside and p.kind == Kind.WALL):
				return false
		elif p.tile == marker.tile or p.tile == stairs.tile:
			return false
	return true
