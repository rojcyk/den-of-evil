extends Node3D

const WorldSimulation := preload("res://game/world/world_simulation.gd")
const WorldManager := preload("res://game/world/world_manager.gd")
const Location := preload("res://game/world/world_location.gd")
const InteractionController := preload("res://game/world/interaction_controller.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const ItemSession := preload("res://game/items/item_session.gd")
const WorldPick := preload("res://game/world/world_pick.gd")
const Interactable := preload("res://game/world/interactable.gd")
const InteractableView := preload("res://game/world/interactable_view.gd")
const OrbitCamera := preload("res://game/camera/orbit_camera.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const RouteLine := preload("res://game/world/route_line.gd")
const HUD := preload("res://game/ui/hud.gd")
const Ground := preload("res://game/world/ground.gd")
const MIN_WINDOW_SIZE := Vector2i(600, 400)
const NO_HOVER := Vector2(1e6, 1e6)

var actor: InteractionController:
	get: return manager.session.actor
var items: ItemSession:
	get: return manager.session.items
var world: WorldSimulation:
	get: return manager.world
var yard: MapInstance:
	get: return manager.active_map

var walk: GridWalk
var ground: Ground
var grid: ShaderMaterial
var _previous_position := Vector2.ZERO
var _notice := ""
var _notice_center: Vector2

@onready var manager: WorldManager = $WorldManager
@onready var hud: HUD = $HUD
@onready var elevation: Label = $HUD/Elevation
@onready var route: RouteLine = $RouteLine
@onready var player: Node3D = $Player
@onready var camera: OrbitCamera = $Player/Camera3D
@onready var mannequin: Node3D = $Player/Mannequin
@onready var fps_label: Label = $HUD/FPS
@onready var _notice_timer: Timer = $Notice


func _ready() -> void:
	manager.map_changed.connect(_on_map_changed)
	var layout_error := manager.start()
	if not layout_error.is_empty():
		process_mode = PROCESS_MODE_DISABLED
		hud.process_mode = PROCESS_MODE_DISABLED
		hud.hide()
		push_error(layout_error)
		return
	if not OS.has_feature("mobile"):
		get_window().min_size = MIN_WINDOW_SIZE
	hud.preferences_changed.connect(_apply_preferences)
	hud.items.bind(items)
	hud.settings_opened.connect(_clear_hover)
	hud.action_menu.chosen.connect(_interact)
	hud.action_menu.ground_chosen.connect(_walk_to_location)
	manager.session.resolved.connect(_show_result)
	_notice_timer.timeout.connect(_clear_notice)
	$WorldPointer.pick = _pick
	$WorldPointer.selected.connect(_select)
	if OS.is_debug_build():
		hud.actor_collision.toggled.connect(func(enabled: bool) -> void: walk.block_actors = enabled)


func _on_map_changed() -> void:
	$WorldPointer.cancel()
	hud.action_menu.hide()
	hud.action_hint.hide()
	hud.items.cancel_gesture()
	_clear_notice()
	ground = yard.ground
	grid = ground.grid
	walk = actor.walk
	if OS.is_debug_build():
		walk.block_actors = hud.actor_collision.button_pressed
	_previous_position = walk.position
	_place_player(walk.position)
	player.reset_physics_interpolation()
	_clear_hover()
	_apply_preferences()


func _clear_hover() -> void:
	grid.set_shader_parameter("hover_tile", NO_HOVER)


func _place_player(pos: Vector2) -> void:
	player.position = Vector3(pos.x, ground.height_at(pos), pos.y)
	grid.set_shader_parameter("player_position", pos)
	elevation.text = "Elevation %+.2f" % player.position.y


func _apply_preferences() -> void:
	grid.set_shader_parameter("show_grid", hud.grid_toggle.button_pressed)
	_update_route()


func _update_route() -> void:
	if hud.route_line.button_pressed:
		route.trace(Vector2(player.position.x, player.position.z), walk, ground)
	else:
		route.visible = false


func _select(selection: WorldPick, screen: Vector2, context: bool) -> void:
	if camera.dragging or not selection:
		return
	var location := selection.location
	if context:
		# A touch hold can outlive a target or its available actions.
		var current := world.pick_at(location)
		if not current:
			return
		selection.ground = current.ground
		for candidate in selection.targets.duplicate():
			if not world.has_target(candidate) or candidate.actions().is_empty():
				selection.targets.erase(candidate)
				if selection.primary == candidate:
					selection.primary = null
		hud.action_menu.show_for(selection, screen)
	elif selection.primary:
		_interact(selection.primary, selection.primary.primary_action(), location)
	else:
		_walk_to_location(location)


func _walk_to(tile: Vector2i) -> void:
	_walk_to_location(world.surface.at(tile))


func _walk_to_location(goal: Location) -> void:
	if actor.move_to_location(goal):
		_clear_notice()
		_update_route()


func _interact(target: Interactable, action: StringName, location: Location) -> void:
	if not world.surface.contains(location):
		return
	_clear_notice()
	actor.interact(target, action, location)
	_update_route()


func _show_result(target: Interactable, _action: StringName, result: Interactable.Result) -> void:
	if result.message.is_empty():
		_clear_notice()
		return
	_notice = result.message
	_notice_center = target.hint_center(walk.tile) if target else walk.position
	_notice_timer.start()
	_update_hint(null)


func _clear_notice() -> void:
	_notice_timer.stop()
	_notice = ""


func _pick(screen: Vector2) -> WorldPick:
	var hit := _ray_target(screen)
	if hit:
		return hit
	# A ray through a shared triangle vertex can miss both faces. Require
	# agreement on either side of the seam so sky and map edges stay empty.
	var offset := Vector2(0.1, 0.0)
	hit = _ray_target(screen + offset)
	if hit:
		var other := _ray_target(screen - offset)
		if other and hit.tile == other.tile and hit.primary == other.primary:
			return hit
	return null


func _ray_target(screen: Vector2) -> WorldPick:
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + ray * camera.far)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not yard.is_ancestor_of(hit.collider):
		return null
	var tile := Vector2i((Vector2(hit.position.x, hit.position.z) + Vector2(0.5, 0.5)).floor())
	if hit.collider is InteractableView:
		var target: Interactable = hit.collider.target
		return world.pick(tile, target)
	return world.pick(tile) if ground.bounds.has_point(tile) else null


func _physics_process(delta: float) -> void:
	_previous_position = walk.position
	manager.advance(delta)


func _process(_delta: float) -> void:
	var pos := _previous_position.lerp(walk.position, Engine.get_physics_interpolation_fraction())
	_place_player(pos)
	if walk.direction != Vector2i.ZERO:
		mannequin.rotation.y = atan2(-walk.direction.x, -walk.direction.y)

	# The floor moves under a stationary pointer as the camera follows the player.
	var mouse := get_viewport().get_mouse_position()
	var hover := NO_HOVER
	var selection: WorldPick
	if (not camera.dragging and not get_viewport().gui_get_hovered_control()
			and get_viewport().get_visible_rect().has_point(mouse)):
		selection = _pick(mouse)
		if selection and not selection.primary:
			hover = Vector2(selection.tile)
	_update_hint(selection)
	grid.set_shader_parameter("hover_tile", hover)
	grid.set_shader_parameter("moving", walk.is_moving())
	grid.set_shader_parameter("destination", Vector2(walk.destination))
	_update_route()


func _update_hint(selection: WorldPick) -> void:
	var label := hud.action_hint
	var target: Interactable = selection.primary if selection else null
	if _notice.is_empty() and (not target or hud.action_menu.visible):
		label.hide()
		return
	# An action result always takes priority over a different hovered target.
	var center := _notice_center if not _notice.is_empty() else target.hint_center(selection.tile)
	var point := Vector3(center.x, ground.height_at(center) + 1.85, center.y)
	label.text = _notice if not _notice.is_empty() else target.hint()
	label.reset_size()
	var anchor := camera.unproject_position(point)
	var bounds := get_viewport().get_visible_rect().grow(-6)
	label.position = (anchor - Vector2(label.size.x / 2.0, label.size.y)).clamp(
		bounds.position, bounds.end - label.size)
	# Only a resolved command may temporarily draw over the inventory.
	label.visible = not camera.is_position_behind(point) and (not _notice.is_empty() or not hud.covered_by_items(label))
