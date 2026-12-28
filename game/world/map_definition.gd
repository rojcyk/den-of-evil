class_name MapDefinition
extends Resource
## Shared, authored data. Mutable objects belong to an individual MapInstance.

const Placement := preload("res://game/world/map_placement.gd")
enum Kind { SURFACE, DUNGEON }

@export var map_id: StringName
@export var kind: Kind
## This layout describes one walkable surface, including its slopes.
@export var surface_id: StringName = &"ground"
## Imported ground owns both the height samples and the playable bounds.
@export var terrain: PackedScene
## ID of an entrance placement.
@export var spawn_id: StringName
@export var placements: Array[Placement] = []


func validation_error(bounds: Rect2i) -> String:
	if String(map_id).strip_edges().is_empty() or kind < 0 or kind >= Kind.size():
		return "A map needs an ID and a valid map kind."
	if String(surface_id).strip_edges().is_empty():
		return "A map needs a walkable surface ID."
	var ids: Dictionary[StringName, bool] = {}
	var has_spawn := false
	for placement in placements:
		if not placement or String(placement.id).strip_edges().is_empty():
			return "Every placement and entrance needs an ID."
		if ids.has(placement.id):
			return "Duplicate placement or entrance ID '%s'." % placement.id
		ids[placement.id] = true
		var error := placement.validation_error(bounds)
		if not error.is_empty():
			return "%s: %s" % [placement.id, error]
		if placement.id == spawn_id and placement.kind == Placement.Kind.ENTRANCE:
			has_spawn = true
	if not has_spawn:
		return "Missing spawn entrance '%s'." % spawn_id
	return ""
