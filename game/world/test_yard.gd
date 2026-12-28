extends Node3D
## Handcrafted yard. The imported floor defines its tile bounds and elevations.

const Ground := preload("res://game/world/ground.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const YardLayout := preload("res://game/world/yard_layout.gd")
const LAYOUT: YardLayout = preload("res://game/world/test_yard_layout.tres")
const Interactable := preload("res://game/world/interactable.gd")
const Chest := preload("res://game/world/chest.gd")
const ChestView := preload("res://game/world/chest_view.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")

const ROPE := preload("res://game/world/obstacles/rope.glb")

const MODELS := {
	&"house_wall": preload("res://game/world/obstacles/house_wall.glb"),
	&"wall": preload("res://game/world/obstacles/wall.glb"),
	&"pillar": preload("res://game/world/obstacles/pillar.glb"),
	&"rock": preload("res://game/world/obstacles/rock.glb"),
}

var spawn := LAYOUT.spawn
@onready var ground: Ground = $Ground

var cells: Dictionary[Vector2i, StringName] = {}
var walls: Dictionary[Vector2i, Array] = {}  # Outward normals on each owning tile.
var ground_items: Dictionary[Vector2i, Node3D] = {}
var doors: Dictionary[Vector2i, Door] = {}
var chest := Chest.new(LAYOUT.chest_tile, YardLayout.DIRECTIONS[LAYOUT.chest_facing])
var targets: Array[Interactable] = [chest]
var _chest_error := ""


func _init() -> void:
	var placed := chest.contents.add(&"coins", LAYOUT.starting_coins)
	if placed != LAYOUT.starting_coins:
		_chest_error = "%s: starting_coins is %d. The chest can hold %d of these coins." % [
			LAYOUT.resource_path, LAYOUT.starting_coins, placed]
	for run in LAYOUT.wall_runs:
		_wall(run)
	var entrance := Door.new(LAYOUT.stone_door, YardLayout.DIRECTIONS[LAYOUT.stone_door_facing])
	cells.erase(entrance.tile)
	doors[entrance.tile] = entrance

	_house(LAYOUT.house, Door.new(LAYOUT.house_door, YardLayout.DIRECTIONS[LAYOUT.house_door_facing], true))

	for tile in LAYOUT.pillars:
		cells[tile] = &"pillar"
	for tile in LAYOUT.rocks:
		cells[tile] = &"rock"
	cells.make_read_only()

	_watch_removal(chest)
	for tile in doors:
		_watch_removal(doors[tile])


func startup_error(grid: GridGraph) -> String:
	var door: Door = grid.doors.get(spawn)
	if not grid.has_floor(spawn) or (door and door.claims_floor()):
		return "%s: move spawn %s to a clear floor tile inside the map." % [LAYOUT.resource_path, spawn]
	return _chest_error


func _watch_removal(target: Interactable) -> void:
	target.removed.connect(_forget, CONNECT_ONE_SHOT | CONNECT_APPEND_SOURCE_OBJECT)


func _forget(target: Interactable) -> void:
	if doors.get(target.tile) == target:
		doors.erase(target.tile)
	else:
		targets.erase(target)
		if target == chest:
			chest = null


func _wall(rect: Rect2i) -> void:
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			cells[Vector2i(x, z)] = &"wall"


func _house(rect: Rect2i, entrance: Door) -> void:
	doors[entrance.tile] = entrance
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			var tile := Vector2i(x, z)
			for facing in YardLayout.DIRECTIONS:
				if rect.has_point(tile + facing) or (tile == entrance.tile and facing == entrance.facing):
					continue
				if not walls.has(tile):
					walls[tile] = []
				walls[tile].append(facing)


func _ready() -> void:
	if chest:
		_place(ChestView.new(chest), chest.center)
	for target in targets:
		if target != chest:
			_watch_removal(target)
	for tile in doors:
		_place(DoorView.new(doors[tile]), doors[tile].center)
	for tile in cells:
		_place_obstacle(cells[tile], Vector2(tile))
	for tile in walls:
		for facing: Vector2i in walls[tile]:
			_place_obstacle(&"house_wall", Vector2(tile) + Vector2(facing) * 0.5, facing)
	_place_item(ROPE, LAYOUT.rope_tile, LAYOUT.rope_offset)


func _place_obstacle(kind: StringName, center: Vector2, facing := Vector2i.DOWN) -> void:
	var model: Node3D = MODELS[kind].instantiate()
	model.rotation.y = atan2(facing.x, facing.y)
	_place(model, center)


func _place_item(scene: PackedScene, tile: Vector2i, offset: Vector2) -> void:
	# No picker or movement blocker. The ground beneath receives the click.
	var item := scene.instantiate() as Node3D
	ground_items[tile] = item
	_place(item, Vector2(tile) + offset)


func _place(model: Node3D, center: Vector2) -> void:
	model.position = Vector3(center.x, ground.height_at(center), center.y)
	add_child(model)
