class_name MapDefinition
extends Resource
## Shared, authored data. Mutable objects belong to an individual MapInstance.

const Placement := preload("res://game/world/map_placement.gd")
const Region := preload("res://game/world/map_region.gd")
const Score := preload("res://game/audio/music_score.gd")
const Cue := preload("res://game/audio/sound_cue.gd")
const CueLibrary := preload("res://game/audio/cue_library.gd")
enum Kind { SURFACE, DUNGEON }

@export var map_id: StringName
@export var music: Score
@export_file("*.tscn") var ambience_path: String
@export var shared_cues: CueLibrary
@export var audio_cues: Array[Cue] = []
@export var kind: Kind
## The continuous base surface, including slopes. Regions can own other floors.
@export var surface_id: StringName = &"ground"
@export var regions: Array[Region] = []
## Reveal the cart track painted in the terrain's vertex alpha.
@export var show_road := false
## Face north on arrival so east-west rows read horizontally. Orbit stays free.
@export var align_camera_to_grid := false
## ID of an entrance placement.
@export var spawn_id: StringName
## A direct dungeon preview needs an authored link to get back out.
@export var preview_instance: StringName
@export var placements: Array[Placement] = []


func validation_error(coverage: Region.Index) -> String:
	if String(map_id).strip_edges().is_empty() or kind < 0 or kind >= Kind.size():
		return "A map needs an ID and a valid map kind."
	if String(surface_id).strip_edges().is_empty():
		return "A map needs a walkable surface ID."
	for floor in coverage.floors:
		if floor and floor.id == surface_id:
			return "Duplicate base surface ID '%s'." % surface_id
	var ids: Dictionary[StringName, bool] = {}
	var has_spawn := false
	for placement in placements:
		if not placement or String(placement.id).strip_edges().is_empty():
			return "Every placement and entrance needs an ID."
		if ids.has(placement.id):
			return "Duplicate placement or entrance ID '%s'." % placement.id
		ids[placement.id] = true
		var error := placement.validation_error(coverage.bounds)
		if not error.is_empty():
			return "%s: %s" % [placement.id, error]
		var rect := placement.footprint()
		# A model contained by its owner needs no second coverage query.
		var single_region := placement.is_prop() or placement.is_furnishing()
		if single_region:
			var owner := coverage.at(placement.tile)
			if not owner.is_empty() and coverage.by_id[owner].encloses(rect):
				continue
		if not coverage.covers(rect):
			return "%s: footprint extends outside the map." % placement.id
		if single_region:
			return "%s: keep the entire model in one region." % placement.id
		if placement.id == spawn_id and placement.kind == Placement.Kind.ENTRANCE:
			has_spawn = true
	if not has_spawn:
		return "Missing spawn entrance '%s'." % spawn_id
	return ""
