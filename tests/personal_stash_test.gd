extends SceneTree
## Stash chest, transfers, ownership and checkpoint tests with isolated profiles.

const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Stash := preload("res://game/world/stash.gd")
const View := preload("res://game/world/interactable_view.gd")
const Chest := preload("res://game/world/chest.gd")
const Passage := preload("res://game/world/passage.gd")
const ItemContainer := preload("res://game/world/item_container.gd")
const InventoryPanel := preload("res://game/ui/inventory_panel.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Store := preload("res://game/world/checkpoint_store.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const ASHWICK := &"ashwick"
const CELLAR := &"ashwick_cellar"
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const LOCKER := &"personal_stash"
const GALLERY := &"asset_map"
const HOUSES := &"houses"
const STASH_TILE := Vector2i(-4, -6)
const DISPLAY_TILE := Vector2i(8, 12)
const FIRST := "checkpoint-0000000000000001.save"
const SECOND := "checkpoint-0000000000000002.save"
const THIRD := "checkpoint-0000000000000003.save"
const STEP := 1.0 / 60.0

var _game: Game
var _folder: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "restart":
		_folder = args[1]
		await _mount("reader-" + args[2])
		_check_restart()
		await _unmount()
	else:
		_folder = ProjectSettings.globalize_path("user://stash-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
		if _check(DirAccess.make_dir_absolute(_folder) == OK, "Create an isolated stash test profile"):
			await _mount("writer")
			if await _check_transfer_and_access() and await _check_cellar_and_displays():
				_check_snapshots()
				if _publish():
					await _unmount()
					for attempt in [1, 2]:
						_run_restart(attempt)
				else:
					await _unmount()
			else:
				await _unmount()
			await _mount("legacy")
			_check_v17_migration()
			await _unmount()
			_clean()
	print("Personal stash tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_transfer_and_access() -> bool:
	var items := _game.items
	var bag := items.bag
	var stash := items.stash
	var target := _locker()
	var lid := _stash_lid(target)
	if not _check(_game.yard.definition.map_id == ASHWICK and target and not target.preview and not target.contents
			and _matches_chest_footprint(target, STASH_TILE) and stash.capacity == 16 and stash.used() == 0
			and lid and not target.is_open and is_zero_approx(target.progress),
			"The two-tile church stash starts with a shut lid, two pickable halves, and 16 character slots"):
		return false
	var shut := lid.transform
	_check(bag.add(&"coins", 37) == 37 and bag.add(&"rope", 1) == 1
		and bag.add_instance(Samples.IRON_SWORD.id, Samples.KNOWN)
		and bag.add_instance(Samples.IRON_SWORD.id, Samples.UNIDENTIFIED),
		"Seed coins, rope and two copies of the same visible base item")
	var full_bag := bag.snapshot()
	var opens: Array[bool] = []
	var watch_open := func() -> void:
		if items.container:
			opens.append(true)
	items.container_changed.connect(watch_open)
	var accepted := _game.actor.interact(target, &"Open")
	_game.manager.advance(STEP)
	var redirected := _game.actor.move_to(Vector2i.RIGHT)
	_advance_until(func() -> bool: return not _game.walk.is_moving())
	_check(accepted and redirected and _game.walk.tile == Vector2i.RIGHT and opens.is_empty()
		and not items.container and items.transfer(bag, 0, stash) == 0
		and bag.snapshot() == full_bag and stash.used() == 0
		and not target.is_open and lid.transform.is_equal_approx(shut),
		"Redirecting before arrival keeps the lid closed and allows no transfers")
	if not _check(await _open_from_viewport(target) and opens.size() == 1 and items.active_storage == stash
			and _game.walk.tile in target.action_cells(&"Open")
			and _game.hud.items.container.storage == stash and _game.hud.items.bag.visible,
			"Clicking the stash approaches a front tile and opens the correct panels once"):
		items.container_changed.disconnect(watch_open)
		return false
	items.container_changed.disconnect(watch_open)
	_game.manager.advance(STEP)
	if not _check(target.is_open and target.progress > 0.0 and target.progress < 1.0
			and not lid.transform.is_equal_approx(shut) and _settle_lid(target, true),
			"The lid swings visibly open while the stash panel is in use"):
		return false
	var opened := lid.transform
	var other_front := STASH_TILE + Vector2i.DOWN
	if other_front == _game.walk.tile:
		other_front += Vector2i.RIGHT
	var walking := _game.actor.move_to(other_front)
	_game.manager.advance(STEP)
	if not _check(walking and not items.container and not target.is_open
			and _advance_until(func() -> bool: return not _game.walk.is_moving())
			and _game.walk.tile == other_front and _settle_lid(target, false)
			and lid.transform.is_equal_approx(shut),
			"Walking to the other front tile closes the panel and returns the lid to its shut pose"):
		return false
	if not _check(_open(target) and _game.walk.tile == other_front and items.active_storage == stash
			and _settle_lid(target, true) and lid.transform.is_equal_approx(opened),
			"Reopening from the other front tile restores the same storage and open lid"):
		return false
	var ui := _game.hud.items
	_click_slot(ui.bag, 0)
	_drag(ui.bag.slot_rect(1).get_center(), ui.container.slot_rect(1).get_center(), true)
	var observations: Array[Dictionary] = []
	var observe := func() -> void: observations.append(_game.manager.snapshot())
	bag.changed.connect(observe)
	stash.changed.connect(observe)
	_drag(ui.bag.slot_rect(3).get_center(), ui.container.slot_rect(7).get_center(), true)
	bag.changed.disconnect(observe)
	stash.changed.disconnect(observe)
	var after := _game.manager.snapshot()
	_check(stash.quantity_at(0) == 37 and stash.item_at(1) == &"rope" and stash.instance_at(7) == Samples.UNIDENTIFIED
		and bag.instance_at(2) == Samples.KNOWN and not bag.instance_at(3) and observations == [after, after],
		"Deposit exactly the chosen sword and publish coherent bag and stash to both observers once")
	_check(target.is_open and is_equal_approx(target.progress, 1.0) and lid.transform.is_equal_approx(opened)
		and ui.container.visible and items.container == target,
		"Deposits leave the browsing panel and chest lid open")
	_click_slot(ui.container, 7)
	var returned := _index_of(bag, Samples.UNIDENTIFIED)
	if not _check(returned >= 0 and not stash.instance_at(7) and bag.instance_at(2) == Samples.KNOWN,
			"Withdraw the same sword with all rolls and identification state intact"):
		return false
	_drag(ui.bag.slot_rect(returned).get_center(), ui.container.slot_rect(7).get_center(), true)
	_check_full_sides()
	var before := _game.manager.snapshot()
	var source := ui.container.slot_rect(7).get_center()
	var destination := ui.bag.slot_rect(0).get_center()
	_drag(source, destination, false)
	var started := ui._preview.visible
	_key(KEY_ESCAPE)
	Inputs.mouse_button(root, destination, MOUSE_BUTTON_LEFT, false)
	_check(started and _game.manager.snapshot() == before and not ui._preview.visible,
		"Cancel a real slot drag and release over the other panel without moving either item")
	if not _open(target):
		return _check(false, "Reopen the stash after cancellation")
	_drag(source, destination, false)
	var departed := _game.actor.move_to(Vector2i(0, -2))
	_check(departed and items.transfer(stash, 7, bag) == 0 and items.take_all() == 0
		and not items.container and items.active_storage == null,
		"Every withdrawal checks access immediately when a walk starts")
	Inputs.mouse_button(root, destination, MOUSE_BUTTON_LEFT, false)
	_advance_until(func() -> bool: return not _game.walk.is_moving())
	_check(bag.snapshot() == before.bag and stash.snapshot() == before.stash and not ui.container.visible,
		"Walking away during a drag closes access and drops no items")
	if not _open(target):
		return _check(false, "Reopen after walking away")
	_drag(ui.container.slot_rect(7).get_center(), ui.bag.slot_rect(0).get_center(), false)
	var replacing := ui._preview.visible and _game.manager.replace_map(GALLERY).is_empty()
	Inputs.mouse_button(root, destination, MOUSE_BUTTON_LEFT, false)
	_check(replacing and not items.container and not _game.actor.interact(target, &"Open")
		and items.transfer(bag, 2, stash) == 0 and items.stash == stash
		and stash.snapshot() == before.stash and bag.snapshot() == before.bag and not ui._preview.visible,
		"Travel mid-drag retires the old target and keeps the character's exact contents")
	await _ticks()
	return _check(_game.manager.replace_map(ASHWICK).is_empty() and _locker() != target
		and _locker() and not _locker().is_open and is_zero_approx(_locker().progress)
		and _open(_locker()) and items.active_storage == stash and stash.snapshot() == before.stash,
		"Returning finds a closed chest with fresh access to the same storage")


func _check_full_sides() -> void:
	var items := _game.items
	var bag := items.bag
	var stash := items.stash
	var original_bag := bag.snapshot()
	var original_stash := stash.snapshot()
	_check(bag.restore(_packed_slots(bag.capacity, 9996)) and stash.restore(_packed_slots(stash.capacity, 37)),
		"Prepare fully occupied bag and stash with room for three coins in one slot")
	_check(items.transfer(stash, 0, bag, 0) == 3 and bag.quantity_at(0) == 9999
		and stash.quantity_at(0) == 34, "A selected-slot withdrawal moves only the three that fit")
	var bag_full := bag.snapshot()
	var stash_before := stash.snapshot()
	_check(items.transfer(stash, 0, bag) == 0 and items.take_all() == 0
		and bag.snapshot() == bag_full and stash.snapshot() == stash_before,
		"A full bag refuses both a single withdrawal and Take All without losing stock")
	_check(bag.restore(_packed_slots(bag.capacity, 37)) and stash.restore(_packed_slots(stash.capacity, 9996))
		and items.transfer(bag, 0, stash, 0) == 3 and bag.quantity_at(0) == 34 and stash.quantity_at(0) == 9999,
		"A selected-slot deposit also moves only the three that fit")
	stash_before = stash.snapshot()
	var bag_before := bag.snapshot()
	_check(items.transfer(bag, 0, stash) == 0 and items.transfer(bag, 1, stash) == 0
		and stash.snapshot() == stash_before and bag.snapshot() == bag_before,
		"A full stash refuses both a coin deposit and a nonstacking rope")
	_check(bag.restore(original_bag) and stash.restore(original_stash),
		"Restore the original sparse fixtures after the capacity checks")


func _check_cellar_and_displays() -> bool:
	var items := _game.items
	var manager := _game.manager
	var stash := items.stash.snapshot()
	var stairs := CellarFixture.reveal(_game)
	if not _check(await _passage(stairs, CELLAR), "Take the actual Ashwick stairs to the cellar"):
		return false
	var chest := _game.yard.targets_by_id.get(&"stores_chest") as Chest
	if not _check(chest and _open(chest) and items.active_storage == chest.contents
			and chest.contents.quantity_at(0) == 3 and chest.contents.item_at(1) == &"rope"
			and items.transfer(items.stash, 7, items.bag) == 0,
			"The ordinary cellar chest has its original three coins and rope and cannot expose the stash"):
		return false
	_check(items.transfer(chest.contents, 0, items.bag) == 3 and items.stash.snapshot() == stash,
		"Changing the cellar chest leaves the personal stash untouched")
	var exit := _game.yard.targets_by_id.get(&"stairs") as Passage
	if not _check(await _passage(exit, ASHWICK) and items.stash.snapshot() == stash,
			"The real stairs return to Ashwick with the same stash"):
		return false
	var instance := Samples.KNOWN.duplicate(true)
	instance.instance_id = &"display_sword"
	var gallery_slots: Array
	for map: StringName in [GALLERY, HOUSES]:
		var error := manager.replace_map(map, &"rows" if map == HOUSES else &"")
		var locker := _locker()
		var lid := _stash_lid(locker)
		var shut := lid.transform if lid else Transform3D.IDENTITY
		if not _check(error.is_empty() and locker and locker.preview and not locker.is_open and lid
				and _matches_chest_footprint(locker, DISPLAY_TILE)
				and _open(locker) and items.active_storage == locker.contents and locker.contents.used() == 0
				and items.transfer(items.stash, 7, items.bag) == 0,
				"%s display owns its own initially empty slots and cannot expose Ashwick storage" % map):
			return false
		_check(_settle_lid(locker, true) and not lid.transform.is_equal_approx(shut),
			"The %s display also raises its lid while its own slots are open" % map)
		if map == GALLERY:
			_check(items.bag.add_instance(Samples.IRON_SWORD.id, instance)
				and items.transfer(items.bag, _index_of(items.bag, instance), locker.contents, 9) == 1,
				"Leave one exact sword in the local Asset Map display")
			gallery_slots = locker.contents.snapshot()
		else:
			_check(items.transfer(items.bag, _slot_of(items.bag, &"coins"), locker.contents, 3) == 3
				and locker.contents.quantity_at(3) == 3 and items.stash.snapshot() == stash,
				"Deposit into Houses without changing the personal stash or the unloaded gallery display")
	_check(manager.replace_map(GALLERY).is_empty() and _open(_locker())
		and items.active_storage.snapshot() == gallery_slots and items.stash.snapshot() == stash,
		"Returning to the Asset Map restores its local deposit while the personal stash remains unchanged")
	return _check(manager.replace_map(ASHWICK).is_empty() and _open(_locker())
		and items.stash.snapshot() == stash and items.active_storage == items.stash,
		"Returning to Ashwick opens only the personal stash")


func _check_snapshots() -> void:
	var manager := _game.manager
	var items := _game.items
	var saved := manager.snapshot()
	var actor := _game.actor
	var target := items.container
	var events: Array[String] = []
	var coherent: Array[bool] = []
	var sources := [items.bag.committed, items.stash.committed, manager.map_changed, items.bag.changed, items.stash.changed]
	var watch := []
	for index in sources.size():
		var observer := func() -> void:
			events.append(["bag commit", "stash commit", "map", "bag", "stash"][index])
			coherent.append(items.bag.snapshot() == saved.bag and items.stash.snapshot() == saved.stash)
		watch.append(observer)
		sources[index].connect(observer)
	var bad := saved.duplicate(true)
	bad.erase("stash")
	_reject(bad, "Reject a current snapshot with missing stash data")
	bad = saved.duplicate(true)
	bad.stash.pop_back()
	_reject(bad, "Reject a stash with the wrong capacity")
	bad = saved.duplicate(true)
	bad.stash[1] = [&"rope", 0]
	_reject(bad, "Reject a malformed stash stack")
	bad = saved.duplicate(true)
	bad.stash[2] = _sword(Samples.KNOWN)
	_reject(bad, "Reject an individual ID duplicated between the bag and stash")
	bad = saved.duplicate(true)
	bad.changes[[GALLERY, &""]][LOCKER].slots[9] = _sword(Samples.UNIDENTIFIED)
	_reject(bad, "Reject an individual ID shared by the stash and an unloaded display record")
	bad = saved.duplicate(true)
	bad.changes[[ASHWICK, &""]] = { [&"ground", Vector2i.ZERO]: [_sword(Samples.UNIDENTIFIED)] }
	_reject(bad, "Reject an individual ID shared by the stash and a loose drop")
	_check(manager.restore(saved, true).is_empty() and manager.snapshot() == saved and events.is_empty()
		and _game.actor == actor and items.container == target,
		"Failed and check-only restores leave actor, access, slots and observers untouched")
	for index in sources.size():
		sources[index].disconnect(watch[index])
	items.transfer(items.stash, 7, items.bag)
	for index in sources.size():
		sources[index].connect(watch[index], CONNECT_ONE_SHOT)
	_check(manager.restore(saved).is_empty() and manager.snapshot() == saved and not items.container
		and events == ["bag commit", "stash commit", "map", "bag", "stash"]
		and coherent == [true, true, true, true, true],
		"Restore installs both inventories before committed, map, or changed observers run")


func _reject(data: Dictionary, label: String) -> void:
	var manager := _game.manager
	var path := _folder.path_join("rejected.doe")
	var before := manager.snapshot()
	_check(Snapshot.write_new(path, data).is_empty() and not manager.verify_checkpoint(path, [], true).is_empty()
		and not manager.load_snapshot(path).is_empty() and manager.snapshot() == before, label)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _publish() -> bool:
	var target := _locker()
	if not _check(_open(target) and _settle_lid(target, true), "Keep the stash visibly open during checkpoint publication"):
		return false
	var snapshot := _game.manager.snapshot()
	var records: Dictionary = snapshot.changes.get([ASHWICK, &""], {})
	if not _check(snapshot.stash[7] == _sword(Samples.UNIDENTIFIED) and not records.has(LOCKER)
			and _game.saves.commit(_game.manager).is_empty(),
			"Publish the same bag, stash and display contents without recording the temporary lid pose"):
		return false
	var expected := FileAccess.open(_folder.path_join("expected.bin"), FileAccess.WRITE)
	if not _check(expected != null, "Open a file for the writer's expectations"):
		return false
	var stored := expected.store_var({"pid": OS.get_process_id(), "snapshot": snapshot})
	expected.close()
	return _check(stored, "Write the expected exact state for comparison in a fresh process")


func _run_restart(attempt: int) -> void:
	var log := _folder.path_join("restart-%d.log" % attempt)
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--fixed-fps", "60", "--quit-after", "6000", "--log-file", log, "--script", get_script().resource_path,
		"--", "restart", _folder, str(attempt)])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Start fresh restart process %d (PID %d)" % [attempt, pid]):
		return
	var deadline := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var output := FileAccess.get_file_as_string(log) if FileAccess.file_exists(log) else ""
	var result := SuiteResult.new(output, code)
	for line in output.split("\n", false):
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_check(line.begins_with("PASS "), "Reader %d · %s" % [attempt, line.substr(5).strip_edges()])
	if not result.error.is_empty():
		print(output)
	_check(not timed_out and result.error.is_empty(), "Fresh restart process %d exits cleanly (%s)" % [attempt, code])


func _check_restart() -> void:
	var evidence := FileAccess.open(_folder.path_join("expected.bin"), FileAccess.READ)
	if not _check(evidence != null, "The reader can open the writer's expectations"):
		return
	var expected: Dictionary = evidence.get_var(false)
	evidence.close()
	var saved: Dictionary = expected.snapshot
	var items := _game.items
	var manager := _game.manager
	var path := _game.saves.current_path
	var bytes := FileAccess.get_file_as_bytes(path)
	if not _check(expected.pid != OS.get_process_id() and _game.phase == Game.Phase.PLAYING
			and manager.snapshot() == saved and not items.container and _locker() and not _locker().is_open
			and is_zero_approx(_locker().progress),
			"The distinct process resumes the exact contents with the stash panel and lid closed"):
		return
	for attempt in 2:
		if not _check(_open(_locker()) and items.stash.snapshot() == saved.stash
				and items.transfer(items.stash, 7, items.bag) == 1
				and _index_of(items.bag, Samples.UNIDENTIFIED) >= 0,
				"Restart cycle %d can still access and withdraw the exact deposited sword" % (attempt + 1)):
			return
		_check(manager.load_snapshot(path).is_empty() and manager.snapshot() == saved and not items.container
			and FileAccess.get_file_as_bytes(path) == bytes, "Restore %d replaces both owners exactly once" % (attempt + 1))


func _check_v17_migration() -> void:
	var manager := _game.manager
	var legacy := manager.snapshot()
	legacy.version = 17
	legacy.erase("stash")
	legacy.erase("run_id")
	legacy.erase("routes")
	legacy.erase("pools")
	legacy.erase("combat")
	legacy.stats.base[&"strength"] = 24
	legacy.bag[5] = _sword(Samples.KNOWN)
	legacy.location = [GALLERY, &"before_locker", &"ground", DISPLAY_TILE]
	var scope := [GALLERY, &""]
	legacy.changes = {scope: {[&"ground", DISPLAY_TILE]: [[&"rope", 1]]}}
	var directory := _folder.path_join("legacy-save")
	var path := directory.path_join(FIRST)
	if not _check(DirAccess.make_dir_absolute(directory) == OK and Snapshot.write_new(path, legacy).is_empty(),
			"Write a literal version 17 save with a player and loose rope on the future display tile"):
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	var store := Store.new()
	store.directory = directory
	var resumed := store.resume(manager)
	if not _check(resumed.is_empty() and manager.relocated_on_load and manager.changes.migrated_on_load
			and not FileAccess.file_exists(path + ".keep"),
			"Resume migrates the blocked location and drop before writing any file (%s)" % resumed):
		return
	var loaded := manager.snapshot()
	var drops: Dictionary = loaded.changes.get(scope, {})
	var addresses := drops.keys()
	_check(loaded.stats == legacy.stats and loaded.bag == legacy.bag and _game.items.stash.capacity == 16
		and _game.items.stash.used() == 0 and _game.walk.tile == _game.yard.spawn
		and addresses.size() == 1 and addresses[0][1].distance_squared_to(DISPLAY_TILE) == 1
		and drops[addresses[0]] == [[&"rope", 1]], "Legacy save keeps stats and exact items and displaces only the obstructed rope")
	_check(manager.load_snapshot(path).is_empty() and manager.snapshot() == loaded
		and FileAccess.get_file_as_bytes(path) == bytes, "Migrating the same version 17 file twice preserves the result and original bytes")
	_check(store.commit(manager).is_empty() and store.commit(manager).is_empty()
		and FileAccess.file_exists(path + ".keep") and FileAccess.get_file_as_bytes(path) == bytes,
		"New publications protect the original migrated checkpoint with a .keep marker")


func _matches_chest_footprint(target: Stash, northwest: Vector2i) -> bool:
	if target.tile != northwest or target.facing != Vector2i.DOWN \
			or target.center != Vector2(northwest) + Vector2(0.5, 0.0) or target.footprint_cells().size() != 2:
		return false
	var openings := target.action_cells(&"Open")
	var examinations := target.action_cells(&"Examine")
	if openings.size() != 2 or examinations.size() != 2:
		return false
	for tile: Vector2i in [northwest, northwest + Vector2i.RIGHT]:
		var selection := _game.world.pick(tile)
		var front := tile + Vector2i.DOWN
		if not selection or selection.primary != target or selection.ground \
				or _game.world.grid.has_floor(tile) or not _game.world.grid.has_floor(front) \
				or front not in openings or front not in examinations:
			return false
	return true


func _open_from_viewport(target: Stash) -> bool:
	var near := STASH_TILE + Vector2i(1, 2)
	if not _game.actor.move_to(near) or not _advance_until(func() -> bool: return _game.walk.tile == near):
		return false
	_game._place_player(_game.walk.position)
	await physics_frame
	var center := target.center
	for height in [0.35, 0.6, 0.2]:
		var aim := Vector3(center.x, _game.ground.height_at(center) + height, center.y)
		var point := _game.camera.unproject_position(aim)
		var pick := _game._pick(point) if root.get_visible_rect().has_point(point) else null
		if pick and pick.primary == target:
			Inputs.click(root, point)
			return _advance_until(func() -> bool: return _game.items.container == target)
	return false


func _stash_lid(target: Stash) -> Node3D:
	if not target:
		return null
	for view in _game.yard.find_children("*", "StaticBody3D", true, false):
		if view is View and view.target == target:
			return view.model.find_child("Lid", true, false) as Node3D
	return null


func _settle_lid(target: Stash, open: bool) -> bool:
	return target.is_open == open and _advance_until(func() -> bool:
		return is_equal_approx(target.progress, 1.0 if open else 0.0))


func _open(target: ItemContainer) -> bool:
	if not target or not _game.actor.interact(target, &"Open"):
		return false
	return _advance_until(func() -> bool: return _game.items.container == target)


func _passage(stairs: Passage, map: StringName) -> bool:
	if not stairs or not _game.actor.interact(stairs, stairs.action):
		return false
	for tick in 1800:
		if _game.yard.definition.map_id == map:
			return true
		if tick % 8 == 0:
			OS.delay_usec(1000)
		await physics_frame
	return false


func _advance_until(condition: Callable) -> bool:
	for tick in 480:
		if condition.call():
			return true
		_game.manager.advance(STEP)
	return condition.call()


func _locker() -> Stash:
	return _game.yard.targets_by_id.get(LOCKER) as Stash


func _packed_slots(capacity: int, coins: int) -> Array:
	var result: Array = [[&"coins", coins]]
	for index in range(1, capacity):
		result.append([&"rope", 1])
	return result


func _slot_of(storage: Inventory, item: StringName) -> int:
	for index in storage.capacity:
		if storage.item_at(index) == item:
			return index
	return -1


func _index_of(storage: Inventory, details: Dictionary) -> int:
	for index in storage.capacity:
		if storage.instance_at(index) == details:
			return index
	return -1


func _sword(details: Dictionary) -> Array:
	return [Samples.IRON_SWORD.id, 1, details]


func _click_slot(panel: InventoryPanel, index: int) -> void:
	var point: Vector2 = panel.slot_rect(index).get_center()
	Inputs.hover(root, point)
	Inputs.click(root, point)


func _drag(from: Vector2, to: Vector2, release: bool) -> void:
	Inputs.hover(root, from)
	Inputs.mouse_button(root, from, MOUSE_BUTTON_LEFT, true)
	Inputs.hover(root, to)
	if release:
		Inputs.mouse_button(root, to, MOUSE_BUTTON_LEFT, false)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _mount(role: String) -> void:
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join(role + ".cfg")
	_game.saves.directory = _folder.path_join("legacy-initial" if role == "legacy" else "profile")
	root.add_child(_game)
	current_scene = _game
	await _ticks()


func _unmount() -> void:
	current_scene = null
	_game.queue_free()
	await _ticks()
	await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE)
	paused = false


func _ticks() -> void:
	for index in 5:
		await physics_frame
		await process_frame


func _clean() -> void:
	for file in ["writer.cfg", "reader-1.cfg", "reader-2.cfg", "legacy.cfg", "expected.bin",
			"restart-1.log", "restart-2.log", "rejected.doe"]:
		var path := _folder.path_join(file)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	for dir in ["profile", "legacy-save"]:
		var path := _folder.path_join(dir)
		if DirAccess.dir_exists_absolute(path):
			for file in [FIRST, FIRST + ".keep", SECOND, THIRD]:
				if FileAccess.file_exists(path.path_join(file)):
					DirAccess.remove_absolute(path.path_join(file))
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(_folder)


func _check(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
