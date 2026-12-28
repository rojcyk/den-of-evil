extends SceneTree
## Run with Godot --headless --path . --script res://tests/inventory_test.gd.

const Inventory := preload("res://game/items/inventory.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
const Session := preload("res://game/items/item_session.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Chest := preload("res://game/world/chest.gd")
const World := preload("res://game/world/world_simulation.gd")
const Actor := preload("res://game/world/interaction_controller.gd")

const CELL := Vector2i(0, -2)
const FRONT := Vector2i(0, -1)
const SIDE := Vector2i(1, -2)
const STEP := 1.0 / 60.0

var _passed := 0
var _failed := 0
var _items: Dictionary[StringName, ItemDefinition] = {}


func _initialize() -> void:
	for id: StringName in [&"token", &"relic"]:
		var definition := ItemDefinition.new()
		definition.id = id
		definition.stack_limit = 3 if id == &"token" else 1
		_items[id] = definition
	_check_shared_definitions()
	_check_stack_capacity()
	_check_slot_transfers()
	_check_take_all()
	_check_chest_access()
	_check_canceled_open()
	_check_chest_lock()
	print("Inventory rules tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_shared_definitions() -> void:
	var bag := Inventory.new(2)
	var chest := Inventory.new(2)
	var added := bag.add(&"coins", 10000)
	chest.add(&"coins", 100)
	var coins := bag.definition_at(0)
	_record(coins != null and coins == bag.definition_at(1) and coins == chest.definition_at(0)
		and coins.id == &"coins" and coins.name == "Coins" and coins.description == "Gold coins stamped with a star."
		and coins.icon != null and coins.stack_limit == 9999,
		"Inventories share the same typed coin definition, with its stable ID, tooltip, icon and stack limit")
	_record(added == 10000 and _quantities(bag) == [9999, 1] and _quantities(chest) == [100, 0]
		and chest.definition_at(1) == null and chest.definition_at(-1) == null,
		"Shared definitions keep quantities independent and empty or invalid slots have no definition")


func _check_stack_capacity() -> void:
	var bag := Inventory.new(3, _items)
	_record(bag.capacity == 3 and bag.used() == 0 and bag.quantity_at(-1) == 0
		and bag.item_at(3) == &"", "Storage begins as an empty fixed number of slots")
	var first := bag.add(&"token", 2)
	var added := bag.add(&"token", 8)
	_record(first == 2 and added == 7 and _quantities(bag) == [3, 3, 3] and bag.used() == 3,
		"Adding items tops up stacks first and reports only the units that fit")
	var reordered := Inventory.new(3, _items)
	reordered.add(&"token", 2)
	reordered.transfer_to(0, reordered, 2)
	_record(reordered.add(&"token", 2) == 2 and _quantities(reordered) == [1, 0, 3],
		"Automatic placement merges with a later matching stack before filling earlier empty slots")
	var relics := Inventory.new(3, _items)
	_record(relics.add(&"relic", 4) == 3 and _quantities(relics) == [1, 1, 1],
		"An item with a stack limit of one occupies one slot per copy")
	var writes := [0]
	bag.changed.connect(func() -> void: writes[0] += 1)
	_record(bag.add(&"token", 1) == 0 and bag.add(&"token", -4) == 0
		and bag.add(&"unknown", 1) == 0 and writes[0] == 0 and _quantities(bag) == [3, 3, 3],
		"Full storage, invalid quantities and unknown IDs make no changes")


func _check_slot_transfers() -> void:
	var source := Inventory.new(2, _items)
	var dest := Inventory.new(3, _items)
	source.add(&"token", 3)
	dest.add(&"token", 2)
	dest.add(&"relic", 1)
	var source_observations: Array = []
	var destination_observations: Array = []
	# Capture both sides during the notification to detect a transient duplicate.
	var source_listener := _observe_transfer.bind(source_observations, source, dest)
	var destination_listener := _observe_transfer.bind(destination_observations, source, dest)
	source.changed.connect(source_listener)
	dest.changed.connect(destination_listener)
	_record(source.transfer_to(0, dest, 0) == 1 and _quantities(source) == [2, 0]
		and _quantities(dest) == [3, 1, 0], "A specified slot partially merges and conserves the remainder")
	_record(source_observations == [5] and destination_observations == [5],
		"A successful transfer emits once per storage with quantities already conserved")
	var blocked := source.transfer_to(0, dest, 0) == 0 and source.transfer_to(0, dest, 1) == 0
	blocked = source.transfer_to(0, dest, 3) == 0 and source.transfer_to(0, dest, -2) == 0 and blocked
	blocked = source.transfer_to(-1, dest, 2) == 0 and source.transfer_to(0, null) == 0 and blocked
	_record(blocked and _quantities(source) == [2, 0] and _quantities(dest) == [3, 1, 0]
		and source_observations == [5] and destination_observations == [5],
		"Wrong item, full slot and invalid source or target leave both inventories untouched")
	_record(source.transfer_to(0, source, 0) == 0 and source.transfer_to(0, source) == 0
		and source.transfer_to(0, source, 1) == 2 and source.item_at(1) == &"token"
		and _quantities(source) == [0, 2] and source_observations == [5, 5],
		"Moving within storage rearranges into the requested slot and rejects self-drops")
	var missing := Inventory.new(1, {})
	_record(source.transfer_to(1, missing) == 0 and source.quantity_at(1) == 2 and missing.used() == 0,
		"Storage with an unknown item definition cannot accept its stack")
	source.changed.disconnect(source_listener)
	dest.changed.disconnect(destination_listener)


func _observe_transfer(observations: Array, source: Inventory, dest: Inventory) -> void:
	var total := 0
	for storage: Inventory in [source, dest]:
		for i in storage.capacity:
			if storage.item_at(i) == &"token":
				total += storage.quantity_at(i)
	observations.append(total)


func _check_take_all() -> void:
	var source := Inventory.new(3, _items)
	var dest := Inventory.new(2, _items)
	source.add(&"token", 8)
	dest.add(&"token", 2)
	_record(source.transfer_all_to(dest) == 4 and _quantities(source) == [0, 2, 2]
		and _quantities(dest) == [3, 3], "Take All fills existing stacks and preserves what will not fit")
	_record(source.transfer_all_to(dest) == 0 and source.transfer_all_to(source) == 0
		and _quantities(source) == [0, 2, 2] and _quantities(dest) == [3, 3],
		"Repeated Take All while full cannot lose or duplicate any loot")
	var empty := Inventory.new(3, _items)
	_record(source.transfer_all_to(empty) == 4 and source.used() == 0 and empty.used() == 2
		and empty.quantity_at(0) + empty.quantity_at(1) == 4,
		"Take All can collect prior leftovers after space becomes available")


func _check_chest_access() -> void:
	var chest := Chest.new(CELL)
	chest.contents.add(&"coins", 100)
	var world := World.new({}, {}, {}, [chest])
	var actor := world.add_actor(SIDE)
	var items := Session.new(actor)
	var opens := [0]
	var listen := func() -> void:
		if items.chest:
			opens[0] += 1
	items.container_changed.connect(listen)
	actor.interact(chest, &"Examine")
	_finish(world, actor)
	_record(items.bag.capacity == 20 and actor.walk.tile == SIDE and not items.chest and items.take_all() == 0
		and chest.contents.quantity_at(0) == 100, "Examine works from the side without opening or exposing contents")
	actor.interact(chest, &"Open")
	_record(actor.walk.is_moving() and not items.chest and items.transfer(chest.contents, 0, items.bag) == 0,
		"Chest contents are unavailable while the actor approaches")
	_finish(world, actor)
	_record(actor.walk.tile == FRONT and items.chest == chest and opens[0] == 1 and chest.is_open,
		"Resolved Open authorizes the chest exactly once at its front approach")
	var unrelated := Chest.new(Vector2i(4, 4))
	unrelated.contents.add(&"coins", 50)
	_record(items.transfer(unrelated.contents, 0, items.bag) == 0 and unrelated.contents.quantity_at(0) == 50,
		"An active chest session cannot transfer another chest's stack")
	actor.move_to(SIDE)
	_record(items.take_all() == 0 and not items.chest and chest.contents.quantity_at(0) == 100,
		"Replacing the command invalidates access before the next simulation tick")
	_finish(world, actor)
	actor.interact(chest, &"Search")
	_finish(world, actor)
	_record(items.chest == chest and opens[0] == 2 and items.take_all() == 100
		and chest.contents.used() == 0 and items.bag.quantity_at(0) == 100,
		"Search from the front restores access and can loot the original stock")
	items.close()
	_finish(world, actor)
	_record(not items.chest and not chest.is_open
		and items.transfer(items.bag, 0, chest.contents) == 0 and items.bag.quantity_at(0) == 100,
		"Closing the chest invalidates transfers and keeps looted items in the bag")
	actor.interact(chest, &"Open")
	_finish(world, actor)
	world.remove_target(chest)
	_record(not world.has_target(chest) and not items.chest and items.take_all() == 0
		and items.transfer(items.bag, 0, chest.contents) == 0 and items.bag.quantity_at(0) == 100,
		"Removing an open chest blocks any stale command to deposit or take its contents")
	items.container_changed.disconnect(listen)


func _check_canceled_open() -> void:
	var chest := Chest.new(CELL)
	chest.contents.add(&"coins", 100)
	var world := World.new({}, {}, {}, [chest])
	var actor := world.add_actor(Vector2i(0, 4))
	var items := Session.new(actor)
	var opens := [0]
	actor.resolved.connect(func(target: Interactable, action: StringName, result: Interactable.Result) -> void:
		if target == chest and action == &"Open" and result.success:
			opens[0] += 1)
	actor.interact(chest, &"Open")
	for i in 6:
		world.advance(STEP)
	var mid_step := actor.walk.is_moving() and actor.walk.position != Vector2(actor.walk.tile)
	var redirect := Vector2i(2, 4)
	actor.move_to(redirect)
	for i in 200:
		world.advance(STEP)
	_record(mid_step and actor.walk.tile == redirect and not chest.is_open and not items.chest
		and chest.contents.quantity_at(0) == 100 and items.bag.used() == 0 and opens[0] == 0,
		"Redirect before arrival cancels the chest without opening or transferring anything")
	actor.interact(chest, &"Open")
	_finish(world, actor)
	_record(items.chest == chest and chest.is_open and opens[0] == 1 and actor.walk.tile == FRONT,
		"A new Open after interruption succeeds exactly once")


func _check_chest_lock() -> void:
	var chest := Chest.new(CELL)
	chest.contents.add(&"coins", 100)
	var world := World.new({}, {}, {}, [chest])
	var actor := world.add_actor(Vector2i(0, 4))
	var items := Session.new(actor)
	var grid := world.grid
	var outcomes: Array = []
	actor.resolved.connect(func(_target: Interactable, action: StringName, result: Interactable.Result) -> void:
		outcomes.append([action, result.success]))
	var opening := actor.interact(chest, &"Open")
	world.advance(STEP)
	var locked := chest.perform(&"Lock").success
	var unlocked := chest.perform(&"Unlock").success
	_finish(world, actor)
	_record(opening and locked and unlocked and outcomes == [[&"Open", false]]
		and not chest.is_open and not items.chest and chest.contents.quantity_at(0) == 100,
		"Lock and Unlock between ticks invalidate the queued Open permanently")

	outcomes.clear()
	actor.move_to(SIDE)
	_finish(world, actor)
	var examine := actor.interact(chest, &"Examine")
	locked = chest.perform(&"Lock").success
	unlocked = chest.perform(&"Unlock").success
	_finish(world, actor)
	_record(examine and locked and unlocked and outcomes == [[&"Examine", true]]
		and actor.walk.tile == SIDE and not items.chest,
		"Examine stays valid through a lock change and works from the side")

	actor.interact(chest, &"Lock")
	_finish(world, actor)
	_record(chest.locked and actor.walk.tile == FRONT and chest.primary_action() == &"Examine"
		and not grid.has_floor(CELL) and world.grid == grid,
		"Lock requires the front; it changes the default action without changing grid occupancy")
	_record(not actor.interact(chest, &"Open") and not actor.interact(chest, &"Search")
		and items.take_all() == 0 and not chest.is_open and items.bag.used() == 0
		and chest.contents.quantity_at(0) == 100 and world.grid == grid,
		"A locked chest refuses Open, Search and Take All without changing contents")
	actor.move_to(SIDE)
	_finish(world, actor)
	actor.interact(chest, &"Unlock")
	_finish(world, actor)
	_record(actor.walk.tile == FRONT and not chest.locked and not chest.is_open and not items.chest,
		"Unlock approaches the front and needs no key or automatic Open")
	actor.interact(chest, &"Open")
	_finish(world, actor)
	_record(chest.is_open and items.chest == chest and not chest.perform(&"Lock").success
		and not chest.locked and chest.contents.quantity_at(0) == 100 and world.grid == grid,
		"An explicit new Open succeeds once and an open chest cannot be locked")


func _finish(world: World, actor: Actor) -> void:
	for i in 240:
		world.advance(STEP)
		if not actor.walk.is_moving():
			break


func _quantities(inventory: Inventory) -> Array[int]:
	var out: Array[int] = []
	for i in inventory.capacity:
		out.append(inventory.quantity_at(i))
	return out


func _record(passed: bool, label: String) -> void:
	print(("PASS " if passed else "FAIL ") + label)
	if passed:
		_passed += 1
	else:
		_failed += 1
