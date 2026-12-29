extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- world_changes.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")
const Definition := preload("res://game/world/map_definition.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const Placement := preload("res://game/world/map_placement.gd")
const WorldSimulation := preload("res://game/world/world_simulation.gd")
const WorldChanges := preload("res://game/world/world_changes.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const YARD_LAYOUT := preload("res://tests/fixtures/test_yard_layout.tres")
const FORK_LAYOUT := preload("res://tests/fixtures/toll_fork.tres")
const YARD := &"test_yard"
const FORK := &"toll_fork"
const COINS := &"coins"
const STONE := &"stone_door"
const EDGE := &"house_door"
const ROAD_BOX := &"road_box"
const TOLL_BOX := &"toll_box"

var _game: Game
var _settings_path: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://den-of-evil-world-changes-%d.cfg" % OS.get_process_id()
	await _round_trip()
	await _deposit_during_reload()
	await _toll_fork_removal()
	_check_removed_doors()
	_check_instance_scopes()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	print("World changes tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _round_trip() -> void:
	_mount()
	await _check_round_trip()
	await _unmount()


func _check_round_trip() -> void:
	var manager := _game.manager
	var old_world := _game.world
	var old_location := _game.actor.location
	var old_map := _game.yard
	var chest := old_map.chest
	var stone := old_map.targets_by_id[STONE] as Door
	var edge := old_map.targets_by_id[EDGE] as Door
	var bag := _game.items.bag
	if not _record(YardFixture.open_yard_chest(_game) and _game.items.take_all() == 101
			and bag.quantity_at(0) == 100 and bag.has_item(YardFixture.HOUSE_KEY),
			"The player unlocks the chest and takes its 100 starting coins and house key"):
		return
	var closed := YardFixture.resolve(_game, chest, &"Close")
	var relocked := YardFixture.resolve(_game, chest, &"Lock")
	var house_changed := YardFixture.resolve(_game, edge, &"Unlock") and YardFixture.resolve(_game, edge, &"Lock")
	stone.perform(&"Close")
	stone.locked = true
	if not _record(closed and relocked and house_changed and chest.locked and stone.locked and edge.locked,
			"Three live lock changes succeed"):
		return
	_record(not manager.replace_map(YARD, &"absent").is_empty() and _game.world == old_world
		and _game.yard == old_map and chest.contents.used() == 0 and chest.locked
		and stone.locked and edge.locked and bag.quantity_at(0) == 100,
		"A rejected visit leaves the changed current world and player bag intact")
	var old_refs: Array[WeakRef] = [weakref(old_map), weakref(old_world), weakref(chest),
		weakref(chest.contents), weakref(stone), weakref(edge)]
	if not _record(manager.replace_map(FORK).is_empty() and _game.yard.definition.map_id == FORK,
			"The yard unloads when the player visits Toll Fork"):
		return
	var roadside := _game.yard.targets_by_id[ROAD_BOX] as Chest
	var toll := _game.yard.targets_by_id[TOLL_BOX] as Chest
	_record(roadside.contents.quantity_at(0) == 17 and toll.contents.quantity_at(0) == 43,
		"Unchanged chests in the other map use their authored contents")
	# The removed tree is still queued for deletion during this frame.
	chest.contents.add(COINS, 234)
	stone.locked = false
	edge.perform_for(&"Unlock", bag)
	old_map = null
	old_world = null
	chest = null
	stone = null
	edge = null
	await _next_frames()
	_record(_released(old_refs), "The departing map, simulation, targets and inventory can be freed")
	if not _record(manager.replace_map(YARD).is_empty()
			and _game.actor.location.surface.instance_id != old_location.surface.instance_id,
			"The same surface returns in a newly loaded instance"):
		return
	chest = _game.yard.chest
	stone = _game.yard.targets_by_id[STONE] as Door
	edge = _game.yard.targets_by_id[EDGE] as Door
	_record(chest.locked and chest.contents.used() == 0 and not chest.is_open and chest.progress == 0.0
		and _game.items.bag == bag and bag.quantity_at(0) == 100 and not _game.items.container,
		"The rebuilt chest is locked and empty, with the same bag and no open access")
	_record(stone.locked and edge.locked and not stone.is_open and not edge.is_open,
		"Both door locks survive and ignore writes to the retired objects")
	_game.actor.move_to(Vector2i(-4, 4))
	_record(_advance_until(func() -> bool: return not _game.walk.is_moving())
		and _game.actor.location.tile == Vector2i(-2, 4) and _game._notice == "Door locked · Use house key",
		"The restored house lock stops the approach outside at (-2, 4)")
	_game.actor.interact(chest, &"Examine")
	_record(_advance_until(func() -> bool: return not _game.walk.is_moving())
		and _game.actor.location.tile == Vector2i(1, -2) and _game._notice == "Door locked",
		"The restored stone lock stops the chest approach outside at (1, -2)")
	stone.locked = false
	_record(YardFixture.open_yard_chest(_game) and _game.items.take_all() == 0 and bag.quantity_at(0) == 100,
		"Unlocking allows reopening, with no second payout from the empty chest")
	if not _record(YardFixture.resolve(_game, edge, &"Unlock") and edge.perform(&"Open").success and edge.swinging(),
			"The edge door can open and begin swinging before departure"):
		return
	if not _record(manager.replace_map(YARD).is_empty(), "A direct reload of the yard succeeds"):
		return
	var restored := _game.yard.targets_by_id[EDGE] as Door
	var panel_tile := restored.tile + Vector2i(-restored.facing.y, restored.facing.x)
	_record(restored.is_open and not restored.locked and not restored.swinging()
		and _game.world.grid.connected(restored.tile, restored.tile + restored.facing)
		and not _game.world.grid.connected(restored.tile, panel_tile),
		"The open edge door restores the doorway and navigation around the leaf")
	var animation := _door_animation(restored)
	_record(animation and is_equal_approx(animation.current_animation_position, animation.current_animation_length),
		"The restored door view starts at the end of its opening animation")
	_record(not _game.yard.chest.is_open and not _game.yard.chest.locked and not _game.items.container,
		"Reload discards the lid animation and chest access while retaining the unlocked state")


func _deposit_during_reload() -> void:
	_mount()
	_check_deposit_during_reload()
	await _unmount()


func _check_deposit_during_reload() -> void:
	var chest := _game.yard.chest
	var bag := _game.items.bag
	var definition := chest.contents.definition_at(0)
	if not _record(YardFixture.open_yard_chest(_game) and _game.items.take_all() == 101
			and bag.item_at(0) == COINS and bag.quantity_at(0) == 100 and bag.has_item(YardFixture.HOUSE_KEY),
			"The player can move the chest stack to the bag before a deposit"):
		return
	var errors: Array[String] = []
	bag.changed.connect(func() -> void:
		errors.append(_game.manager.replace_map(YARD)), CONNECT_ONE_SHOT)
	var moved := _game.items.transfer(bag, 0, chest.contents, 7)
	_record(moved == 100 and errors == [""] and bag.used() == 2 and bag.quantity_at(0) == 0
		and bag.has_item(YardFixture.CHEST_KEY) and bag.has_item(YardFixture.HOUSE_KEY) and _game.yard.chest != chest
		and _game.yard.chest.contents.used() == 1 and _game.yard.chest.contents.quantity_at(7) == 100,
		"A bag listener reloading mid-notification sees the complete deposit in its exact slot")
	var original_limit := definition.stack_limit
	definition.stack_limit = 50
	var added := _game.yard.chest.contents.add(COINS, 7)
	var slots := _game.yard.chest.contents.snapshot()
	var error := _game.manager.replace_map(YARD)
	definition.stack_limit = original_limit
	var restored := _game.yard.chest.contents
	_record(added == 7 and error.is_empty() and restored.snapshot() == slots and restored.item_at(0) == COINS
		and restored.quantity_at(0) == 7 and restored.quantity_at(7) == 100 and bag.used() == 2
		and bag.quantity_at(0) == 0 and bag.has_item(YardFixture.CHEST_KEY) and bag.has_item(YardFixture.HOUSE_KEY),
		"Reload retains sparse slots and a stack above the lowered limit without duplicating coins")


func _toll_fork_removal() -> void:
	_mount()
	if _record(_game.manager.replace_map(FORK).is_empty(), "Toll Fork loads with its two authored chests"):
		var roadside := _game.yard.targets_by_id[ROAD_BOX] as Chest
		var cell := roadside.tile
		_game.world.remove_target(roadside)
		_record(not _game.yard.chest and _game.yard.targets_by_id.has(TOLL_BOX),
			"Removing one of two chests leaves the single-chest convenience reference empty")
		if _record(_game.manager.replace_map(FORK).is_empty(), "Toll Fork reloads after the removal"):
			var pick := _game.world.pick(cell)
			var remaining := _game.yard.targets_by_id[TOLL_BOX] as Chest
			_record(not _game.yard.chest and _game.yard.targets.size() == 1
				and not _game.yard.targets_by_id.has(ROAD_BOX) and remaining.contents.quantity_at(0) == 43,
				"Reload neither restores the removed chest nor promotes the untouched one")
			_record(pick.ground and not pick.primary and pick.targets.is_empty() and not _game.world.has_target(roadside),
				"The removed chest no longer blocks its tile or appears in picks")
	await _unmount()


func _check_removed_doors() -> void:
	var layout := YARD_LAYOUT.duplicate_deep() as Definition
	var changes := WorldChanges.new()
	var entrance: Placement
	for placement in layout.placements:
		if placement.id == layout.spawn_id:
			entrance = placement
			break
	if not _record(entrance != null, "The fixture uses the authored entrance ID"):
		return
	entrance.tile = Vector2i(-3, 4)
	var yard := MapInstance.new(layout, &"first", &"", changes)
	if not _record(yard.load_error.is_empty(), "An authored edge doorway is a legal entrance"):
		yard.free()
		return
	var world := _simulate(yard)
	for target in yard.targets_by_id.values():
		world.remove_target(target)
	world.shutdown()
	yard.free()
	yard = MapInstance.new(layout, &"return", &"", changes)
	if _record(yard.load_error.is_empty(), "Removing an edge door leaves its authored entrance legal on reload"):
		world = _simulate(yard)
		var arrival := yard.entrance_location(entrance.id)
		_record(yard.startup_error(world.grid).is_empty() and world.add_actor_at(arrival) != null,
			"The player can spawn at the former edge door")
		var remaining := yard.targets_by_id
		_record(remaining.size() == 2 and remaining.has(&"east_vault") and remaining.has(&"west_vault") and not yard.chest
			and not yard.targets_by_id[&"east_vault"].removable
			and not yard.targets_by_id[&"west_vault"].removable,
			"Every original door and chest stays removed while both fixed stairs remain")
		_record(world.grid.connected(Vector2i(-3, 4), Vector2i(-2, 4))
			and world.grid.connected(Vector2i(1, -3), Vector2i(1, -2))
			and world.grid.connected(Vector2i(1, -3), Vector2i(1, -4)),
			"Removing doors preserves both traversable openings when rebuilding")
		world.shutdown()
	yard.free()
	for blocked in [Vector2i(1, -3), Vector2i(0, -6)]:
		entrance.tile = blocked
		var invalid := MapInstance.new(layout, &"invalid", &"", changes)
		_record(invalid.load_error.contains("blocked"),
			"Removing an object does not permit an invalid authored entrance at %s" % blocked)
		invalid.free()


func _check_instance_scopes() -> void:
	var layout := FORK_LAYOUT.duplicate_deep() as Definition
	var changes := WorldChanges.new()
	var surface := MapInstance.new(layout, &"surface", &"", changes)
	var roadside := surface.targets_by_id[ROAD_BOX] as Chest
	roadside.contents.transfer_to(0, roadside.contents, 4)
	roadside.locked = true
	surface.free()
	layout.kind = Definition.Kind.DUNGEON
	var first := MapInstance.new(layout, &"first", &"", changes)
	var second := MapInstance.new(layout, &"second", &"", changes)
	var first_chest := first.targets_by_id[ROAD_BOX] as Chest
	var second_chest := second.targets_by_id[ROAD_BOX] as Chest
	_record(first_chest.contents.quantity_at(0) == 17 and not first_chest.locked,
		"The same placement ID in a dungeon does not inherit changes from the surface")
	first_chest.contents.transfer_to(0, first_chest.contents, 6)
	first_chest.locked = true
	_record(second_chest.contents.quantity_at(0) == 17 and not second_chest.locked,
		"Mutating one live dungeon instance leaves the other instance untouched")
	first.free()
	second.free()
	layout.placements.reverse()
	first = MapInstance.new(layout, &"first", &"", changes)
	second = MapInstance.new(layout, &"second", &"", changes)
	first_chest = first.targets_by_id[ROAD_BOX] as Chest
	second_chest = second.targets_by_id[ROAD_BOX] as Chest
	_record(first_chest.contents.quantity_at(6) == 17 and first_chest.locked
		and second_chest.contents.quantity_at(0) == 17 and not second_chest.locked,
		"Only the same dungeon instance and placement ID restore state after reordering")
	first.free()
	second.free()
	layout.kind = Definition.Kind.SURFACE
	surface = MapInstance.new(layout, &"return", &"", changes)
	roadside = surface.targets_by_id[ROAD_BOX] as Chest
	_record(roadside.contents.quantity_at(4) == 17 and roadside.locked,
		"A fresh surface visit still restores the original placement after reordering")
	surface.free()


func _door_animation(door: Door) -> AnimationPlayer:
	for child in _game.yard.find_children("*", "Node3D", true, false):
		if child is DoorView and child.target == door:
			return child.model.get_node("AnimationPlayer") as AnimationPlayer
	return null


func _simulate(map: MapInstance) -> WorldSimulation:
	return map.create_simulation()


func _advance_until(ready: Callable) -> bool:
	for tick in 240:
		_game.manager.advance(1.0 / 60.0)
		if ready.call():
			return true
	return false


func _released(objects: Array[WeakRef]) -> bool:
	for object in objects:
		if object.get_ref() != null:
			return false
	return true


func _mount() -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _settings_path
	root.add_child(_game)
	current_scene = _game


func _unmount() -> void:
	current_scene = null
	_game.queue_free()
	await _next_frames()
	_game = null


func _next_frames() -> void:
	for frame in 3:
		await process_frame


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
