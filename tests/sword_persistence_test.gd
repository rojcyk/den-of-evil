extends SceneTree
## Exercise individual loot through the normal game session and checkpoint entry points.

const Game := preload("res://game/main.gd")
const Preview := preload("res://game/items/sword_preview.tscn")
const Samples := preload("res://game/items/sword_samples.gd")
const Chest := preload("res://game/world/chest.gd")
const Target := preload("res://game/world/interactable.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const World := preload("res://game/world/world_simulation.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Session := preload("res://game/items/item_session.gd")
const Inventory := preload("res://game/items/inventory.gd")
const InventoryPanel := preload("res://game/ui/inventory_panel.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const SuiteResult := preload("res://tests/suite_result.gd")

const ASHWICK := [&"ashwick", &""]
const START := Vector2i(1, 0)
const STEP := 1.0 / 60.0
const CHECKPOINT := "checkpoint-0000000000000002.save"
const PUBLIC_UNKNOWN := "Iron sword · Unidentified"
const SWORD_DESCRIPTION := "The edge bears old nicks."
const KNOWN_DETAIL := "Iron sword · Weapon\nInherent · +5% Damage\nMagical · +2 Strength\n" + SWORD_DESCRIPTION
const UNKNOWN_DETAIL := "Iron sword · Weapon\nUnidentified\n" + SWORD_DESCRIPTION
# The preview supplies the input. Check checkpoint values against an independent expectation.
const SAVED_KNOWN := [&"iron_sword", 1, {
	"instance_id": &"sample_iron_sword_1", "level": 3, "identified": true,
	"inherent": {"id": &"edge", "tier": &"base", "value": 5},
	"magical": [{"id": &"strength", "tier": &"minor", "value": 2}],
}]
const SAVED_UNKNOWN := [&"iron_sword", 1, {
	"instance_id": &"sample_iron_sword_2", "level": 7, "identified": false, "unique_id": &"oathkeeper",
	"inherent": {"id": &"edge", "tier": &"base", "value": 7},
	"magical": [{"id": &"strength", "tier": &"greater", "value": 4}, {"id": &"dexterity", "tier": &"minor", "value": 1}],
}]

var _game: Game
var _folder: String
var _events: Array
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "restart":
		_folder = args[1]
		await _mount("reader")
		await _restart()
		await _unmount()
	else:
		_check_no_drop_space()
		_check_legacy_callback()
		_folder = ProjectSettings.globalize_path("user://sword-persistence-%d-%d" % [
			OS.get_process_id(), Time.get_ticks_usec()])
		if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate preview preferences and checkpoints"):
			await _mount("writer")
			var published := await _journey()
			await _unmount()
			if published:
				_restart_process()
			_clean()
	print("Sword persistence tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _journey() -> bool:
	var bag := _game.items.bag
	var world := _game.world
	var initial := world.pick(START).primary as GroundItem
	if not _check(_game.phase == Game.Phase.PLAYING and _game.walk.tile == Vector2i.ZERO and initial
			and initial.contents.capacity == GroundItem.BAG_SLOTS and bag.used() == 0
			and _game.yard.ground_items.size() == 1 and _ownership(_game.manager.snapshot())
			and initial.contents.instance_at(0) == Samples.KNOWN and initial.contents.instance_at(1) == Samples.UNIDENTIFIED,
			"Fresh preview seeds one bag with one exact copy of each sword"):
		return false
	var view: Node3D = _game.yard.ground_items[initial.cell]
	var initial_save := _game.manager.snapshot()
	world.ground_spawned.emit(initial)
	world.ground_spawned.emit(initial)
	_check(_game.manager.snapshot() == initial_save and _game.yard.ground_items[initial.cell] == view,
		"Repeated live spawn notifications preserve the journal and the original view")
	if not _check(await _use(initial, &"Open") and _game.items.container == initial,
			"Open the sample bag through the player's normal interaction"):
		return false
	var ui := _game.hud.items
	_check_panel_details(ui.container, 0, 1, "Loot bag")
	await _check_compact_loot(initial)
	if not _check(_index(Samples.KNOWN) >= 0 and _index(Samples.UNIDENTIFIED) >= 0
			and not world.has_target(initial) and _game.items.container == null,
			"Bag Take All retrieves both exact copies and retires the empty source"):
		return false
	var bagged := _game.manager.snapshot()
	world.ground_spawned.emit(initial)
	_check(_game.manager.snapshot() == bagged and _ownership(bagged),
		"Replaying the emptied bag's spawn cannot resurrect it")
	_check_backpack_details("Backpack")
	if not await _stash_round_trip():
		return false

	var book: Target = _game.yard.targets_by_id.get(&"prayer_book")
	var chest := _game.yard.targets_by_id.get(&"church_chest") as Chest
	if not _check(book and chest and await _use(book, &"Examine") and await _use(chest, &"Unlock")
			and await _use(chest, &"Open") and _game.items.container == chest and bag.has_item(&"church_key"),
			"Discover the church key and open its authored chest"):
		return false
	_mouse_drag(ui.bag.slot_rect(_index(Samples.KNOWN)).get_center(), ui.container.slot_rect(6).get_center())
	Inputs.click(root, ui.bag.slot_rect(_index(Samples.UNIDENTIFIED)).get_center())
	if not _check(chest.contents.instance_at(6) == Samples.KNOWN and chest.contents.instance_at(0) == Samples.UNIDENTIFIED
			and _index(Samples.KNOWN) < 0 and _index(Samples.UNIDENTIFIED) < 0 and _ownership(_game.manager.snapshot()),
			"Drag to an exact chest slot and automatic transfer preserve the two distinct copies"):
		return false
	_check_panel_details(ui.container, 6, 0, "Chest")
	_click(ui.take_all)
	if not _check(chest.contents.used() == 0 and _index(Samples.KNOWN) >= 0 and _index(Samples.UNIDENTIFIED) >= 0
			and _ownership(_game.manager.snapshot()), "Chest Take All returns both swords whole without another owner"):
		return false

	if not _check(await _walk(START) and _game.items.container == null
			and _game.items.drop(_index(Samples.KNOWN)) and _game.items.drop(_index(Samples.UNIDENTIFIED)),
			"Walk away from the chest and drop both swords from the same standing tile"):
		return false
	var known := _sword_on_ground(Samples.KNOWN)
	var unknown := _sword_on_ground(Samples.UNIDENTIFIED)
	if not _check(known and unknown and known.tile == START and (unknown.tile - START).length_squared() == 1
			and _ownership(_game.manager.snapshot()), "Second drop takes a nearest free cardinal tile and preserves both records"):
		return false
	_check(await _use(known, &"Examine") and _events.back()[3] == "Iron sword\n" + SWORD_DESCRIPTION,
		"Known ground Examine is brief and omits the level and rolled bonus")
	_check(await _use(unknown, &"Examine") and _events.back()[3] == PUBLIC_UNKNOWN + "\n" + SWORD_DESCRIPTION,
		"Unknown ground Examine is brief and omits the level, Unique name and rolled bonuses")
	_show_ground_labels()
	if not _check(await _use(known, &"Take") and _index(Samples.KNOWN) >= 0 and _index(Samples.UNIDENTIFIED) < 0
			and not world.has_target(known) and world.has_target(unknown), "Pick up just the known sword and leave the unknown sword behind"):
		return false
	var after_pickup := _game.manager.snapshot()
	world.ground_spawned.emit(known)
	_check(_game.manager.snapshot() == after_pickup and _ownership(after_pickup),
		"A stale notification after pickup cannot add the known sword back to the journal")

	if not _check(_game.manager.replace_map(&"asset_map").is_empty() and not world.has_target(unknown),
			"Leaving Ashwick unloads the map containing the chest and remaining sword"):
		return false
	var state := _game.manager.snapshot()
	world.ground_spawned.emit(unknown)
	var saved := state.changes[ASHWICK] as Dictionary
	_check(_game.manager.snapshot() == state and _ownership(state)
		and saved[&"prayer_book"].discovery_id == &"torn_binding" and saved[&"church_chest"].slots.count(null) == Chest.SLOTS
		and saved[unknown.entry.address] == [_slot(Samples.UNIDENTIFIED)],
		"Unloaded records preserve the missed sword, empty chest and church discovery exactly once")
	_check(_game.saves.commit(_game.manager).is_empty(), "Commit a first checkpoint with split ownership")
	var first := _game.saves.current_path
	_game.request_save_and_exit()
	for frame in 40:
		if _game.phase != Game.Phase.SAVING:
			break
		await process_frame
	var one := {}
	var two := {}
	var coherent := _check(_game.phase == Game.Phase.SAVED and _game.saves.current_path.get_file() == CHECKPOINT
		and Snapshot.read(first, one).is_empty() and Snapshot.read(_game.saves.current_path, two).is_empty()
		and one == state and two == state,
		"Repeated save and real Save and Exit publish identical coherent generations")
	_check(coherent and _ownership(two),
		"Decoded checkpoint keeps both IDs, levels 3 and 7, identification, and each tiered roll exactly once")
	return coherent


func _restart() -> void:
	var path := _folder.path_join("profile").path_join(CHECKPOINT)
	var saved := {}
	var bytes := FileAccess.get_file_as_bytes(path)
	if not _check(Snapshot.read(path, saved).is_empty() and _game.phase == Game.Phase.PLAYING
			and _game.manager.snapshot() == saved and _ownership(saved) and saved.version == Snapshot.VERSION
			and _game.yard.definition.map_id == &"asset_map" and _game.yard.ground_items.is_empty(),
			"A fresh preview process resumes the saved map and does not reseed the two-item bag"):
		return
	_check_invalid_checkpoints(saved)

	for repeat in 2:
		_check(_game.manager.load_snapshot(path).is_empty() and _game.manager.snapshot() == saved and _ownership(saved)
			and FileAccess.get_file_as_bytes(path) == bytes and _game.yard.ground_items.is_empty(),
			"Restore %d keeps the exact saved values and never regenerates the source" % (repeat + 1))
		await process_frame
	_check_version_16(saved)
	if _check(_game.manager.replace_map(&"ashwick").is_empty(), "Re-enter Ashwick to rebuild resident views"):
		var unknown := _sword_on_ground(Samples.UNIDENTIFIED)
		var chest := _game.yard.targets_by_id.get(&"church_chest") as Chest
		if _check(unknown and _game.yard.ground_items.size() == 1 and _index(Samples.KNOWN) >= 0 and _index(Samples.UNIDENTIFIED) < 0
				and chest and not chest.locked and chest.contents.used() == 0
				and _game.yard.targets_by_id[&"prayer_book"].discovered and _game.items.bag.has_item(&"church_key"),
				"Re-entry restores one loose sword, its unaltered hidden values and prior church state"):
			_check(unknown.title == PUBLIC_UNKNOWN
				and await _use(unknown, &"Examine") and _events.back()[3] == PUBLIC_UNKNOWN + "\n" + SWORD_DESCRIPTION,
				"Restored loose sword exposes only its brief name and description")
			if _check(await _use(unknown, &"Take") and _index(Samples.UNIDENTIFIED) >= 0,
					"Recover the exact unidentified copy after a fresh process restart"):
				_check_backpack_details("Backpack after restart")
				_check_rarity_and_stacks()
	await _check_legacy_file()


func _check_invalid_checkpoints(saved: Dictionary) -> void:
	var manager := _game.manager
	var candidate := saved.duplicate(true)
	candidate.stash[0] = [&"coins", 5]
	var chest_record: Dictionary = candidate.changes[ASHWICK][&"church_chest"]
	var distinct: Dictionary = Samples.KNOWN.duplicate(true)
	distinct.instance_id = &"another_sword"
	distinct.inherent.value = 6
	chest_record.slots[2] = _slot(distinct)
	if not _check(manager.restore(candidate, true).is_empty() and manager.snapshot() == saved,
			"A valid copy with a different ID and roll in the unloaded chest passes preflight without applying"):
		return

	var duplicate := distinct.duplicate(true)
	duplicate.instance_id = Samples.KNOWN.instance_id
	var bad_tier := distinct.duplicate(true)
	bad_tier.magical[0].tier = &"not_authored"
	var flat := {"instance_id": &"old_sword", "level": 3, "identified": true, "properties": {&"strength": 2}}
	var original_map := _game.yard
	var original_actor := _game.actor
	var original_session := manager.session
	var notices := []
	var signal_watch := func() -> void: notices.append(true)
	manager.map_changed.connect(signal_watch)
	_game.items.bag.changed.connect(signal_watch)
	_game.items.stash.changed.connect(signal_watch)
	for invalid: Array in [
		["duplicate ID with different rolls", duplicate], ["unknown magical tier", bad_tier], ["old flat record", flat],
	]:
		chest_record.slots[2] = _slot(invalid[1])
		var error := manager.restore(candidate)
		_check(error.contains("church_chest") and manager.snapshot() == saved and manager.session == original_session
			and _game.yard == original_map and _game.actor == original_actor and notices.is_empty(),
			"Unloaded chest %s is rejected before changing the map, actor, inventories or signals" % invalid[0])
	manager.map_changed.disconnect(signal_watch)
	_game.items.bag.changed.disconnect(signal_watch)
	_game.items.stash.changed.disconnect(signal_watch)


func _check_version_16(saved: Dictionary) -> void:
	var manager := _game.manager
	var legacy := saved.duplicate(true)
	legacy.version = 16
	legacy.erase("stats")
	legacy.erase("stash")
	legacy.erase("run_id")
	legacy.erase("routes")
	legacy.erase("pools")
	legacy.erase("combat")
	var original := legacy.duplicate(true)
	var expected := legacy.duplicate(true)
	expected.version = Snapshot.VERSION
	expected.stats = _default_stats()
	expected.stash = _empty_stash()
	expected.run_id = &""
	expected.routes = []
	expected.pools = {"player": {"health": 100.0, "mana": 50.0}, "world": {}}
	var combat := Snapshot.CombatRolls.new()
	combat.rng.seed = Snapshot.CombatRolls.LEGACY_SEED
	expected.combat = combat.snapshot()
	if not _check(manager.session.stats.set_base(&"strength", 43) and manager.restore(legacy).is_empty()
			and manager.snapshot() == expected and not manager.relocated_on_load and legacy == original
			and _ownership(manager.snapshot()) and _game.actor.stats.effective(&"strength") == 10,
			"Version 16 restores default statistics and preserves exact individual items, place and world records"):
		return
	var duplicate := legacy.duplicate(true)
	duplicate.changes[ASHWICK][&"church_chest"].slots[2] = _slot(Samples.KNOWN)
	_check(manager.restore(duplicate).contains("church_chest") and manager.snapshot() == expected,
		"Version 16 still rejects a duplicate individual ID in an unloaded chest")
	var blocked := legacy.duplicate(true)
	blocked.location = [&"ashwick", &"older_visit", &"ground", Vector2i(-1, -15)]
	_check(manager.restore(blocked).contains("blocked") and manager.snapshot() == expected
		and not manager.relocated_on_load, "Version 16 still rejects a blocked tile without relocation")


func _check_legacy_file() -> void:
	var bag: Array = []
	bag.resize(_game.items.bag.capacity)
	bag[3] = [&"church_key", 1]
	bag[7] = [&"coins", 10018]
	var ground_slot := [&"ground", START]
	var legacy := {
		"version": 15, "location": [&"ashwick", &"older_visit", &"ground", Vector2i.ZERO],
		"return_point": [], "bag": bag, "changes": {
			ASHWICK: {
				&"prayer_book": {"kind": Placement.Kind.SCENERY, "discovery_id": &"torn_binding"},
				ground_slot: [[&"rope", 1]],
			},
		},
	}
	var path := _folder.path_join("legacy.save")
	if not _check(Snapshot.write_new(path, legacy).is_empty(), "Write a literal compact version 15 checkpoint"):
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	var expected := legacy.duplicate(true)
	expected.version = Snapshot.VERSION
	expected.stats = _default_stats()
	expected.stash = _empty_stash()
	expected.run_id = &""
	expected.routes = []
	expected.pools = {"player": {"health": 100.0, "mana": 50.0}, "world": {}}
	var combat := Snapshot.CombatRolls.new()
	combat.rng.seed = Snapshot.CombatRolls.LEGACY_SEED
	expected.combat = combat.snapshot()
	_check(_game.manager.load_snapshot(path).is_empty() and _game.manager.snapshot() == expected
		and not _game.manager.relocated_on_load and _game.yard.targets_by_id[&"prayer_book"].discovered
		and _game.world.pick(START).primary.contents.item_at(0) == &"rope" and FileAccess.get_file_as_bytes(path) == bytes,
		"Version 15 keeps location, discovery, rope and sparse over-limit slots without rewriting the file")
	for owner in ["bag", "chest", "loose item"]:
		var corrupt := legacy.duplicate(true)
		match owner:
			"bag":
				corrupt.bag[0] = _slot(Samples.KNOWN)
			"chest":
				var slots: Array = [_slot(Samples.KNOWN)]
				slots.resize(Chest.SLOTS)
				corrupt.changes[ASHWICK][&"church_chest"] = {"kind": Placement.Kind.CHEST, "removed": false,
					"locked": false, "is_open": false, "slots": slots}
			"loose item":
				corrupt.changes[ASHWICK][ground_slot] = [_slot(Samples.KNOWN)]
		_check(not _game.manager.restore(corrupt).is_empty() and _game.manager.snapshot() == expected,
			"Version 15 rejects an individual record in the %s" % owner)


func _empty_stash() -> Array:
	var slots := []
	slots.resize(_game.items.stash.capacity)
	return slots


func _default_stats() -> Dictionary:
	return {&"base": {&"strength": 10, &"dexterity": 10, &"vitality": 10, &"intelligence": 10, &"willpower": 10},
		&"permanent": {}, &"equipment": {}, &"temporary": {}}


func _check_no_drop_space() -> void:
	var blocked := GroundItem.new(GroundItem.Entry.new(&"ground", Vector2i.ZERO, [[&"rope", 1]]), 0)
	var walls := {Vector2i.ZERO: [Vector2i.RIGHT]}
	var world := World.new({}, {}, walls, [blocked], Rect2i(0, 0, 2, 1))
	var items := Session.new(world.add_actor(Vector2i.ZERO))
	var bag := items.bag
	bag.add_instance(Samples.IRON_SWORD.id, Samples.UNIDENTIFIED)
	var before := bag.snapshot()
	var changes := []
	var spawns := []
	bag.changed.connect(func() -> void: changes.append(true))
	world.ground_spawned.connect(func(target: GroundItem) -> void: spawns.append(target.contents.snapshot()))
	_check(not items.drop(0) and bag.snapshot() == before and changes.is_empty() and spawns.is_empty()
		and world.pick(Vector2i.ZERO).primary == blocked and world.pick(Vector2i.RIGHT).primary == null,
		"With no legal drop tile, the exact source survives and no spawn or inventory notification fires")
	world.remove_target(blocked)
	_check(items.drop(0) and changes.size() == 1 and spawns == [[_slot(Samples.UNIDENTIFIED)]]
		and bag.used() == 0 and world.pick(Vector2i.ZERO).primary.contents.instance_at(0) == Samples.UNIDENTIFIED,
		"Free the original tile and retry to publish exactly one intact sword")
	world.shutdown()


func _check_legacy_callback() -> void:
	var bag := Inventory.new(2)
	bag.add(&"coins", 11)
	bag.add_instance(Samples.IRON_SWORD.id, Samples.KNOWN)
	var calls := []
	var place := func(id: StringName, count: int) -> bool:
		calls.append([id, count])
		return true
	_check(bag.drop_stack(0, place) and not bag.drop_stack(1, place) and calls == [[&"coins", 11]]
		and bag.instance_at(1) == Samples.KNOWN, "Legacy two-argument placement still handles stacks and cannot strip sword identity")
	var full := Inventory.new(1)
	full.add(&"rope", 1)
	var before := bag.snapshot()
	var changes := []
	bag.changed.connect(func() -> void: changes.append(true))
	full.changed.connect(func() -> void: changes.append(true))
	_check(bag.transfer_to(1, full) == 0 and bag.snapshot() == before and full.snapshot() == [[&"rope", 1]]
		and changes.is_empty(), "Full destination refuses a sword without changing either inventory")
	_check(bag.transfer_to(1, Inventory.new(1)) == 1 and bag.used() == 0,
		"A free destination accepts the previously refused sword")


func _check_backpack_details(context: String) -> void:
	var ui := _game.hud.items
	_click(ui.backpack)
	_check_panel_details(ui.bag, _index(Samples.KNOWN), _index(Samples.UNIDENTIFIED), context)
	_click(ui.close)


func _check_panel_details(panel: InventoryPanel, known_slot: int, unknown_slot: int, context: String) -> void:
	if not _check(known_slot >= 0 and unknown_slot >= 0 and panel.is_visible_in_tree(),
			"%s has both sword slots available to inspect" % context):
		return
	var before := panel.storage.snapshot()
	var detail := _game.hud.items.get_node("Detail") as Label
	var known_point := panel.slot_rect(known_slot).get_center()
	var unknown_point := panel.slot_rect(unknown_slot).get_center()
	Inputs.hover(root, known_point)
	_check(detail.visible and detail.text == KNOWN_DETAIL, "%s known sword hover separates inherent damage and magical Strength without its level" % context)
	Inputs.hover(root, unknown_point)
	_check(detail.visible and detail.text == UNKNOWN_DETAIL, "%s unknown sword hover shows only public information" % context)
	Inputs.click(root, known_point, MOUSE_BUTTON_RIGHT)
	_check(detail.visible and detail.text == KNOWN_DETAIL, "%s known sword mouse inspection matches its hover text" % context)
	Inputs.click(root, unknown_point, MOUSE_BUTTON_RIGHT)
	_check(detail.visible and detail.text == UNKNOWN_DETAIL and panel.storage.snapshot() == before,
		"%s unknown sword mouse inspection matches its hover text and does not change contents" % context)


func _check_compact_loot(loot: GroundItem) -> void:
	var ui := _game.hud.items
	var detail := ui.get_node("Detail") as Label
	var before := _game.manager.snapshot()
	for dimensions: Vector2i in [Vector2i(320, 568), Vector2i(568, 320)]:
		root.min_size = Vector2i.ZERO
		root.size = dimensions
		await process_frame
		await process_frame
		_check(root.size == dimensions, "Set compact viewport to %s" % dimensions)
		await _check_loot_holds(loot, before, str(dimensions))

	var header := ui.layout.container_header
	var saved_position := header.preferred
	var from := header.get_global_rect().get_center()
	var dest := from + Vector2(200, 9) - ui.container.position
	Inputs.touch(root, from, true)
	var drag := InputEventScreenDrag.new()
	drag.position = dest
	drag.relative = dest - from
	drag.screen_relative = drag.relative
	root.push_input(drag, true)
	Inputs.touch(root, dest, false)
	_check(ui.container.position == Vector2(200, 9), "Drag the Loot bag to (200, 9) in phone landscape")
	await _check_loot_holds(loot, before, "Moved Loot bag")
	await _hold(ui.container.slot_rect(0).get_center())
	var action := ui.take_all.get_global_rect()
	_check(detail.visible and detail.text == KNOWN_DETAIL and not action.intersects(detail.get_global_rect())
		and _game.manager.snapshot() == before,
		"The moved Loot bag still shows the known sword with Take All clear after inspecting its neighbor")
	Inputs.touch(root, action.get_center(), true)
	Inputs.touch(root, action.get_center(), false)
	header.preferred = saved_position
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame


func _check_loot_holds(loot: GroundItem, before: Dictionary, context: String) -> void:
	var ui := _game.hud.items
	var detail := ui.get_node("Detail") as Label
	for index in 2:
		await _hold(ui.container.slot_rect(index).get_center())
		var expected := KNOWN_DETAIL if index == 0 else UNKNOWN_DETAIL
		_check(detail.visible and detail.text == expected
			and root.get_visible_rect().encloses(detail.get_global_rect())
			and not detail.get_global_rect().intersects(ui.take_all.get_global_rect())
			and _game.items.container == loot and _game.manager.snapshot() == before,
			"%s touch hold reveals sword %d and leaves Take All clear without looting" % [context, index + 1])
	var description_point := detail.get_global_rect().get_center()
	description_point.y = detail.get_global_rect().end.y - 17.0
	Inputs.touch(root, description_point, true)
	Inputs.touch(root, description_point, false)
	_check(detail.visible and _game.items.container == loot and _game.manager.snapshot() == before
		and not _game.walk.is_moving(), "%s tapping the description leaves both owners and movement unchanged" % context)


func _hold(point: Vector2) -> void:
	Inputs.touch(root, point, true)
	await create_timer(0.55).timeout
	Inputs.touch(root, point, false)


func _stash_round_trip() -> bool:
	var target: Target = _game.yard.targets_by_id.get(&"personal_stash")
	var ui := _game.hud.items
	var stash := _game.items.stash
	if not _check(await _use(target, &"Open") and _game.items.active_storage == stash,
			"Open the real personal stash before inspecting the swords in storage"):
		return false
	Inputs.click(root, ui.bag.slot_rect(_index(Samples.KNOWN)).get_center())
	Inputs.click(root, ui.bag.slot_rect(_index(Samples.UNIDENTIFIED)).get_center())
	if not _check(stash.instance_at(0) == Samples.KNOWN and stash.instance_at(1) == Samples.UNIDENTIFIED
			and _index(Samples.KNOWN) < 0 and _index(Samples.UNIDENTIFIED) < 0
			and _ownership(_game.manager.snapshot()),
			"Deposit both exact swords in the stash with one owner each"):
		return false
	_check_panel_details(ui.container, 0, 1, "Stash")
	_click(ui.take_all)
	return _check(stash.used() == 0 and _index(Samples.KNOWN) >= 0 and _index(Samples.UNIDENTIFIED) >= 0
		and _ownership(_game.manager.snapshot()), "Withdraw both original swords from the stash")


func _check_rarity_and_stacks() -> void:
	var bag := _game.items.bag
	var ordinary := Samples.UNIDENTIFIED.duplicate(true)
	ordinary.instance_id = &"test_unknown_non_unique"
	ordinary.erase("unique_id")
	if not _check(bag.add_instance(Samples.IRON_SWORD.id, ordinary) and bag.add(&"coins", 17) == 17,
			"Add a non-Unique copy with the same hidden rolls and a 17-coin stack"):
		return
	var ui := _game.hud.items
	var detail := ui.get_node("Detail") as Label
	_click(ui.backpack)
	Inputs.hover(root, ui.bag.slot_rect(_index(ordinary)).get_center())
	var ordinary_color := detail.get_theme_color(&"font_color")
	var ordinary_text := detail.text if detail.visible else ""
	Inputs.hover(root, ui.bag.slot_rect(_index(Samples.UNIDENTIFIED)).get_center())
	var unique_color := detail.get_theme_color(&"font_color")
	_check(detail.visible and detail.text == UNKNOWN_DETAIL and detail.text == ordinary_text
		and ordinary_color == detail.get_theme_color(&"font_color", &"MagicItemDetail")
		and unique_color == detail.get_theme_color(&"font_color", &"UniqueItemDetail")
		and unique_color != ordinary_color,
		"Unknown Unique and non-Unique swords show the same public text with their own rarity colors")
	var plain_color := detail.get_theme_color(&"font_color", &"TooltipLabel")
	var contents := bag.snapshot()
	for example in [
		[[&"church_key", 1], "Church key  × 1\nA brass key for the\nchurch chest."],
		[[&"coins", 17], "Coins  × 17\nGold coins stamped with a star."],
	]:
		var index := contents.find(example[0])
		Inputs.hover(root, ui.bag.slot_rect(index).get_center())
		_check(index >= 0 and detail.visible and detail.text == example[1]
			and detail.theme_type_variation == &"ItemDetail" and detail.get_theme_color(&"font_color") == plain_color,
			"%s retains its quantity, description and plain text color after inspecting a Unique" % example[0][0])
	_click(ui.close)


func _show_ground_labels() -> void:
	var alt := InputEventKey.new()
	alt.keycode = KEY_ALT
	alt.physical_keycode = KEY_ALT
	alt.location = KEY_LOCATION_LEFT
	alt.pressed = true
	alt.alt_pressed = true
	root.push_input(alt)
	_game._process(STEP)
	var labels: Array[String] = []
	for label: Label in _game.hud.ground_labels.get_children():
		if label.is_visible_in_tree():
			labels.append(label.text)
	_check(labels.has("Iron sword") and labels.has(PUBLIC_UNKNOWN) and labels.size() == 2,
		"Alt shows just each sword's public name and identification status: " + str(labels))
	var release := alt.duplicate() as InputEventKey
	release.pressed = false
	release.alt_pressed = false
	root.push_input(release)


func _slot(details: Dictionary) -> Array:
	return [Samples.IRON_SWORD.id, 1, details]


func _index(details: Dictionary) -> int:
	for slot in _game.items.bag.capacity:
		if _game.items.bag.instance_at(slot) == details and _game.items.bag.quantity_at(slot) == 1:
			return slot
	return -1


func _sword_on_ground(details: Dictionary) -> GroundItem:
	for view in _game.yard.ground_items.values():
		var loose := view.target as GroundItem
		if loose.contents.capacity == 1 and loose.contents.snapshot() == [_slot(details)]:
			return loose
	return null


func _ownership(data: Dictionary) -> bool:
	var copies := _individuals(data.bag)
	copies.append_array(_individuals(data.stash))
	for records: Dictionary in data.changes.values():
		for record in records.values():
			if record is Array:
				copies.append_array(_individuals(record))
			elif record.has("slots"):
				copies.append_array(_individuals(record.slots))
	return copies.size() == 2 and SAVED_KNOWN in copies and SAVED_UNKNOWN in copies


func _individuals(slots: Array) -> Array:
	return slots.filter(func(slot: Variant) -> bool: return slot is Array and slot.size() == 3)


func _use(target: Target, action: StringName) -> bool:
	_events.clear()
	if not target or not _game.actor.interact(target, action):
		return false
	for step in 720:
		if not _events.is_empty():
			break
		_tick()
		if step % 16 == 0:
			await process_frame
	return _events.size() == 1 and _events[0].slice(0, 3) == [target, action, true]


func _walk(tile: Vector2i) -> bool:
	if not _game.actor.move_to(tile):
		return false
	for step in 1500:
		if not _game.walk.is_moving():
			return _game.walk.tile == tile
		_tick()
		if step % 16 == 0:
			await process_frame
	return false


func _tick() -> void:
	_game.manager.stream()
	_game._physics_process(STEP)
	_game._place_player(_game.walk.position)


func _observe(target: Target, action: StringName, result: Target.Result) -> void:
	_events.append([target, action, result.success, result.message])


func _click(control: Control) -> void:
	Inputs.click(root, control.get_global_rect().get_center())


func _mouse_drag(from: Vector2, to: Vector2) -> void:
	Inputs.mouse_button(root, from, MOUSE_BUTTON_LEFT, true)
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to - from
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)
	Inputs.mouse_button(root, to, MOUSE_BUTTON_LEFT, false)


func _mount(role: String) -> void:
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	_game = Preview.instantiate() as Game
	_game.can_quit = false
	_game.get_node("HUD").settings_path = _folder.path_join(role + ".cfg")
	_game.saves.directory = _folder.path_join("profile")
	root.add_child(_game)
	current_scene = _game
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.hud.music_volume.value = 0.0
	_game.manager.session.resolved.connect(_observe)
	_events.clear()
	await process_frame


func _unmount() -> void:
	_events.clear()
	_game.hud.effects_volume.value = 0.0
	current_scene = null
	_game.queue_free()
	for frame in 4:
		await process_frame
	_game = null
	paused = false
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE), "Teardown drains Ashwick audio before exit")


func _restart_process() -> void:
	var log_path := _folder.path_join("restart.log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--quit-after", "10000", "--script",
		get_script().resource_path, "--", "restart", _folder])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Launch a fresh process against the preview's saved profile"):
		return
	var deadline := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var result := SuiteResult.new(log, code)
	for raw in log.split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_check(line.begins_with("PASS "), line.substr(5))
	for diagnostic in result.diagnostics:
		print("Restart diagnostic: ", diagnostic)
	_check(not timed_out and result.error.is_empty(), "Fresh process exits cleanly (%s)"
		% ("timeout" if timed_out else result.error if not result.error.is_empty() else "exit 0"))


func _clean() -> void:
	var profile := _folder.path_join("profile")
	for file in DirAccess.get_files_at(profile):
		DirAccess.remove_absolute(profile.path_join(file))
	if DirAccess.dir_exists_absolute(profile):
		DirAccess.remove_absolute(profile)
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func _check(ok: bool, label: String) -> bool:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return ok
