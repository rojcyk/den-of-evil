class_name MapPlacement
extends Resource
## One authored object, structure or entrance. Tile coordinates are in world X/Z.

enum Kind { ENTRANCE, WALL, HOUSE, STONE_DOOR, EDGE_DOOR, CHEST, PILLAR, ROCK, ROPE, STAIRS }
enum Facing { NORTH, EAST, SOUTH, WEST }
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## Permanent within the map, even if the object moves or its neighbors change.
@export var id: StringName
@export var kind: Kind
@export var tile: Vector2i
## Doors, chests and stairs. Edge doors face outward from their house.
@export var facing: Facing = Facing.SOUTH
## Wall or house footprint, extending from tile toward positive X and Z.
@export var size := Vector2i.ONE
## Initial chest contents.
@export_range(0, 9999, 1, "or_greater") var starting_coins: int
## Position of a decorative rope within its tile.
@export var offset: Vector2


func validation_error(bounds: Rect2i) -> String:
	if kind < 0 or kind >= Kind.size() or facing < 0 or facing >= DIRECTIONS.size():
		return "Invalid placement kind or facing."
	if not bounds.has_point(tile):
		return "Tile %s is outside the map." % tile
	if kind == Kind.WALL or kind == Kind.HOUSE:
		var available := bounds.end - tile
		if size.x < 1 or size.y < 1 or size.x > available.x or size.y > available.y:
			return "Size %s must fit inside the map." % size
	if kind == Kind.ROPE and (not offset.is_finite() or absf(offset.x) >= 0.5 or absf(offset.y) >= 0.5):
		return "Keep the rope offset inside its tile."
	return ""
