extends Node3D

const GridWalk := preload("res://game/world/grid_walk.gd")
const OrbitCamera := preload("res://game/camera/orbit_camera.gd")
const TestYard := preload("res://game/world/test_yard.gd")
const RouteLine := preload("res://game/world/route_line.gd")
const HUD := preload("res://game/ui/hud.gd")
const FLOOR := Plane(Vector3.UP, 0.0)
const MIN_WINDOW_SIZE := Vector2i(600, 400)
const NO_HOVER := Vector2(1e6, 1e6)

var _previous_position := Vector2.ZERO

@onready var yard: TestYard = $TestYard
@onready var walk := GridWalk.new(yard.cells)
@onready var hud: HUD = $HUD
@onready var route: RouteLine = $RouteLine
@onready var player: Node3D = $Player
@onready var camera: OrbitCamera = $Player/Camera3D
@onready var mannequin: Node3D = $Player/Mannequin
@onready var grid: ShaderMaterial = $Ground.material_override
@onready var fps_label: Label = $HUD/FPS


func _ready() -> void:
	if not OS.has_feature("mobile"):
		get_window().min_size = MIN_WINDOW_SIZE
	$Ground.mesh.size = Vector2(GridWalk.BOUNDS.size)
	var mask := Image.create_empty(GridWalk.BOUNDS.size.x, GridWalk.BOUNDS.size.y, false, Image.FORMAT_R8)
	for cell in yard.cells:
		mask.set_pixelv(cell - GridWalk.BOUNDS.position, Color.WHITE)
	grid.set_shader_parameter("blocked_cells", ImageTexture.create_from_image(mask))
	hud.preferences_changed.connect(_apply_preferences)
	hud.settings_opened.connect(grid.set_shader_parameter.bind("hover_tile", NO_HOVER))
	_apply_preferences()


func _apply_preferences() -> void:
	grid.set_shader_parameter("show_debug", hud.debug_overlay.button_pressed)
	_update_route()


func _update_route() -> void:
	if hud.route_line.button_pressed and walk.is_moving():
		route.trace(Vector2(player.position.x, player.position.z), walk.remaining_route())
	else:
		route.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if camera.dragging:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var target := _ground_tile(event.position)
		if walk.move_to(target):
			_update_route()
		get_viewport().set_input_as_handled()


func _ground_tile(screen: Vector2) -> Vector2i:
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	# Clicking the visible face of a prop selects its solid cell, not a tile behind it.
	var query := PhysicsRayQueryParameters3D.create(origin, origin + ray * camera.far)
	var prop := get_world_3d().direct_space_state.intersect_ray(query)
	var hit: Variant = prop.position if prop else FLOOR.intersects_ray(origin, ray)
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
	if (not camera.dragging and not get_viewport().gui_get_hovered_control()
			and get_viewport().get_visible_rect().has_point(mouse)):
		hover = Vector2(_ground_tile(mouse))
	grid.set_shader_parameter("hover_tile", hover)
	grid.set_shader_parameter("player_position", pos)
	grid.set_shader_parameter("moving", walk.is_moving())
	grid.set_shader_parameter("destination", Vector2(walk.destination))
	_update_route()
