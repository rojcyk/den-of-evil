extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- church_discovery.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Target := preload("res://game/world/interactable.gd")
const Scenery := preload("res://game/world/examinable_scenery.gd")
const Chest := preload("res://game/world/chest.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const BOOK := &"prayer_book"
const CHURCH_CHEST := &"church_chest"
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const KEY := &"church_key"
const BOOK_APPROACH := Vector2i(-2, -14)
const KEY_DROP := Vector2i(0, -14)
const CHEST_APPROACH := Vector2i(2, -14)
const FOUND := "You take the church key\nfrom the torn binding."
const NO_ROOM := "Bag full. Free a slot\nfor the church key."
const AGAIN := "The burial prayers\nhave been torn out."
const LETTER := "Father, the bell is gone.\nIt tolled under my feet.\n— The sexton"
const SCOPE := [&"ashwick", &""]
const CHECKPOINT := "checkpoint-0000000000000001.save"
const STAGES := ["found", "moved", "opened"]
const STEP := 1.0 / 60.0

var _game: Game
var _folder: String
var _events: Array = []
var _heard: Array[String] = []
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "--read" and args[2] in STAGES:
		_folder = args[1]
		await _mount(args[2])
		await _read_stage(args[2])
		await _unmount()
	else:
		_folder = ProjectSettings.globalize_path("user://church-discovery-%d-%d" % [
			OS.get_process_id(), Time.get_ticks_usec()])
		var ready := DirAccess.make_dir_absolute(_folder) == OK
		for stage in STAGES:
			ready = DirAccess.make_dir_absolute(_folder.path_join(stage)) == OK and ready
		if _check(ready, "Create separate isolated folders for all three church save stages"):
			await _mount("journey")
			var written := await _journey()
			await _unmount()
			if written:
				for stage in STAGES:
					_run_child(stage)
			await _mount("legacy")
			_check_previous_layout()
			await _unmount()
		_clean()
	print("Church discovery tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _journey() -> bool:
	var book := _book()
	var chest := _chest()
	if not _check(book != null and chest != null and chest.locked and not book.discovered
			and await _walk(Vector2i(0, -8)), "Enter Ashwick church with an undiscovered book and locked chest"):
		return false
	_events.clear()
	_heard.clear()
	var approach := _game.actor.interact(book, &"Examine")
	_tick(6)
	approach = approach and _game.walk.is_moving() and _events.is_empty()
	var redirected := await _walk(Vector2i(1, -14))
	_tick(100)
	_check(approach and redirected and _events.is_empty() and _heard.is_empty() and not book.discovered
		and _key_count(_game.items.bag.snapshot()) == 0 and _discovery_record().is_empty(),
		"Redirecting a pending Examine with free inventory slots consumes nothing and stays silent")

	var guest := _game.world.add_actor(BOOK_APPROACH)
	var refused: Array = []
	if guest:
		guest.resolved.connect(func(_target: Target, _action: StringName, result: Target.Result) -> void:
			refused.append([result.success, result.message, result.pickup]))
		guest.interact(book, &"Examine")
		_tick(3)
		_game.world.remove_actor(guest)
	_check(refused == [[false, "Action unavailable", null]] and _discovery_record().is_empty() and not book.discovered,
		"A second actor without a bag cannot consume or receive the discovery")

	var bag := _game.items.bag
	if not _check(bag.add(&"chest_key", 1) == 1 and bag.add(&"rope", bag.capacity - 1) == bag.capacity - 1
			and await _walk(KEY_DROP), "Fill every bag slot and start outside the book's approach"):
		return false
	var full := bag.snapshot()
	var failed := await _use(book, &"Examine", false)
	_check(failed and _last() == [BOOK, &"Examine", false, NO_ROOM, &"", &"InventoryFull"]
		and _game.hud.action_hint.visible and _game.hud.action_hint.text == NO_ROOM and _heard == ["full.ogg"]
		and bag.snapshot() == full and not book.discovered and _discovery_record().is_empty()
		and _game.hud.items.backpack.self_modulate == Color.WHITE,
		"A full bag gets one refusal and no key, discovery or backpack pulse")
	if not _check(bag.item_at(1) == &"rope" and _game.items.drop(1)
			and bag.used() == bag.capacity - 1, "Drop one rope stack to free one slot"):
		return false
	_heard.clear()
	var observations: Array = []
	bag.committed.connect(func() -> void: observations.append(_publication(book)), CONNECT_ONE_SHOT)
	bag.changed.connect(func() -> void:
		observations.append(_publication(book))
		# The observer requests the write, which runs between simulation ticks.
		(func() -> void: observations.append(_game.manager.write_snapshot(_path("found")))).call_deferred(),
		CONNECT_ONE_SHOT)
	var acquired := await _use(book, &"Examine")
	for frame in 3:
		if observations.size() >= 3:
			break
		await process_frame
	if not acquired or observations != [[true, 1, &"torn_binding"], [true, 1, &"torn_binding"], ""]:
		print("Grant diagnostic: resolved ", _last(), " observations ", observations)
	if not _check(acquired and observations == [[true, 1, &"torn_binding"], [true, 1, &"torn_binding"], ""]
			and FileAccess.file_exists(_path("found")), "Both bag observers see committed discovery and key before the immediate save"):
		return false
	_check(_last() == [BOOK, &"Examine", true, FOUND, KEY, &""] and _heard == ["key.ogg"]
		and _game.hud.items.backpack.self_modulate != Color.WHITE and _game.walk.direction == Vector2i.UP
		and _game.walk.tile == BOOK_APPROACH and _game.hud.action_hint.text == FOUND,
		"The successful retry faces the book and produces one key notice, pulse and pickup cue")
	_game.hud.items.clear_pickup()
	_heard.clear()
	var repeated := await _use(book, &"Examine")
	_check(repeated and _last() == [BOOK, &"Examine", true, AGAIN, &"", &""] and _heard.is_empty()
		and _game.hud.items.backpack.self_modulate == Color.WHITE and _key_count(bag.snapshot()) == 1,
		"Repeat Examine gives the changed text with no key, pulse or pickup sound")
	_check_rejected_records()

	if not _check(await _walk(KEY_DROP) and bag.item_at(1) == KEY and _game.items.drop(1)
			and _game.manager.write_snapshot(_path("moved")).is_empty(), "Save immediately with the only church key moved to the floor"):
		return false
	var wrong := await _use(chest, &"Unlock", false)
	_check(wrong and _last()[3] == "You need the church key." and chest.locked and not chest.is_open
		and bag.has_item(&"chest_key") and not bag.has_item(KEY), "The yard key cannot unlock the church chest")
	var drop := _game.world.pick(KEY_DROP).primary
	if not _check(drop != null and await _use(drop, &"Take") and await _use(chest, &"Unlock")
			and not chest.locked and not chest.is_open and bag.has_item(KEY)
			and _game.walk.tile == CHEST_APPROACH, "Recover the church key and unlock without opening or consuming it"):
		return false
	if not _check(await _use(chest, &"Open") and await _letter_fits(chest), "Open separately and read the letter above the eight chest slots"):
		return false
	var no_stock := await _use(chest, &"Examine")
	_check(no_stock and _last()[3] == "A letter lies inside." and chest.contents.used() == 0 and chest.is_open,
		"Examine on the open letter-only chest reports the letter without creating inventory stock")
	if not _check(bag.item_at(2) == &"rope" and _game.items.drop(2) and bag.add(&"coins", 3) == 3
			and _game.items.transfer(bag, 2, chest.contents) == 3, "Deposit a real three-coin stack beside the letter"):
		return false
	var stocked := await _use(chest, &"Examine")
	_check(stocked and _last()[3] == "A letter and other items\nlie inside." and chest.contents.quantity_at(0) == 3,
		"Examine on the open stocked chest reports the letter and other items")
	if not _check(await _use(chest, &"Close") and await _use(chest, &"Open")
			and _game.manager.write_snapshot(_path("opened")).is_empty(), "Save right after opening the stocked letter chest"):
		return false
	await _ordinary_container(chest)
	return true


func _ordinary_container(chest: Chest) -> void:
	var left := await _walk(KEY_DROP)
	_check(left and not _game.items.container and not _game.hud.items.container.visible and chest.is_open,
		"Walking away dismisses the letter and container panel while leaving the lid open")
	_check(await _use(chest, &"Search") and await _letter_fits(chest), "Search reopens the same letter without changing chest stock")
	var stairs := CellarFixture.reveal(_game)
	if not _check(stairs and await _use(stairs, &"Enter", true, 1800) and _game.yard.definition.map_id == &"ashwick_cellar",
			"Visit the western cottage storage cellar through its stairs"):
		return
	var ordinary := _game.yard.targets_by_id.get(&"stores_chest") as Chest
	var label := _game.hud.items.container.get_node("Letter") as Label
	_check(ordinary and await _use(ordinary, &"Open") and _game.hud.items.container.visible and not label.visible
		and label.text.is_empty() and ordinary.contents.quantity_at(0) == 3 and ordinary.contents.item_at(1) == &"rope",
		"The ordinary cellar chest uses the same panel without a stale letter and retains its original stock")


func _read_stage(stage: String) -> void:
	var path := _path(stage)
	var original := FileAccess.get_file_as_bytes(path)
	var saved := {}
	if not _check(Snapshot.read(path, saved).is_empty() and _game.saves.current_path == path
			and _game.phase == Game.Phase.PLAYING and _game.manager.snapshot() == saved and _saved_state(stage),
			stage + " starts a fresh process with its exact checkpoint and only one key"):
		return
	var returned := await _woodland_round_trip()
	_check(returned and _saved_state(stage) and await _use(_book(), &"Examine", true, 1200) and _last()[3] == AGAIN
		and _saved_state(stage), stage + " crosses the real woodland seam and returns without duplicating discovery, key or stock")
	var old_map: WeakRef = weakref(_game.yard)
	var old_book: WeakRef = weakref(_book())
	var restored := _game.manager.load_snapshot(path).is_empty()
	for frame in 4:
		await process_frame
	_check(restored and _game.manager.snapshot() == saved and _saved_state(stage)
		and old_map.get_ref() == null and old_book.get_ref() == null and FileAccess.get_file_as_bytes(path) == original,
		stage + " reloads the same bytes a second time and releases the previous scene and book")
	if stage == "opened":
		var chest := _chest()
		if not _check(await _use(chest, &"Open"), "The unlocked chest can be opened after restarting twice"):
			return
		for size in [Vector2i(1280, 720), Vector2i(320, 568), Vector2i(568, 320)]:
			root.min_size = Vector2i.ZERO
			root.size = size
			_check(await _letter_fits(chest) and chest.contents.quantity_at(0) == 3,
				"Letter and restored stock fit at %dx%d" % [size.x, size.y])


func _saved_state(stage: String) -> bool:
	var book := _book()
	var chest := _chest()
	var snapshot := _game.manager.snapshot()
	var records: Dictionary = snapshot.changes.get(SCOPE, {})
	var key_on_ground := 0
	for address in records:
		if address is Array:
			key_on_ground += _key_count(records[address])
	var total := _key_count(snapshot.bag) + _key_count(chest.contents.snapshot()) + key_on_ground
	return book.discovered and _discovery_record() == {"kind": 10, "discovery_id": &"torn_binding"} \
		and total == 1 and not chest.is_open and chest.letter == LETTER and not _game.items.container \
		and chest.locked == (stage != "opened") and chest.contents.quantity_at(0) == (3 if stage == "opened" else 0) \
		and records.get([&"ground", KEY_DROP], []) == ([[KEY, 1]] if stage == "moved" else []) \
		and _key_count(snapshot.bag) == (0 if stage == "moved" else 1)


func _woodland_round_trip() -> bool:
	var verge := Vector2i(-15, -27)
	if not await _walk(verge):
		return false
	for frame in 240:
		if _game.world.grid.is_region_loaded(&"north_wood"):
			break
		_game.manager.stream()
		OS.delay_usec(500)
		await process_frame
	var wood := Vector2i(-15, -38)
	return await _walk(wood) and _game.ground.coverage.at(_game.walk.tile) == &"north_wood" \
		and await _walk(verge) and _game.ground.coverage.at(_game.walk.tile) == &"commons" \
		and _game.yard.definition.map_id == &"ashwick"


func _check_rejected_records() -> void:
	var live := _game.manager.snapshot()
	for placement: StringName in [BOOK, &"village_well"]:
		var altered := live.duplicate(true)
		var records: Dictionary = altered.changes[SCOPE]
		records[placement] = {"kind": 10, "discovery_id": &"unknown" if placement == BOOK else &"torn_binding"}
		_check(_game.manager.restore(altered).contains("Invalid saved state") and _game.manager.snapshot() == live,
			"Reject an invalid discovery record at %s without changing the live game" % placement)


func _check_previous_layout() -> void:
	var legacy := _game.manager.snapshot()
	var blocked := Vector2i(-1, -15)
	var clear := Vector2i(0, -14)
	legacy.version = 14
	legacy.erase("stats")
	legacy.erase("stash")
	legacy.erase("run_id")
	legacy.erase("routes")
	legacy.erase("pools")
	legacy.erase("combat")
	legacy.location[3] = blocked
	legacy.changes = {SCOPE: { [&"ground", blocked]: [[&"coins", 17]], [&"ground", clear]: [[&"rope", 1]] }}
	var path := _folder.path_join("version-14.save")
	if not _check(Snapshot.write_new(path, legacy).is_empty(), "Write a literal version 14 save from before the reading table"):
		return
	var original := FileAccess.get_file_as_bytes(path)
	var restored := _game.manager.load_snapshot(path).is_empty()
	var migrated := _game.manager.snapshot()
	var records: Dictionary = migrated.changes.get(SCOPE, {})
	var moved := records.keys().filter(func(address: Variant) -> bool:
		return address is Array and records[address] == [[&"coins", 17]])
	_check(restored and _game.walk.tile == _game.yard.spawn and _game.manager.relocated_on_load
		and migrated.version == Snapshot.VERSION and not _book().discovered and FileAccess.get_file_as_bytes(path) == original,
		"Version 14 player on the now-obstructed church tile relocates to the square without altering the file")
	_check(moved.size() == 1 and moved[0][1] != blocked and _game.world.grid.has_floor(moved[0][1])
		and records.get([&"ground", clear]) == [[&"rope", 1]], "Only the obstructed old drop moves and both stacks keep their exact contents")
	legacy.location[3] = clear
	_check(_game.manager.restore(legacy).is_empty() and _game.walk.tile == clear and not _game.manager.relocated_on_load,
		"An old player on a clear church tile keeps their original position")


func _letter_fits(chest: Chest) -> bool:
	for frame in 3:
		await process_frame
	var panel := _game.hud.items.container
	var label := panel.get_node("Letter") as Label
	var letter := label.get_global_rect()
	var bounds := root.get_visible_rect()
	if _game.items.container != chest or not panel.visible or not label.visible or label.text != LETTER \
			or not bounds.encloses(panel.get_global_rect()) or not panel.get_global_rect().encloses(letter):
		return false
	for slot in chest.contents.capacity:
		var rect := panel.slot_rect(slot)
		if letter.end.y > rect.position.y or not panel.get_global_rect().encloses(rect):
			return false
	return chest.contents.capacity == 8


func _run_child(stage: String) -> void:
	var log_path := _folder.path_join(stage + ".log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", "--read", _folder, stage])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Launch a separate process for the %s checkpoint" % stage):
		return
	var deadline := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var result := SuiteResult.new(log, -1 if timed_out else OS.get_process_exit_code(pid))
	for raw in log.split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_check(line.begins_with("PASS "), line.substr(5))
		elif line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR:"):
			print("Child ", stage, " diagnostic: ", line)
	_check(not timed_out and result.error.is_empty(), "The %s checkpoint reader exits cleanly (%s)" % [
		stage, "timeout" if timed_out else result.error if not result.error.is_empty() else "exit 0"])


func _mount(profile: String) -> void:
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join(profile + ".cfg")
	_game.saves.directory = _folder.path_join(profile)
	root.add_child(_game)
	current_scene = _game
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.hud.music_volume.value = 0.0
	_game.manager.session.resolved.connect(_observe)
	_game.get_node("Cues").child_entered_tree.connect(_hear)
	_events.clear()
	_heard.clear()
	await process_frame


func _unmount() -> void:
	_game.hud.effects_volume.value = 0.0
	current_scene = null
	_game.queue_free()
	for frame in 4:
		await process_frame
	_game = null
	paused = false
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE + ["res://game/audio/cellar/vault.ogg"]),
		"Scene teardown drains the headless ambient playback before exit")


func _clean() -> void:
	for stage in STAGES:
		if FileAccess.file_exists(_path(stage)):
			DirAccess.remove_absolute(_path(stage))
		DirAccess.remove_absolute(_folder.path_join(stage))
	for filename in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(filename))
	DirAccess.remove_absolute(_folder)


func _path(stage: String) -> String:
	return _folder.path_join(stage).path_join(CHECKPOINT)


func _book() -> Scenery:
	return _game.yard.targets_by_id.get(BOOK) as Scenery


func _chest() -> Chest:
	return _game.yard.targets_by_id.get(CHURCH_CHEST) as Chest


func _discovery_record() -> Dictionary:
	var records: Dictionary = _game.manager.changes.snapshot().get(SCOPE, {})
	return records.get(BOOK, {})


func _key_count(slots: Array) -> int:
	var count := 0
	for slot in slots:
		if slot and slot[0] == KEY:
			count += slot[1]
	return count


func _publication(book: Scenery) -> Array:
	return [book.discovered, _key_count(_game.items.bag.snapshot()), _discovery_record().get("discovery_id")]


func _observe(target: Target, action: StringName, result: Target.Result) -> void:
	_events.append([target.placement_id if target else &"", action, result.success, result.message,
		result.pickup.id if result.pickup else &"", result.refusal])


func _hear(child: Node) -> void:
	var voice := child as AudioStreamPlayer
	if voice and voice.stream:
		_heard.append(voice.stream.resource_path.get_file())


func _last() -> Array:
	return _events.back() if not _events.is_empty() else []


func _use(target: Target, action: StringName, success := true, limit := 480) -> bool:
	var before := _events.size()
	_game.actor.interact(target, action)
	for step in limit:
		if _events.size() != before:
			break
		_tick(1)
		if step % 16 == 0:
			await process_frame
	return _events.size() == before + 1 and _last()[0] == target.placement_id \
		and _last()[1] == action and _last()[2] == success


func _walk(tile: Vector2i) -> bool:
	if not _game.actor.move_to(tile):
		return false
	for step in 1600:
		if not _game.walk.is_moving():
			return _game.walk.tile == tile
		_tick(1)
		if step % 16 == 0:
			await process_frame
	return false


func _tick(count: int) -> void:
	for step in count:
		_game.manager.stream()
		_game._physics_process(STEP)
		_game._place_player(_game.walk.position)


func _check(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
