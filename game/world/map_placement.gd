class_name MapPlacement
extends Resource
## One authored object, structure or entrance. Tile coordinates are in world X/Z.

# Existing kind numbers are persisted in world changes.
enum Kind {
	ENTRANCE, WALL, HOUSE, STONE_DOOR, EDGE_DOOR, CHEST, PILLAR, ROCK, GROUND_ITEM, STAIRS,
	SCENERY, DECORATION, ROOF, EDGE_WALL, CHAIR, BED, HEARTH, CANDLE_TABLE, ALTAR,
	FITTING_STATION, STASH, STASH_PREVIEW, PRACTICE_TARGET, WAYPOINT,
}
enum Facing { NORTH, EAST, SOUTH, WEST }
const Items := preload("res://game/items/catalog.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const ChestType := preload("res://game/world/chest_definition.gd")
const SceneryType := preload("res://game/world/scenery_definition.gd")
const Discovery := preload("res://game/world/key_discovery.gd")
const Observations := preload("res://game/world/light_observations.gd")
const Lever := preload("res://game/world/hearth_lever.gd")
const DEFAULT_CHEST: ChestType = preload("res://game/world/iron_bound_chest.tres")
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const LIGHT_KINDS := {
	Kind.HEARTH: "Fireplace",
	Kind.CANDLE_TABLE: "Table candle",
	Kind.ALTAR: "Altar candles",
}

## Permanent within the map, even if the object moves or its neighbors change.
@export var id: StringName
@export var kind: Kind
@export var tile: Vector2i
## A stationary practice target draws its HP from this map-local NPC owner.
@export var npc_id: StringName
## The model's local +Z faces this way. Edge doors swing into their anchor tile.
@export var facing: Facing = Facing.SOUTH
## Extends toward positive world X and Z, independent of model rotation.
## Scenery and furnishings block these tiles. Decorations and roofs leave the ground open.
## Edge walls block only the outward edges of a single row of interior tiles.
@export var size := Vector2i.ONE
## Required for props and furnishings. Doors and stairs may override their usual model.
## An edge door with its own model can stand without a house.
@export_file("*.glb", "*.tscn") var model_path: String
## An interactive model can light nearby objects without lighting the entire terrain mesh.
@export var light_terrain := true
## Only scenery with a definition offers Examine. The model and blocker stay the same.
@export var scenery_definition: SceneryType
## Optional one-time find on this particular examinable placement.
@export var key_discovery: Discovery
## Unvisited light fixtures use this state until a player changes it.
@export var starts_lit := true
## Adds Examine after Light or Extinguish without changing the fixture's approach.
@export var light_observations: Observations
## Assign the same link to an examinable hearth and its door or hidden stairs.
@export var lever: Lever
## Static scenery shown instead of the stairs until the lever is pulled.
@export_file("*.glb") var cover_path: String
## A walkable stone decoration with terrain UVs shares the floor paint and navigation grid.
@export var floor_finish := false
## Tilt the prop to match the slope at its centre. Its grid footprint stays fixed.
@export var align_to_ground := false
## Scenery linked to this roof cuts away on the camera side of the room.
@export var roof_id: StringName
## A partition has covered tiles on both sides and can cut away from either room.
@export var interior_wall := false
## Optional rectangles of covered tiles, relative to tile in world X/Z like size.
## Empty means the roof covers its entire rectangular footprint.
@export var roof_sections: Array[Rect2i] = []
## Open-sided roofs cut away overhead without muffling outdoor sounds.
@export var open_air := false
## Lockable chests and doors. An empty key ID permits keyless operation.
@export var required_key: StringName
@export var starts_locked := false
## Only destructible doors and chests opt into HP. Zero means no health pool.
@export_range(0, 1000000) var max_health := 0
## Use the same signed resistance statistic IDs as characters.
@export_range(0, 1000000) var armor := 0
@export var resistances: Dictionary[StringName, int] = {}
@export var damage_immunities: Array[StringName] = []
## Chests without an explicit definition use the standard iron-bound chest.
@export var chest_definition: ChestType
## Empty display overrides inherit the chest definition's text.
@export var name_override: String
@export_multiline var description_override: String
## Permanent text inside an open chest, independent of its movable contents.
@export_multiline var letter: String
## Initial chest contents, in addition to the coins.
@export var starting_items: Array[StringName] = []
@export_range(0, 9999, 1, "or_greater") var starting_coins: int
## Catalog ID of an individual collectible on the ground.
@export var item_id: StringName
## World X/Z offset for scenery, decoration or a collectible. The footprint stays fixed.
@export var offset: Vector2


func chest_type() -> ChestType:
	if kind != Kind.CHEST:
		return null
	return chest_definition if chest_definition else DEFAULT_CHEST


func destructible() -> bool:
	return kind in [Kind.CHEST, Kind.EDGE_DOOR, Kind.STONE_DOOR] and max_health > 0


func is_prop() -> bool:
	return kind in [Kind.SCENERY, Kind.DECORATION, Kind.ROOF, Kind.EDGE_WALL, Kind.WAYPOINT]


func is_furnishing() -> bool:
	return kind in [Kind.CHAIR, Kind.BED, Kind.FITTING_STATION, Kind.STASH, Kind.STASH_PREVIEW] \
		or kind in LIGHT_KINDS


func footprint() -> Rect2i:
	return Rect2i(tile, size if kind in [Kind.WALL, Kind.HOUSE] or is_prop() or is_furnishing() else Vector2i.ONE)


func footprint_center() -> Vector2:
	# The authored tile is the centre of the northwestern cell.
	return Rect2(footprint()).get_center() - Vector2.ONE * 0.5


func local_footprint(blocks_movement := true) -> Dictionary[Vector2i, bool]:
	var axis := DIRECTIONS[facing]
	var cells: Dictionary[Vector2i, bool] = {}
	for x in size.x:
		for z in size.y:
			# Express each world offset in the model's right/forward basis.
			var local := Vector2i(x * axis.y - z * axis.x, x * axis.x + z * axis.y)
			cells[local] = blocks_movement
	return cells


func furnishing_approaches(cells: Dictionary[Vector2i, bool], walls: Dictionary) -> Array[Vector2i]:
	var approaches: Array[Vector2i] = []
	var front_only := kind in [Kind.HEARTH, Kind.STASH, Kind.STASH_PREVIEW]
	for cell in cells:
		for side in DIRECTIONS:
			if front_only and side != DIRECTIONS[facing]:
				continue
			var approach := cell + side
			if not cells.has(approach) and side not in walls.get(cell, []) and -side not in walls.get(approach, []):
				approaches.append(approach)
	approaches.make_read_only()
	return approaches


func lever_error(placements: Dictionary) -> String:
	var hearth := placements.get(lever.hearth_id) as MapPlacement
	var gate := placements.get(lever.gate_id) as MapPlacement
	if not hearth or hearth.kind != Kind.HEARTH or hearth.lever != lever or not hearth.light_observations \
			or not gate or gate.lever != lever or self not in [hearth, gate] \
			or gate.kind not in [Kind.EDGE_DOOR, Kind.STAIRS] \
			or (gate.kind == Kind.EDGE_DOOR and (not gate.starts_locked or not gate.required_key.is_empty())):
		return "A lever needs one examinable hearth and one bolted edge door or concealed stairway on this map."
	if gate.kind == Kind.STAIRS and not gate.cover_path.begins_with("res://"):
		return "Lever-operated stairs need a cover model."
	if String(lever.id).strip_edges().is_empty():
		return "A lever needs a discovery ID."
	var messages := [lever.found, lever.pulled, lever.spent]
	if gate.kind == Kind.EDGE_DOOR:
		messages.append_array([lever.gate_name, lever.bolted])
	for text: String in messages:
		if text.strip_edges().is_empty():
			return "Supply all lever messages."
	return ""


func validation_error(bounds: Rect2i) -> String:
	if kind < 0 or kind >= Kind.size() or facing < 0 or facing >= DIRECTIONS.size():
		return "Invalid placement kind or facing."
	if not bounds.has_point(tile):
		return "Tile %s is outside the map." % tile
	var available := bounds.end - tile
	var extent := footprint().size
	if extent.x < 1 or extent.y < 1 or extent.x > available.x or extent.y > available.y:
		return "Size %s must fit inside the map." % size
	for section in roof_sections:
		if kind != Kind.ROOF or not section.has_area() or not Rect2i(Vector2i.ZERO, size).encloses(section):
			return "Roof sections must fit inside the roof footprint."
	if interior_wall and (kind not in [Kind.EDGE_WALL, Kind.SCENERY] or roof_id.is_empty()):
		return "An interior wall needs a panel or scenery linked to a roof."
	if kind == Kind.EDGE_WALL or interior_wall:
		var axis := DIRECTIONS[facing]
		if (axis.x != 0 and size.x != 1) or (axis.y != 0 and size.y != 1):
			return "A wall panel must run across a single row perpendicular to its facing."
	if floor_finish and kind != Kind.DECORATION:
		return "Only walkable decorations can opt into the floor finish."
	if kind == Kind.WAYPOINT and size != Vector2i(3, 3):
		return "A waypoint needs a 3 by 3 footprint."
	if is_furnishing():
		var expected := Vector2i.ONE
		if kind == Kind.BED:
			expected += DIRECTIONS[facing].abs()
		elif kind in LIGHT_KINDS or kind in [Kind.STASH, Kind.STASH_PREVIEW]:
			var width: int
			match kind:
				Kind.HEARTH, Kind.STASH, Kind.STASH_PREVIEW:
					width = 2
				Kind.ALTAR:
					width = 3
				Kind.CANDLE_TABLE:
					width = mini(3, maxi(size.x, size.y))
			expected += DIRECTIONS[(facing + 1) % 4].abs() * (width - 1)
		if size != expected:
			return "This furnishing needs size %s in its current facing." % expected
	if is_prop() or is_furnishing() \
			or (kind in [Kind.STONE_DOOR, Kind.EDGE_DOOR, Kind.STAIRS] and not model_path.is_empty()):
		if not model_path.begins_with("res://") or model_path.get_extension() not in ["glb", "tscn"]:
			return "Select a .glb or .tscn model in the project."
	if not roof_id.is_empty() and kind not in [Kind.SCENERY, Kind.EDGE_WALL]:
		return "Only wall panels and scenery can link to a roof."
	if not cover_path.is_empty() and (kind != Kind.STAIRS or not lever or not cover_path.ends_with(".glb")):
		return "Only lever-operated stairs can use a .glb cover."
	if not starts_lit and kind not in LIGHT_KINDS:
		return "Only a light fixture can start extinguished."
	if light_observations:
		if kind not in LIGHT_KINDS:
			return "Only a light fixture can use light observations."
		if light_observations.lit.strip_edges().is_empty() or light_observations.extinguished.strip_edges().is_empty():
			return "An examinable light needs observations for both states."
	if scenery_definition:
		if kind != Kind.SCENERY:
			return "Only scenery can use a scenery definition."
		if String(scenery_definition.id).strip_edges().is_empty():
			return "A scenery definition needs an ID."
		if scenery_definition.name.strip_edges().is_empty() or scenery_definition.description.strip_edges().is_empty():
			return "Examinable scenery needs a name and description."
	if key_discovery:
		if not scenery_definition or String(key_discovery.id).strip_edges().is_empty():
			return "A key discovery needs examinable scenery and a discovery ID."
		if not Items.items.has(key_discovery.key_id) or not Items.items[key_discovery.key_id].is_key:
			return "Unknown discovery key '%s'." % key_discovery.key_id
		if key_discovery.found.strip_edges().is_empty() or key_discovery.no_room.strip_edges().is_empty():
			return "A key discovery needs both a find and a full bag message."
	if (starts_locked or not required_key.is_empty()) and kind not in [Kind.CHEST, Kind.EDGE_DOOR, Kind.STONE_DOOR]:
		return "Only a door or chest can have a lock."
	if max_health != 0 and not destructible():
		return "Only a destructible door or chest can have positive HP."
	if armor != 0 or not resistances.is_empty() or not damage_immunities.is_empty():
		if not destructible() or armor < 0 or armor > Stats.MAX_VALUE or not Stats.valid_immunities(damage_immunities):
			return "Supply valid defenses on a destructible door or chest."
		for stat in resistances:
			if stat not in Stats.RESISTANCES or resistances[stat] < -Stats.MAX_VALUE or resistances[stat] > Stats.MAX_VALUE:
				return "Invalid object resistance '%s'." % stat
	if not required_key.is_empty() and (not Items.items.has(required_key) or not Items.items[required_key].is_key):
		return "Unknown key '%s'." % required_key
	if kind == Kind.CHEST:
		if String(chest_type().id).strip_edges().is_empty():
			return "A chest definition needs an ID."
	elif chest_definition or not name_override.is_empty() or not description_override.is_empty():
		return "Only a chest can use a chest definition or display overrides."
	if not letter.is_empty() and (kind != Kind.CHEST or letter.strip_edges().is_empty()):
		return "A letter needs a chest and readable text."
	if not starting_items.is_empty() and kind != Kind.CHEST:
		return "Only a chest can hold starting items."
	for item in starting_items:
		if not Items.items.has(item) or Items.items[item].individual:
			return "Unknown starting item '%s'." % item
	if kind == Kind.GROUND_ITEM and (not Items.items.has(item_id) or Items.items[item_id].individual):
		return "Unknown ground item '%s'." % item_id
	if kind in [Kind.GROUND_ITEM, Kind.SCENERY, Kind.DECORATION] \
			and (not offset.is_finite() or absf(offset.x) >= 0.5 or absf(offset.y) >= 0.5):
		return "Keep the offset within half a tile of the centre."
	return ""
