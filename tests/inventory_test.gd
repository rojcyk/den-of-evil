extends SceneTree
## Run with Godot --headless --path . --script res://tests/inventory_test.gd.

const Inventory := preload("res://game/items/inventory.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
const Session := preload("res://game/items/item_session.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Chest := preload("res://game/world/chest.gd")
const StorageFixture := preload("res://tests/storage_fixture.gd")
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
	_check_lowered_stack_limit()
	_check_slot_transfers()
	_check_take_all()
	_check_external_storage()
	_check_chest_access()
	_check_removed_actor_chest_access()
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


func _check_lowered_stack_limit() -> void:
	var definition := ItemDefinition.new()
	definition.id = &"token"
	definition.stack_limit = 100
	var catalog: Dictionary[StringName, ItemDefinition] = {definition.id: definition}
	var full := Inventory.new(1, catalog)
	var drop_target := Inventory.new(1, catalog)
	var bag := Inventory.new(4, catalog)
	var source := Inventory.new(2, catalog)
	for storage: Inventory in [full, drop_target, bag]:
		storage.add(&"token", 100)
	source.add(&"token", 108)
	bag.definition_at(0).stack_limit = 10

	var rejected_changes := [0]
	var observe := func() -> void: rejected_changes[0] += 1
	full.changed.connect(observe)
	drop_target.changed.connect(observe)
	source.changed.connect(observe)
	var added := full.add(&"token", 1)
	_record(added == 0 and _quantities(full) == [100] and rejected_changes[0] == 0,
		"Adding to an oversized stack reports zero and preserves the stack without a signal")
	var dropped := source.transfer_to(1, drop_target, 0)
	_record(dropped == 0 and _quantities(drop_target) == [100] and _quantities(source) == [100, 8]
		and rejected_changes[0] == 0, "A drop onto an oversized stack preserves both sides without a signal")

	_record(bag.add(&"token", 3) == 3 and _quantities(bag) == [100, 3, 0, 0],
		"Adding items automatically skips an oversized stack and starts a new one")
	_record(source.transfer_to(1, bag) == 8 and _quantities(bag) == [100, 10, 1, 0]
		and _quantities(source) == [100, 0], "Automatic transfer skips an oversized stack and fills available room")
	_record(source.transfer_all_to(bag) == 19 and _quantities(bag) == [100, 10, 10, 10]
		and _quantities(source) == [81, 0], "Take All moves only what fits and preserves the oversized source remainder")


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
	var source_observations: Array = []
	var destination_observations: Array = []
	var observe := func(observations: Array) -> void:
		observations.append([_quantities(source), _quantities(dest)])
	var source_listener := observe.bind(source_observations)
	var destination_listener := observe.bind(destination_observations)
	source.changed.connect(source_listener)
	dest.changed.connect(destination_listener)

	_record(source.transfer_all_to(dest) == 4 and _quantities(source) == [0, 2, 2]
		and _quantities(dest) == [3, 3], "Take All fills existing stacks and preserves what will not fit")
	var expected := [[[0, 2, 2], [3, 3]]]
	_record(source_observations == expected and destination_observations == expected,
		"Take All notifies each inventory once with both final inventories already visible")

	source_observations.clear()
	destination_observations.clear()
	var empty := Inventory.new(3, _items)
	var empty_notifications := [0]
	empty.changed.connect(func() -> void: empty_notifications[0] += 1)
	var rejected := source.transfer_all_to(dest) == 0
	rejected = source.transfer_all_to(source) == 0 and rejected
	rejected = source.transfer_all_to(null) == 0 and rejected
	rejected = empty.transfer_all_to(source) == 0 and rejected
	_record(rejected and _quantities(source) == [0, 2, 2] and _quantities(dest) == [3, 3]
		and empty.used() == 0 and empty_notifications[0] == 0
		and source_observations.is_empty() and destination_observations.is_empty(),
		"Take All leaves both sides untouched and emits nothing when no items can move")
	source.changed.disconnect(source_listener)
	dest.changed.disconnect(destination_listener)

	_record(source.transfer_all_to(empty) == 4 and source.used() == 0 and empty.used() == 2
		and empty.quantity_at(0) + empty.quantity_at(1) == 4,
		"Take All can collect prior leftovers after space becomes available")


func _check_external_storage() -> void:
	var crate := StorageFixture.new(CELL)
	var other := StorageFixture.new(Vector2i(1, -2))
	crate.contents.add(&"coins", 10000)
	other.contents.add(&"coins", 37)
	var world := World.new({}, {}, {}, [crate, other])
	var actor := world.add_actor(Vector2i.ZERO)
	var items := Session.new(actor)
	var outcomes: Array = []
	actor.resolved.connect(func(_target: Interactable, action: StringName, result: Interactable.Result) -> void:
		outcomes.append([action, result.success]))

	actor.interact(crate, &"Examine")
	_finish(world, actor)
	crate.browse_succeeds = false
	actor.interact(crate, &"Browse")
	_finish(world, actor)
	_record(outcomes == [[&"Examine", true], [&"Browse", false]] and not items.container
		and items.take_all() == 0 and crate.contents.used() == 2 and items.bag.used() == 0,
		"Examining external storage or failing its access action grants no transfers")

	crate.browse_succeeds = true
	actor.move_to(Vector2i.ZERO)
	_finish(world, actor)
	actor.interact(crate, &"Browse")
	_record(actor.walk.is_moving() and not items.container and items.transfer(crate.contents, 0, items.bag) == 0,
		"External storage stays inaccessible while the actor approaches")
	_finish(world, actor)
	var an_active_container := items.container == crate
	var refused_other := items.transfer(other.contents, 0, items.bag) == 0
	var took_one := items.transfer(crate.contents, 1, items.bag) == 1
	var deposited := items.transfer(items.bag, 0, crate.contents, 2) == 1
	var took_rest := items.take_all() == 10000
	_record(an_active_container and refused_other and took_one and deposited and took_rest
		and crate.contents.used() == 0 and other.contents.quantity_at(0) == 37
		and _quantities(items.bag).slice(0, 3) == [9999, 1, 0],
		"Browse grants transfers and Take All for the selected external storage only")

	crate.available = false
	var revoked := not items.container
	crate.available = true
	_record(revoked and not items.container and items.transfer(items.bag, 0, crate.contents) == 0,
		"Restoring an access action after revocation requires a new interaction")
	actor.interact(crate, &"Browse")
	_finish(world, actor)
	var result_count := outcomes.size()
	items.close()
	world.advance(STEP)
	_record(not items.container and outcomes.size() == result_count and not actor.walk.is_moving(),
		"Dismissing storage without a close action issues no world command")

	actor.interact(other, &"Browse")
	_finish(world, actor)
	var other_open := items.container == other
	world.remove_target(other)
	_record(other_open and not items.container and items.take_all() == 0
		and items.transfer(items.bag, 0, other.contents) == 0 and other.contents.quantity_at(0) == 37,
		"Removing external storage immediately revokes access and blocks stale transfers")


func _check_chest_access() -> void:
	var chest := Chest.new(CELL)
	chest.contents.add(&"coins", 100)
	var world := World.new({}, {}, {}, [chest])
	var actor := world.add_actor(SIDE)
	var items := Session.new(actor)
	var opens := [0]
	var listen := func() -> void:
		if items.container:
			opens[0] += 1
	items.container_changed.connect(listen)
	actor.interact(chest, &"Examine")
	_finish(world, actor)
	_record(items.bag.capacity == 20 and actor.walk.tile == SIDE and not items.container and items.take_all() == 0
		and chest.contents.quantity_at(0) == 100, "Examine works from the side without opening or exposing contents")
	actor.interact(chest, &"Open")
	_record(actor.walk.is_moving() and not items.container and items.transfer(chest.contents, 0, items.bag) == 0,
		"Chest contents are unavailable while the actor approaches")
	_finish(world, actor)
	_record(actor.walk.tile == FRONT and items.container == chest and opens[0] == 1 and chest.is_open,
		"Resolved Open authorizes the chest exactly once at its front approach")
	var unrelated := Chest.new(Vector2i(4, 4))
	unrelated.contents.add(&"coins", 50)
	_record(items.transfer(unrelated.contents, 0, items.bag) == 0 and unrelated.contents.quantity_at(0) == 50,
		"An active chest session cannot transfer another chest's stack")
	actor.move_to(SIDE)
	_record(items.take_all() == 0 and not items.container and chest.contents.quantity_at(0) == 100,
		"Replacing the command invalidates access before the next simulation tick")
	_finish(world, actor)
	actor.interact(chest, &"Search")
	_finish(world, actor)
	_record(items.container == chest and opens[0] == 2 and items.take_all() == 100
		and chest.contents.used() == 0 and items.bag.quantity_at(0) == 100,
		"Search from the front restores access and can loot the original stock")
	items.close()
	_finish(world, actor)
	_record(not items.container and not chest.is_open
		and items.transfer(items.bag, 0, chest.contents) == 0 and items.bag.quantity_at(0) == 100,
		"Closing the chest invalidates transfers and keeps looted items in the bag")
	actor.interact(chest, &"Open")
	_finish(world, actor)
	world.remove_target(chest)
	_record(not world.has_target(chest) and not items.container and items.take_all() == 0
		and items.transfer(items.bag, 0, chest.contents) == 0 and items.bag.quantity_at(0) == 100,
		"Removing an open chest blocks any stale command to deposit or take its contents")
	items.container_changed.disconnect(listen)


func _check_removed_actor_chest_access() -> void:
	var chest := Chest.new(CELL)
	chest.contents.add(&"coins", 100)
	var world := World.new({}, {}, {}, [chest])
	var actor := world.add_actor(FRONT)
	var other := world.add_actor(FRONT, true)
	var items := Session.new(actor)
	var other_items := Session.new(other)
	items.bag.add(&"coins", 40)
	actor.interact(chest, &"Open")
	world.advance(STEP)
	other.interact(chest, &"Search")
	world.advance(STEP)
	var shared := items.container == chest and other_items.container == chest and chest.is_open
	var changes: Array[int] = [0]
	items.container_changed.connect(func() -> void: changes[0] += 1)

	world.remove_actor(actor)
	world.remove_actor(actor)
	_record(shared and items.container == null and changes[0] == 1 and chest.is_open
		and other_items.container == chest and world.has_target(chest),
		"Removing an actor immediately revokes only its own chest access and leaves the shared lid open")
	var blocked := items.take_all() == 0 and items.transfer(chest.contents, 0, items.bag) == 0 \
		and items.transfer(items.bag, 0, chest.contents) == 0 and not actor.in_reach(chest, &"Search")
	_record(blocked and items.bag.quantity_at(0) == 40 and chest.contents.quantity_at(0) == 100
		and other_items.take_all() == 100 and other_items.bag.quantity_at(0) == 100,
		"Removed actors cannot take or deposit items and other actors retain access to the stock")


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
	_record(mid_step and actor.walk.tile == redirect and not chest.is_open and not items.container
		and chest.contents.quantity_at(0) == 100 and items.bag.used() == 0 and opens[0] == 0,
		"Redirect before arrival cancels the chest without opening or transferring anything")
	actor.interact(chest, &"Open")
	_finish(world, actor)
	_record(items.container == chest and chest.is_open and opens[0] == 1 and actor.walk.tile == FRONT,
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
		and not chest.is_open and not items.container and chest.contents.quantity_at(0) == 100,
		"Lock and Unlock between ticks invalidate the queued Open permanently")

	outcomes.clear()
	actor.move_to(SIDE)
	_finish(world, actor)
	var examine := actor.interact(chest, &"Examine")
	locked = chest.perform(&"Lock").success
	unlocked = chest.perform(&"Unlock").success
	_finish(world, actor)
	_record(examine and locked and unlocked and outcomes == [[&"Examine", true]]
		and actor.walk.tile == SIDE and not items.container,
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
	_record(actor.walk.tile == FRONT and not chest.locked and not chest.is_open and not items.container,
		"Unlock approaches the front and needs no key or automatic Open")
	actor.interact(chest, &"Open")
	_finish(world, actor)
	_record(chest.is_open and items.container == chest and not chest.perform(&"Lock").success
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
