extends StaticBody3D
## Pick the animated leaf and lock. Exposed floor stays selectable as ground.

const Door := preload("res://game/world/door.gd")
const MODEL := preload("res://game/world/obstacles/door.glb")
const HOUSE_MODEL := preload("res://game/world/obstacles/house_door.glb")

var door: Door
var _leaf: MeshInstance3D
var _lock: MeshInstance3D
var _animation: AnimationPlayer
var _leaf_shape: CollisionShape3D
var _lock_shape: CollisionShape3D


func _init(state: Door) -> void:
	door = state
	position = Vector3(door.center.x, 0, door.center.y)
	rotation.y = atan2(door.facing.x, door.facing.y)


func _ready() -> void:
	var model := (HOUSE_MODEL if door.is_edge else MODEL).instantiate()
	add_child(model)
	_leaf = model.get_node("Leaf")
	_lock = model.get_node("Leaf/Lock")
	_animation = model.get_node("AnimationPlayer")
	_animation.play("Open")
	_animation.pause()
	_leaf_shape = _pick_shape(_leaf)
	_lock_shape = _pick_shape(_lock)
	door.changed.connect(_sync)
	_sync()


func _pick_shape(visual: MeshInstance3D) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	collider.shape = visual.mesh.create_trimesh_shape()
	collider.transform = visual.transform
	add_child(collider)
	return collider


func _sync() -> void:
	_animation.seek(door.progress * _animation.current_animation_length, true)
	_leaf_shape.transform = _leaf.transform
	_lock.visible = door.locked
	_lock_shape.disabled = not door.locked
	_lock_shape.transform = _leaf.transform * _lock.transform
