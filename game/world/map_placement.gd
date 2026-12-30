class_name MapPlacement
extends Resource
## One authored object, structure or entrance. Tile coordinates are in world X/Z.

# Existing kind numbers are persisted in world changes.
enum Kind {
	ENTRANCE, WALL, HOUSE, STONE_DOOR, EDGE_DOOR, CHEST, PILLAR, ROCK, GROUND_ITEM, STAIRS,
	SCENERY, DECORATION, ROOF, EDGE_WALL, CHAIR, BED, HEARTH, CANDLE_TABLE, ALTAR,
	FITTING_STATION,
}
enum Facing { NORTH, EAST, SOUTH, WEST }
const Items := preload("res://game/items/catalog.gd")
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
## The model's local +Z faces this way. Edge doors swing into their anchor tile.
@export var facing: Facing = Facing.SOUTH
## Extends toward positive world X and Z, independent of model rotation.
## Scenery and furnishings block these tiles. Decorations and roofs leave the ground open.
## Edge walls block only the outward edges of a single row of interior tiles.
@export var size := Vector2i.ONE
## Required for props and furnishings. Doors and stairs may override their usual model.
## An edge door with its own model can stand without a house.
@export_file("*.glb", "*.tscn") var model_path: String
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
## Initial chest contents, in addition to the coins.
@export var starting_items: Array[StringName] = []
@export_range(0, 9999, 1, "or_greater") var starting_coins: int
## Catalog ID of an individual collectible on the ground.
@export var item_id: StringName
## Offset of a decoration or collectible from its footprint centre.
@export var offset: Vector2


func is_prop() -> bool:
	return kind in [Kind.SCENERY, Kind.DECORATION, Kind.ROOF, Kind.EDGE_WALL]


func is_furnishing() -> bool:
	return kind in [Kind.CHAIR, Kind.BED, Kind.FITTING_STATION] or kind in LIGHT_KINDS


func footprint() -> Rect2i:
	return Rect2i(tile, size if kind in [Kind.WALL, Kind.HOUSE] or is_prop() or is_furnishing() else Vector2i.ONE)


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
	if kind == Kind.EDGE_WALL:
		var axis := DIRECTIONS[facing]
		if (axis.x != 0 and size.x != 1) or (axis.y != 0 and size.y != 1):
			return "An edge wall must run across a single row perpendicular to its facing."
	if is_furnishing():
		var expected := Vector2i.ONE
		if kind == Kind.BED:
			expected += DIRECTIONS[facing].abs()
		elif kind in LIGHT_KINDS:
			var width: int
			match kind:
				Kind.HEARTH:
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
	if interior_wall and (kind != Kind.EDGE_WALL or roof_id.is_empty()):
		return "An interior wall needs an edge panel linked to a roof."
	if (starts_locked or not required_key.is_empty()) and kind not in [Kind.CHEST, Kind.EDGE_DOOR, Kind.STONE_DOOR]:
		return "Only a door or chest can have a lock."
	if not required_key.is_empty() and (not Items.items.has(required_key) or not Items.items[required_key].is_key):
		return "Unknown key '%s'." % required_key
	if not starting_items.is_empty() and kind != Kind.CHEST:
		return "Only a chest can hold starting items."
	for item in starting_items:
		if not Items.items.has(item):
			return "Unknown starting item '%s'." % item
	if kind == Kind.GROUND_ITEM and not Items.items.has(item_id):
		return "Unknown ground item '%s'." % item_id
	if kind in [Kind.GROUND_ITEM, Kind.DECORATION] and (not offset.is_finite() or absf(offset.x) >= 0.5 or absf(offset.y) >= 0.5):
		return "Keep the offset within half a tile of the centre."
	return ""
