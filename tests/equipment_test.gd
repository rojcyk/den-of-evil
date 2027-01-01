extends SceneTree
## Exercise gameplay equipment through the world manager and checkpoint store.

const Manager := preload("res://game/world/world_manager.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Store := preload("res://game/world/checkpoint_store.gd")
const Chest := preload("res://game/world/chest.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Catalog := preload("res://game/items/catalog.gd")
const Item := preload("res://game/items/item_definition.gd")
const Property := preload("res://game/items/item_property.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const SuiteResult := preload("res://tests/suite_result.gd")

const STR := &"strength"
const DEX := &"dexterity"
const HP := &"max_health"
const MP := &"max_mana"
const FIRE := &"fire_resistance"
const COLD := &"cold_resistance"
const ARMOR := &"armor"
const RING := &"iron_ring"
const PLATE := &"iron_breastplate"
const LONGSWORD := &"iron_two_handed_sword"
const RIGHT := &"ring_1"
const LEFT := &"ring_2"
const BODY := &"body"
const MAIN := &"main_hand"
const OFF := &"off_hand"
const YARD := [&"test_yard", &""]
const CHEST := &"courtyard_chest"
const NEWEST := Store.FORMAT % 2 + ".save"

var _passed := 0
var _failed := 0
var _folder: String
var _manager: Manager


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "read":
		_folder = args[1]
		await _read_checkpoints()
	else:
		var parent := OS.get_environment("DEN_EQUIPMENT_EVIDENCE")
		if parent.is_empty():
			parent = ProjectSettings.globalize_path("user://")
		_folder = parent.path_join("equipment-fixtures-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
		if _check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "Create isolated checkpoint fixture directory"):
			await _slots_and_offhands()
			await _unique_rings()
			await _resistances_and_eligibility()
			await _resource_swaps()
			await _dormancy()
			await _two_handed_and_conflicts()
			if _failed == 0:
				_restart_process()
			_clean_fixtures()
	print("Equipment tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _open(items: Dictionary = Catalog.items) -> bool:
	_manager = Manager.new()
	_manager.session.items.bag = Inventory.new(20, items)
	root.add_child(_manager)
	return _check(_manager.start().is_empty(), "Mount the isolated yard simulation")


func _close() -> void:
	_manager.queue_free()
	await process_frame
	await process_frame
	_manager = null


func _slots_and_offhands() -> void:
	var items := Catalog.items.duplicate()
	var pieces := [&"head", BODY, &"pants", &"gloves", &"shoes", &"amulet"]
	for slot in pieces:
		var part := _definition(slot, slot)
		items[part.id] = part
	var wand := _definition(&"wand", MAIN)
	wand.damage = Vector2i(3, 10)
	wand.attack_speed = 1.25
	items[wand.id] = wand
	for id in [&"book", &"talisman", &"focus"]:
		items[id] = _definition(id, OFF)
	if _open(items):
		var stats := _manager.session.stats
		var worn := {}
		for slot in pieces:
			var id := StringName("test_" + String(slot))
			worn[slot] = _copy(slot, id)
			_check(_put(worn[slot], slot), "Equip the %s slot" % slot)
		worn[RIGHT] = _copy(RING, &"first_ring", {STR: 2})
		worn[LEFT] = _copy(RING, &"second_ring", {STR: 3})
		worn[MAIN] = _copy(wand.id, &"wand_copy")
		worn[OFF] = _copy(&"book", &"book_copy")
		for slot in [RIGHT, LEFT, MAIN, OFF]:
			_check(_put(worn[slot], slot), "Equip %s alongside the other slots" % slot)
		_check(stats.loadout() == worn and stats.effective(STR) == 15 and _manager.session.items.bag.used() == 0,
			"Ten slots own ten exact copies, including wand with book")
		var book: Array = worn[OFF]
		for id in [&"talisman", &"focus"]:
			worn[OFF] = _copy(id, StringName(String(id) + "_copy"))
			_check(_put(worn[OFF], OFF) and book in _manager.session.items.bag.snapshot() and stats.loadout() == worn,
				"Replace the off-hand with %s and preserve the rest of the set" % id)
			book = worn[OFF]
		var weapon := stats.active_weapon()
		_check(weapon and weapon.id == wand.id and weapon.damage == Vector2i(3, 10)
			and is_equal_approx(weapon.attack_speed, 1.25), "The only active weapon uses its authored range and speed")
		var spare := _copy(wand.id, &"spare_wand")
		_check(_add(spare) and _refuse(spare, OFF), "A second weapon cannot replace an off-hand focus")
		var new_ring := _copy(RING, &"replacement_a", {STR: 4})
		_check(_put(new_ring, RIGHT) and stats.equipped(LEFT) == worn[LEFT] and worn[RIGHT] in _manager.session.items.bag.snapshot(),
			"Replacing the first ring preserves the second")
		var other_ring := _copy(RING, &"replacement_b", {STR: 5})
		_check(_put(other_ring, LEFT) and stats.equipped(RIGHT) == new_ring and worn[LEFT] in _manager.session.items.bag.snapshot(),
			"Replacing the second ring preserves the first")
		_check(_refuse(worn[LEFT], BODY), "A ring cannot displace body armor")
	await _close()


func _unique_rings() -> void:
	if _open():
		var stats := _manager.session.stats
		var first := _copy(RING, &"first_sentry", {STR: 2, HP: 7}, &"sentry")
		var second := _copy(RING, &"second_sentry", {STR: 5, HP: 13}, &"sentry")
		var hidden := _copy(RING, &"hidden_sentry", {STR: 21, HP: 23}, &"sentry")
		hidden[2].identified = false
		var definition: Item = Catalog.items[RING]
		var stored := definition.inventory_text(1, first[2])
		_check(_put(first, RIGHT) and _put(second, LEFT) and stats.equipped(RIGHT) == first
			and stats.equipped(LEFT) == second and stats.effective(STR) == 17 and stats.effective(HP) == 120,
			"Both copies of the same Unique contribute their own rolls once")
		_check(definition.inventory_text(1, stats.equipped(RIGHT)[2]) == stored and stored.contains("Sentry")
			and stored.contains("+2 Strength") and not stored.contains("29"), "Stored and equipped copies disclose the same known rolls and hide level")
		var repeated_owner := _manager.snapshot()
		repeated_owner.stats.gear[LEFT] = first
		var before := _manager.snapshot()
		_check(not _manager.restore(repeated_owner).is_empty() and _manager.snapshot() == before,
			"A checkpoint cannot put the same Unique instance in both ring slots")
		if _check(_add(hidden), "Place a valid unidentified copy of the same Unique in the bag"):
			var text := definition.inventory_text(1, hidden[2])
			_check(text.contains("Unidentified") and not text.contains("Sentry") and not text.contains("+21")
				and not text.contains("+23") and not text.contains("29"), "Unidentified Unique inspection conceals name, level, and rolls")
			_check(_refuse(hidden, RIGHT, "Identify") and stats.equipped(RIGHT) == first,
				"Unidentified Unique refuses before displacing a worn copy")
		_check(_manager.unequip(RIGHT, first[2].instance_id).is_empty() and stats.equipped(LEFT) == second
			and stats.effective(STR) == 15 and stats.effective(HP) == 113, "Removing a Unique subtracts only that instance")
	await _close()


func _resistances_and_eligibility() -> void:
	var items := Catalog.items.duplicate()
	var charm := _definition(&"resistance_charm", &"amulet")
	charm.inherent_property = _property(&"inherent_fire", FIRE)
	var magical_fire := _property(&"magical_fire", FIRE)
	charm.magical_properties = [magical_fire, _property(&"magical_cold", COLD)]
	items[charm.id] = charm
	var self_support := _definition(&"self_support", &"gloves")
	self_support.requirements[STR] = 50
	self_support.magical_properties = [_property(STR, STR)]
	items[self_support.id] = self_support
	var scoped := _definition(&"scoped_plate", BODY)
	scoped.requirements[STR] = 50
	scoped.armor = 4
	var ability := Property.new()
	ability.id = &"guard"
	ability.ability = &"guard"
	ability.tiers[&"base"] = Vector2i(1, 3)
	scoped.magical_properties = [ability]
	items[scoped.id] = scoped
	if _open(items):
		var stats := _manager.session.stats
		var good := _copy(charm.id, &"paired_resistances", {&"magical_fire": 18, &"magical_cold": 15})
		good[2].inherent = _roll(&"inherent_fire", 12)
		var bad := good.duplicate(true)
		bad[2].instance_id = &"extra_fire"
		bad[2].magical[0].value = 19
		stats.set_modifier(Stats.PERMANENT, &"training", {FIRE: 6})
		_check(_put(good, &"amulet") and good[2].magical.size() == 2 and charm.rarity(good[2]) == Item.Rarity.MAGIC
			and stats.effective(FIRE) == 36 and stats.effective(COLD) == 15,
			"Inherent 12 plus two magical rolls grants 30 Fire and 15 Cold independently of permanent Fire")
		_check(magical_fire.accepts(bad[2].magical[0]) and not _add(bad),
			"The item refuses 31 Fire even though the +19 tier value is valid")
		stats.set_base(STR, 40)
		var glove := _copy(self_support.id, &"self_supporting_glove", {STR: 10})
		_check(_add(glove) and _refuse(glove, &"gloves"), "A candidate cannot use its own Strength grant to qualify")
		var adjusted := _copy(PLATE, &"fitted_plate", {&"lighter": 10})
		_check(_put(adjusted, BODY) and stats.effective(STR) == 40 and stats.effective(ARMOR) == 12,
			"An explicit requirement reduction permits the same 40 Strength to equip a 50 Strength base")
		var unknown := _copy(PLATE, &"hidden_requirement")
		unknown[2].identified = false
		_check(_add(unknown) and _refuse(unknown, BODY, "Identify")
			and stats.equipped(BODY) == adjusted, "An unidentified ineligible item conceals its unmet requirement")
		var refusal := _equip(unknown, BODY).to_lower()
		_check(not refusal.contains("strength") and not refusal.contains("50") and not refusal.contains("40"),
			"The refusal exposes neither the required attribute nor its thresholds")
		var ring := _copy(RING, &"scoped_support", {STR: 10})
		var grant := _copy(scoped.id, &"scoped_effect", {&"guard": 2})
		_check(_put(ring, RIGHT) and _put(grant, BODY) and stats.ability_ranks(&"guard") == 2
			and _manager.unequip(RIGHT, &"scoped_support").is_empty() and stats.ability_ranks(&"guard") == 0
			and stats.equipped(BODY) == grant and _equip(ring, RIGHT).is_empty() and stats.ability_ranks(&"guard") == 2,
			"Dormancy suppresses a scoped grant and requalification restores it once")
		_check(_manager.unequip(RIGHT, &"scoped_support").is_empty(), "Remove the support before testing conflicting ownership")
		stats.set_modifier(Stats.EQUIPMENT, &"scoped_support", {STR: 10})
		var plate := _copy(PLATE, &"unsupported_plate")
		_check(_add(plate) and _refuse(plate, BODY), "A direct source cannot qualify a swap while its ID is already in the bag")
	await _close()


func _resource_swaps() -> void:
	var cases := [
		["equal", 20, Vector4(115, 120, 65, 70)],
		["higher", 30, Vector4(115, 130, 65, 80)],
		["lower", 10, Vector4(110, 110, 60, 60)],
		["separate", 20, Vector4(100, 120, 50, 70)],
		["refused", 10, Vector4(115, 120, 65, 70)],
	]
	for entry in cases:
		if _open():
			_resource_swap(entry[0], entry[1], entry[2])
		await _close()


func _resource_swap(mode: String, amount: int, expected: Vector4) -> void:
	var stats := _manager.session.stats
	var pools := _manager.session.pools
	stats.set_base(STR, 40)
	var old := _copy(RING, &"vitals_original", {STR: 10, HP: 20, MP: 20})
	var replacement := _copy(RING, &"vitals_replacement", {STR: 10, HP: amount, MP: amount})
	var plate := _copy(PLATE, &"vitals_dependent", {DEX: 5})
	if mode == "lower":
		replacement[2].magical.pop_front()
	if mode == "refused":
		replacement[2].identified = false
	if not _check(_put(old, RIGHT) and _put(plate, BODY) and _add(replacement), "Prepare the %s swap with one retained dependent" % mode):
		return
	pools.heal(15)
	pools.restore_mana(15)
	_check(_vitals() == Vector4(115, 120, 65, 70), "Begin %s at 115/120 HP and 65/70 mana" % mode)
	if mode == "separate":
		var separate := _watch()
		var result := _manager.unequip(RIGHT, &"vitals_original")
		var complete := _unwatch(separate, true)
		_check(result.is_empty() and complete and _vitals() == Vector4(100, 100, 50, 50)
			and not stats.gear_active(&"vitals_dependent"), "Separate removal clamps both pools and suspends the dependent")
		_check(_save_case("removed"), "Save the separate removal before re-equipping")
	var observed := _watch()
	var before := _manager.snapshot()
	var error := _equip(replacement, RIGHT)
	var refused := mode == "refused"
	var coherent := _unwatch(observed, not refused)
	var label := "Refused swap preserves both pools and publishes no change" if refused else \
		"%s swap publishes final inventory, equipment, stats, and both clamped pools exactly once" % mode.capitalize()
	_check(coherent and error.is_empty() != refused and (not refused or _manager.snapshot() == before)
		and _vitals() == expected, label)
	_check(stats.equipped(BODY) == plate and stats.gear_active(&"vitals_dependent") == (mode != "lower")
		and stats.effective(ARMOR) == (0 if mode == "lower" else 12), "The %s swap resolves retained armor from the final loadout" % mode)
	_check(_save_case(mode), "Save the %s swap outcome for fresh-process verification" % mode)


func _dormancy() -> void:
	if _open():
		var stats := _manager.session.stats
		stats.set_base(STR, 40)
		var ring := _copy(RING, &"support_ring", {STR: 10})
		var plate := _copy(PLATE, &"dormant_plate", {DEX: 5, HP: 20})
		var sword := _copy(LONGSWORD, &"dormant_sword", {STR: 10})
		if _check(_put(ring, RIGHT) and _put(plate, BODY) and _put(sword, MAIN),
				"Independent Strength activates the breastplate, then its Dexterity activates the longsword"):
			_check(_manager.unequip(RIGHT, &"support_ring").is_empty() and _dormant_pair()
				and _manager.session.items.bag.used() == 1, "Removing the qualifying ring leaves the cyclic pair in its slots, inactive")
			stats.set_modifier(Stats.TEMPORARY, &"potion", {STR: 10})
			_check(stats.effective(STR) == 50 and _dormant_pair(), "Temporary Strength cannot activate either dormant piece")
			var reversed := _manager.snapshot()
			reversed.stats.gear = {MAIN: sword, BODY: plate}
			_check(_save_case("dormant") and Snapshot.write_new(_path("reordered"), reversed).is_empty(),
				"Write the dormant pair in both slot evaluation orders")
			_check(_equip(ring, RIGHT).is_empty() and _active_pair(), "Re-equipping support restores armor, pools, and weapon exactly once")
	await _close()


func _two_handed_and_conflicts() -> void:
	if _open():
		var stats := _manager.session.stats
		var bag := _manager.session.items.bag
		stats.set_base(STR, 25)
		var sword := _copy(&"iron_sword", &"sword")
		sword[2].inherent = _roll(&"edge", 5)
		var shield := _copy(&"iron_shield", &"shield")
		var long := _copy(LONGSWORD, &"longsword", {&"balanced": 5, STR: 3})
		_check(_put(sword, MAIN) and _put(shield, OFF) and _add(long), "Prepare a sword, shield, and incoming two-hander")
		for index in bag.capacity - 1:
			bag.add(&"rope", 1)
		_check(bag.used() == bag.capacity and _refuse(long, MAIN) and stats.equipped(MAIN) == sword
			and stats.equipped(OFF) == shield and stats.effective(ARMOR) == 5,
			"A full bag cannot fit two displacements after freeing only the incoming slot")
		var open_space := Inventory.new(1)
		_check(bag.transfer_to(bag.snapshot().find([&"rope", 1]), open_space) == 1,
			"Free one additional bag slot and retry the same swap")
		var journal := _watch()
		var replacement := _equip(long, MAIN)
		var coherent := _unwatch(journal, true)
		_check(replacement.is_empty() and coherent and _two_handed(long) and sword in bag.snapshot() and shield in bag.snapshot(),
			"One atomic swap returns sword and shield and commits one two-handed owner")
		_check(bag.transfer_to(bag.snapshot().find([&"rope", 1]), Inventory.new(1)) == 1,
			"Make room for removing the two-hander after restart")

		var chest := _manager.active_map.targets_by_id.get(CHEST) as Chest
		var locker_ring := _copy(RING, &"stored_ring", {STR: 4})
		_check(chest and chest.contents.add_instance(RING, locker_ring[2])
			and _manager.replace_map(&"toll_fork").is_empty() and _two_handed(long),
			"Equipment survives unloading the yard, which retains a different copy in its chest")
		var recovery := Store.new()
		recovery.directory = _folder
		if _check(recovery.resume(_manager).is_empty() and recovery.commit(_manager).is_empty(),
				"Publish a real checkpoint containing the two-handed swap and an unloaded chest"):
			_checkpoint_conflicts(long)
	await _close()


func _checkpoint_conflicts(long: Array) -> void:
	var live := _manager.snapshot()
	var duplicate := long.duplicate(true)
	duplicate[2].magical[1].value = 4
	var free: int = live.bag.find(null)
	var good := live.duplicate(true)
	good.bag[free] = duplicate.duplicate(true)
	good.bag[free][2].instance_id = &"other_longsword"
	_check(_manager.restore(good, true).is_empty() and _manager.snapshot() == live,
		"Different instance IDs with different valid rolls can share a definition")
	var controls := [live.duplicate(true), live.duplicate(true), live.duplicate(true), live.duplicate(true)]
	controls[0].bag[free] = duplicate
	controls[1].stash[0] = duplicate
	controls[2].changes[YARD][CHEST].slots[2] = duplicate
	controls[3].pools.player.health = float(_manager.session.pools.max_health + 1)
	var reasons := ["backpack owner", "stash owner", "unloaded chest owner", "over-maximum saved HP"]
	var signals := _watch()
	var actor := _manager.session.actor
	var pools := _manager.session.pools
	for index in controls.size():
		_check(not _manager.restore(controls[index]).is_empty() and _manager.snapshot() == live
			and _manager.session.actor == actor and _manager.session.pools == pools,
			"Reject a checkpoint with %s without replacing live state" % reasons[index])
	_check(_unwatch(signals, false), "Conflicting checkpoints publish no inventory, pool, stat, or map event")
	_check(Snapshot.write_new(_folder.path_join(NEWEST), controls[0]).is_empty(),
		"Place a newer conflicting generation beside the verified recovery checkpoint")


func _read_checkpoints() -> void:
	if not _open():
		await _close()
		return
	var cases := {
		"equal": Vector4(115, 120, 65, 70), "higher": Vector4(115, 130, 65, 80),
		"lower": Vector4(110, 110, 60, 60), "removed": Vector4(100, 100, 50, 50),
		"separate": Vector4(100, 120, 50, 70), "refused": Vector4(115, 120, 65, 70),
	}
	for key in cases:
		_check(_load_case(key) and _vitals() == cases[key] and _manager.session.stats.gear_active(&"vitals_dependent")
			== (key not in ["lower", "removed"]), "Fresh process restores the %s swap and final limits exactly" % key)
	for key in ["dormant", "reordered"]:
		var support := _copy(RING, &"support_ring", {STR: 10})
		_check(_load_case(key) and _dormant_pair() and _manager.session.items.bag.used() == 1
			and _manager.session.stats.effective(STR) == 50, "Restore dormant ownership and sources from %s slot order" % key)
		_check(_equip(support, RIGHT).is_empty() and _active_pair(), "Requalify the %s loadout exactly once" % key)

	var before := _manager.snapshot()
	var recovery := Store.new()
	recovery.directory = _folder
	var good := _folder.path_join(Store.FORMAT % 1 + ".save")
	var corrupt := _folder.path_join(NEWEST)
	var bytes := FileAccess.get_file_as_bytes(corrupt)
	_check(not recovery.resume(_manager).is_empty() and recovery.recovery_path == good and _manager.snapshot() == before,
		"A newer duplicated owner prompts recovery without applying the staged checkpoint")
	var long := _copy(LONGSWORD, &"longsword", {&"balanced": 5, STR: 3})
	if _check(recovery.recover(_manager).is_empty() and _two_handed(long) and _manager.session.stats.effective(STR) == 28
			and _manager.snapshot().location[0] == &"toll_fork" and FileAccess.get_file_as_bytes(corrupt) == bytes,
			"Recover the last verified two-handed swap with one owner and one contribution"):
		_check(_manager.unequip(MAIN, &"longsword").is_empty() and _refuse_stale_removal()
			and _manager.session.stats.equipped(OFF).is_empty() and _manager.session.stats.equipped(MAIN).is_empty()
			and _manager.session.items.bag.snapshot().count(long) == 1 and _manager.session.stats.effective(STR) == 25,
			"Remove the restored two-hander once, clearing both hands and subtracting one bonus")
	await _close()


func _two_handed(record: Array) -> bool:
	var stats := _manager.session.stats
	var weapon := stats.active_weapon()
	return stats.loadout() == {MAIN: record} and stats.equipped(OFF) == record \
		and weapon and weapon.damage == Vector2i(20, 30) and is_equal_approx(weapon.attack_speed, 0.8) \
		and record not in _manager.session.items.bag.snapshot() and stats.effective(ARMOR) == 0


func _dormant_pair() -> bool:
	var stats := _manager.session.stats
	return stats.loadout().size() == 2 and stats.equipped(BODY) == _copy(PLATE, &"dormant_plate", {DEX: 5, HP: 20}) \
		and stats.equipped(MAIN) == _copy(LONGSWORD, &"dormant_sword", {STR: 10}) \
		and stats.equipped(OFF) == stats.equipped(MAIN) and stats.qualifying(STR) == 40 \
		and stats.effective(ARMOR) == 0 and stats.effective(DEX) == 10 and stats.effective(HP) == 100 \
		and not stats.active_weapon() and not stats.gear_active(&"dormant_plate") and not stats.gear_active(&"dormant_sword") \
		and stats.missing_requirements(BODY) == {STR: {"required": 50, "available": 40}} \
		and stats.missing_requirements(MAIN) == {DEX: {"required": 15, "available": 10}}


func _active_pair() -> bool:
	var stats := _manager.session.stats
	return stats.gear_active(&"dormant_plate") and stats.gear_active(&"dormant_sword") \
		and stats.effective(ARMOR) == 12 and stats.effective(DEX) == 15 and stats.effective(HP) == 120 \
		and stats.qualifying(STR) == 60 and stats.active_weapon() != null


func _watch() -> Array:
	var events := []
	var bag := _manager.session.items.bag
	var sources := {
		"committed": bag.committed, "bag": bag.changed, "stats": _manager.session.stats.changed,
		"pools": _manager.session.pools.changed, "map": _manager.map_changed,
	}
	var connections := []
	for label in sources:
		var signal_source: Signal = sources[label]
		var observe := func() -> void: events.append([label, _manager.snapshot(), _vitals()])
		signal_source.connect(observe)
		connections.append([signal_source, observe])
	return [events, connections]


func _unwatch(watch: Array, changed: bool) -> bool:
	for connection in watch[1]:
		connection[0].disconnect(connection[1])
	var events: Array = watch[0]
	if not changed:
		return events.is_empty()
	var keys := []
	for event in events:
		if event[1] != _manager.snapshot() or event[2] != _vitals():
			return false
		keys.append(event[0])
	keys.sort()
	return keys == ["bag", "committed", "pools", "stats"]


func _refuse(copy: Array, slot: StringName, reason := "") -> bool:
	var before := _manager.snapshot()
	var watch := _watch()
	var error := _equip(copy, slot)
	return _unwatch(watch, false) and not error.is_empty() and error.begins_with(reason) and _manager.snapshot() == before


func _refuse_stale_removal() -> bool:
	var before := _manager.snapshot()
	var watch := _watch()
	var error := _manager.unequip(MAIN, &"longsword")
	return _unwatch(watch, false) and not error.is_empty() and _manager.snapshot() == before


func _vitals() -> Vector4:
	var pools := _manager.session.pools
	return Vector4(pools.health, pools.max_health, pools.mana, pools.max_mana)


func _path(key: String) -> String:
	return _folder.path_join(key + ".doe")


func _save_case(key: String) -> bool:
	return _manager.write_snapshot(_path(key)).is_empty()


func _load_case(key: String) -> bool:
	var saved := {}
	var path := _path(key)
	return Snapshot.read(path, saved).is_empty() and _manager.load_snapshot(path).is_empty() \
		and _manager.snapshot() == saved and _manager.load_snapshot(path).is_empty() and _manager.snapshot() == saved


func _restart_process() -> void:
	var log_path := _folder.path_join("reader.log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--script", get_script().resource_path, "--", "read", _folder])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Launch a fresh Godot process to read the checkpoints"):
		return
	var deadline := Time.get_ticks_msec() + 30000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var status := -1 if timed_out else OS.get_process_exit_code(pid)
	var result := SuiteResult.new(log, status)
	for raw in log.split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_check(line.begins_with("PASS "), line.substr(5))
		elif line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR:"):
			print("Reader diagnostic: ", line)
	_check(not timed_out and result.error.is_empty(), "Fresh checkpoint reader exits cleanly (%s)" % [
		"timeout" if timed_out else result.error if not result.error.is_empty() else "exit 0"])


func _clean_fixtures() -> void:
	for file in DirAccess.get_files_at(_folder):
		if file != "reader.log" or OS.get_environment("DEN_EQUIPMENT_EVIDENCE").is_empty():
			DirAccess.remove_absolute(_folder.path_join(file))
	if DirAccess.get_files_at(_folder).is_empty():
		DirAccess.remove_absolute(_folder)


func _add(copy: Array) -> bool:
	return _manager.session.items.bag.add_instance(copy[0], copy[2])


func _put(copy: Array, slot: StringName) -> bool:
	return _add(copy) and _equip(copy, slot).is_empty()


func _equip(copy: Array, slot: StringName) -> String:
	return _manager.equip(_manager.session.items.bag.snapshot().find(copy), slot, copy[2].instance_id)


func _definition(id: StringName, slot: StringName) -> Item:
	var definition := Item.new()
	definition.id = id
	definition.name = String(id).capitalize()
	definition.individual = true
	definition.equip_kind = slot
	return definition


func _property(id: StringName, stat: StringName) -> Property:
	var property := Property.new()
	property.id = id
	property.tiers[&"base"] = Vector2i(1, 30)
	property.stats = [stat]
	return property


func _copy(base: StringName, id: StringName, properties: Dictionary = {}, unique_id := &"") -> Array:
	var magical := []
	for property in properties:
		magical.append(_roll(property, properties[property]))
	var details := {"instance_id": id, "level": 29, "identified": true, "inherent": {}, "magical": magical}
	if not unique_id.is_empty():
		details.unique_id = unique_id
	return [base, 1, details]


func _roll(id: StringName, value: int) -> Dictionary:
	return {"id": id, "tier": &"base", "value": value}


func _check(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return condition
