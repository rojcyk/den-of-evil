extends SceneTree
## Exercise Maps through the normal viewport and live world manager.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")

const YARD := &"test_yard"
const ASHWICK := &"ashwick"
const FORK := &"toll_fork"
const WEST := &"west_vault"
const EAST := &"east_vault"
const CHEST_KEY_ID := &"courtyard_chest_key"

var _game: Game
var _folder: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_folder = ProjectSettings.globalize_path("user://maps-menu-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate map menu saves and settings"):
		await _mount("journey")
		if _check(_closed(YARD), "Open the authored Test Yard in play"):
			await _modal_controls()
			await _visit_and_return()
		await _mount("guard")
		if _check(_closed(YARD), "Open a fresh yard for the locked-house guard"):
			await _locked_house()
		await _mount("hover")
		if _check(_closed(YARD), "Open a fresh yard for the compact hover regression"):
			await _hover_hint()
		await _unmount()
		_check(_clean(), "Remove all isolated fixtures")
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE),
		"Unloading the game releases Ashwick's ambient recordings")
	print("Map menu tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _modal_controls() -> void:
	var key := _target(CHEST_KEY_ID) as GroundItem
	if not _check(key != null, "Find the authored key for the pending pickup"):
		return
	var pointer := _game.camera.unproject_position(_game.yard.ground_items[key.cell].global_position + Vector3.UP * 0.02)
	Inputs.click(root, pointer)
	var destination := _game.walk.destination
	var position := _game.walk.position
	_press(KEY_M)
	await _settle()
	var menu := _game.hud.map_menu
	_check(menu.visible and paused and _current(YARD) and destination == key.tile
		and _game.walk.is_moving() and _game.walk.position == position,
		"M opens the paused menu and keeps the pickup pending")
	_check(_choice(ASHWICK) and _choice(FORK) and _choice(WEST) and _choice(EAST)
		and not menu.has_node("Rows/Scroll/Choices/watch_vault"), "Show three surfaces and the two linked vaults")
	# The backdrop covers this walkable floor point away from the dialog.
	var other := Vector2(4, 2)
	var screen := _game.camera.unproject_position(Vector3(other.x, _game.ground.height_at(other), other.y))
	var picked := _game._pick(screen)
	_event(KEY_M, true, true)
	Inputs.click(root, screen)
	await _settle()
	_check(picked and picked.ground and not menu.get_global_rect().has_point(screen)
		and menu.visible and paused and _game.walk.position == position and _game.walk.destination == destination,
		"A repeated M press and a backdrop click leave the same action paused")
	_press(KEY_ESCAPE)
	for frame in 240:
		if _game.items.bag.has_item(&"chest_key"):
			break
		await physics_frame
	_check(_closed(YARD) and not _target(CHEST_KEY_ID) and _game.items.bag.has_item(&"chest_key"),
		"Escape closes Maps and the original pickup resumes")
	_click(_game.hud.maps)
	await _settle()
	_check(paused and menu.visible, "Sidebar Maps opens the same dialog")
	_click(menu.close)
	_check(_closed(YARD), "The close button resumes the source map")

	_click(_game.hud.gear)
	_press(KEY_M)
	await _settle()
	_check(paused and _game.hud.panel.visible and not menu.visible and not _game.hud.maps.visible,
		"The shortcut respects the open Settings panel")
	_press(KEY_ESCAPE)
	_check(_closed(YARD) and not _game.hud.panel.visible, "Escape resumes from Settings without opening Maps")


func _visit_and_return() -> void:
	var bag := _game.items.bag
	if not _check(bag.has_item(&"chest_key") and bag.add(&"coins", 28) == 28 and _game.items.drop(1),
			"Keep the collected key and move a pile of coins onto the yard floor"):
		return
	var drop_tile := _game.walk.tile
	var starting_map := _game.yard
	_press(KEY_M)
	await _settle()
	var file: MapInstance.Catalog.MapFileEntry
	for entry in MapInstance.MAPS.maps:
		if entry.map_id == ASHWICK:
			file = entry
			break
	if not _check(file != null, "Find the catalog entry for the failed-load fixture"):
		return
	var original_path := file.path
	file.path = "res://tests/missing-menu-destination.tres"
	_click(_choice(ASHWICK))
	file.path = original_path
	await _settle()
	var error := _game.hud.map_menu.get_node("Rows/Error") as Label
	_check(error.visible and not error.text.is_empty() and paused and _game.yard == starting_map
		and _game.items.bag == bag and _current(YARD), "A failed selection keeps the source and offers retry")
	_click(_choice(ASHWICK))
	await _settle()
	if not _check(_closed(ASHWICK) and _current(ASHWICK) and _game.items.bag == bag and bag.has_item(&"chest_key"),
			"Retry arrives in Ashwick and keeps the exact bag"):
		return
	_check(await _choose(FORK) and _current(FORK), "Select Toll Fork from the same menu")

	if not _check(await _choose(WEST) and _game.yard.surface.instance_id == WEST
			and _game.manager.snapshot().return_point == [YARD, &"west_return"],
			"Menu entry uses the linked West vault and its real return point"):
		return
	var west := _game.yard.chest
	var gate := _target(&"vault_door")
	var looted := west and YardFixture.resolve(_game, west, &"Open") and _game.items.take_all() == 61
	var closed := looted and YardFixture.resolve(_game, west, &"Close")
	_check(closed and YardFixture.resolve(_game, west, &"Lock") and west.locked and gate != null
		and gate.perform(&"Close").success and gate.perform(&"Lock").success,
		"Loot West, then lock its chest and divider door")
	if not _check(await _use_exit(Vector2i(40, 8)), "West stairs return the player to the west yard marker"):
		return
	var restored: Dictionary = _game.manager.snapshot().changes.get([YARD, &""], {})
	_check(bag.has_item(&"chest_key") and restored.get([&"ground", drop_tile]) == [[&"coins", 28]],
		"The collected key and exact yard drop survive the journey")

	if not _check(await _choose(EAST) and _game.yard.surface.instance_id == EAST
			and _game.manager.snapshot().return_point == [YARD, &"east_return"],
			"Menu entry resolves the independent East vault link"):
		return
	var east := _game.yard.chest
	var east_gate := _target(&"vault_door")
	_check(east and east_gate and not east.locked and not east_gate.get("locked")
		and east.contents.quantity_at(0) == 61, "East keeps its own full chest and unlocked door")
	if not _check(await _use_exit(Vector2i(71, 8)), "East stairs return the player beyond the bridge"):
		return
	if not _check(await _choose(WEST) and _game.yard.chest.contents.used() == 0
			and _game.yard.chest.locked and _target(&"vault_door").get("locked"),
			"The West vault keeps its looted chest and both locks across menu visits"):
		return

	_press(KEY_M)
	await _settle()
	var saved := _game.manager.snapshot()
	_game.can_quit = false
	_game.request_save_and_exit()
	_check(paused and not _game.hud.map_menu.visible and _game.hud.panel.visible
		and not _game.hud.maps.visible and _game.phase == Game.Phase.SAVING,
		"Save and Exit takes over from Maps without resuming the world")
	_press(KEY_M)
	for frame in 10:
		if _game.phase != Game.Phase.SAVING:
			break
		await process_frame
	if not _check(_game.phase == Game.Phase.SAVED and not _game.saves.current_path.is_empty()
			and not _game.hud.map_menu.visible, "Commit a checkpoint in the selected West vault"):
		return
	await _mount("journey")
	_check(_closed(WEST) and _current(WEST) and _game.manager.snapshot() == saved,
		"A fresh game restores the chosen vault, bag, drops and locks from the saved checkpoint")


func _locked_house() -> void:
	var checkpoint := _game.manager.snapshot()
	checkpoint.location[3] = Vector2i(-5, 3)
	checkpoint.bag[0] = [&"house_key", 1]
	if not _check(_game.manager.restore(checkpoint).is_empty() and _game.items.drop(0),
			"Leave the matching key on the floor inside the locked house"):
		return
	_press(KEY_M)
	await _settle()
	var map := _game.yard
	_click(_choice(ASHWICK))
	var error := _game.hud.map_menu.get_node("Rows/Error") as Label
	_check(paused and _game.yard == map and error.visible and "house key" in error.text,
		"Leaving would strand the key, so Maps keeps the house active and names the key")
	_click(_game.hud.map_menu.close)
	var key_view := _game.yard.ground_items.get(Vector3i(-5, 3, 0)) as MapInstance.InteractableView
	if not _check(_closed(YARD) and key_view != null and YardFixture.resolve(_game, key_view.target, &"Take"),
			"Close Maps and pick up the previously dropped key"):
		return
	_check(await _choose(ASHWICK) and _game.items.bag.has_item(&"house_key"),
		"Travel succeeds after bringing the key")


func _hover_hint() -> void:
	root.size = Vector2i(600, 400)
	var checkpoint := _game.manager.snapshot()
	checkpoint.location[3] = Vector2i(4, -1)
	if not _check(_game.manager.restore(checkpoint).is_empty(), "Place the actor by the key for the screenshot regression"):
		return
	_game.camera._orbit(Vector2(97, 512))
	await _settle()
	var key := _target(CHEST_KEY_ID) as GroundItem
	var origin := _game.yard.ground_items[key.cell].global_position
	var cursor := _game.camera.unproject_position(origin + Vector3.UP * 0.02)
	var pick := _game._pick(cursor)
	_game._update_hint(pick)
	var hint := _game.hud.action_hint
	_check(pick and pick.primary == key and hint.visible and hint.text == "Take chest key"
		and not hint.get_global_rect().intersects(_game.hud.maps.get_global_rect()),
		"The compact overhead key hint remains visible and clear of the Maps button")


func _choose(id: StringName) -> bool:
	_click(_game.hud.maps)
	await _settle()
	var button := _choice(id)
	if not _game.hud.map_menu.visible or not button or button.disabled:
		return false
	_click(button)
	await _settle()
	return _closed(id)


func _use_exit(tile: Vector2i) -> bool:
	var stairs := _target(&"stairs")
	if not stairs or not _game.actor.interact(stairs, &"Exit"):
		return false
	for tick in 480:
		if _closed(YARD):
			return _game.walk.tile == tile
		await physics_frame
		# A fixed-FPS headless loop can finish before the resource worker.
		if _game.manager._arrival:
			OS.delay_usec(125)
	return false


func _target(id: StringName) -> Interactable:
	return _game.yard.targets_by_id.get(id) as Interactable


func _choice(id: StringName) -> Button:
	return _game.hud.map_menu.get_node_or_null("Rows/Scroll/Choices/" + String(id)) as Button


func _current(id: StringName) -> bool:
	var button := _choice(id)
	return button and button.disabled and button.get_node("Status").text == "Current"


func _closed(id: StringName) -> bool:
	return _game.phase == Game.Phase.PLAYING and _game.yard and _game.yard.destination_id() == id \
		and not _game.hud.map_menu.visible and not paused


func _click(control: Control) -> void:
	Inputs.click(root, control.get_global_rect().get_center())


func _event(code: Key, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	event.echo = echo
	root.push_input(event)


func _press(code: Key) -> void:
	_event(code, true)
	_event(code, false)


func _settle() -> void:
	for frame in 3:
		await process_frame


func _mount(profile: String) -> void:
	await _unmount()
	root.size = Vector2i(1280, 720)
	_game = Main.instantiate() as Game
	_game.saves.directory = _folder.path_join(profile)
	_game.get_node("HUD").settings_path = _folder.path_join(profile + ".cfg")
	root.add_child(_game)
	await _settle()


func _unmount() -> void:
	if _game:
		_game.queue_free()
		_game = null
		await _settle()
	paused = false


func _clean() -> bool:
	for profile in ["journey", "guard", "hover"]:
		var directory := _folder.path_join(profile)
		if DirAccess.dir_exists_absolute(directory):
			for file in DirAccess.get_files_at(directory):
				DirAccess.remove_absolute(directory.path_join(file))
			DirAccess.remove_absolute(directory)
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	return DirAccess.remove_absolute(_folder) == OK


func _check(condition: bool, description: String) -> bool:
	print(("PASS " if condition else "FAIL ") + description)
	if condition:
		_passed += 1
	else:
		_failed += 1
	return condition
