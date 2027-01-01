extends Resource
## Resolve only explicitly registered maps. The command line never supplies a path.

const MapFileEntry := preload("res://game/world/map_file.gd")
const Definition := preload("res://game/world/map_definition.gd")
const Link := preload("res://game/world/dungeon_link.gd")
const CHURCH_STEPS := &"church_steps"

enum Route { SHORTCUT, WAYPOINT }

@export var default_id: StringName
@export var maps: Array[MapFileEntry] = []
@export var dungeons: Dictionary[StringName, Link] = {}
## Permanent unlocks are named independently of floor layouts and placements.
@export var routes: Dictionary[StringName, Route] = {}


func defines_route(id: StringName) -> bool:
	return String(id).is_valid_identifier() and routes.get(id) in [Route.SHORTCUT, Route.WAYPOINT]


func validation_error() -> String:
	for id in routes:
		if not defines_route(id):
			return "Invalid permanent route '%s'." % id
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
	var floors := {}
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
		if not link.run_exit.is_empty():
			if link.listed or String(link.run_exit).strip_edges().is_empty() \
					or link.dungeon_map == &"ashwick" or floors.has(link.dungeon_map):
				return "Invalid run floor entrance '%s'." % id
			floors[link.dungeon_map] = id
	# Each run floor has one parent, with a way back to the church.
	var connected := {}
	for floor_id in floors:
		var current: StringName = floor_id
		var seen := {}
		while not connected.has(current):
			if seen.has(current):
				return "Circular dungeon route at '%s'." % current
			seen[current] = true
			var stairs: StringName = floors[current]
			current = dungeons[stairs].surface_map
			if stairs == CHURCH_STEPS:
				if current != &"ashwick":
					return "The church entrance must be in Ashwick."
				break
			if not floors.has(current):
				return "No route from '%s' to the church." % floor_id
		connected.merge(seen)
	return ""


func floor_entry(map_id: StringName) -> Link:
	for link in dungeons.values():
		if link and not link.run_exit.is_empty() and link.dungeon_map == map_id:
			return link
	return null


## Check each stair pair on the way back to town. Only the definitions
## are needed, even for a restart below the first floor.
func has_floor_return(link: Link) -> bool:
	for depth in dungeons.size():
		var id: Variant = dungeons.find_key(link)
		var parent := definition_for(link.surface_map)
		var above := floor_entry(link.surface_map)
		if id == null or not link.has_return(parent, id, above != null):
			return false
		if not above:
			return id == CHURCH_STEPS
		if not Link.has_landing(parent, above.run_exit, parent.spawn_id):
			return false
		link = above
	return false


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
