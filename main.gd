extends Node3D

const GridWalk := preload("res://world/grid_walk.gd")
const OrbitCamera := preload("res://orbit_camera.gd")
const FLOOR := Plane(Vector3.UP, 0.0)
const MIN_WINDOW_SIZE := Vector2i(600, 400)
const NO_HOVER := Vector2(1e6, 1e6)

var walk := GridWalk.new()
var _previous_position := Vector2.ZERO
var _last_fps := -1

@onready var player: Node3D = $Player
@onready var camera: OrbitCamera = $Player/Camera3D
@onready var mannequin: Node3D = $Player/Mannequin
@onready var grid: ShaderMaterial = $Ground.material_override
@onready var fps_label: Label = $HUD/FPS


func _ready() -> void:
	if not OS.has_feature("mobile"):
		get_window().min_size = MIN_WINDOW_SIZE
	$Ground.mesh.size = Vector2(GridWalk.BOUNDS.size)


func _unhandled_input(event: InputEvent) -> void:
	if camera.dragging:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		walk.move_to(_ground_tile(event.position))
		get_viewport().set_input_as_handled()


func _ground_tile(screen: Vector2) -> Vector2i:
	var hit: Variant = FLOOR.intersects_ray(
		camera.project_ray_origin(screen), camera.project_ray_normal(screen)
	)
	if hit == null:
		return Vector2i(NO_HOVER)
	return Vector2i((Vector2(hit.x, hit.z) + Vector2(0.5, 0.5)).floor())


func _physics_process(delta: float) -> void:
	_previous_position = walk.position
	walk.advance(delta)


func _process(_delta: float) -> void:
	var pos := _previous_position.lerp(walk.position, Engine.get_physics_interpolation_fraction())
	player.position = Vector3(pos.x, 0, pos.y)
	if walk.direction != Vector2i.ZERO:
		mannequin.rotation.y = atan2(-walk.direction.x, -walk.direction.y)

	# The floor moves under a stationary pointer as the camera follows the player.
	var mouse := get_viewport().get_mouse_position()
	var hover := NO_HOVER
	if not camera.dragging and get_viewport().get_visible_rect().has_point(mouse):
		hover = Vector2(_ground_tile(mouse))
	grid.set_shader_parameter("hover_tile", hover)
	grid.set_shader_parameter("player_position", pos)
	grid.set_shader_parameter("moving", walk.is_moving())
	grid.set_shader_parameter("destination", Vector2(walk.destination))

	var fps := int(Engine.get_frames_per_second())
	if fps != _last_fps:
		fps_label.text = "%d FPS" % fps
		_last_fps = fps
