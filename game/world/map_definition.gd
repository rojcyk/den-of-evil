class_name MapDefinition
extends Resource
## Shared, authored data. Mutable objects belong to an individual MapInstance.

const Placement := preload("res://game/world/map_placement.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Items := preload("res://game/items/catalog.gd")
const Region := preload("res://game/world/map_region.gd")
const Score := preload("res://game/audio/music_score.gd")
const Cue := preload("res://game/audio/sound_cue.gd")
const CueLibrary := preload("res://game/audio/cue_library.gd")
const Encounter := preload("res://game/combat/melee_encounter.gd")
## A fixed dungeon uses its permanent link as the instance. For a run floor
## map_id is the stable floor ID, shared by every run of the church dungeon.
enum Kind { SURFACE, DUNGEON, RUN_FLOOR }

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
## Stable local owner IDs, independent of the region an NPC occupies.
@export var npcs: Dictionary[StringName, Stats.Definition] = {}
var encounter: Encounter
var practice_hit: Encounter.Hit
var practice_area: Rect2i


func validation_error(coverage: Region.Index) -> String:
	if not Items.load_error.is_empty():
		return Items.load_error
	if String(map_id).strip_edges().is_empty() or kind < 0 or kind >= Kind.size():
		return "A map needs an ID and a valid map kind."
	if String(surface_id).strip_edges().is_empty():
		return "A map needs a walkable surface ID."
	for floor in coverage.floors:
		if floor and floor.id == surface_id:
			return "Duplicate base surface ID '%s'." % surface_id
	var ids: Dictionary[StringName, Placement] = {}
	var linked: Array[Placement] = []
	var chests: Dictionary[StringName, Placement.ChestType] = {}
	var scenery: Dictionary[StringName, Placement.SceneryType] = {}
	var has_spawn := false
	for placement in placements:
		if not placement or String(placement.id).strip_edges().is_empty():
			return "Every placement and entrance needs an ID."
		if ids.has(placement.id):
			return "Duplicate placement or entrance ID '%s'." % placement.id
		ids[placement.id] = placement
		if placement.lever:
			linked.append(placement)
		var error := placement.validation_error(coverage.bounds)
		if not error.is_empty():
			return "%s: %s" % [placement.id, error]
		if placement.kind == Placement.Kind.CHEST:
			var source := placement.chest_type()
			if chests.get_or_add(source.id, source) != source:
				return "%s: Duplicate chest definition ID '%s'." % [placement.id, source.id]
		if placement.scenery_definition:
			var feature := placement.scenery_definition
			if scenery.get_or_add(feature.id, feature) != feature:
				return "%s: Duplicate scenery definition ID '%s'." % [placement.id, feature.id]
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
	for id in npcs:
		var npc := npcs[id]
		if String(id).strip_edges().is_empty() or ids.has(id) or not npc or npc.player or not Stats.create(npc):
			return "Invalid or ambiguous NPC owner '%s'." % id
	for placement in linked:
		var error := placement.lever_error(ids)
		if not error.is_empty():
			return "%s: %s" % [placement.id, error]
	return ""
