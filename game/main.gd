extends Node3D

const WorldSimulation := preload("res://game/world/world_simulation.gd")
const WorldManager := preload("res://game/world/world_manager.gd")
const CheckpointStore := preload("res://game/world/checkpoint_store.gd")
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
const Ground := preload("res://game/world/map_ground.gd")
const MIN_WINDOW_SIZE := Vector2i(600, 400)
const NO_HOVER := Vector2(1e6, 1e6)
const SEAM_OFFSETS := [Vector2(0.1, 0.0), Vector2(0.0, 0.4), Vector2(0.3, 0.3)]

enum Phase { STARTING, PLAYING, LOAD_FAILED, SAVING, SAVE_FAILED, QUITTING, SAVED }

var saves := CheckpointStore.new()
var phase := Phase.STARTING
var can_quit := OS.get_name() != "iOS"
var _auto_quit: bool
var _back_quit: bool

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
var _on_raised_floor := false

@onready var manager: WorldManager = $WorldManager
@onready var hud: HUD = $HUD
@onready var elevation: Label = $HUD/Elevation
@onready var route: RouteLine = $RouteLine
@onready var player: Node3D = $Player
@onready var camera: OrbitCamera = $Player/Camera3D
@onready var mannequin: Node3D = $Player/Mannequin
@onready var _figure_parts := mannequin.find_children("*", "MeshInstance3D", true, false)
@onready var fps_label: Label = $HUD/FPS
@onready var _notice_timer: Timer = $Notice


func _ready() -> void:
	for part: MeshInstance3D in _figure_parts:
		part.material_overlay = preload("res://game/characters/occlusion_outline.tres")
	manager.map_changed.connect(_on_map_changed)
	# Resume straight into the saved region. The default map may be far
	# from the checkpoint and must never be materialized as a placeholder.
	if saves.directory.is_empty():
		saves.directory = _save_directory()
	var problem := saves.resume(manager)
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
	_auto_quit = get_tree().auto_accept_quit
	_back_quit = get_tree().quit_on_go_back
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	hud.save_exit.pressed.connect(request_save_and_exit)
	hud.save_primary.pressed.connect(_confirm_save_action)
	hud.save_secondary.pressed.connect(_cancel_save_action)
	_show_resume_result(problem)


func _save_directory() -> String:
	if hud.settings_path != "user://settings.cfg":
		return hud.settings_path + ".saves"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			return "user://previews".path_join(arg.trim_prefix("--map=").sha256_text())
	return "user://saves"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if phase == Phase.LOAD_FAILED:
			_cancel_save_action()
		else:
			request_save_and_exit()


func _exit_tree() -> void:
	if phase != Phase.STARTING:
		get_tree().auto_accept_quit = _auto_quit
		get_tree().quit_on_go_back = _back_quit


func _resume_game(recover := false) -> void:
	phase = Phase.STARTING
	var problem := saves.recover(manager) if recover else saves.resume(manager)
	_show_resume_result(problem)


func _show_resume_result(problem: String) -> void:
	if problem.is_empty():
		hud.resume_game()
		phase = Phase.PLAYING
		return
	phase = Phase.LOAD_FAILED
	var quit_label := "Quit" if can_quit else ""
	if saves.start_failed:
		push_error(problem)
		hud.show_save_status("Cannot start", "Could not load the starting map.", "Retry", quit_label)
		return
	if problem.length() > 76:
		problem = "This save is incompatible with the current game."
	if not saves.recovery_path.is_empty():
		hud.show_save_status("Recover save", problem + "\nLoad the last verified save?", "Recover save", quit_label)
	elif saves.can_start_new:
		hud.show_save_status("Cannot load", problem + "\nYour files will be kept.", "Start new game", quit_label)
	else:
		hud.show_save_status("Cannot load", problem, "Retry", quit_label)


func request_save_and_exit() -> void:
	if phase != Phase.PLAYING:
		return
	phase = Phase.SAVING
	hud.show_save_status("Save and Exit", "Saving your game…")
	# Finish any synchronous transfer or simulation tick and present the
	# progress page for a frame before starting file I/O on the main thread.
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	if not is_inside_tree():
		return
	var problem := saves.commit(manager)
	if not problem.is_empty():
		phase = Phase.SAVE_FAILED
		hud.show_save_status("Save failed", problem, "Retry", "Return to game")
	elif can_quit:
		phase = Phase.QUITTING
		tree.quit()
	else:
		# iOS leaves closing the app to the player.
		phase = Phase.SAVED
		hud.show_save_status("Game saved", "You can now close the app.", "", "Return to game")


func _confirm_save_action() -> void:
	if phase == Phase.SAVE_FAILED:
		phase = Phase.PLAYING
		request_save_and_exit()
	elif phase == Phase.LOAD_FAILED:
		_resume_game(not saves.recovery_path.is_empty() or saves.can_start_new)


func _cancel_save_action() -> void:
	if phase == Phase.SAVE_FAILED or phase == Phase.SAVED:
		hud.resume_game()
		phase = Phase.PLAYING
	elif phase == Phase.LOAD_FAILED and can_quit:
		phase = Phase.QUITTING
		get_tree().quit()


func _on_map_changed() -> void:
	$WorldPointer.cancel()
	hud.action_menu.hide()
	world.region_detached.connect($WorldPointer.cancel_region)
	world.region_detached.connect(hud.action_menu.cancel_region)
	hud.action_hint.hide()
	hud.items.cancel_gesture()
	_clear_notice()
	ground = yard.ground
	ground.set_background($WorldEnvironment.environment.background_color)
	route.set_background($WorldEnvironment.environment.background_color)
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
	if grid:
		grid.set_shader_parameter(&"hover_tile", NO_HOVER)


func _place_player(pos: Vector2) -> void:
	var layer := walk.layer_at(pos)
	player.position = Vector3(pos.x, ground.height_at(pos, layer), pos.y)
	var raised := layer != 0
	if raised != _on_raised_floor:
		_on_raised_floor = raised
		for part: MeshInstance3D in _figure_parts:
			part.set_instance_shader_parameter(&"on_raised_floor", raised)
	ground.follow(player.position, layer)
	elevation.text = "Elevation %+.2f" % player.position.y


func _apply_preferences() -> void:
	if not grid:
		return
	grid.set_shader_parameter(&"show_grid", hud.grid_toggle.button_pressed)
	_update_route()


func _update_route() -> void:
	if hud.route_line.button_pressed:
		route.trace(Vector2(player.position.x, player.position.z), walk, ground)
	else:
		route.visible = false


func _select(selection: WorldPick, screen: Vector2, context: bool) -> void:
	if phase != Phase.PLAYING or camera.dragging or not selection:
		return
	var location := selection.location
	# A restore can recreate the same logical address. Gestures still belong
	# to the specific loaded surface that produced the pick.
	var layer := world.surfaces.layer_for(location, true)
	if layer < 0 or not world.grid.is_loaded(location.tile, layer):
		return
	if context:
		# A touch hold can outlive a target or its available actions.
		var current := world.pick_at(location)
		if not current:
			return
		selection.ground = current.ground
		for candidate in selection.targets.duplicate():
			if not actor.accepts_interaction(candidate) or candidate.actions().is_empty():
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
	if world.surfaces.layer_for(goal, true) >= 0 and actor.move_to_location(goal):
		_clear_notice()
		_update_route()


func _interact(target: Interactable, action: StringName, location: Location) -> void:
	if location.surface != world.surface or not actor.accepts_interaction(target, location):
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
	if hit and (hit.surface != world.surface or not ground.may_hit_raised(camera, screen)):
		return hit
	# A ray through a shared vertex can miss both faces, even hitting a
	# different floor behind the hole. Only correct it when both sides agree.
	for offset: Vector2 in SEAM_OFFSETS:
		var side := _ray_target(screen + offset)
		if side and (not hit or side.surface != world.surface):
			var other := _ray_target(screen - offset)
			if other and side.surface == other.surface and side.tile == other.tile and side.primary == other.primary:
				return side
	return hit


func _ray_target(screen: Vector2) -> WorldPick:
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + ray * camera.far)
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	if hit.is_empty() or not yard.is_ancestor_of(hit.collider):
		return null
	var piece := hit.collider.owner as Ground.Ground
	var layer := piece.layer if piece else 0
	var point := Vector2(hit.position.x, hit.position.z)
	if point.distance_squared_to(Vector2(player.position.x, player.position.z)) >= Ground.VIEW_LIMIT * Ground.VIEW_LIMIT:
		return null
	if layer != 0 and hit.collider.get_parent().name == &"Supports":
		# A pier belongs to the blocked ground tile. Sample just inside
		# the hit face so a flush wall doesn't round onto its neighbor.
		point -= Vector2(hit.normal.x, hit.normal.z) * 0.001
		layer = 0
	var tile := Vector2i((point + Vector2(0.5, 0.5)).floor())
	if layer != 0:
		return world.pick_at(world.surfaces.at(layer, tile))
	if hit.collider is InteractableView:
		var target: Interactable = hit.collider.target
		return world.pick(tile, target)
	return world.pick(tile) if world.grid.contains(tile) else null


func _physics_process(delta: float) -> void:
	if not walk:
		return
	_previous_position = walk.position
	manager.advance(delta)


func _process(_delta: float) -> void:
	if not walk:
		return
	manager.stream()
	var pos := _previous_position.lerp(walk.position, Engine.get_physics_interpolation_fraction())
	_place_player(pos)
	if walk.direction != Vector2i.ZERO:
		mannequin.rotation.y = atan2(-walk.direction.x, -walk.direction.y)

	# The floor moves under a stationary pointer as the camera follows the player.
	var mouse := get_viewport().get_mouse_position()
	var selection: WorldPick
	if (not camera.dragging and not get_viewport().gui_get_hovered_control()
			and get_viewport().get_visible_rect().has_point(mouse)):
		selection = _pick(mouse)
	_update_hint(selection)
	_update_grid(selection)
	_update_route()


func _update_grid(selection: WorldPick) -> void:
	var hover := NO_HOVER
	if selection and not selection.primary:
		hover = Vector2(selection.tile)
		grid.set_shader_parameter("hover_layer", world.surfaces.layer_of(selection.surface.surface_id))
	grid.set_shader_parameter("hover_tile", hover)
	grid.set_shader_parameter("moving", walk.is_moving())
	grid.set_shader_parameter("destination_layer", walk.destination_layer)
	grid.set_shader_parameter("destination", Vector2(walk.destination))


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
