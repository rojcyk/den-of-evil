extends SceneTree
## Verify the authored yard progression and compatibility of its checkpoints.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Map := preload("res://game/world/map_instance.gd")
const World := preload("res://game/world/world_simulation.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const Door := preload("res://game/world/door.gd")
const Chest := preload("res://game/world/chest.gd")
const Target := preload("res://game/world/interactable.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Session := preload("res://game/items/item_session.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Changes := preload("res://game/world/world_changes.gd")
const Items := preload("res://game/items/catalog.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const Fixture := preload("res://tests/yard_fixture.gd")
const YARD := &"test_yard"
const FORK := &"toll_fork"
const CHEST_ID := &"courtyard_chest"
const HOUSE_ID := &"house_door"
const PICKUP_ID := &"courtyard_chest_key"
const CK := &"chest_key"
const HK := &"house_key"
const CHEST_FRONT := Vector2i(0, -5)
const HOUSE_OUTSIDE := Vector2i(-2, 4)
const ROPE_TILE := Vector2i(-5, 2)
const OUTDOOR_KEY_TILE := Vector2i(1, -1)
const SCOPE := [YARD, &""]
const STEP := 1.0 / 60.0

var _game: Game
var _folder: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_check_stack_rules()
	_check_actor_scope()
	_check_key_at_resolution()
	_check_starting_stock()
	_folder = ProjectSettings.globalize_path("user://keys-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _record(DirAccess.make_dir_absolute(_folder) == OK, "Isolate keyed progression and legacy files"):
		await _mount("progression")
		await _check_progression()
		await _unmount()
		await _mount("migration")
		_check_legacy_saves()
		_check_rejections()
		await _unmount()
		_clean()
	print("Keys tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_stack_rules() -> void:
	var bag := Inventory.new(3)
	var moved := bag.add(CK, 2)
	_record(moved == 2 and bag.item_at(0) == CK and bag.item_at(1) == CK
		and bag.quantity_at(0) == 1 and bag.quantity_at(1) == 1
		and bag.transfer_to(0, bag, 1) == 0,
		"Copies of the same key occupy separate slots and cannot be merged")
	_record(bag.add(HK, 2) == 1 and bag.item_at(2) == HK and bag.quantity_at(2) == 1
		and bag.add(CK, 1) == 0, "Different keys also use one slot each and respect full capacity")
	var saved := bag.snapshot()
	var invalid := saved.duplicate(true)
	invalid[0][1] = 2
	_record(not bag.restore(invalid) and bag.snapshot() == saved,
		"An invalid stacked key cannot enter an existing inventory through restoration")


func _check_actor_scope() -> void:
	var chest := Chest.new(Vector2i(2, 0), Vector2i.DOWN, Items.items[CK], true)
	var storage := Chest.new(Vector2i(0, 0))
	storage.contents.add(CK, 1)
	var world := World.new({}, {}, {}, [chest, storage], Rect2i(0, 0, 5, 3))
	var actor := world.add_actor(Vector2i(2, 1))
	var other := world.add_actor(Vector2i(3, 1))
	var active := Session.new(actor)
	var bystander := Session.new(other)
	active.bag.add(HK, 1)
	bystander.bag.add(CK, 1)
	var events: Array = []
	actor.resolved.connect(func(_target: Target, action: StringName, result: Target.Result) -> void:
		events.append([action, result.success, result.message]))
	actor.interact(chest, &"Unlock")
	world.advance(STEP)
	_record(events == [[&"Unlock", false, "You need the chest key."]] and chest.locked
		and not active.container and bystander.bag.quantity_at(0) == 1
		and storage.contents.quantity_at(0) == 1 and active.bag.quantity_at(0) == 1,
		"The wrong key, another actor's matching key and a stored key cannot unlock the chest")
	_record(not chest.perform(&"Unlock").success and chest.locked,
		"A direct keyless command cannot bypass the lock")
	actor.interact(storage, &"Open")
	_settle_sim(world, actor)
	_record(active.container == storage and active.transfer(storage.contents, 0, active.bag) == 1,
		"An accessible storage key can be transferred into the actor's own inventory")
	actor.interact(chest, &"Unlock")
	_settle_sim(world, actor)
	_record(not chest.locked and not chest.is_open and not active.check_access() and active.bag.has_item(CK),
		"Retry with the matching personally held key unlocks without opening or consuming it")
	world.shutdown()


func _check_key_at_resolution() -> void:
	var target := Door.new(Vector2i(4, 1), Vector2i.LEFT, true, Items.items[HK], true)
	var doors: Dictionary[Vector2i, Door] = {target.tile: target}
	var world := World.new({}, doors, {}, [], Rect2i(0, 0, 7, 3))
	var actor := world.add_actor(Vector2i(0, 1))
	var items := Session.new(actor)
	items.bag.add(HK, 1)
	var events: Array = []
	actor.resolved.connect(func(acted_on: Target, action: StringName, result: Target.Result) -> void:
		if acted_on == target:
			events.append([action, result.success]))
	_record(actor.interact(target, &"Unlock") and actor.walk.is_moving(), "Queue Unlock while the actor still holds the house key")
	world.advance(STEP)
	var key_tile := actor.location.tile
	_record(items.drop(0) and _settle_sim(world, actor) and events == [[&"Unlock", false]] and target.locked
		and not target.is_open and not items.bag.has_item(HK),
		"Dropping the key while approaching makes the original Unlock fail on arrival")
	var drop := world.pick(key_tile).primary as GroundItem
	if not _record(drop and actor.interact(drop, &"Take") and _settle_sim(world, actor) and items.bag.has_item(HK),
			"Recover the dropped key for another attempt"):
		world.shutdown()
		return
	actor.interact(target, &"Unlock")
	world.advance(STEP)
	actor.move_to(Vector2i(0, 2))
	_record(_settle_sim(world, actor) and events == [[&"Unlock", false]] and target.locked,
		"A movement redirect prevents a queued Unlock from resolving")
	actor.interact(target, &"Unlock")
	_settle_sim(world, actor)
	_record(events == [[&"Unlock", false], [&"Unlock", true]] and not target.locked and not target.is_open
		and items.bag.quantity_at(0) == 1, "The next valid attempt changes the lock exactly once without spending its key")
	actor.move_to(Vector2i(0, 2))
	_settle_sim(world, actor)
	actor.interact(target, &"Lock")
	world.advance(STEP)
	var deposited := Inventory.new(1)
	var moved := items.bag.transfer_to(0, deposited)
	_settle_sim(world, actor)
	_record(moved == 1 and not target.locked and events.back() == [&"Lock", false]
		and deposited.item_at(0) == HK and not items.bag.has_item(HK),
		"A key transferred out of the actor's bag while approaching cannot relock the door")
	deposited.transfer_to(0, items.bag)
	actor.interact(target, &"Lock")
	_settle_sim(world, actor)
	_record(target.locked and not target.is_open and events.back() == [&"Lock", true]
		and items.bag.quantity_at(0) == 1, "Relocking at the door works when the same key is carried")
	var ordinary := Door.new(Vector2i.ZERO)
	_record(ordinary.perform(&"Lock").success and ordinary.perform(&"Unlock").success
		and ordinary.perform(&"Open").success, "A lock with no required key retains its original operation")
	world.shutdown()


func _check_progression() -> void:
	var chest := _game.yard.chest
	var gate := _game.yard.targets_by_id.get(&"stone_door") as Door
	var house := _house()
	var bag := _game.items.bag
	var key := _game.yard.targets_by_id.get(PICKUP_ID) as GroundItem
	if not _record(chest and gate and house and key and chest.locked and house.locked and not gate.locked
			and chest.contents.quantity_at(0) == 100 and chest.contents.item_at(1) == HK,
			"Fresh authored yard starts with the keyed chest and house but an unlocked stone entrance"):
		return
	_record(not Fixture.resolve(_game, chest, &"Unlock") and _game.walk.tile == CHEST_FRONT
		and chest.locked and not chest.is_open and _game._notice == "You need the chest key."
		and bag.used() == 0 and not _game.items.container,
		"Missing chest key gives specific feedback at the chest without opening the lid")
	await physics_frame
	await process_frame
	var point := Vector2(OUTDOOR_KEY_TILE) + Vector2(-0.15, 0.18)
	var pixel := _game.camera.unproject_position(Vector3(point.x, _game.ground.height_at(point), point.y))
	var selected := _game._pick(pixel)
	if not _record(selected and selected.primary == key and selected.location.tile == OUTDOOR_KEY_TILE,
			"The world viewport picks the outdoor key from an unoccupied point on its floor tile"):
		return
	Inputs.click(root, pixel)
	if not _record(await _at(OUTDOOR_KEY_TILE) and bag.item_at(0) == CK and bag.quantity_at(0) == 1
			and not _game.yard.targets_by_id.has(PICKUP_ID), "Normal primary input takes the authored key exactly once"):
		return
	_record(not Fixture.resolve(_game, house, &"Unlock") and house.locked and bag.used() == 1
		and _game._notice == "You need the house key.", "The chest key cannot unlock the house door")
	if not _record(Fixture.resolve(_game, chest, &"Unlock") and not chest.locked and not chest.is_open
			and not _game.items.container and bag.quantity_at(0) == 1,
			"The chest unlocks with its matching key and requires a separate Open"):
		return
	if not _record(Fixture.resolve(_game, chest, &"Open") and _game.items.container == chest
			and _game.items.take_all() == 101 and bag.item_at(2) == HK and bag.quantity_at(2) == 1
			and bag.item_at(0) == CK and bag.quantity_at(1) == 100 and chest.contents.used() == 0,
			"Open and Take All yield the house key and 100 coins with both keys in separate bag slots"):
		return
	_record(_game.items.transfer(bag, 0, chest.contents) == 1 and Fixture.resolve(_game, chest, &"Close")
		and not Fixture.resolve(_game, chest, &"Lock") and not chest.locked and not chest.is_open,
		"Closing leaves the chest unlocked and a deposited key cannot relock it")
	_record(Fixture.resolve(_game, chest, &"Open") and _game.items.take_all() == 1
		and Fixture.resolve(_game, chest, &"Close") and Fixture.resolve(_game, chest, &"Lock")
		and chest.locked and Fixture.resolve(_game, chest, &"Unlock") and not chest.locked
		and not chest.is_open and bag.quantity_at(0) == 1,
		"Recover the deposited key, relock, and explicitly unlock again without any key consumption")
	var rope := _game.yard.targets_by_id.get(&"house_rope") as GroundItem
	_game.actor.interact(rope, &"Take")
	_record(await _at(HOUSE_OUTSIDE) and house.locked and not house.is_open
		and _game._notice == "Door locked · Use house key" and not bag.has_item(&"rope"),
		"Even a matching key does not auto-unlock during an approach to a different target")
	if not _record(Fixture.resolve(_game, house, &"Unlock") and not house.locked and not house.is_open
			and Fixture.resolve(_game, rope, &"Take") and _game.walk.tile == ROPE_TILE
			and house.is_open and bag.has_item(&"rope") and bag.quantity_at(2) == 1,
			"Explicit house Unlock lets the player take the rope through the working doorway"):
		return
	if not _record(Fixture.resolve(_game, house, &"Close") and not house.locked and not house.is_open
			and _game.items.drop(0) and _game.items.drop(2) and bag.used() == 2,
			"Close without relocking and drop both keys as separate ground items"):
		return
	var chest_drop := _find_drop(CK)
	var house_drop := _find_drop(HK)
	if not _record(chest_drop and house_drop and chest_drop.cell != house_drop.cell,
			"The dropped keys occupy different floor slots"):
		return
	var checkpoint := _game.manager.snapshot()
	var path := _folder.path_join("unlocked.doe")
	if not _record(_game.manager.write_snapshot(path).is_empty() and _game.manager.replace_map(FORK).is_empty()
			and _game.manager.load_snapshot(path).is_empty() and _game.manager.snapshot() == checkpoint,
			"Persist the unlocked state and both drops across unloading and checkpoint restore"):
		return
	chest = _game.yard.chest
	house = _house()
	_record(not chest.locked and not chest.is_open and not house.locked and not house.is_open
		and not bag.has_item(CK) and not bag.has_item(HK) and not _game.yard.targets_by_id.has(PICKUP_ID),
		"Restored locks remain unlocked without keys in the bag and the authored key stays collected")
	_record(Fixture.resolve(_game, house, &"Open") and Fixture.resolve(_game, chest, &"Open"),
		"Both restored locks can be opened without carrying either key")
	_record(Fixture.resolve(_game, _find_drop(CK), &"Take") and Fixture.resolve(_game, _find_drop(HK), &"Take")
		and bag.has_item(CK) and bag.has_item(HK) and not _find_drop(CK) and not _find_drop(HK),
		"Recover both restored drops exactly once with no authored duplicate")


func _check_legacy_saves() -> void:
	var original := _game.manager.snapshot()
	for version in [1, 2]:
		var legacy := _legacy(original, version)
		legacy.location[3] = Vector2i(-4, 3)
		legacy.changes = {SCOPE: {HOUSE_ID: _record_for(Placement.Kind.EDGE_DOOR, true)}}
		var input := legacy.duplicate(true)
		var filename := _folder.path_join("v%d-inside.doe" % version)
		var written := Snapshot.write_new(filename, legacy).is_empty()
		var bytes := FileAccess.get_file_as_bytes(filename) if written else PackedByteArray()
		_record(written and _game.manager.load_snapshot(filename).is_empty() and legacy == input
			and FileAccess.get_file_as_bytes(filename) == bytes and _game.manager.snapshot().version == Snapshot.VERSION
			and not _house().locked and not _house().is_open and _game.walk.tile == Vector2i(-4, 3)
			and _game.world.grid.connected(HOUSE_OUTSIDE, Vector2i(-3, 4)),
			"Version %d loading inside the old locked house frees the exit without changing the saved bytes" % version)

	for kind in ["empty", "full", "removed"]:
		var legacy := _legacy(original, 2)
		var slots: Array = []
		if kind != "removed":
			slots.resize(Chest.SLOTS)
		if kind == "full":
			for index in Chest.SLOTS:
				slots[index] = [&"coins", index + 10]
		var state := _record_for(Placement.Kind.CHEST, kind != "removed", kind == "removed", slots)
		legacy.changes = {SCOPE: {CHEST_ID: state}}
		var before := legacy.duplicate(true)
		var error := _game.manager.restore(legacy)
		var chest := _game.yard.chest
		var stock_kept := (chest == null if kind == "removed" else chest and chest.locked and chest.contents.snapshot() == slots)
		_record(error.is_empty() and legacy == before and stock_kept and _find_drop(HK) and _find_drop(CK)
			and _count_on_ground(HK) == 1 and _game.items.bag.used() == 0,
			"Legacy %s chest keeps its exact state and receives one accessible house key outside" % kind)
		var first := _game.manager.snapshot()
		_record(_game.manager.restore(legacy).is_empty() and _game.manager.snapshot() == first
			and _game.manager.restore(first).is_empty() and _game.manager.snapshot() == first
			and _count_on_ground(HK) == 1 and _count_on_ground(CK) == 1,
			"Rereading the legacy %s chest and its upgraded checkpoint cannot duplicate keys" % kind)

	var collision := _legacy(original, 2)
	var location := [&"ground", OUTDOOR_KEY_TILE]
	collision.changes = {SCOPE: {location: [[&"coins", 41]]}}
	var before := collision.duplicate(true)
	var error := _game.manager.restore(collision)
	var existing := _game.world.pick(OUTDOOR_KEY_TILE).primary as GroundItem
	var replacement := _find_drop(CK)
	_record(error.is_empty() and collision == before and existing and existing.contents.quantity_at(0) == 41
		and replacement and replacement.tile != OUTDOOR_KEY_TILE and _count_on_ground(CK) == 1
		and not _game.yard.targets_by_id.has(PICKUP_ID) and _game.yard.chest.contents.item_at(1) == HK,
		"An old drop at the new key tile is preserved and the single replacement key appears beside it")


func _check_rejections() -> void:
	var valid := _game.manager.snapshot()
	var world := _game.world
	var wrong_version := valid.duplicate(true)
	wrong_version.version = Snapshot.VERSION + 1
	var bag := valid.duplicate(true)
	bag.bag[0] = [CK, 2]
	var ground := valid.duplicate(true)
	ground.changes[SCOPE][[&"ground", Vector2i(1, 0)]] = [[HK, 2]]
	var container := valid.duplicate(true)
	var contents: Array = [[HK, 2]]
	contents.resize(Chest.SLOTS)
	container.changes[SCOPE][CHEST_ID] = _record_for(Placement.Kind.CHEST, false, false, contents)
	var bad_id := valid.duplicate(true)
	bad_id.bag[0] = [&"missing_key", 1]
	for pair in [[wrong_version, "future version"], [bag, "stacked inventory key"], [ground, "stacked ground key"],
			[container, "stacked container key"], [bad_id, "missing item ID"]]:
		_record(not _game.manager.restore(pair[0]).is_empty() and _game.world == world
			and _game.manager.snapshot() == valid, "Reject %s without modifying the current world or save values" % pair[1])


func _check_starting_stock() -> void:
	var layout := Fixture.unkeyed_layout()
	var chest: Placement
	for placement in layout.placements:
		if placement.id == CHEST_ID:
			chest = placement
			break
	var capacity: int = Chest.SLOTS * Items.COINS.stack_limit
	chest.starting_coins = capacity
	var exact := Map.new(layout, &"coin-exact", &"", null, true)
	var coin_only := exact.load_error.is_empty() and exact.ground.regions.is_empty() and not exact.chest
	chest.starting_coins = capacity + 1
	var excess := Map.new(layout, &"coin-excess", &"", null, true)
	_record(coin_only and excess.load_error.contains("cannot hold its starting contents"),
		"Unloaded coin-only chest validates exactly to its slot limit and rejects additional coins")
	chest.starting_coins = capacity
	chest.starting_items = [HK]
	var mixed := Map.new(layout, &"mixed-excess", &"", null, true)
	chest.starting_coins = capacity - Items.COINS.stack_limit
	var fits := Map.new(layout, &"mixed-fits", &"", null, true)
	_record(mixed.load_error.contains("cannot hold its starting contents") and fits.load_error.is_empty()
		and not fits.chest, "Mixed starting stock reserves a separate unloaded chest slot for its key")
	chest.starting_coins = capacity
	var changes := Changes.new()
	changes.record(SCOPE, CHEST_ID, Chest.new(Vector2i.ZERO))
	var override := Map.new(layout, &"saved-override", &"", changes, true)
	_record(override.load_error.is_empty() and not override.chest,
		"Saved empty contents supersede now-invalid mixed starting stock before loading its region")
	for instance in [exact, excess, mixed, fits, override]:
		instance.free()


func _legacy(original: Dictionary, version: int) -> Dictionary:
	var state := original.duplicate(true)
	state.version = version
	state.erase("stats")
	state.erase("stash")
	state.erase("run_id")
	state.erase("routes")
	state.erase("pools")
	state.erase("combat")
	if version == 1:
		state.erase("return_point")
	return state


func _record_for(kind: int, locked: bool, removed := false, slots: Array = []) -> Dictionary:
	return {"kind": kind, "removed": removed, "locked": locked, "is_open": false, "slots": slots}


func _house() -> Door:
	return _game.yard.targets_by_id.get(HOUSE_ID) as Door


func _find_drop(id: StringName) -> GroundItem:
	for view in _game.yard.ground_items.values():
		var item := view.target as GroundItem
		if item and item.contents.item_at(0) == id:
			return item
	return null


func _count_on_ground(id: StringName) -> int:
	var count := 0
	for view in _game.yard.ground_items.values():
		var item := view.target as GroundItem
		if item and item.contents.item_at(0) == id:
			count += item.contents.quantity_at(0)
	return count


func _settle_sim(world: World, actor: Actor) -> bool:
	for i in 420:
		world.advance(STEP)
		if not actor.walk.is_moving():
			return true
	return false


func _at(tile: Vector2i) -> bool:
	await physics_frame
	await physics_frame
	for i in 420:
		if not _game.walk.is_moving():
			await process_frame
			return _game.walk.tile == tile
		await physics_frame
	return false


func _mount(case_name: String) -> void:
	root.size = Vector2i(1280, 720)
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join(case_name + ".cfg")
	_game.saves.directory = _folder.path_join(case_name)
	root.add_child(_game)
	await physics_frame
	await process_frame


func _unmount() -> void:
	if _game:
		_game.queue_free()
		_game = null
		await process_frame
		await process_frame
	paused = false


func _clean() -> void:
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func _record(condition: bool, message: String) -> bool:
	print(("PASS " if condition else "FAIL ") + message)
	if condition:
		_passed += 1
	else:
		_failed += 1
	return condition
