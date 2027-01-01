extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- ground_items.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const World := preload("res://game/world/world_simulation.gd")
const Target := preload("res://game/world/interactable.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const Door := preload("res://game/world/door.gd")
const Session := preload("res://game/items/item_session.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const YardFixture := preload("res://tests/yard_fixture.gd")
const STEP := 1.0 / 60.0
const YARD := &"test_yard"
const YARD_REGION := &"yard"
const WEST := &"west_vault"
const EAST := &"east_vault"
const ROPE_ID := &"house_rope"
const ROPE_TILE := Vector2i(-5, 2)
const BRIDGE_ID := &"bridge"
const BRIDGE_TILE := Vector2i(58, 9)

var _passed := 0
var _failed := 0
var _folder: String
var _game: Game


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_pickup()
	_oversized_and_partial()
	_failed_drop()
	_weighted_placement()
	_bag_access()
	_folder = ProjectSettings.globalize_path("user://ground-items-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _record(DirAccess.make_dir_absolute(_folder) == OK, "Isolate ground item saves and settings"):
		_mount("journey")
		await _save_and_unload()
		await _unmount()
		_mount("floors")
		await _overlapping_floors()
		await _unmount()
		_mount("vaults")
		await _vault_instances()
		await _unmount()
		_clean()
	print("Ground item tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _pickup() -> void:
	var rope := _loose(Vector2i(4, 1), &"rope", 1)
	var world := World.new({}, {}, {}, [rope], Rect2i(0, 0, 6, 3))
	var actor := world.add_actor(Vector2i(0, 1))
	var items := Session.new(actor)
	var resolved := []
	actor.resolved.connect(func(target: Target, action: StringName, result: Target.Result) -> void:
		if target == rope:
			resolved.append([action, result.success, result.message]))
	var pick := world.pick(rope.tile)
	_record(pick and pick.primary == rope and pick.ground and pick.targets == [rope],
		"A loose stack is the primary interaction and shares walkable floor")
	_record(actor.interact(rope, &"Take", pick.location), "Queue Take from outside the rope tile")
	world.advance(STEP)
	_record(actor.walk.is_moving() and items.bag.used() == 0 and resolved.is_empty(),
		"A pending Take leaves the stack on the ground while walking")
	var redirect := Vector2i(1, 0)
	_record(actor.move_to(redirect) and _arrive_sim(world, actor, redirect)
		and items.bag.used() == 0 and resolved.is_empty() and world.has_target(rope),
		"A movement command cancels the pending Take before the interaction can resolve")
	_record(actor.interact(rope, &"Examine") and _arrive_sim(world, actor, rope.tile)
		and resolved.size() == 1 and resolved[0][0] == &"Examine" and resolved[0][1]
		and "Rope" in resolved[0][2] and items.bag.used() == 0 and world.has_target(rope),
		"Examine reaches the exact tile, describes the rope and makes no transfer")
	var observations := []
	var observe := func() -> void:
		observations.append([items.bag.quantity_at(0), world.has_target(rope)])
	items.bag.changed.connect(observe)
	_record(actor.interact(rope, &"Take") and _arrive_sim(world, actor, rope.tile)
		and not world.has_target(rope) and observations == [[1, false]]
		and items.bag.item_at(0) == &"rope" and items.bag.quantity_at(0) == 1
		and resolved.size() == 2 and resolved.back()[0] == &"Take" and resolved.back()[1],
		"Retry takes the stack once and removes the target before inventory observers run")
	actor.interact(rope, &"Take", pick.location)
	world.advance(STEP)
	_record(items.bag.quantity_at(0) == 1 and not world.pick(rope.tile).primary and resolved.size() == 3
		and not resolved.back()[1] and world.pick(rope.tile).ground,
		"A stale Take cannot duplicate the stack or remove walkable floor")
	items.bag.changed.disconnect(observe)
	world.shutdown()


func _oversized_and_partial() -> void:
	var world := World.new({}, {}, {}, [], Rect2i(0, 0, 3, 1))
	var actor := world.add_actor(Vector2i.ZERO)
	var items := Session.new(actor)
	var slots := items.bag.snapshot()
	slots[0] = [&"coins", 12000]
	items.bag.restore(slots)
	var publications := []
	var observe := func(target: GroundItem) -> void:
		publications.append([items.bag.used(), target.contents.quantity_at(0)])
	world.ground_spawned.connect(observe)
	_record(items.drop(0) and publications == [[0, 12000]], "Drop publishes an intact oversized stack from the bag")
	world.ground_spawned.disconnect(observe)
	var coins := world.pick(Vector2i.ZERO).primary as GroundItem
	if not _record(coins and coins.contents.quantity_at(0) == 12000, "The original pile retains all oversized coins"):
		world.shutdown()
		return
	var last_result: Array[Target.Result] = []
	actor.resolved.connect(func(_target: Target, _action: StringName, result: Target.Result) -> void:
		last_result.assign([result]))
	slots = _full_bag(items.bag.capacity, 9999)
	items.bag.restore(slots)
	actor.interact(coins, &"Take")
	world.advance(STEP)
	_record(last_result.size() == 1 and not last_result[0].success and last_result[0].message == "Inventory full"
		and coins.contents.quantity_at(0) == 12000 and items.bag.snapshot() == slots,
		"A full inventory rejects Take and preserves the entire pile")
	slots[0][1] = 9998
	items.bag.restore(slots)
	actor.interact(coins, &"Take")
	world.advance(STEP)
	_record(last_result.size() == 1 and last_result[0].success and items.bag.quantity_at(0) == 9999
		and last_result[0].message == "Took coins × 1 · 11999 left\nInventory full"
		and coins.contents.quantity_at(0) == 11999 and world.pick(Vector2i.ZERO).primary == coins,
		"Partial Take fills a compatible stack and retains the rest at the same ground slot")
	slots.fill(null)
	items.bag.restore(slots)
	actor.interact(coins, &"Take")
	world.advance(STEP)
	_record(items.bag.quantity_at(0) == 9999 and items.bag.quantity_at(1) == 2000
		and not world.pick(Vector2i.ZERO).primary,
		"Retry with space recovers the remainder under normal stacking limits")
	world.shutdown()


func _failed_drop() -> void:
	var wall := {Vector2i.ZERO: [Vector2i.RIGHT]}
	var first := _loose(Vector2i.ZERO, &"rope", 1)
	var world := World.new({}, {}, wall, [first], Rect2i(0, 0, 3, 1))
	var actor := world.add_actor(Vector2i.ZERO)
	var items := Session.new(actor)
	items.bag.add(&"coins", 7)
	var bag_events := []
	var spawn_events := []
	items.bag.changed.connect(func() -> void: bag_events.append(true))
	world.ground_spawned.connect(func(target: GroundItem) -> void: spawn_events.append(target.cell))
	_record(not items.drop(-1) and not items.drop(1) and not items.drop(0)
		and bag_events.is_empty() and spawn_events.is_empty()
		and items.bag.quantity_at(0) == 7 and world.pick(Vector2i.ZERO).primary == first
		and not world.pick(Vector2i.RIGHT).primary,
		"Empty and invalid slots or no reachable ground space cannot lose items or drop through a wall")
	world.remove_target(first)
	_record(items.drop(0) and bag_events.size() == 1
		and spawn_events == [Vector3i.ZERO] and items.bag.used() == 0
		and (world.pick(Vector2i.ZERO).primary as GroundItem).contents.quantity_at(0) == 7,
		"Retry succeeds on a free ground slot underneath the actor")
	world.shutdown()


func _weighted_placement() -> void:
	# All slots in the centered 7×7 square are occupied except its far corner.
	# The only other free slot is four moves west, shorter than three diagonals.
	var corner := Vector2i(3, 3)
	var west := Vector2i(-4, 0)
	var occupied: Array[Target] = []
	var blocks := {}
	for x in range(-4, 4):
		for z in range(-3, 4):
			var tile := Vector2i(x, z)
			if tile == corner or tile == west:
				continue
			if x == -4:
				blocks[tile] = true
			else:
				occupied.append(_loose(tile, &"rope", 1))
	var world := World.new(blocks, {}, {}, occupied, Rect2i(-4, -3, 8, 7))
	var blocker := world.add_actor(west)
	var origin_item := world.pick(Vector2i.ZERO).primary
	var dropped := world.spawn_loot(world.surface.at(Vector2i.ZERO), [[&"coins", 7], [&"rope", 1]])
	_record(blocker and dropped and dropped.tile == west and world.pick(west).primary == dropped
		and world.pick(Vector2i.ZERO).primary == origin_item and not world.pick(corner).primary,
		"Occupied ground favors four cardinal moves over three diagonals, ignoring actor occupancy")
	world.shutdown()


func _bag_access() -> void:
	var world := World.new({}, {}, {}, [], Rect2i(0, 0, 3, 1))
	var actor := world.add_actor(Vector2i.ZERO)
	var items := Session.new(actor)
	var location := actor.location
	_record(not world.spawn_loot(location, []) and not world.spawn_loot(location, [[&"bogus", 1]])
		and not world.spawn_loot(location, [[&"coins", 0]]) and not world.pick(location.tile).primary,
		"Invalid or empty loot sources leave the available ground slot empty")
	var bag := world.spawn_loot(location, [[&"coins", 5], [&"rope", 1]])
	if not _record(bag and bag.primary_action() == &"Open" and bag.contents.used() == 2,
			"One bag represents both loose stacks with separate storage"):
		world.shutdown()
		return
	var storage := bag.contents
	actor.interact(bag, &"Open")
	world.advance(STEP)
	_record(items.container == bag and world.pick(location.tile).ground,
		"Only successful Open grants container access and the occupied slot remains walkable")
	items.bag.restore(_full_bag(items.bag.capacity, 9998))
	_record(items.take_all() == 1 and storage.quantity_at(0) == 4 and storage.quantity_at(1) == 1
		and items.container == bag and world.has_target(bag),
		"Take All moves what fits and keeps both remaining stacks accessible")
	actor.move_to(Vector2i.RIGHT)
	_record(items.transfer(storage, 0, items.bag) == 0 and not items.container and world.has_target(bag),
		"Walking away revokes access and a stale transfer cannot touch the loot bag")
	_arrive_sim(world, actor, Vector2i.RIGHT)
	var empty := items.bag.snapshot()
	empty.fill(null)
	items.bag.restore(empty)
	actor.interact(bag, &"Open")
	_record(_arrive_sim(world, actor, location.tile) and items.container == bag
		and items.take_all() == 5 and not items.container and not world.has_target(bag)
		and items.bag.item_at(0) == &"coins" and items.bag.quantity_at(0) == 4
		and items.bag.item_at(1) == &"rope" and items.bag.quantity_at(1) == 1,
		"Reopen and take the remainder from both stacks, removing the empty bag and its access")
	world.shutdown()


func _save_and_unload() -> void:
	var rope := _game.yard.targets_by_id.get(ROPE_ID) as GroundItem
	var door := _game.yard.targets_by_id.get(&"house_door") as Door
	var legacy := _game.manager.snapshot()
	legacy.version = 2
	legacy.erase("stats")
	legacy.erase("stash")
	legacy.erase("run_id")
	legacy.erase("routes")
	legacy.erase("pools")
	legacy.erase("combat")
	_record(_game.manager.restore(legacy, true).is_empty() and _game.yard.targets_by_id.get(ROPE_ID) == rope,
		"A version 2 checkpoint without ground changes still validates without applying it")
	if not _record(YardFixture.open_yard_chest(_game) and _game.items.take_all() == 101
			and YardFixture.resolve(_game, door, &"Unlock"), "Collect both keys and unlock the real house"):
		return
	var ready_bag := _game.items.bag.snapshot()
	const ROPE_SLOT := 2
	if not _record(rope and _game.actor.interact(rope, &"Take") and await _wait_at(ROPE_TILE)
			and _game.items.bag.item_at(ROPE_SLOT) == &"rope" and not _game.yard.targets_by_id.has(ROPE_ID),
			"Take the authored house rope and leave a persisted removal"):
		return
	if not _record(_game.actor.move_to(Vector2i(-4, 2)) and await _wait_at(Vector2i(-4, 2))
			and _game.items.drop(ROPE_SLOT), "Place the rope in a different ground slot"):
		return
	var drop_tile := _game.walk.tile
	var cell := Vector3i(drop_tile.x, drop_tile.y, 0)
	var retired_target: WeakRef = weakref(_game.world.pick(drop_tile).primary)
	var retired_view: WeakRef = weakref(_game.yard.ground_items[cell])
	rope = null
	for tile in [Vector2i(30, 9), Vector2i(46, 9), Vector2i(61, 9), Vector2i(75, 9)]:
		if not _record(await _walk_to_loaded(tile), "Walk the streamed road to %s" % tile):
			return
	for i in 600:
		if not _game.ground.regions.has(YARD_REGION):
			break
		await process_frame
	await process_frame
	_record(not _game.ground.regions.has(YARD_REGION) and not _game.yard.ground_items.has(cell)
		and not retired_target.get_ref() and not retired_view.get_ref() and _game.items.bag.snapshot() == ready_bag,
		"Region retirement releases the ground target and view while the rope remains outside inventory")
	var expected := _game.manager.snapshot()
	if not _record(_game.saves.commit(_game.manager).is_empty(), "Commit the checkpoint while the drop's region is unloaded"):
		return
	await _unmount()
	_mount("journey")
	if not _record(_game.manager.snapshot() == expected and not _game.ground.regions.has(YARD_REGION)
			and _game.items.bag.snapshot() == ready_bag, "A fresh main scene restores the checkpoint without the distant region"):
		return
	var scope := [YARD, &""]
	var ground_id: StringName = expected.location[2]
	var drop_id := [ground_id, drop_tile]
	var invalid := expected.duplicate(true)
	invalid.changes[scope][drop_id] = [[&"bogus", 1]]
	_reject(invalid, expected, "Unknown saved item")
	invalid = expected.duplicate(true)
	invalid.changes[scope][[&"missing_surface", drop_tile]] = [[&"rope", 1]]
	_reject(invalid, expected, "Unknown saved drop floor")
	invalid = expected.duplicate(true)
	invalid.changes[scope][[ground_id, Vector2i(0, -6)]] = [[&"rope", 1]]
	_reject(invalid, expected, "Drop on an authored blocker")
	invalid = expected.duplicate(true)
	invalid.changes[scope].erase(ROPE_ID)
	invalid.changes[scope][[ground_id, ROPE_TILE]] = [[&"rope", 1]]
	_reject(invalid, expected, "Drop sharing an authored rope slot")
	_record(_game.manager.restore(expected).is_empty() and _game.manager.snapshot() == expected,
		"Restoring after rejected checkpoints still restores the last valid world exactly")
	for tile in [Vector2i(64, 9), Vector2i(46, 9), Vector2i(30, 9), drop_tile]:
		if not _record(await _walk_to_loaded(tile), "Walk back across the streamed road to %s" % tile):
			return
	var drop := _game.world.pick(drop_tile).primary as GroundItem
	if not _record(drop and drop.contents.quantity_at(0) == 1 and _game.yard.ground_items.size() == 1
			and not _game.yard.targets_by_id.has(ROPE_ID) and _game.items.bag.snapshot() == ready_bag,
			"Returning recreates one dropped rope and leaves the authored rope absent"):
		return
	_game.actor.interact(drop, &"Take")
	await _wait_at(drop_tile)
	_record(not _game.yard.ground_items.has(cell) and _game.items.bag.item_at(ROPE_SLOT) == &"rope"
		and _game.items.bag.quantity_at(ROPE_SLOT) == 1, "The restored rope is collectible exactly once")


func _reject(data: Dictionary, expected: Dictionary, description: String) -> void:
	var scene := _game.yard
	_record(not _game.manager.restore(data).is_empty() and _game.yard == scene
		and _game.manager.snapshot() == expected, "%s cannot replace the live checkpoint" % description)


func _overlapping_floors() -> void:
	var data := _game.manager.snapshot()
	data.location[3] = BRIDGE_TILE
	if not _record(_game.manager.restore(data).is_empty(), "Restore a player on the road under the bridge"):
		return
	var world := _game.world
	var ground := world.surface.at(BRIDGE_TILE)
	var deck := world.surfaces.get_surface(BRIDGE_ID).at(BRIDGE_TILE)
	var below := world.spawn_loot(ground, [[&"coins", 9]])
	var above := world.spawn_loot(deck, [[&"rope", 1]])
	if not _record(below and above and below.cell.z == 0 and above.cell.z > 0
			and world.pick_at(ground).primary == below and world.pick_at(deck).primary == above
			and _game.yard.ground_items[below.cell].position.y < _game.yard.ground_items[above.cell].position.y,
			"Equal X/Z addresses on road and bridge pick different targets at different heights"):
		return
	var extra := world.spawn_loot(deck, [[&"coins", 12]])
	_record(extra and extra.cell.z == above.cell.z and extra.tile != BRIDGE_TILE,
		"A second bridge drop stays on the bridge rather than claiming the matching road slot")
	_record(not _game.actor.in_reach(above, &"Open") and _game.actor.interact(above, &"Open")
		and not _game.items.container, "Standing underneath a bag cannot open it before walking up a ramp")
	_record(await _wait_at(BRIDGE_TILE, above.layer) and _game.items.container == above
		and _game.items.take_all() == 1 and below.contents.quantity_at(0) == 9
		and world.pick_at(ground).primary == below, "Taking the deck contents preserves ground contents and access")
	var saved := _game.manager.snapshot()
	_record(_game.manager.restore(saved).is_empty() and _game.manager.snapshot() == saved
		and _game.world.pick(BRIDGE_TILE).primary and not _game.world.pick_at(
			_game.world.surfaces.get_surface(BRIDGE_ID).at(BRIDGE_TILE)).primary,
		"Restoring at the bridge keeps the road drop and does not recreate the emptied deck bag")


func _vault_instances() -> void:
	if not _record(_place_surface(Vector2i(40, 8)) and await _passage(WEST, &"Enter", WEST),
			"Enter the west instance through its paired stairs"):
		return
	var tile := _game.actor.location.tile
	var west := _game.world.spawn_loot(_game.actor.location, [[&"coins", 17]])
	if not _record(west and west.tile == tile and await _passage(&"stairs", &"Exit"),
			"Leave a west-instance bag at its landing tile"):
		return
	if not _record(_place_surface(Vector2i(71, 8)) and await _passage(EAST, &"Enter", EAST)
			and _game.actor.location.tile == tile and not _game.world.pick(tile).primary,
			"The east instance has an independent slot at the same vault location"):
		return
	var east := _game.world.spawn_loot(_game.actor.location, [[&"rope", 1]])
	if not _record(east and east.tile == tile and await _passage(&"stairs", &"Exit")
			and _place_surface(Vector2i(40, 8)) and await _passage(WEST, &"Enter", WEST),
			"Place different east-instance contents and re-enter west"):
		return
	var seen := _game.world.pick(tile).primary as GroundItem
	var saved := _game.manager.snapshot()
	var address: Array = [_game.actor.location.surface.surface_id, tile]
	var records: Dictionary = saved.changes
	_record(seen and seen.contents.item_at(0) == &"coins" and seen.contents.quantity_at(0) == 17
		and records[[&"watch_vault", EAST]][address][0] == [&"rope", 1],
		"The live west bag and saved east bag keep separate contents")


func _place_surface(tile: Vector2i) -> bool:
	var data := _game.manager.snapshot()
	data.location[3] = tile
	return _game.manager.restore(data).is_empty()


func _passage(id: StringName, action: StringName, instance: StringName = &"") -> bool:
	var target: Target = _game.yard.targets_by_id.get(id)
	if not target or not _game.actor.interact(target, action):
		return false
	for i in 1000:
		var surface := _game.actor.location.surface
		if (instance.is_empty() and surface.map_id == YARD) or surface.instance_id == instance:
			return true
		await physics_frame
	return false


func _loose(tile: Vector2i, item: StringName, count: int) -> GroundItem:
	return GroundItem.new(GroundItem.Entry.new(&"ground", tile, [[item, count]]), 0)


func _full_bag(capacity: int, coins: int) -> Array:
	var slots := []
	slots.append([&"coins", coins])
	for i in range(1, capacity):
		slots.append([&"rope", 1])
	return slots


func _arrive_sim(world: World, actor: Actor, tile: Vector2i) -> bool:
	for i in 300:
		world.advance(STEP)
		if not actor.walk.is_moving():
			return actor.walk.tile == tile
	return false


func _walk_to_loaded(tile: Vector2i) -> bool:
	for i in 600:
		if _game.world.grid.is_loaded(tile):
			return _game.actor.move_to(tile) and await _wait_at(tile)
		await process_frame
	return false


func _wait_at(tile: Vector2i, layer := 0) -> bool:
	await physics_frame
	for i in 1000:
		if not _game.walk.is_moving():
			await process_frame
			return _game.walk.tile == tile and _game.walk.layer == layer
		await physics_frame
	return false


func _mount(case_name: String) -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join(case_name + ".cfg")
	_game.saves.directory = _folder.path_join(case_name)
	root.add_child(_game)


func _unmount() -> void:
	if _game:
		_game.queue_free()
		_game = null
		await process_frame
		await process_frame
	paused = false


func _clean() -> void:
	var journey := _folder.path_join("journey")
	if DirAccess.dir_exists_absolute(journey):
		for file in DirAccess.get_files_at(journey):
			DirAccess.remove_absolute(journey.path_join(file))
		DirAccess.remove_absolute(journey)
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
