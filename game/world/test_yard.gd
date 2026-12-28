extends StaticBody3D
## A tile can have walls on its edges and an item on its floor without being solid.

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

var cells: Dictionary[Vector2i, StringName] = {}
var walls: Dictionary[Vector2i, Array] = {}  # Outward normals on each owning tile.
var ground_items: Dictionary[Vector2i, Node3D] = {}
var doors: Dictionary[Vector2i, Door] = {}
var chest := Chest.new(Vector2i(0, -6))
var targets: Array[Interactable] = [chest]
var _shapes: Dictionary[StringName, Shape3D] = {}


func _init() -> void:
	chest.contents.add(&"coins", 100)

	# H with two open bays.
	_wall(Rect2i(-7, -4, 1, 5))
	_wall(Rect2i(-3, -4, 1, 5))
	_wall(Rect2i(-6, -2, 3, 1))

	# The near wall of the square has one door.
	_wall(Rect2i(-1, -7, 5, 1))
	_wall(Rect2i(-1, -3, 5, 1))
	_wall(Rect2i(-1, -6, 1, 3))
	_wall(Rect2i(3, -6, 1, 3))
	var entrance := Door.new(Vector2i(1, -3))
	cells.erase(entrance.tile)
	doors[entrance.tile] = entrance

	_house(Rect2i(-6, 2, 4, 4), Door.new(Vector2i(-3, 4), Vector2i.RIGHT, true))

	cells[Vector2i(-1, 3)] = &"pillar"
	cells[Vector2i(1, 3)] = &"pillar"
	cells[Vector2i(3, -1)] = &"rock"
	cells[Vector2i(4, 0)] = &"rock"
	cells.make_read_only()


func _wall(rect: Rect2i) -> void:
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			cells[Vector2i(x, z)] = &"wall"


func _house(rect: Rect2i, entrance: Door) -> void:
	doors[entrance.tile] = entrance
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			var tile := Vector2i(x, z)
			for facing: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if rect.has_point(tile + facing) or (tile == entrance.tile and facing == entrance.facing):
					continue
				if not walls.has(tile):
					walls[tile] = []
				walls[tile].append(facing)


func _ready() -> void:
	add_child(ChestView.new(chest))
	for tile in doors:
		add_child(DoorView.new(doors[tile]))
	for tile in cells:
		_place_obstacle(cells[tile], Vector2(tile))
	for tile in walls:
		for facing: Vector2i in walls[tile]:
			_place_obstacle(&"house_wall", Vector2(tile) + Vector2(facing) * 0.5, facing)
	_place_item(ROPE, Vector2i(-5, 2), Vector2(-0.32, -0.30))


func _place_obstacle(kind: StringName, center: Vector2, facing := Vector2i.DOWN) -> void:
	var model: Node3D = MODELS[kind].instantiate()
	model.position = Vector3(center.x, 0, center.y)
	model.rotation.y = atan2(facing.x, facing.y)
	add_child(model)
	if not _shapes.has(kind):
		var visual: MeshInstance3D = model.find_children("*", "MeshInstance3D")[0]
		_shapes[kind] = visual.mesh.create_trimesh_shape()
	var collider := CollisionShape3D.new()
	collider.shape = _shapes[kind]
	collider.transform = model.transform
	add_child(collider)


func _place_item(scene: PackedScene, tile: Vector2i, offset: Vector2) -> void:
	# No picker or movement blocker. The ground beneath receives the click.
	var item := scene.instantiate() as Node3D
	item.position = Vector3(tile.x + offset.x, 0, tile.y + offset.y)
	ground_items[tile] = item
	add_child(item)
