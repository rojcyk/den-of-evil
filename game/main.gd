extends Node3D

const SaveText := preload("res://game/world/save_messages.gd").MESSAGES
const WorldSimulation := preload("res://game/world/world_simulation.gd")
const WorldManager := preload("res://game/world/world_manager.gd")
const CheckpointStore := preload("res://game/world/checkpoint_store.gd")
const SaveLocation := preload("res://game/world/save_location.gd")
const Location := preload("res://game/world/world_location.gd")
const InteractionController := preload("res://game/world/interaction_controller.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
const ItemSession := preload("res://game/items/item_session.gd")
const WorldPick := preload("res://game/world/world_pick.gd")
const Interactable := preload("res://game/world/interactable.gd")
const InteractableView := preload("res://game/world/interactable_view.gd")
const Furnishing := preload("res://game/world/furnishing.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const OrbitCamera := preload("res://game/camera/orbit_camera.gd")
const PlayerFigure := preload("res://game/characters/player_figure.gd")
const TravellerEquipment := preload("res://game/characters/traveller_equipment.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const RouteLine := preload("res://game/world/route_line.gd")
const HUD := preload("res://game/ui/hud.gd")
const Ground := preload("res://game/world/map_ground.gd")
const MIN_WINDOW_SIZE := Vector2i(600, 400)
const NO_HOVER := Vector2(1e6, 1e6)
const SEAM_OFFSETS := [Vector2(0.1, 0.0), Vector2(0.0, 0.4), Vector2(0.3, 0.3)]

enum Phase {
	STARTING, PLAYING, LOAD_FAILED, CONFIRM_ORIGINAL, LOADED,
	SAVING, SAVE_FAILED, AUTOSAVE_FAILED, AUTOSAVE_LOCATION, SELECTING_FOLDER, CONFIRM_QUIT, QUITTING, SAVED,
}

## Gameplay seconds. Zero leaves only expedition and manual saves.
@export_range(0, 3600, 1, "or_greater", "suffix:s") var autosave_interval := 120.0
var autosaving := false
var _autosave_elapsed := 0.0
var _queued_save: WorldManager.Checkpoint
var saves := CheckpointStore.new()
var save_location := SaveLocation.new()
var phase := Phase.STARTING
var can_quit := OS.get_name() != "iOS"
var _save_problem := ""
var _remember_folder := false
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
var practice: Control
var _audio_region: Rect2i
var ground: Ground
var grid: ShaderMaterial
var _previous_position := Vector2.ZERO
var _rest_center := Vector2.INF
var _notice := ""
var _notice_center: Vector2
var _notice_layer := 0
var _notice_on_ground_item := false
var _outline_cell := Vector3i.ZERO
var _outline_slope := Vector2.ZERO

@onready var manager: WorldManager = $WorldManager
@onready var hud: HUD = $HUD
@onready var elevation: Label = $HUD/Elevation
@onready var route: RouteLine = $RouteLine
@onready var player: Node3D = $Player
@onready var camera: OrbitCamera = $Player/Camera3D
@onready var figure: PlayerFigure = $Player/Figure
@onready var equipment := TravellerEquipment.new(figure)
@onready var _figure_parts := figure.find_children("*", "MeshInstance3D", true, false)
@onready var fps_label: Label = $HUD/FPS
@onready var _notice_timer: Timer = $Notice


func _ready() -> void:
	hud.map_menu.populate(MapInstance.MAPS)
	hud.map_menu.chosen.connect(_visit_map)
	hud.fitting_prompt.pressed.connect(_use_fitting_station)
	manager.map_changed.connect(_on_map_changed)
	manager.expedition_committed.connect(_request_autosave)
	# Resume straight into the saved region. The default map may be far
	# from the checkpoint and must never be materialized as a placeholder.
	if saves.directory.is_empty():
		saves.directory = _save_directory()
	save_location.default_directory = saves.directory
	var problem := _load_game()
	if not OS.has_feature("mobile"):
		get_window().min_size = MIN_WINDOW_SIZE
	hud.preferences_changed.connect(_apply_preferences)
	hud.grid_opacity.preview_changed.connect(_apply_grid_opacity.unbind(1))
	hud.items.bind(items)
	items.withdrawn.connect(_on_withdrawal)
	hud.modal_opened.connect(_clear_hover)
	hud.action_menu.chosen.connect(_interact)
	hud.action_menu.ground_chosen.connect(_walk_to_location)
	manager.session.resolved.connect(_show_result)
	_notice_timer.timeout.connect(_clear_notice)
	$WorldPointer.pick = _pick
	$WorldPointer.selected.connect(_select)
	hud.character.toggled.connect(func(open: bool) -> void:
		if open:
			$WorldPointer.cancel())
	if OS.is_debug_build():
		hud.actor_collision.toggled.connect(func(enabled: bool) -> void: walk.block_actors = enabled)
	_auto_quit = get_tree().auto_accept_quit
	_back_quit = get_tree().quit_on_go_back
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	hud.save_exit.pressed.connect(request_save_and_exit)
	hud.save_primary.pressed.connect(_on_save_primary)
	hud.save_secondary.pressed.connect(_on_save_secondary)
	hud.save_elsewhere.pressed.connect(_choose_save_folder)
	hud.quit_without_saving.pressed.connect(_ask_to_quit)
	hud.open_save_folder.pressed.connect(_open_save_folder)
	hud.use_original_folder.pressed.connect(_ask_to_use_original)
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
			_on_save_secondary()
		else:
			request_save_and_exit()


func _exit_tree() -> void:
	# Manual exits already drained the writer. A scene removed directly
	# must also join its worker before releasing the store.
	if autosaving:
		saves.finish_autosave()
		if _queued_save and _start_autosave().is_empty():
			saves.finish_autosave()
		autosaving = false
	if phase != Phase.STARTING:
		get_tree().auto_accept_quit = _auto_quit
		get_tree().quit_on_go_back = _back_quit


func _load_game() -> String:
	var problem := save_location.resolve(saves)
	return saves.resume(manager) if problem.is_empty() else problem


func _resume_game(recover := false) -> void:
	phase = Phase.STARTING
	_show_resume_result(saves.recover(manager) if recover else _load_game())


func _save_message(problem: String, loading := false) -> String:
	if problem in SaveText.values():
		return tr(problem)
	# FileAccess and world validation may return paths, IDs and engine errors.
	push_warning(problem)
	return tr("This save is incompatible with the current game.") if loading else tr("Could not verify the new checkpoint.")


func _show_resume_result(problem: String) -> void:
	var quit_label := tr("Quit") if can_quit else ""
	if problem.is_empty():
		var warning := save_location.finish_resume()
		if not warning.is_empty():
			phase = Phase.LOADED
			hud.show_save_status(tr("Game loaded"), _save_message(warning), quit_label, tr("Return to game"))
			return
		_finish_load()
		return
	phase = Phase.LOAD_FAILED
	if saves.start_failed:
		push_error(problem)
		hud.show_save_status(tr("Cannot start"), tr("Could not load the starting map."), tr("Retry"), quit_label)
		return
	var message := _save_message(problem, true)
	if not saves.recovery_path.is_empty():
		hud.show_save_status(tr("Recover save"), tr("{problem}\nLoad the last verified save?").format({"problem": message}), tr("Recover save"), quit_label)
	elif saves.can_start_new:
		hud.show_save_status(tr("Cannot load"), tr("{problem}\nYour files will be kept.").format({"problem": message}), tr("Start new game"), quit_label)
	elif can_quit and save_location.using_alternate():
		_save_problem = problem
		hud.show_save_status(tr("Cannot load"), message, tr("Retry"), quit_label, HUD.SaveOptions.ORIGINAL_FOLDER)
	else:
		hud.show_save_status(tr("Cannot load"), message, tr("Retry"), quit_label)


func _finish_load() -> void:
	hud.resume_game()
	phase = Phase.PLAYING
	if manager.relocated_on_load and yard.definition.map_id == &"asset_map":
		_show_notice(null, tr("You moved to the Asset Map\nentrance. Your original save\nhas been kept."))
	elif manager.relocated_on_load and yard.definition.map_id in [&"forest", &"houses"]:
		_show_notice(null, tr("You moved to the preview\nentrance. Original save kept."))
	elif manager.blocked_on_load and manager.changes.retired_maps_on_load:
		_show_notice(null, tr("You moved to the square.\nItems on retired maps stay\nin the original save."))
	elif manager.blocked_on_load:
		_show_notice(null, tr("Your old spot is blocked.\nYou moved to the square.\nOriginal save kept."))
	elif manager.relocated_on_load:
		_show_notice(null, tr("You moved to Ashwick\nwith your bag. Old map items\nstay in the original save."))
	elif manager.changes.retired_maps_on_load:
		_show_notice(null, tr("Old map contents stay\nin the original save."))
	elif manager.changes.migrated_on_load:
		_show_notice(null, tr("Map updated. Your original\nsave has been kept."))


func _ask_to_use_original() -> void:
	if phase != Phase.LOAD_FAILED or not hud.use_original_folder.is_visible_in_tree():
		return
	phase = Phase.CONFIRM_ORIGINAL
	hud.show_save_status(tr("Switch folders?"),
		tr("You may load older progress or start a new game. Your other saves will be kept."),
		tr("Cancel"), tr("Use original folder"))


func request_save_and_exit() -> void:
	if phase in [Phase.PLAYING, Phase.AUTOSAVE_FAILED, Phase.AUTOSAVE_LOCATION]:
		_save_and_exit()


func _request_autosave() -> void:
	if phase != Phase.PLAYING:
		return
	_autosave_elapsed = 0.0
	# Keep only the newest complete state behind the current writer.
	_queued_save = manager.capture_checkpoint()
	if not _queued_save:
		_show_autosave_failure(SaveText.STANDING)
	elif not autosaving:
		_write_autosaves()


func _start_autosave() -> String:
	var capture := _queued_save
	_queued_save = null
	var problem := _check_folder()
	return problem if not problem.is_empty() else saves.start_autosave(capture)


func _write_autosaves() -> void:
	autosaving = true
	var problem := ""
	# A newer capture can resolve an earlier failure. Drain it before
	# reporting the outcome or retrying the alternate folder reference.
	while _queued_save and phase == Phase.PLAYING:
		problem = _start_autosave()
		if problem.is_empty():
			while saves.autosave_pending():
				await get_tree().process_frame
				if not is_inside_tree():
					return
			problem = saves.finish_autosave()
	autosaving = false
	# A manual save accepted during the write supersedes its result.
	if phase != Phase.PLAYING:
		return
	if not problem.is_empty():
		_show_autosave_failure(problem)
	elif _remember_folder:
		_remember_copy(false)


func _show_autosave_failure(problem: String) -> void:
	_autosave_elapsed = 0.0
	phase = Phase.AUTOSAVE_FAILED
	hud.show_save_status(tr("Autosave failed"), _save_message(problem), tr("Retry"), tr("Return to game"))


func _check_folder() -> String:
	return "" if _remember_folder else save_location.check_current()


func _remember_copy(exit_after: bool) -> bool:
	var problem := save_location.remember(saves.directory)
	_remember_folder = not problem.is_empty()
	if _remember_folder:
		phase = Phase.SAVED if exit_after else Phase.AUTOSAVE_LOCATION
		var quit_label := tr("Quit") if can_quit else ""
		hud.show_save_status(tr("Game saved"), _save_message(problem), quit_label if exit_after else tr("Retry"),
			tr("Return to game"), HUD.SaveOptions.SAVED_COPY)
	return not _remember_folder


func _save_and_exit(parent_folder := "", exit_after := true) -> void:
	phase = Phase.SAVING
	_queued_save = null
	hud.show_save_status(tr("Save and Exit") if exit_after else tr("Autosave"), tr("Saving your game…"))
	# Finish any synchronous transfer or simulation tick and present the
	# progress page for a frame before starting file I/O on the main thread.
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	while autosaving:
		await tree.process_frame
	if not is_inside_tree():
		return
	var problem := ""
	if parent_folder.is_empty():
		problem = _check_folder()
		if problem.is_empty():
			problem = saves.commit(manager)
	else:
		problem = saves.commit_elsewhere(manager, parent_folder)
	if not problem.is_empty():
		if exit_after:
			_show_save_failure(problem)
		else:
			_show_autosave_failure(problem)
		return
	_autosave_elapsed = 0.0
	if (not parent_folder.is_empty() or _remember_folder) and not _remember_copy(exit_after):
		return
	if not exit_after:
		hud.resume_game()
		phase = Phase.PLAYING
	elif can_quit:
		_quit()
	else:
		# iOS leaves closing the app to the player.
		phase = Phase.SAVED
		hud.show_save_status(tr("Game saved"), tr("You can now close the app."), "", tr("Return to game"))


func _show_save_failure(problem: String) -> void:
	_save_problem = problem
	phase = Phase.SAVE_FAILED
	var options := HUD.SaveOptions.DESKTOP_FAILURE if can_quit else HUD.SaveOptions.NONE
	hud.show_save_status(tr("Save failed"), _save_message(problem), tr("Retry"), tr("Return to game"), options)


func _open_save_folder() -> void:
	if phase not in [Phase.SAVED, Phase.AUTOSAVE_LOCATION] or not _remember_folder:
		return
	if OS.shell_show_in_file_manager(ProjectSettings.globalize_path(saves.current_path)) != OK:
		hud.save_message.text = tr("Find your copy in the folder you chose, under {folder}").format({
			"folder": saves.directory.get_file()})


func _choose_save_folder() -> void:
	if phase != Phase.SAVE_FAILED or not can_quit:
		return
	phase = Phase.SELECTING_FOLDER
	hud.show_save_status(tr("Save elsewhere"), tr("Choose a folder for a new copy of this game."))
	if _open_folder_dialog() != OK:
		_show_save_failure(SaveText.DIALOG)


func _open_folder_dialog() -> Error:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		return ERR_UNAVAILABLE
	return DisplayServer.file_dialog_show(tr("Choose a folder for your new save"),
		OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), "", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_DIR, [], _on_folder_selected)


func _on_folder_selected(selected: bool, paths: PackedStringArray, _filter: int) -> void:
	if phase != Phase.SELECTING_FOLDER or not is_inside_tree():
		return
	if not selected or paths.is_empty() or paths[0].is_empty():
		_show_save_failure(_save_problem)
		return
	_save_and_exit(paths[0])


func _ask_to_quit() -> void:
	if phase != Phase.SAVE_FAILED or not can_quit:
		return
	phase = Phase.CONFIRM_QUIT
	# Cancel occupies the previous quit button's row, so a second click is safe.
	hud.show_save_status(tr("Quit the game?"), tr("You will lose all progress since your last save."),
		tr("Cancel"), tr("Quit without saving"))


func _on_save_primary() -> void:
	if phase == Phase.AUTOSAVE_LOCATION:
		if _remember_copy(false):
			_on_save_secondary()
	elif phase == Phase.AUTOSAVE_FAILED:
		_save_and_exit("", false)
	elif phase == Phase.SAVE_FAILED:
		_save_and_exit()
	elif phase == Phase.CONFIRM_QUIT:
		_show_save_failure(_save_problem)
	elif phase == Phase.CONFIRM_ORIGINAL:
		_show_resume_result(_save_problem)
	elif phase in [Phase.SAVED, Phase.LOADED] and can_quit:
		_quit()
	elif phase == Phase.LOAD_FAILED:
		_resume_game(not saves.recovery_path.is_empty() or saves.can_start_new)


func _on_save_secondary() -> void:
	if phase == Phase.LOADED:
		_finish_load()
	elif phase in [Phase.SAVE_FAILED, Phase.AUTOSAVE_FAILED, Phase.AUTOSAVE_LOCATION, Phase.SAVED]:
		hud.resume_game()
		phase = Phase.PLAYING
	elif phase == Phase.CONFIRM_ORIGINAL and can_quit:
		phase = Phase.STARTING
		# A missing or unreadable alternate may already have populated its file list.
		saves = CheckpointStore.new()
		save_location.use_original(saves)
		_show_resume_result(saves.resume(manager))
	elif phase in [Phase.LOAD_FAILED, Phase.CONFIRM_QUIT] and can_quit:
		_quit()


func _quit() -> void:
	phase = Phase.QUITTING
	var tree := get_tree()
	if $Music.is_processing() or $Ambience.get_child_count() > 0:
		$Music.set_music_volume(0.0)
		$Ambience.set_enabled(false)
		# The mixer needs one buffer to retire playing streams. Use real time:
		# the frame that wrote the save can already be longer than a buffer.
		var buffer := AudioServer.get_time_since_last_mix() + AudioServer.get_time_to_next_mix()
		var deadline := Time.get_ticks_usec() + mini(120000, ceili(buffer * 1000000.0))
		while Time.get_ticks_usec() < deadline:
			await tree.process_frame
	tree.quit()


func _visit_map(id: StringName, entrance: StringName) -> void:
	if phase != Phase.PLAYING or not hud.map_menu.is_visible_in_tree() or hud.panel.visible:
		return
	var problem := manager.visit_map(id, entrance)
	if not problem.is_empty():
		hud.map_menu.show_error(problem)
	else:
		hud.close_maps()


func _on_map_changed() -> void:
	_end_practice()
	$Cues.stop_swings()
	hud.close_equipment_preview()
	hud.character_panel.header.cancel()
	hud.character_panel.bind(manager.session.stats)
	hud.items.bind_equipment(manager)
	equipment.bind(manager.session.stats)
	hud.vitals.bind(manager.session.pools)
	hud.fitting_prompt.hide()
	hud.map_menu.set_current(yard.destination_id())
	camera.set_grid_alignment(yard.definition.align_camera_to_grid)
	$WorldPointer.cancel()
	hud.action_menu.hide()
	world.region_detached.connect($WorldPointer.cancel_region)
	world.region_detached.connect(hud.action_menu.cancel_region)
	world.ground_spawned.connect(_on_ground_spawned)
	hud.action_hint.hide()
	hud.items.cancel_gesture()
	hud.items.clear_pickup()
	_clear_notice()
	ground = yard.ground
	hud.map_displayed.emit(ground, yard.definition.kind == MapDefinition.Kind.SURFACE)
	ground.set_background($WorldEnvironment.environment.background_color)
	route.set_background($WorldEnvironment.environment.background_color)
	grid = ground.grid
	_apply_grid_opacity()
	if walk:
		walk.opened_door.disconnect(_on_door_opened)
	walk = actor.walk
	walk.opened_door.connect(_on_door_opened)
	_follow_region(true)
	if OS.is_debug_build():
		walk.block_actors = hud.actor_collision.button_pressed
	_previous_position = walk.position
	_rest_center = Vector2.INF
	_outline_cell = Vector3i(0, 0, -1)
	_place_player(walk.position)
	player.reset_physics_interpolation()
	_clear_hover()
	_apply_preferences()


func _follow_region(entering_map := false) -> void:
	if not entering_map and _audio_region.has_point(walk.tile):
		return
	var region := ground.entries[ground.coverage.at(walk.tile)]
	_audio_region = region.bounds
	$Cues.set_cues(yard.definition.audio_cues, region.audio_cues, yard.definition.shared_cues)
	$Music.set_score(region.music if region.music else yard.definition.music)
	$Ambience.set_area(region.ambience_path if region.ambience_path else yard.definition.ambience_path)
	if not entering_map:
		$Cues.trigger(&"EnterRegion", region.id)


func _on_door_opened(door: Interactable) -> void:
	_follow_region()
	_play_interaction(door, &"Open")


func _clear_hover() -> void:
	if grid:
		grid.set_shader_parameter(&"hover_tile", NO_HOVER)


func _place_player(pos: Vector2) -> void:
	if yard.definition.practice_hit:
		_show_practice_weapon()
	# Keep the approach tile reserved for standing up. Only the rendered
	# traveller and camera move onto the occupied furniture.
	var center := actor.resting.center if actor.resting else Vector2.INF
	if actor.resting:
		pos = center
	var layer := walk.layer_at(pos)
	var point := Vector3(pos.x, ground.height_at(pos, layer), pos.y)
	if center != _rest_center:
		_rest_center = center
		camera.ease_from(player.position - point)
	player.position = point
	equipment.set_resting(actor.resting != null)
	figure.pose(walk.direction, actor.resting)
	_update_outline_floor(pos, walk.upper_step_layer())
	ground.follow(player.position, layer)
	$Ambience.follow(point, camera.basis, ground.sheltered)
	elevation.text = tr("Elevation {height}").format({"height": "%+.2f" % player.position.y})


func _show_practice_weapon() -> void:
	if not yard.definition.practice_area.has_point(walk.tile) and not actor.melee.target:
		_end_practice()
	elif not practice:
		var scene := load("res://game/combat/melee_presentation.tscn") as PackedScene
		practice = scene.instantiate()
		hud.add_child(practice)
		hud.move_child(practice, 0)
		practice.bind(self)


func _end_practice() -> void:
	if practice:
		practice.free()
		practice = null


func _update_outline_floor(pos: Vector2, layer: int) -> void:
	# A foot can overlap a ramp before the player's center crosses its seam.
	var cell := Vector3i(roundi(pos.x), roundi(pos.y), layer) if layer else Vector3i.ZERO
	if cell == _outline_cell:
		return
	_outline_cell = cell
	var slope := ground.raised[layer].tile_slope(Vector2i(cell.x, cell.y)) if layer else Vector2.ZERO
	if slope.is_equal_approx(_outline_slope):
		return
	_outline_slope = slope
	for part: MeshInstance3D in _figure_parts + equipment.meshes:
		part.set_instance_shader_parameter(&"floor_slope", slope)


func _apply_grid_opacity() -> void:
	grid.set_shader_parameter(&"grid_opacity", hud.grid_opacity.ratio)


func _apply_preferences() -> void:
	$Music.set_music_volume(hud.music_volume.ratio)
	$Cues.set_effects_volume(hud.effects_volume.ratio)
	$Ambience.set_enabled(hud.effects_volume.ratio > 0.0)
	if not grid:
		return
	var outline := preload("res://game/characters/occlusion_outline.tres") if hud.player_outline.button_pressed else null
	for part: MeshInstance3D in _figure_parts + equipment.meshes:
		part.material_overlay = outline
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
			if not actor.accepts_interaction(candidate) or candidate.actions().is_empty() or _covered(candidate):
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
	if world.surfaces.layer_for(location, true) < 0 or not actor.accepts_interaction(target, location) \
			or _covered(target):
		return
	_clear_notice()
	actor.interact(target, action, location)
	_update_route()


func _on_ground_spawned(target: Interactable) -> void:
	# Only loose stacks come from Drop. Spawning a loot bag is silent.
	if world and world.has_target(target) and target.primary_action() == &"Take":
		_show_result(target, &"Drop", Interactable.Result.new(true, tr("Dropped {item}").format({"item": target.sentence_title()})))


func _pickup_sound(item: ItemDefinition) -> StringName:
	if item and item.is_key:
		return &"TakeKey"
	return &"TakeCoins" if item and item.id == &"coins" else &"TakeCloth"


func _on_withdrawal(item: ItemDefinition, quantity: int, slots: PackedInt32Array) -> void:
	if quantity:
		hud.items.show_pickup(slots)
	else:
		hud.items.clear_pickup()
	$Cues.trigger(_pickup_sound(item) if quantity else &"InventoryFull")


func _play_interaction(target: Interactable, action: StringName, pickup: ItemDefinition = null) -> void:
	var source := target.placement_id if target else &""
	var door := target is MapInstance.Door
	if action in [&"Open", &"Close"] and (door or target is MapInstance.Chest):
		if action == &"Open":
			$Cues.trigger(action, source, Signal(), &"DoorOpen" if door else &"ChestOpen",
				target.get_instance_id(), 0.0 if door else MapInstance.Chest.LID_TIME * target.progress)
		else:
			var duration := MapInstance.Door.SWING_TIME if door else MapInstance.Chest.LID_TIME
			$Cues.trigger(action, source, Signal(), &"DoorClose" if door else &"ChestClose",
				target.get_instance_id(), duration * (1.0 - target.progress))
		return
	var fallback := _pickup_sound(pickup) if pickup else &""
	if target is GroundItem and action == &"Take":
		fallback = _pickup_sound(target.item)
	if target is MapInstance.Chest and action == &"Examine" and target.locked and not target.required_key:
		fallback = &"Locked"
	if target is MapInstance.LightFixture and action in [&"Light", &"Extinguish"]:
		fallback = &"CandleLit" if action == &"Light" else &"CandleOut"
	var travel := target is InteractionController.Passage
	$Cues.trigger(action, source, manager.map_changed if travel else Signal(), fallback)


func _show_result(target: Interactable, action: StringName, result: Interactable.Result) -> void:
	if result.success:
		# A synchronous bag listener can replace the map before a discovery returns.
		if result.pickup and (not actor or not actor.accepts_interaction(target)):
			return
		# The final step can resolve an action before the physics tick returns.
		_follow_region()
		_play_interaction(target, action, result.pickup)
		if result.pickup or (target is GroundItem and action == &"Take"):
			hud.items.show_pickup()
		# Searching a held container again grants access without changing owners.
		if items.container and target == items.container and items.container.grants_access(action):
			hud.items.resume_container()
		if target is MapInstance.FittingStation:
			hud.open_equipment_preview(ground.get_node_or_null("Sunlight") as DirectionalLight3D)
	elif result.refusal:
		if result.refusal == &"InventoryFull":
			hud.items.clear_pickup()
		_follow_region()
		$Cues.trigger(result.refusal, target.placement_id)
	if result.message.is_empty():
		_clear_notice()
		return
	_show_notice(target, result.message)


func _show_notice(target: Interactable, message: String) -> void:
	_notice = message
	_notice_center = target.hint_center(walk.tile) if target else walk.position
	_notice_layer = target.layer if target else walk.layer
	_notice_on_ground_item = target is GroundItem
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
	var view := hit.collider as InteractableView
	if not view and not world.grid.contains(tile):
		return null
	var pick := world.pick(tile, view.target if view else null)
	if pick and _covered(pick.primary):
		# Keep the normal walk towards blocked scenery under a visible roof.
		pick.targets.erase(pick.primary)
		pick.primary = null
	return pick


# Roofs have no physics. Test the selection after both mesh and floor hits,
# and again if a touch or menu choice outlives the room's cutaway.
func _covered(target: Interactable) -> bool:
	return (target is Furnishing or target is MapInstance.Chest or target is MapInstance.Passage) \
		and ground.under_visible_roof(target.center)


func _physics_process(delta: float) -> void:
	if not walk or not actor or get_tree().paused:
		return
	var periodic := phase == Phase.PLAYING and autosave_interval > 0.0 \
		and (yard.definition.map_id in [&"ashwick", &"ashwick_cellar"] \
		or (yard.definition.kind == MapDefinition.Kind.RUN_FLOOR and yard.dungeon_link != null))
	if periodic:
		_autosave_elapsed += delta
	_previous_position = walk.position
	manager.advance(delta)
	_follow_region()
	# A committed expedition crossing already reset the clock this tick.
	if periodic and not autosaving and _autosave_elapsed >= autosave_interval and actor and not actor.passage \
			and not get_tree().paused and (not yard.streamer or not yard.streamer.preparing_arrival(walk.tile)):
		_request_autosave()


func _process(_delta: float) -> void:
	if not walk:
		return
	manager.stream()
	var pos := _previous_position.lerp(walk.position, Engine.get_physics_interpolation_fraction())
	_place_player(pos)

	# The floor moves under a stationary pointer as the camera follows the player.
	var mouse := get_viewport().get_mouse_position()
	var selection: WorldPick
	if (not camera.dragging and not get_viewport().gui_get_hovered_control()
			and get_viewport().get_visible_rect().has_point(mouse)):
		selection = _pick(mouse)
	_update_hint(selection)
	if hud.ground_labels.visible:
		hud.ground_labels.refresh(yard.ground_items, camera, Vector2(player.position.x, player.position.z))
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


func _use_fitting_station() -> void:
	var station := yard.targets_by_id.get(&"fitting_station") as MapInstance.FittingStation
	if station and hud.fitting_prompt.visible and not get_tree().paused:
		_interact(station, station.primary_action(), world.surface.at(station.tile))


func _show_fitting_prompt(station: MapInstance.FittingStation) -> bool:
	if station.center.distance_squared_to(walk.position) > 16.0 or _covered(station):
		return false
	var point := Vector3(station.center.x, ground.height_at(station.center), station.center.y)
	if not camera.is_position_in_frustum(point):
		return false
	var button := hud.fitting_prompt
	var anchor := camera.unproject_position(point + Vector3.UP * 0.94)
	var bounds := get_viewport().get_visible_rect().grow(-6).grow_side(SIDE_LEFT, -hud.items.layout.left_edge)
	button.position = (anchor - Vector2(button.size.x / 2.0, button.size.y + 4)).clamp(
		bounds.position, bounds.end - button.size)
	hud.avoid_vitals(button)
	button.visible = not hud.covered_by_items(button) and not hud.items.detail_overlaps(button.get_global_rect())
	return button.visible


func _update_hint(selection: WorldPick) -> void:
	var label := hud.action_hint
	var target: Interactable = selection.primary if selection else null
	if _notice.is_empty() and not hud.action_menu.visible and (not target or target is MapInstance.FittingStation):
		var station := yard.targets_by_id.get(&"fitting_station") as MapInstance.FittingStation
		if station and _show_fitting_prompt(station):
			label.hide()
			return
	hud.fitting_prompt.hide()
	if _notice.is_empty() and (not target or hud.action_menu.visible
			or (target is GroundItem and hud.ground_labels.visible)):
		label.hide()
		return
	# An action result always takes priority over a different hovered target.
	var center := _notice_center if not _notice.is_empty() else target.hint_center(selection.tile)
	var layer := _notice_layer if not _notice.is_empty() else target.layer
	var point := Vector3(center.x, ground.height_at(center, layer), center.y)
	label.text = _notice if not _notice.is_empty() else target.hint()
	label.reset_size()
	var anchor := camera.unproject_position(point + Vector3.UP * 1.85)
	var bounds := get_viewport().get_visible_rect().grow(-6)
	# Keep the toolbar clear, borrowing only the space a wide hint needs.
	var inset := minf(hud.items.layout.left_edge, maxf(0.0, bounds.size.x - label.size.x))
	bounds = bounds.grow_side(SIDE_LEFT, -inset)
	var on_item := _notice_on_ground_item if not _notice.is_empty() else target is GroundItem
	if on_item:
		# Looking straight down, height alone gives no screen clearance.
		# Reserve the projected prop radius plus a small gap at every zoom.
		var floor_y := camera.unproject_position(point).y
		var edge_y := camera.unproject_position(point + camera.global_basis.y * 0.26).y
		var gap := floor_y - edge_y + 6.0
		anchor.y = minf(anchor.y, floor_y - gap)
		if floor_y - gap - label.size.y < bounds.position.y:
			anchor.y = floor_y + gap + label.size.y
	label.position = (anchor - Vector2(label.size.x / 2.0, label.size.y)).clamp(
		bounds.position, bounds.end - label.size)
	hud.avoid_vitals(label)
	# A result can overlay inventory panels, but never an active choice or description.
	var rect := label.get_global_rect()
	label.visible = not camera.is_position_behind(point) and not hud.items.detail_overlaps(rect) \
		and not (hud.action_menu.visible and hud.action_menu.get_global_rect().intersects(rect)) \
		and (not _notice.is_empty() or not hud.covered_by_items(label))
