extends Node3D

const GridWalk := preload("res://game/world/grid_walk.gd")
const OrbitCamera := preload("res://game/camera/orbit_camera.gd")
const TestYard := preload("res://game/world/test_yard.gd")
const RouteLine := preload("res://game/world/route_line.gd")
const HUD := preload("res://game/ui/hud.gd")
const Ground := preload("res://game/world/ground.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")
const MIN_WINDOW_SIZE := Vector2i(600, 400)
const NO_HOVER := Vector2(1e6, 1e6)

var _previous_position := Vector2.ZERO
var _locked_door: Door
var _notice_time := 0.0

@onready var yard: TestYard = $TestYard
@onready var walk := GridWalk.new(yard.cells, yard.doors, yard.walls)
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
	hud.door_menu.chosen.connect(_interact)
	walk.door_locked.connect(_show_locked)
	$WorldPointer.pick = _pick
	$WorldPointer.selected.connect(_select)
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


func _select(target: Variant, screen: Vector2, context: bool) -> void:
	if camera.dragging:
		return
	# Both approaches to a thin doorway remain normal ground for primary clicks.
	if context and target is Vector2i:
		target = yard.context_doors.get(target, target)
	if target is Door:
		if context:
			hud.door_menu.show_for(target, screen)
		else:
			_interact(target, Door.Action.CLOSE if target.is_open else Door.Action.OPEN)
	elif not context and walk.move_to(target):
		_locked_door = null
		_update_route()


func _interact(door: Door, action: Door.Action) -> void:
	if walk.interact(door, action):
		_locked_door = null
		_update_route()


func _show_locked(door: Door) -> void:
	_locked_door = door
	_notice_time = 1.6


# Picks either an interactive object or the actual floor tile.
func _pick(screen: Vector2) -> Variant:
	var hit: Variant = _ray_target(screen)
	if hit != null:
		return hit
	# A ray through a shared triangle vertex can miss both faces. Require
	# agreement on either side of the seam so sky and map edges stay empty.
	var offset := Vector2(0.1, 0.0)
	hit = _ray_target(screen + offset)
	if hit != null and is_same(hit, _ray_target(screen - offset)):
		return hit
	return Vector2i(NO_HOVER)


func _ray_target(screen: Vector2) -> Variant:
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	# One ray selects the nearest visible triangle, whether terrain or a prop.
	var query := PhysicsRayQueryParameters3D.create(origin, origin + ray * camera.far)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	if hit.collider is DoorView:
		return hit.collider.door
	var tile := Vector2i((Vector2(hit.position.x, hit.position.z) + Vector2(0.5, 0.5)).floor())
	var door: Door = yard.doors.get(tile)
	if door and not door.is_edge and not door.is_open:
		return door
	return tile


func _physics_process(delta: float) -> void:
	if _locked_door:
		_notice_time -= delta
		if _notice_time <= 0.0:
			_locked_door = null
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
	var hint := _locked_door
	if (not camera.dragging and not get_viewport().gui_get_hovered_control()
			and get_viewport().get_visible_rect().has_point(mouse)):
		var target: Variant = _pick(mouse)
		if target is Door:
			hint = target
		else:
			hover = Vector2(target)
	_update_door_hint(hint)
	grid.set_shader_parameter("hover_tile", hover)
	grid.set_shader_parameter("player_position", pos)
	grid.set_shader_parameter("moving", walk.is_moving())
	grid.set_shader_parameter("destination", Vector2(walk.destination))
	_update_route()


func _update_door_hint(door: Door) -> void:
	var label := hud.door_hint
	if not door or hud.door_menu.visible:
		label.hide()
		return
	var point := Vector3(door.center.x, 1.85, door.center.y)
	label.text = "Close door" if door.is_open else "Open door"
	if door.locked:
		label.text = "Door locked"
	var anchor := camera.unproject_position(point)
	var bounds := get_viewport().get_visible_rect().grow(-6)
	label.position = (anchor - Vector2(label.size.x / 2.0, label.size.y)).clamp(
		bounds.position, bounds.end - label.size)
	label.visible = not camera.is_position_behind(point)
