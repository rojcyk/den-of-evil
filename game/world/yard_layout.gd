extends Resource
## Authored tile coordinates in world X/Z. Each yard builds its own live objects.

enum Facing { NORTH, EAST, SOUTH, WEST }
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

@export var spawn: Vector2i

@export_group("Stone walls")
@export var wall_runs: Array[Rect2i]
## Replaces one wall tile. Face out of the enclosure.
@export var stone_door: Vector2i
@export var stone_door_facing: Facing

@export_group("House")
@export var house: Rect2i
## Set this to a tile inside the house, facing across its outer edge.
@export var house_door: Vector2i
@export var house_door_facing: Facing

@export_group("Props")
@export var pillars: Array[Vector2i]
@export var rocks: Array[Vector2i]
@export var chest_tile: Vector2i
@export var chest_facing: Facing
@export_range(0, 9999) var starting_coins: int
@export var rope_tile: Vector2i
@export var rope_offset: Vector2
