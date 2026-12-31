extends StaticBody3D
## Bind each imported mesh to a picking shape. Animated views may seek a clip.

const Interactable := preload("res://game/world/interactable.gd")
const PICK_SHAPE := &"_den_picking_shape"

var target: Interactable
var model: Node3D
var _animation: AnimationPlayer
var _shapes: Dictionary[MeshInstance3D, CollisionShape3D] = {}


func _init(state: Interactable, scene: PackedScene, pick_base: CylinderShape3D = null) -> void:
	target = state
	model = scene.instantiate()
	# Stage picking shapes and paintable geometry together off-tree.
	add_child(model)
	position = Vector3(state.center.x, 0, state.center.y)
	rotation.y = atan2(state.facing.x, state.facing.y)
	if pick_base:
		# A tree's canopy and trunk can be one mesh. Pick only its lower trunk.
		var base := CollisionShape3D.new()
		base.shape = pick_base
		base.position.y = pick_base.height * 0.5
		add_child(base)
		return
	for visual: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		var collider := CollisionShape3D.new()
		collider.shape = _picking_shape(visual.mesh)
		add_child(collider)
		_shapes[visual] = collider


func _ready() -> void:
	# A fixed prop has no moving parts. Its region retires the view and
	# releases its paint bounds together, independently of target removal.
	if _shapes.is_empty() and not target.removable:
		return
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
	# The simulation owns elapsed time, including reversals. Ease only the visual pose.
	_animation.seek(smoothstep(0.0, 1.0, progress) * _animation.current_animation_length, true)


func _burst(scene: PackedScene, at: Vector3) -> CPUParticles3D:
	var particles := scene.instantiate() as CPUParticles3D
	particles.position = at
	particles.finished.connect(particles.queue_free)
	add_child(particles)
	particles.emitting = true
	return particles


func _sync() -> void:
	# A retained target can change after its map leaves the tree but before
	# deferred deletion disconnects this view.
	if not is_inside_tree():
		return
	_apply_state()
	for visual in _shapes:
		_shapes[visual].disabled = not visual.visible
		_shapes[visual].global_transform = visual.global_transform
