extends Resource
## Resolve only explicitly registered maps. The command line never supplies a path.

const MapFileEntry := preload("res://game/world/map_file.gd")

@export var default_id: StringName
@export var maps: Array[MapFileEntry] = []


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
	return ""


func path_for(id: StringName) -> String:
	for file in maps:
		if file.map_id == id:
			return file.path
	return ""
