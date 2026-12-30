extends Resource
## Resolve only explicitly registered maps. The command line never supplies a path.

const MapFileEntry := preload("res://game/world/map_file.gd")
const Definition := preload("res://game/world/map_definition.gd")
const Link := preload("res://game/world/dungeon_link.gd")

@export var default_id: StringName
@export var maps: Array[MapFileEntry] = []
@export var dungeons: Dictionary[StringName, Link] = {}


func validation_error() -> String:
	var ids: Dictionary[StringName, bool] = {}
	for file in maps:
		if not file or String(file.map_id).strip_edges().is_empty() or file.path.is_empty():
			return "Every catalog entry needs a map ID and file."
		if ids.has(file.map_id):
			return "Duplicate map ID '%s' in the catalog." % file.map_id
		ids[file.map_id] = true
	if not ids.has(default_id):
		return "Unknown default map ID '%s'." % default_id
	var returns := {}
	for id in dungeons:
		var link := dungeons[id]
		if ids.has(id):
			return "Dungeon link '%s' conflicts with a map ID." % id
		if not link or String(id).strip_edges().is_empty() or link.title.strip_edges().is_empty() \
				or link.model_path.is_empty() or String(link.return_id).strip_edges().is_empty() \
				or not ids.has(link.surface_map) or not ids.has(link.dungeon_map) \
				or link.surface_map == link.dungeon_map:
			return "Invalid dungeon link '%s'." % id
		if returns.has(link.return_point()):
			return "Duplicate return entrance '%s'." % link.return_id
		returns[link.return_point()] = true
	return ""


func surface_destinations() -> Dictionary[StringName, MapFileEntry]:
	var destinations: Dictionary[StringName, MapFileEntry] = {}
	for file in maps:
		if file and not file.title.strip_edges().is_empty():
			destinations[file.map_id] = file
	for link in dungeons.values():
		if link:
			destinations.erase(link.dungeon_map)
	return destinations


func path_for(id: StringName) -> String:
	for file in maps:
		if file.map_id == id:
			return file.path
	return ""


func definition_for(id: StringName) -> Definition:
	var path := path_for(id)
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var definition := load(path) as Definition
	return definition if definition and definition.map_id == id else null
