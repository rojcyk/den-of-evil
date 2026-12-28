extends StaticBody3D
## Bind each imported mesh to a picking shape. Animated views may seek a clip.

const Interactable := preload("res://game/world/interactable.gd")
const PICK_SHAPE := &"_den_picking_shape"

var target: Interactable
var model: Node3D
var _animation: AnimationPlayer
var _shapes: Dictionary[MeshInstance3D, CollisionShape3D] = {}


func _init(state: Interactable, scene: PackedScene) -> void:
	target = state
	model = scene.instantiate()
	position = Vector3(state.center.x, 0, state.center.y)
	rotation.y = atan2(state.facing.x, state.facing.y)


func _ready() -> void:
	add_child(model)
	for visual: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		var collider := CollisionShape3D.new()
		collider.shape = _picking_shape(visual.mesh)
		add_child(collider)
		_shapes[visual] = collider
	target.changed.connect(_sync)
	target.removed.connect(queue_free)
	_sync()


# Imported mesh geometry is immutable. Keep its triangle shape for exactly
# the mesh's lifetime, while each view owns its collider, pose and visibility.
static func _picking_shape(mesh: Mesh) -> Shape3D:
	if not mesh.has_meta(PICK_SHAPE):
		mesh.set_meta(PICK_SHAPE, mesh.create_trimesh_shape())
	return mesh.get_meta(PICK_SHAPE) as Shape3D


func _apply_state() -> void:
	pass


func _pose(clip: StringName, progress: float) -> void:
	if not _animation:
		_animation = model.get_node("AnimationPlayer")
		_animation.play(clip)
		_animation.pause()
	_animation.seek(progress * _animation.current_animation_length, true)


func _sync() -> void:
	_apply_state()
	for visual in _shapes:
		_shapes[visual].disabled = not visual.visible
		_shapes[visual].global_transform = visual.global_transform
