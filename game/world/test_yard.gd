extends StaticBody3D
## Each entry places one solid tile. Only picking uses the visible triangle shapes.

const MODELS := {
	&"wall": preload("res://game/world/obstacles/wall.glb"),
	&"pillar": preload("res://game/world/obstacles/pillar.glb"),
	&"rock": preload("res://game/world/obstacles/rock.glb"),
}

var cells: Dictionary[Vector2i, StringName] = {}


func _init() -> void:
	# H with two open bays.
	_wall(Rect2i(-7, -4, 1, 5))
	_wall(Rect2i(-3, -4, 1, 5))
	_wall(Rect2i(-6, -2, 3, 1))

	# A hollow square with a walkable but unreachable interior.
	_wall(Rect2i(-1, -7, 5, 1))
	_wall(Rect2i(-1, -3, 5, 1))
	_wall(Rect2i(-1, -6, 1, 3))
	_wall(Rect2i(3, -6, 1, 3))

	cells[Vector2i(-1, 3)] = &"pillar"
	cells[Vector2i(1, 3)] = &"pillar"
	cells[Vector2i(3, -1)] = &"rock"
	cells[Vector2i(4, 0)] = &"rock"
	cells.make_read_only()


func _wall(rect: Rect2i) -> void:
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			cells[Vector2i(x, z)] = &"wall"


func _ready() -> void:
	var shapes := {}
	for tile in cells:
		var kind := cells[tile]
		var model: Node3D = MODELS[kind].instantiate()
		model.position = Vector3(tile.x, 0, tile.y)
		add_child(model)
		if not shapes.has(kind):
			var visual: MeshInstance3D = model.find_children("*", "MeshInstance3D")[0]
			shapes[kind] = visual.mesh.create_trimesh_shape()
		var collider := CollisionShape3D.new()
		collider.shape = shapes[kind]
		collider.position = model.position
		add_child(collider)
