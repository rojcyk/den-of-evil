extends Node3D

const GridWalk := preload("res://game/world/grid_walk.gd")
const OrbitCamera := preload("res://game/camera/orbit_camera.gd")
const TestYard := preload("res://game/world/test_yard.gd")
const RouteLine := preload("res://game/world/route_line.gd")
const HUD := preload("res://game/ui/hud.gd")
const Ground := preload("res://game/world/ground.gd")
const MIN_WINDOW_SIZE := Vector2i(600, 400)
const NO_HOVER := Vector2(1e6, 1e6)

var _previous_position := Vector2.ZERO

@onready var yard: TestYard = $TestYard
@onready var walk := GridWalk.new(yard.cells)
@onready var hud: HUD = $HUD
@onready var terrain_switch: Button = hud.get_node("%UnevenTerrain")
@onready var elevation: Label = $HUD/Elevation
@onready var ground: Ground = $Ground
@onready var route: RouteLine = $RouteLine
@onready var player: Node3D = $Player
@onready var camera: OrbitCamera = $Player/Camera3D
@onready var mannequin: Node3D = $Player/Mannequin
@onready var grid: ShaderMaterial = $Ground.material_override
@onready var fps_label: Label = $HUD/FPS


func _ready() -> void:
	if not OS.has_feature("mobile"):
		get_window().min_size = MIN_WINDOW_SIZE
	hud.preferences_changed.connect(_apply_preferences)
	hud.settings_opened.connect(grid.set_shader_parameter.bind("hover_tile", NO_HOVER))
	terrain_switch.toggled.connect(_set_terrain)
	_set_terrain(terrain_switch.button_pressed)
	_apply_preferences()


func _set_terrain(enabled: bool) -> void:
	ground.set_uneven(enabled)
	elevation.visible = enabled
	# Settings pauses the game. Keep the current rendered XZ and pending walk.
	_place_player(Vector2(player.position.x, player.position.z))
	_update_route()


func _place_player(pos: Vector2) -> void:
	player.position = Vector3(pos.x, ground.height_at(pos), pos.y)
	elevation.text = "Elevation %+.2f" % player.position.y


func _apply_preferences() -> void:
	grid.set_shader_parameter("show_grid", hud.grid_toggle.button_pressed)
	_update_route()


func _update_route() -> void:
	if hud.route_line.button_pressed and walk.is_moving():
		route.trace(Vector2(player.position.x, player.position.z), walk.remaining_route(), ground)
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
	var tile := _ray_tile(screen)
	if tile != Vector2i(NO_HOVER):
		return tile
	# A ray through a shared triangle vertex can miss both faces. Require
	# agreement on either side of the seam so sky and map edges stay empty.
	var offset := Vector2(0.1, 0.0)
	tile = _ray_tile(screen + offset)
	if tile != Vector2i(NO_HOVER) and tile == _ray_tile(screen - offset):
		return tile
	return Vector2i(NO_HOVER)


func _ray_tile(screen: Vector2) -> Vector2i:
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	# One ray selects the nearest visible triangle, whether terrain or a prop.
	var query := PhysicsRayQueryParameters3D.create(origin, origin + ray * camera.far)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector2i(NO_HOVER)
	return Vector2i((Vector2(hit.position.x, hit.position.z) + Vector2(0.5, 0.5)).floor())


func _physics_process(delta: float) -> void:
	_previous_position = walk.position
	walk.advance(delta)


func _process(_delta: float) -> void:
	var pos := _previous_position.lerp(walk.position, Engine.get_physics_interpolation_fraction())
	_place_player(pos)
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
