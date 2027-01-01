extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- save_exit.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Store := preload("res://game/world/checkpoint_store.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Map := preload("res://game/world/map_instance.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const YARD := &"test_yard"
const FORK := &"toll_fork"
const COINS := &"coins"
const FIRST := "checkpoint-0000000000000001.save"
const SECOND := "checkpoint-0000000000000002.save"
const THIRD := "checkpoint-0000000000000003.save"
const FOURTH := "checkpoint-0000000000000004.save"
const FIFTH := "checkpoint-0000000000000005.save"
const PENDING := "checkpoint-0000000000000002.pending"
const CHANGED_FOLDER := "changed-folder"
const ELSEWHERE_PROFILE := "elsewhere-profile"
const ELSEWHERE_SOURCE := ELSEWHERE_PROFILE + "/saves"
const ELSEWHERE_MOVED := "elsewhere-moved"
const ELSEWHERE_ORIGINAL := ELSEWHERE_MOVED + "/saves"
const ELSEWHERE_DESTINATION := "elsewhere-destination"
const UNREMEMBERED_SOURCE := "unremembered-source"
const CASE_DIRS := ["journey", "exhausted", "interrupted", "skipped-pending",
		"incompatible", "damaged-newest", "damaged-only", "unavailable-region",
		CHANGED_FOLDER, ELSEWHERE_SOURCE, ELSEWHERE_PROFILE, ELSEWHERE_ORIGINAL, ELSEWHERE_MOVED,
		ELSEWHERE_DESTINATION, UNREMEMBERED_SOURCE]
const CHILD_TIMEOUT_MS := 20000

class FolderPickerGame:
	extends Game
	var picker_requests := 0

	func _open_folder_dialog() -> Error:
		# The native dialog needs a desktop. The test drives its callback.
		picker_requests += 1
		return OK

class ShortWriter:
	extends Store
	var attempts := 0
	var fail := true
	var interrupt := false

	func _write(manager: WorldManager, path: String) -> String:
		attempts += 1
		if not fail:
			return super(manager, path)
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_32(2)
			file.close()
		if interrupt:
			# The parent stops only its own child after the partial file exists.
			OS.delay_msec(4000)
		return "Cannot finish saving. Check storage and permissions."

var _game: Game
var _folder: String
var _passed := 0
var _failed := 0
var _mount_count := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2:
		_folder = args[1]
		await _run_workload(args[0])
		_finish()
		return
	_folder = ProjectSettings.globalize_path("user://save-exit-test-%d-%d" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	if _record(DirAccess.make_dir_absolute(_folder) == OK, "Create isolated storage for saves and settings"):
		await _verify()
		_clean()
	_finish()


func _verify() -> void:
	if not _run_child("write") or not _run_child("read"):
		return
	var initial := _folder.path_join("journey").path_join(FIRST)
	var latest := _folder.path_join("journey").path_join(SECOND)
	if not _record(FileAccess.file_exists(initial) and FileAccess.file_exists(latest)
			and not FileAccess.file_exists(_folder.path_join("journey").path_join(THIRD)),
			"Two real exits produce two checkpoints despite duplicate requests"):
		return
	await _newest_checkpoint()
	await _short_write(initial)
	await _invalid_folder()
	if _seed(CHANGED_FOLDER, initial):
		_run_child("discard")
		_record(_kept_original_saves(CHANGED_FOLDER),
			"Confirmed discard exits without writing or changing either checkpoint")
	var nested_profile := _record(DirAccess.make_dir_absolute(_folder.path_join(ELSEWHERE_PROFILE)) == OK,
		"Create a nested save profile for the alternate location case")
	if nested_profile and _seed(ELSEWHERE_SOURCE, initial) and _seed(ELSEWHERE_DESTINATION, initial):
		if _run_child("write-elsewhere"):
			_run_child("read-elsewhere")
		_record(_kept_original_saves(ELSEWHERE_ORIGINAL),
			"Saving elsewhere preserves both checkpoints in the moved original folder")
		var destination := _folder.path_join(ELSEWHERE_DESTINATION)
		_record(DirAccess.get_files_at(destination) == PackedStringArray([FIRST])
				and FileAccess.get_file_as_bytes(destination.path_join(FIRST)) == FileAccess.get_file_as_bytes(initial),
				"Saving elsewhere leaves the selected parent folder's own checkpoint intact")
		if _seed(UNREMEMBERED_SOURCE, initial):
			_run_child("unremembered-folder")
	if _seed("interrupted", initial) and _run_child("interrupt"):
		await _recover_previous("interrupted", PENDING)
	if _seed("skipped-pending", initial):
		var pending := _folder.path_join("skipped-pending").path_join(PENDING)
		if _record(DirAccess.copy_absolute(latest, pending) == OK,
				"Leave a complete newer checkpoint interrupted before publication"):
			await _preserve_pending(pending)
	if _seed("incompatible", initial):
		await _incompatible(latest)
	if _seed("damaged-newest", initial):
		var damaged := FileAccess.get_file_as_bytes(latest)
		damaged[damaged.size() - 1] = damaged[damaged.size() - 1] ^ 1
		var path := _folder.path_join("damaged-newest").path_join(SECOND)
		if _record(_write_bytes(path, damaged), "Damage the payload of the latest published checkpoint"):
			await _recover_previous("damaged-newest", SECOND)
	await _damaged_only()
	await _preserve_unavailable_checkpoint()


func _run_child(role: String) -> bool:
	var path := _folder.path_join(role + ".log")
	var staged := _folder.path_join("interrupted").path_join(PENDING)
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", role, _folder])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _record(pid > 0, "Start a dedicated %s process" % role):
		return false
	var deadline := Time.get_ticks_msec() + CHILD_TIMEOUT_MS
	var interrupted := false
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		if role == "interrupt" and FileAccess.file_exists(staged) and FileAccess.get_file_as_bytes(staged).size() == 4:
			interrupted = OS.kill(pid) == OK
			break
		OS.delay_msec(10)
	var timed_out := not interrupted and OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	if role == "interrupt":
		# Let the OS release the isolated child's file handles before restarting.
		var stopped_by := Time.get_ticks_msec() + 2000
		while OS.is_process_running(pid) and Time.get_ticks_msec() < stopped_by:
			OS.delay_msec(10)
		return _record(interrupted and not OS.is_process_running(pid)
			and FileAccess.get_file_as_bytes(staged).size() == 4,
			"Interrupt the writer after a short staged write and before publication")
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var log := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var result := SuiteResult.new(log, code)
	for raw in log.split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_record(line.begins_with("PASS "), line.substr(5))
		elif line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR:"):
			print("Child %s diagnostic: %s" % [role, line])
	return _record(not timed_out and result.error.is_empty(), "The %s process exits without errors (%s)" % [
		role, result.error if not result.error.is_empty() else "exit 0"])


func _run_workload(role: String) -> void:
	match role:
		"discard":
			await _discard()
			return
		"write-elsewhere":
			await _write_elsewhere()
			return
		"read-elsewhere":
			await _read_elsewhere()
			return
		"unremembered-folder":
			await _unremembered_folder()
			return
	if role == "interrupt":
		var disk := ShortWriter.new()
		disk.interrupt = true
		_mount("interrupted", true, disk)
		_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		for frame in 8:
			await process_frame
		_record(false, "The parent did not stop the staged writer")
		return
	if role == "quit":
		_mount("damaged-only")
		await _settle()
		_record(paused and _game.phase == Game.Phase.LOAD_FAILED and _game.hud.save_secondary.text == "Quit",
			"The desktop startup failure offers Quit")
		_print_summary()
		_press(_game.hud.save_secondary)
		for frame in 8:
			await process_frame
		_record(false, "Quitting a failed load did not exit")
		return
	_mount("journey")
	await _settle()
	if role == "write":
		await _save_from_settings()
	elif role == "read":
		_save_from_close_request()
	if _failed:
		return
	_print_summary()
	for frame in 8:
		await process_frame
	_record(false, "The game did not exit after saving")


func _save_from_settings() -> void:
	var stats := _game.manager.session.stats
	var pools := _game.manager.session.pools
	stats.set_base(&"strength", 25)
	stats.set_modifier(Stats.TEMPORARY, &"potion", {&"strength": 7})
	if not _record(stats.set_gear([[&"iron_sword", 1, Samples.KNOWN]])
			and stats.gear_active(Samples.KNOWN.instance_id) and stats.effective(&"strength") == 34,
			"Attach the identified catalog sword before the real Save and Exit"):
		return
	pools.damage(9.75)
	pools.spend_mana(17.5)

	var chest := _game.yard.chest
	if not _record(YardFixture.open_yard_chest(_game) and _game.items.take_all() == 101
			and _game.items.bag.quantity_at(0) == 100 and _game.items.bag.has_item(YardFixture.HOUSE_KEY),
			"Unlock and take all 100 coins and the house key before saving"):
		return
	if not _record(YardFixture.resolve(_game, chest, &"Close") and YardFixture.resolve(_game, chest, &"Lock")
			and chest.locked and _game.manager.replace_map(FORK).is_empty(),
			"Leave the locked empty chest in the unloaded yard"):
		return
	_game.actor.move_to(Vector2i(1, 0))
	_game.manager.advance(1.0 / 60.0)
	var last := _game.actor.location.tile
	var between := _game.walk.position != Vector2(last)
	root.size = Vector2i(600, 400)
	_press(_game.hud.gear)
	await _settle()
	var scroll := _game.hud.settings_scroll
	var footer := _game.hud.save_exit.get_global_rect()
	scroll.ensure_control_visible(_game.hud.effects_volume)
	await _settle()
	_record(paused and between and scroll.scroll_vertical > 0 and _game.hud.save_exit.is_visible_in_tree()
		and footer == _game.hud.save_exit.get_global_rect() and _game.actor.location.tile == last,
		"Settings pauses mid-step and Save and Exit remains available after scrolling")
	_press(_game.hud.save_exit)
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_game.request_save_and_exit()
	_record(paused and _game.phase == Game.Phase.SAVING and _game.hud.save_message.visible
		and not scroll.is_visible_in_tree() and _game.actor.location.tile == last,
		"Save and Exit replaces the options with progress and repeated requests cannot move the player")


func _save_from_close_request() -> void:
	if not _record(_game.phase == Game.Phase.PLAYING and _game.saves.current_path.get_file() == FIRST
			and _game.yard.definition.map_id == FORK and _game.actor.location.tile == Vector2i(1, 2)
			and not _game.walk.is_moving() and _game.items.bag.quantity_at(0) == 100,
			"A fresh process restores the checkpoint at the last committed tile"):
		return
	var stats := _game.manager.session.stats
	var pools := _game.manager.session.pools
	_record(stats.gear_active(Samples.KNOWN.instance_id) and stats.effective(&"strength") == 34
		and stats.qualifying(&"strength") == 27 and stats.qualifying(&"strength", Samples.KNOWN.instance_id) == 25
		and stats.attack_bonus(false) == 5 and pools.health == 90.25 and pools.mana == 32.5,
		"Fresh process reconstructs exactly one catalog sword, distinct qualifying Strength and depleted pools")

	_record(not auto_accept_quit and not quit_on_go_back,
		"Native close and go-back are routed through the game")
	if not _record(_game.manager.replace_map(YARD).is_empty() and _game.yard.chest.locked
			and _game.yard.chest.contents.used() == 0,
			"The previously unloaded yard chest is still locked and empty"):
		return
	var chest := _game.yard.chest
	if not _record(YardFixture.open_yard_chest(_game), "Reopen the empty chest before returning the coins"):
		return
	var bag := _game.items.bag
	bag.changed.connect(func() -> void:
		_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		_game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		_game.request_save_and_exit(), CONNECT_ONE_SHOT)
	var moved := _game.items.transfer(bag, 0, chest.contents, 7)
	_record(moved == 100 and bag.used() == 2 and bag.quantity_at(0) == 0
		and bag.has_item(YardFixture.CHEST_KEY) and bag.has_item(YardFixture.HOUSE_KEY)
		and chest.contents.quantity_at(7) == 100
		and paused and _game.phase == Game.Phase.SAVING,
		"An OS close from the transfer callback saves only after the whole transfer")


func _newest_checkpoint() -> void:
	_mount("journey", false)
	await _settle()
	var chest := _game.yard.chest
	var bag := _game.items.bag
	_record(_game.saves.current_path.get_file() == SECOND and _game.phase == Game.Phase.PLAYING
		and bag.used() == 2 and bag.quantity_at(0) == 0 and bag.has_item(YardFixture.CHEST_KEY)
		and bag.has_item(YardFixture.HOUSE_KEY) and chest and chest.contents.used() == 1
		and chest.contents.quantity_at(7) == 100 and not _game.items.container,
		"Another fresh game selects the newest complete chest and bag checkpoint")
	await _unmount()


func _short_write(initial: String) -> void:
	if not _seed("exhausted", initial):
		return
	var disk := ShortWriter.new()
	_mount("exhausted", false, disk)
	await _settle()
	if _record(_game.manager.replace_map(YARD).is_empty() and _game.yard.chest.locked,
			"Short-write case starts from the previous complete checkpoint"):
		await _exercise_short_write(disk)
	await _unmount()


func _exercise_short_write(disk: ShortWriter) -> void:
	var chest := _game.yard.chest
	if not _record(YardFixture.open_yard_chest(_game), "Open the empty chest to prepare an uncommitted drag"):
		return
	await _settle()
	var view := _game.hud.items
	var source := view.bag.slot_rect(0).get_center()
	var drop := view.container.slot_rect(0).get_center()
	var preview := view.get_node("Preview") as TextureRect
	Inputs.mouse_button(root, source, MOUSE_BUTTON_LEFT, true)
	Inputs.hover(root, drop)
	var had_drag := preview.visible
	var saved_file := disk.directory.path_join(FIRST)
	var before_save := FileAccess.get_file_as_bytes(saved_file)
	var live := _game.manager.snapshot()
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	Inputs.mouse_button(root, drop, MOUSE_BUTTON_LEFT, false)
	_record(had_drag and not preview.visible and _game.phase == Game.Phase.SAVING
		and _game.items.bag.quantity_at(0) == 100 and chest.contents.used() == 0,
		"Save cancels an uncommitted drag without moving its items")
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await _settle()
	_record(_game.phase == Game.Phase.SAVE_FAILED and paused and disk.attempts == 1
		and _game.hud.save_primary.text == "Retry" and _game.hud.save_secondary.text == "Return to game"
		and FileAccess.get_file_as_bytes(saved_file) == before_save
		and not FileAccess.file_exists(disk.directory.path_join(SECOND)),
		"An injected short write preserves the previous save and offers Retry and Return to game")
	root.size = Vector2i(320, 568)
	await _settle()
	var portrait := _status_fits()
	root.size = Vector2i(568, 320)
	await _settle()
	_record(portrait and _status_fits()
		and not _game.hud.save_elsewhere.is_visible_in_tree()
		and not _game.hud.quit_without_saving.is_visible_in_tree(),
		"Emulated iOS keeps Retry and Return to game reachable in both orientations")
	root.size = Vector2i(1280, 720)
	await _settle()
	var actor := _game.actor
	var pick := _game.world.pick(Vector2i(1, -4))
	_game._select(pick, Vector2.ZERO, false)
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_press(_game.hud.gear)
	_record(_game.actor == actor and not _game.walk.is_moving() and paused and disk.attempts == 1
		and _game.manager.snapshot() == live,
		"During failure, close and gameplay input do not proceed or change the session")
	_press(_game.hud.save_secondary)
	_record(not paused and _game.phase == Game.Phase.PLAYING and _game.items.container == chest,
		"Return to game restores input and live chest access")
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await _settle()
	disk.fail = false
	_press(_game.hud.save_primary)
	await _settle()
	_record(_game.phase == Game.Phase.SAVED and disk.attempts == 3 and paused
		and disk.current_path.get_file() == SECOND and _game.hud.save_secondary.text == "Return to game"
		and FileAccess.get_file_as_bytes(saved_file) == before_save,
		"A successful Retry commits a new generation and offers in-app continuation")
	_press(_game.hud.save_secondary)
	_record(_game.phase == Game.Phase.PLAYING and not paused and _game.manager.snapshot() == live,
		"Return to game after a successful mobile save resumes the unchanged live session")


func _invalid_folder() -> void:
	_mount("invalid-folder", false)
	var folder := _game.saves.directory
	if _record(_write_bytes(folder, PackedByteArray([1, 2, 3])), "Substitute a regular file for an unused save directory"):
		_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		await _settle()
		_record(_game.phase == Game.Phase.SAVE_FAILED and paused
			and FileAccess.get_file_as_bytes(folder) == PackedByteArray([1, 2, 3]),
			"A real unusable folder aborts saving without replacing the existing file")
	await _unmount()


func _add_external_checkpoint() -> bool:
	var original := _game.saves.current_path
	var added := _game.saves.directory.path_join(SECOND)
	return _record(FileAccess.file_exists(original)
		and DirAccess.copy_absolute(_folder.path_join("journey").path_join(SECOND), added) == OK,
		"Add another checkpoint after the desktop session opens the folder")


func _discard() -> void:
	_mount(CHANGED_FOLDER)
	if not _add_external_checkpoint() or not _record(_game.manager.replace_map(YARD).is_empty(),
			"Change maps after the previous checkpoint to leave live progress to discard"):
		return
	root.size = Vector2i(600, 400)
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await _settle()
	if not _record(_folder_conflict() and _status_fits()
			and _game.hud.save_elsewhere.is_visible_in_tree() and _game.hud.quit_without_saving.is_visible_in_tree(),
			"The changed folder pauses play and offers both escape routes at minimum desktop size"):
		return
	root.size = Vector2i(320, 568)
	await _settle()
	var portrait := _status_fits()
	root.size = Vector2i(568, 320)
	await _settle()
	_record(portrait and _status_fits(),
		"All four desktop failure actions stay reachable at narrow portrait and short landscape sizes")
	root.size = Vector2i(600, 400)
	await _settle()
	var live := _game.manager.snapshot()
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_press_escape()
	_record(_folder_conflict(), "Repeated close, go back and Escape leave the failure open")
	_press(_game.hud.save_primary)
	await _settle()
	_record(_folder_conflict() and _game.manager.snapshot() == live and _kept_original_saves(CHANGED_FOLDER),
		"Retry repeats the folder conflict while preserving the live session and both checkpoints")
	_press(_game.hud.save_secondary)
	_record(not paused and _game.phase == Game.Phase.PLAYING and _game.manager.snapshot() == live,
		"Return to game keeps the desktop session intact after the folder conflict")
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await _settle()
	var quit_point := _game.hud.quit_without_saving.get_global_rect().get_center()
	_press(_game.hud.quit_without_saving)
	await _settle()
	if not _record(paused and _game.phase == Game.Phase.CONFIRM_QUIT and _status_fits()
			and _game.hud.save_message.text.to_lower().contains("progress since your last save"),
			"Quit without saving opens a separate warning about lost progress"):
		return
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_press_escape()
	_record(paused and _game.phase == Game.Phase.CONFIRM_QUIT and _kept_original_saves(CHANGED_FOLDER),
		"Closing the window or pressing Escape cannot confirm discarding progress")
	Inputs.click(root, quit_point)
	await _settle()
	_record(paused and _game.phase in [Game.Phase.SAVE_FAILED, Game.Phase.CONFIRM_QUIT],
		"A second click in the same spot cannot confirm discarding progress")
	if _game.phase == Game.Phase.SAVE_FAILED:
		_press(_game.hud.quit_without_saving)
		await _settle()
	_press(_game.hud.save_primary)
	await _settle()
	_record(_folder_conflict() and _game.manager.snapshot() == live,
		"Cancel returns to the original folder error with the same live session")
	_press(_game.hud.quit_without_saving)
	await _settle()
	if _failed:
		return
	_print_summary()
	_press(_game.hud.save_secondary)
	await _settle()
	_record(false, "Confirming Quit without saving did not exit")


func _write_elsewhere() -> void:
	_mount(ELSEWHERE_SOURCE, true, null, true)
	var picker := _game as FolderPickerGame
	var original := picker.saves.current_path
	if not _add_external_checkpoint() or not _record(picker.manager.replace_map(YARD).is_empty()
			and YardFixture.open_yard_chest(picker)
			and picker.items.transfer(picker.items.bag, 0, picker.yard.chest.contents, 3) == 100,
			"Prepare new live progress by returning the coins to a different chest slot"):
		return
	var live := picker.manager.snapshot()
	var location_file := _folder.path_join(ELSEWHERE_SOURCE + ".location")
	picker.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await _settle()
	if not _record(_folder_conflict(), "The progress to save elsewhere stays live after the conflict"):
		return
	_press(picker.hud.save_elsewhere)
	await _settle()
	picker.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	if not _record(paused and picker.phase == Game.Phase.SELECTING_FOLDER and picker.picker_requests == 1,
			"The folder chooser keeps play paused and handles a single request"):
		return
	picker._on_folder_selected(false, PackedStringArray(), 0)
	await _settle()
	_record(_folder_conflict() and picker.manager.snapshot() == live and not FileAccess.file_exists(location_file),
		"Canceling the chooser returns to the original failure without switching folders")
	_press(picker.hud.save_elsewhere)
	await _settle()
	# A file path simulates a selected folder becoming unusable before writing.
	picker._on_folder_selected(true, PackedStringArray([original]), 0)
	await _settle()
	_record(paused and picker.phase == Game.Phase.SAVE_FAILED and picker.saves.current_path == original
		and picker.manager.snapshot() == live and not FileAccess.file_exists(location_file),
		"A bad destination keeps the game paused and the original checkpoint selected")
	var profile := _folder.path_join(ELSEWHERE_PROFILE)
	_record(DirAccess.rename_absolute(profile, _folder.path_join(ELSEWHERE_MOVED)) == OK
		and not DirAccess.dir_exists_absolute(profile),
		"Move the original profile out of the way, including the location file's parent")
	_press(picker.hud.save_elsewhere)
	await _settle()
	if _failed:
		return
	_print_summary()
	picker._on_folder_selected(true, PackedStringArray([_folder.path_join(ELSEWHERE_DESTINATION)]), 0)
	await _settle()
	_record(false, "A successful save elsewhere did not exit")


func _read_elsewhere() -> void:
	_mount(ELSEWHERE_SOURCE)
	var checkpoint := _game.saves.current_path
	var parent := _folder.path_join(ELSEWHERE_DESTINATION)
	var alternate := checkpoint.get_base_dir()
	if not _record(_game.phase == Game.Phase.PLAYING and not paused and checkpoint.get_file() == FIRST
			and alternate.get_base_dir().simplify_path() == parent.simplify_path(),
			"A fresh process automatically loads the checkpoint in a new child folder of the chosen location"):
		return
	_record(_game.yard and _game.yard.definition.map_id == YARD and _game.yard.chest
		and _game.yard.chest.contents.quantity_at(3) == 100 and not _game.items.bag.has_item(COINS)
		and _game.items.bag.has_item(YardFixture.HOUSE_KEY),
		"Restart restores both the bag and chest changes from the alternate checkpoint")
	var live := _game.manager.snapshot()
	await _unmount()
	if not _seed(ELSEWHERE_SOURCE, _folder.path_join("journey").path_join(FIRST)):
		return
	var disconnected := parent.path_join("disconnected")
	if not _record(DirAccess.rename_absolute(alternate, disconnected) == OK,
			"Simulate disconnecting the chosen storage with the original profile still present"):
		return
	_mount(ELSEWHERE_SOURCE)
	await _settle()
	_record(_can_retry_location() and not DirAccess.dir_exists_absolute(alternate),
		"A missing alternate folder leaves play paused and does not fall back or recreate an empty folder")
	var pointer := _folder.path_join(ELSEWHERE_SOURCE + ".location")
	var selected := FileAccess.get_file_as_bytes(pointer)
	if _record(_game.hud.use_original_folder.is_visible_in_tree() and not selected.is_empty(),
			"Desktop recovery offers Use original folder alongside Retry and Quit"):
		_press(_game.hud.use_original_folder)
		await _settle()
		_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		_press_escape()
		var warning := _game.hud.save_message.text.to_lower()
		_record(paused and _game.phase == Game.Phase.CONFIRM_ORIGINAL and not _game.world and _status_fits()
			and warning.contains("older") and warning.contains("new game")
			and FileAccess.get_file_as_bytes(pointer) == selected,
			"Switching folders waits for confirmation and warns about older progress or a new game")
		_press(_game.hud.save_primary)
		await _settle()
		_record(_can_retry_location() and FileAccess.get_file_as_bytes(pointer) == selected,
			"Cancel keeps the alternate folder selected and lets Retry reconnect it")
	if _record(DirAccess.make_dir_absolute(alternate) == OK, "Reconnect an empty alternate folder"):
		_press(_game.hud.save_primary)
		await _settle()
		_record(_can_retry_location() and DirAccess.get_files_at(alternate).is_empty(),
			"Retry on empty alternate storage still waits for the real checkpoint")
		DirAccess.remove_absolute(alternate)
	if _record(DirAccess.rename_absolute(disconnected, alternate) == OK, "Restore the alternate checkpoint folder"):
		_press(_game.hud.save_primary)
		await _settle()
		_record(_game.phase == Game.Phase.PLAYING and not paused and _game.saves.current_path == checkpoint
			and _game.manager.snapshot() == live,
			"Retry with the alternate storage restored resumes the saved player and world")
		await _switch_back_to_original(checkpoint, disconnected)


func _switch_back_to_original(alternate_checkpoint: String, disconnected: String) -> void:
	var alternate := alternate_checkpoint.get_base_dir()
	var original := _folder.path_join(ELSEWHERE_SOURCE).path_join(FIRST)
	var original_bytes := FileAccess.get_file_as_bytes(original)
	var alternate_bytes := FileAccess.get_file_as_bytes(alternate_checkpoint)
	await _unmount()
	if not _record(DirAccess.rename_absolute(alternate, disconnected) == OK,
			"Disconnect the alternate again before explicitly switching to the older save"):
		return
	_mount(ELSEWHERE_SOURCE)
	await _settle()
	_press(_game.hud.use_original_folder)
	await _settle()
	if _record(paused and _game.phase == Game.Phase.CONFIRM_ORIGINAL and not _game.world,
			"Choosing the original folder still waits for the second action"):
		_press(_game.hud.save_secondary)
		await _settle()
		_record(not paused and _game.phase == Game.Phase.PLAYING and _game.saves.current_path == original
			and _game.yard.definition.map_id == FORK and _game.items.bag.quantity_at(0) == 100,
			"Confirming loads the older checkpoint from the original folder")
	await _unmount()
	if _record(DirAccess.rename_absolute(disconnected, alternate) == OK, "Reconnect the alternate after switching back"):
		_mount(ELSEWHERE_SOURCE)
		_record(not paused and _game.phase == Game.Phase.PLAYING and _game.saves.current_path == original
			and FileAccess.get_file_as_bytes(original) == original_bytes
			and FileAccess.get_file_as_bytes(alternate_checkpoint) == alternate_bytes,
			"Restart keeps using the confirmed original folder and preserves both checkpoints")
		await _restore_readable_reference(alternate, original)


func _restore_readable_reference(alternate: String, original: String) -> void:
	await _unmount()
	var pointer := _folder.path_join(ELSEWHERE_SOURCE + ".location")
	var prior_files := DirAccess.get_files_at(pointer.get_base_dir())
	if not _record(DirAccess.make_dir_absolute(pointer) == OK, "Block the location file before launch"):
		return
	_mount(ELSEWHERE_SOURCE)
	await _settle()
	if _record(_can_retry_location() and _game.hud.use_original_folder.is_visible_in_tree(),
			"An unreadable location file still offers the original folder"):
		_press(_game.hud.use_original_folder)
		await _settle()
		_press(_game.hud.save_secondary)
		await _settle()
		_record(paused and _game.phase == Game.Phase.LOADED and _game.saves.current_path == original
			and _game.hud.save_secondary.text == "Return to game",
			"The game warns when the original loads but the folder choice cannot be remembered yet")
		_press(_game.hud.save_secondary)
		await _settle()
	var pointer_bytes := alternate.to_utf8_buffer()
	if not _record(DirAccess.remove_absolute(pointer) == OK and _write_bytes(pointer, pointer_bytes),
			"Restore the readable alternate reference after returning to play"):
		return
	var resumed := _game.phase == Game.Phase.PLAYING and not paused
	var saved := resumed and _game.save_location.check_current().is_empty() and _game.saves.commit(_game.manager).is_empty()
	var archived := false
	for file in DirAccess.get_files_at(pointer.get_base_dir()):
		if not prior_files.has(file) and file.begins_with(pointer.get_file() + ".") and file.ends_with(".previous"):
			archived = FileAccess.get_file_as_bytes(pointer.get_base_dir().path_join(file)) == pointer_bytes
	_record(saved and archived and not FileAccess.file_exists(pointer)
		and _game.saves.current_path == original.get_base_dir().path_join(SECOND),
		"The next save completes the original-folder switch, preserves the alternate reference and commits")


func _can_retry_location() -> bool:
	return (paused and _game.phase == Game.Phase.LOAD_FAILED and not _game.world
		and _game.hud.save_primary.text == "Retry" and _game.hud.save_secondary.text == "Quit")


func _unremembered_folder() -> void:
	_mount(UNREMEMBERED_SOURCE, true, null, true)
	var picker := _game as FolderPickerGame
	var live := picker.manager.snapshot()
	var pointer := picker.saves.directory + ".location"
	if not _record(DirAccess.make_dir_absolute(pointer) == OK,
			"Block the location file with a directory after startup"):
		return
	picker.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await _settle()
	if _record(paused and picker.phase == Game.Phase.SAVE_FAILED,
			"The changed location file prevents a normal save"):
		_press(picker.hud.save_elsewhere)
		await _settle()
		picker._on_folder_selected(true, PackedStringArray([_folder.path_join(ELSEWHERE_DESTINATION)]), 0)
		await _settle()
		var verified := {}
		_record(paused and picker.phase == Game.Phase.SAVED and picker.hud.save_message.text.contains("remember")
			and picker.hud.save_primary.text == "Quit" and picker.hud.save_secondary.text == "Return to game"
			and picker.hud.open_save_folder.is_visible_in_tree() and _status_fits()
			and DirAccess.dir_exists_absolute(pointer)
			and Snapshot.read(picker.saves.current_path, verified).is_empty() and verified == live,
			"A verified alternate save stays on disk and reports when its location cannot be remembered")
		_press(picker.hud.save_secondary)
		_record(not paused and picker.phase == Game.Phase.PLAYING and picker.manager.snapshot() == live,
			"The location warning still offers a way back to the same live session")
	DirAccess.remove_absolute(pointer)


func _folder_conflict() -> bool:
	return (paused and _game.phase == Game.Phase.SAVE_FAILED
		and _game.hud.save_message.text.contains("save folder changed"))


func _kept_original_saves(test_case: String) -> bool:
	var original := _folder.path_join(test_case)
	var journey := _folder.path_join("journey")
	if DirAccess.get_files_at(original) != PackedStringArray([FIRST, SECOND]):
		return false
	for file in [FIRST, SECOND]:
		if FileAccess.get_file_as_bytes(original.path_join(file)) != FileAccess.get_file_as_bytes(journey.path_join(file)):
			return false
	return true


func _recover_previous(name: String, skipped: String) -> void:
	_mount(name, false)
	await _settle()
	var absolute := _game.saves.directory.path_join(skipped)
	var contents := FileAccess.get_file_as_bytes(absolute)
	_record(paused and _game.phase == Game.Phase.LOAD_FAILED and _game.items.bag.used() == 0
		and _game.saves.recovery_path.get_file() == FIRST
		and _game.hud.save_primary.text == "Recover save",
		"An interrupted or invalid latest checkpoint offers verified recovery before resuming")
	_press(_game.hud.save_primary)
	await _settle()
	_record(not paused and _game.phase == Game.Phase.PLAYING and _game.yard.definition.map_id == FORK
		and _game.items.bag.quantity_at(0) == 100 and FileAccess.get_file_as_bytes(absolute) == contents,
		"Explicit recovery uses the older complete checkpoint and preserves the skipped file")
	await _unmount()


func _preserve_pending(pending: String) -> void:
	var contents := FileAccess.get_file_as_bytes(pending)
	_mount("skipped-pending", false)
	await _settle()
	_record(_game.saves.recovery_path.get_file() == FIRST and _game.hud.save_primary.text == "Recover save",
		"Prefer a verified published checkpoint to an uncommitted newer one")
	_press(_game.hud.save_primary)
	_game.request_save_and_exit()
	await _settle()
	_record(_game.phase == Game.Phase.SAVED and _game.saves.current_path.get_file() == THIRD
		and FileAccess.file_exists(_game.saves.directory.path_join(FIRST))
		and FileAccess.get_file_as_bytes(pending) == contents,
		"After recovery and saving again, the newer skipped pending file and previous good backup survive")
	await _unmount()


func _incompatible(latest: String) -> void:
	var data := {}
	var base := _folder.path_join("incompatible")
	if not _record(Snapshot.read(latest, data).is_empty(), "Read a complete fixture to create a newer unsupported version"):
		return
	data.version += 1
	var incompatible := base.path_join(SECOND)
	if not _record(Snapshot.write_new(incompatible, data).is_empty(), "Create a readable but unsupported checkpoint"):
		return
	await _recover_previous("incompatible", SECOND)
	_mount("incompatible", false)
	await _settle()
	var previous := base.path_join(FIRST)
	var valid := FileAccess.get_file_as_bytes(previous)
	_write_bytes(previous, valid.slice(0, 4))
	_press(_game.hud.save_primary)
	await _settle()
	_record(_game.phase == Game.Phase.LOAD_FAILED and paused
		and _game.saves.recovery_path.is_empty() and _game.hud.save_primary.text == "Retry",
		"If the proposed recovery breaks before confirmation, the screen offers Retry")
	_write_bytes(previous, valid)
	_press(_game.hud.save_primary)
	await _settle()
	_record(_game.phase == Game.Phase.LOAD_FAILED and _game.saves.recovery_path.get_file() == FIRST,
		"Retry rescans repaired storage and offers the verified recovery explicitly again")
	await _unmount()


func _damaged_only() -> void:
	var directory := _folder.path_join("damaged-only")
	var path := directory.path_join(FIRST)
	var damaged := PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8])
	if not _record(DirAccess.make_dir_absolute(directory) == OK and _write_bytes(path, damaged),
			"Create an isolated damaged-only published save"):
		return
	_run_child("quit")
	_record(FileAccess.get_file_as_bytes(path) == damaged and not FileAccess.file_exists(directory.path_join(SECOND)),
		"Quit from failed startup does not overwrite or create a checkpoint")
	_mount("damaged-only", false)
	await _settle()
	root.size = Vector2i(320, 568)
	await _settle()
	_record(paused and _game.phase == Game.Phase.LOAD_FAILED and _game.saves.can_start_new
		and _game.hud.save_primary.text == "Start new game" and not _game.hud.save_secondary.visible
		and _status_fits(),
		"On a phone-sized viewport, the entire error and explicit new-game button fit without Quit")
	root.size = Vector2i(568, 320)
	await _settle()
	var landscape := _status_fits()
	root.size = Vector2i(320, 568)
	await _settle()
	_record(landscape and _status_fits() and paused and _game.phase == Game.Phase.LOAD_FAILED,
		"Rotating to small landscape and back keeps the whole status screen on-screen")
	_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_record(paused and _game.phase == Game.Phase.LOAD_FAILED, "Closing is unavailable on the emulated iOS recovery screen")
	_press(_game.hud.save_primary)
	await _settle()
	_record(not paused and _game.phase == Game.Phase.PLAYING and _game.items.bag.used() == 0
		and _game.yard.chest.contents.quantity_at(0) == 100 and FileAccess.get_file_as_bytes(path) == damaged,
		"Explicitly starting a new game keeps the only damaged checkpoint and begins with authored state")
	_game.request_save_and_exit()
	await _settle()
	_record(_game.phase == Game.Phase.SAVED and paused and _status_fits()
		and _game.hud.save_secondary.text == "Return to game" and _game.saves.current_path.get_file() == SECOND
		and FileAccess.get_file_as_bytes(path) == damaged,
		"Mobile save completion fits and a new checkpoint does not overwrite the damaged one")
	_press(_game.hud.save_secondary)
	_record(_game.phase == Game.Phase.PLAYING and not paused and not _game.hud.panel.visible,
		"Returning after a successful mobile save resumes play")
	await _unmount()


func _preserve_unavailable_checkpoint() -> void:
	const CASE := "unavailable-region"
	var layout := Map.MAPS.definition_for(YARD)
	var east = null
	for region in layout.regions:
		if region.id == &"east_road":
			east = region
			break
	if not _record(east != null, "Find the authored east road for an isolated missing-asset recovery"):
		return
	_mount(CASE, false)
	var saves := _game.saves.directory
	var older := saves.path_join(FIRST)
	var rejected := saves.path_join(SECOND)
	var good := _game.saves.commit(_game.manager).is_empty()
	var snapshot := _game.manager.snapshot()
	snapshot.location[3] = Vector2i(75, 9)
	var pair := good and _game.manager.restore(snapshot).is_empty() and _game.saves.commit(_game.manager).is_empty()
	var bytes := FileAccess.get_file_as_bytes(rejected)
	await _unmount()
	if not _record(pair and not bytes.is_empty(), "Save valid yard and distant east checkpoints"):
		return
	var original: String = east.terrain_path
	east.terrain_path = "res://game/world/missing-east-recovery-fixture.glb"
	_mount(CASE, false)
	await _settle()
	_record(paused and not _game.world and _game.saves.recovery_path == older
		and _game.hud.save_primary.text == "Recover save",
		"An unavailable arrival rejects the newest save and offers the older usable location")
	_press(_game.hud.save_primary)
	await _settle()
	_record(not paused and _game.phase == Game.Phase.PLAYING and _game.walk.tile == Vector2i.ZERO
		and not _game.ground.regions.has(&"east_road") and _game.saves.commit(_game.manager).is_empty()
		and FileAccess.file_exists(rejected + ".keep") and FileAccess.get_file_as_bytes(rejected) == bytes,
		"Explicit recovery can publish locally and protects the rejected generation without altering its bytes")
	await _unmount()
	east.terrain_path = original

	for generation in [FOURTH, FIFTH]:
		_mount(CASE, false)
		_record(_game.phase == Game.Phase.PLAYING and _game.walk.tile == Vector2i.ZERO
			and not _game.ground.regions.has(&"east_road") and _game.saves.commit(_game.manager).is_empty()
			and _game.saves.current_path.get_file() == generation
			and not ResourceLoader.has_cached(original) and FileAccess.get_file_as_bytes(rejected) == bytes
			and FileAccess.file_exists(rejected + ".keep"),
			"A fresh yard session publishes %s while leaving the protected east file and assets alone" % generation)
		await _unmount()
	_record(not FileAccess.file_exists(older) and not FileAccess.file_exists(saves.path_join(THIRD))
		and FileAccess.file_exists(saves.path_join(FOURTH)) and FileAccess.file_exists(saves.path_join(FIFTH)),
		"Normal generation cleanup still retains only the two latest verified yard saves")


func _mount(case_name: String, can_quit := true, store: Store = null, simulate_picker := false) -> void:
	_mount_count += 1
	var scene := Main.instantiate()
	if simulate_picker:
		scene.set_script(FolderPickerGame)
	_game = scene as Game
	_game.get_node("HUD").settings_path = _folder.path_join(
		"settings-%d-%d.cfg" % [OS.get_process_id(), _mount_count])
	_game.can_quit = can_quit
	if store:
		_game.saves = store
	_game.saves.directory = _folder.path_join(case_name)
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	current_scene = _game
	root.min_size = Vector2i.ZERO


func _unmount() -> void:
	current_scene = null
	_game.queue_free()
	await _settle()
	_game = null


func _seed(case_name: String, initial: String) -> bool:
	var directory := _folder.path_join(case_name)
	return _record(DirAccess.make_dir_absolute(directory) == OK
		and DirAccess.copy_absolute(initial, directory.path_join(FIRST)) == OK,
		"Copy the prior verified checkpoint into the %s fixture" % case_name)


func _status_fits() -> bool:
	var hud := _game.hud
	var bounds := hud.panel.get_global_rect()
	if not hud.panel.visible or not root.get_visible_rect().encloses(bounds):
		return false
	if hud.settings_scroll.is_visible_in_tree() or hud.save_exit.is_visible_in_tree():
		return false
	for control in [hud.save_message, hud.save_primary, hud.save_secondary,
			hud.save_elsewhere, hud.quit_without_saving, hud.open_save_folder, hud.use_original_folder]:
		if control.is_visible_in_tree() and not bounds.encloses(control.get_global_rect()):
			return false
	return true


func _press(control: Control) -> void:
	Inputs.click(root, control.get_global_rect().get_center())


func _press_escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _settle() -> void:
	for frame in 6:
		await process_frame


func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	var stored := file.store_buffer(bytes)
	file.close()
	return stored


func _clean() -> void:
	var directory := DirAccess.open(_folder)
	if not directory:
		return
	for name in CASE_DIRS:
		var child := DirAccess.open(_folder.path_join(name))
		if not child or directory.is_link(name):
			continue
		if name == ELSEWHERE_DESTINATION:
			for subfolder in child.get_directories():
				if child.is_link(subfolder):
					continue
				var alternate := DirAccess.open(_folder.path_join(name).path_join(subfolder))
				if not alternate:
					continue
				for file in alternate.get_files():
					alternate.remove(file)
				child.remove(subfolder)
		for file in child.get_files():
			child.remove(file)
		directory.remove(name)
	for file in directory.get_files():
		directory.remove(file)
	var blocked_location := UNREMEMBERED_SOURCE + ".location"
	if directory.dir_exists(blocked_location) and not directory.is_link(blocked_location):
		directory.remove(blocked_location)
	DirAccess.remove_absolute(_folder)


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed


func _print_summary() -> void:
	print("Save exit tests: %d passed, %d failed" % [_passed, _failed])


func _finish() -> void:
	_print_summary()
	quit(1 if _failed else 0)
