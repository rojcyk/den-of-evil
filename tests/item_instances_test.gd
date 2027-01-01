extends SceneTree
## Fixed individual items exercise the storage model and native checkpoint codec.

const Inventory := preload("res://game/items/inventory.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
const ItemProperty := preload("res://game/items/item_property.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const CharacterDefinition := preload("res://game/characters/character_definition.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const MAPS := preload("res://game/world/maps.tres")
const CAPACITY := 5
const CHILD_TIMEOUT_MS := 15000

var _sword := Samples.IRON_SWORD.id
var _passed := 0
var _failed := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] in ["write", "read"]:
		if args[0] == "write":
			_write_checkpoint(args[1])
		else:
			_read_checkpoint(args[1])
	else:
		_check_rearrangement()
		_check_refusals()
		_check_validation()
		_check_variants()
		_check_resistances()
		_check_rarity()
		_check_blank_definitions()
		_check_value_ownership()
		_check_legacy_slots()
		_check_codec()
	print("Item instances tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check_rearrangement() -> void:
	var bag := Inventory.new(CAPACITY, Samples.items)
	var events: Array[String] = []
	bag.committed.connect(func() -> void: events.append("commit"))
	bag.changed.connect(func() -> void: events.append("change"))
	var seeded := bag.add_instance(_sword, Samples.KNOWN) and bag.add_instance(_sword, Samples.UNIDENTIFIED)
	_record(seeded and bag.used() == 2 and _matches(bag, 0, Samples.KNOWN)
		and _matches(bag, 1, Samples.UNIDENTIFIED) and events == ["commit", "change", "commit", "change"],
		"Two fixed swords expose distinct identities, levels, rolls and knowledge at quantity one")
	events.clear()
	var before := bag.snapshot()
	_record(bag.transfer_to(0, bag, 1) == 0 and bag.transfer_to(1, bag, 0) == 0
		and bag.transfer_to(0, bag, 0) == 0 and bag.transfer_to(0, bag) == 0
		and bag.snapshot() == before and events.is_empty(),
		"Swords cannot merge and refused drags do not write or notify")
	_record(bag.transfer_to(0, bag, 3) == 1 and bag.item_at(0) == &"" and bag.instance_at(0).is_empty()
		and _matches(bag, 3, Samples.KNOWN) and _matches(bag, 1, Samples.UNIDENTIFIED)
		and events == ["commit", "change"], "Moving one sword to an empty slot keeps both rolls and IDs")


func _check_refusals() -> void:
	var bag := Inventory.new(2, Samples.items)
	var destination := Inventory.new(2, Samples.items)
	var without_sword := Samples.items.duplicate()
	without_sword.erase(_sword)
	var missing := Inventory.new(2, without_sword)
	var seeded := bag.add_instance(_sword, Samples.KNOWN) and bag.add_instance(_sword, Samples.UNIDENTIFIED) \
		and destination.add_instance(_sword, Samples.KNOWN) and destination.add(&"rope", 1) == 1
	if not _record(seeded, "Set up a full destination and a source with both individual copies"):
		return
	var events: Array[String] = []
	for storage in [bag, destination, missing]:
		storage.committed.connect(func() -> void: events.append("commit"))
		storage.changed.connect(func() -> void: events.append("change"))
	var before := bag.snapshot()
	var full := destination.snapshot()
	_record(bag.transfer_to(1, destination) == 0 and bag.transfer_to(1, destination, 1) == 0
		and bag.transfer_to(1, missing, 0) == 0 and bag.snapshot() == before
		and destination.snapshot() == full and missing.used() == 0 and events.is_empty(),
		"Full or unknown destinations retain the exact source item and emit nothing")
	var free_slot := Inventory.new(1)
	if not _record(destination.transfer_to(1, free_slot, 0) == 1, "Free a destination slot via the stack API"):
		return
	events.clear()
	var with_space := destination.snapshot()
	_record(bag.transfer_to(0, destination, 1) == 0 and not destination.add_instance(_sword, Samples.KNOWN)
		and bag.snapshot() == before and destination.snapshot() == with_space and events.is_empty(),
		"An ID already owned by the destination cannot be added or transferred again")
	_record(bag.transfer_to(1, destination, 1) == 1 and bag.item_at(1) == &""
		and _matches(bag, 0, Samples.KNOWN) and _matches(destination, 0, Samples.KNOWN)
		and _matches(destination, 1, Samples.UNIDENTIFIED) and events == ["commit", "commit", "change", "change"],
		"The previously blocked distinct sword moves whole when the slot is available")


func _check_validation() -> void:
	var bag := Inventory.new(CAPACITY, Samples.items)
	if not _record(bag.restore(_example_slots()), "Set up a live bag before exercising validation"):
		return
	var events: Array[String] = []
	bag.committed.connect(func() -> void: events.append("commit"))
	bag.changed.connect(func() -> void: events.append("change"))
	var before := bag.snapshot()
	var invalid := {
		"scalar slot": true,
		"missing sword details": [_sword, 1],
		"unknown base": [&"unknown_sword", 1, Samples.KNOWN],
		"zero copies": [_sword, 0, Samples.KNOWN],
		"two copies in one slot": [_sword, 2, Samples.KNOWN],
		"floating-point count": [_sword, 1.0, Samples.KNOWN],
		"details on a stack": [&"coins", 1, Samples.KNOWN],
		"blank identity": [_sword, 1, _changed(Samples.KNOWN, "instance_id", &" ")],
		"nonpositive level": [_sword, 1, _changed(Samples.KNOWN, "level", 0)],
		"nonboolean knowledge": [_sword, 1, _changed(Samples.KNOWN, "identified", 1)],
		"old flat property record": [_sword, 1, {"instance_id": &"old_sword", "level": 3,
			"properties": {&"strength": 2}, "identified": true}],
		"missing inherent roll": [_sword, 1, _changed(Samples.KNOWN, "inherent", {})],
		"unknown inherent tier": [_sword, 1, _changed(Samples.KNOWN, "inherent", _roll(&"edge", 5, &"absent"))],
		"wrong inherent property": [_sword, 1, _changed(Samples.KNOWN, "inherent", _roll(&"strength", 2))],
		"inherent magnitude out of range": [_sword, 1, _changed(Samples.KNOWN, "inherent", _roll(&"edge", 4, &"base"))],
		"nonarray magical rolls": [_sword, 1, _changed(Samples.KNOWN, "magical", {&"strength": 2})],
		"nonrecord magical roll": [_sword, 1, _changed(Samples.KNOWN, "magical", [2])],
		"non-StringName magical property ID": [_sword, 1, _changed(Samples.KNOWN, "magical",
			[{"id": "strength", "tier": &"minor", "value": 2}])],
		"ineligible magical property": [_sword, 1, _changed(Samples.KNOWN, "magical", [_roll(&"unknown", 2)])],
		"unknown magical tier": [_sword, 1, _changed(Samples.KNOWN, "magical", [_roll(&"strength", 2, &"absent")])],
		"noninteger magical magnitude": [_sword, 1, _changed(Samples.KNOWN, "magical",
			[{"id": &"strength", "tier": &"minor", "value": 2.0}])],
		"harmful ordinary magnitude": [_sword, 1, _changed(Samples.KNOWN, "magical", [_roll(&"strength", -2)])],
		"repeat magical property across tiers": [_sword, 1, _changed(Samples.KNOWN, "magical",
			[_roll(&"strength", 2, &"minor"), _roll(&"strength", 4, &"greater")])],
		"unknown Unique ID": [_sword, 1, _changed(Samples.KNOWN, "unique_id", &"unknown")],
		"duplicate ID with different rolls": [_sword, 1, _changed(Samples.KNOWN, "instance_id", Samples.UNIDENTIFIED.instance_id)],
	}
	for label: String in invalid:
		# A valid earlier slot must never be applied if a later record fails.
		var candidate := [[&"coins", 7], [_sword, 1, Samples.UNIDENTIFIED], null, null, invalid[label]]
		_record(not Inventory.valid_slots(candidate, CAPACITY, Samples.items) and not bag.restore(candidate)
			and bag.snapshot() == before and events.is_empty(), "Reject %s without changing or notifying the bag" % label)
	var next := _changed(Samples.KNOWN, "instance_id", &"item_instance_control")
	var bad_roll := _changed(next, "magical", [{"id": &"dexterity", "tier": &"minor", "value": false}])
	_record(not bag.add_instance(_sword, bad_roll) and not bag.add_instance(&"coins", Samples.KNOWN)
		and not bag.add_instance(&"unknown_sword", Samples.KNOWN) and bag.add(_sword, 1) == 0
		and bag.snapshot() == before and events.is_empty(),
		"Add rejects malformed or unsupported forms without consuming the next valid insertion")
	_record(bag.add_instance(_sword, next) and _matches(bag, 1, next)
		and events == ["commit", "change"], "Valid insertion succeeds after refusals")


func _check_variants() -> void:
	var flanged := _equipment(&"flanged_iron_mace")
	var broad := _equipment(&"broad_iron_mace")
	flanged.inherent_property = _property(&"direct", [&"single_target_damage_percent"], 10, 15)
	broad.inherent_property = _property(&"sweep", [&"area_damage_percent"], 8, 12)
	var gift := _property(&"strength", [&"strength"], 5, 5)
	var relief := _property(&"lighter_grip", [], 5, 5)
	relief.reduces_requirement = &"strength"
	flanged.magical_properties = [gift, relief]
	var catalog: Dictionary[StringName, ItemDefinition] = {flanged.id: flanged, broad.id: broad}
	var storage := Inventory.new(2, catalog)
	var strike := _copy(&"flanged_copy", _roll(&"direct", 15), [])
	var sweep := _copy(&"broad_copy", _roll(&"sweep", 8), [])
	if not _record(storage.add_instance(flanged.id, strike) and storage.add_instance(broad.id, sweep)
			and storage.definition_at(0).id == flanged.id and storage.definition_at(1).id == broad.id,
			"The two mace variants store distinct authored IDs and valid inherent rolls"):
		return
	var effects := flanged.resolve(storage.instance_at(0))
	var area := broad.resolve(storage.instance_at(1))
	if not _record(effects != null and area != null and effects.bonuses == {&"single_target_damage_percent": 15}
			and area.bonuses == {&"area_damage_percent": 8},
			"The same base mace range supports distinct single-target and area effects"):
		return
	for index in 2:
		var definition := storage.definition_at(index)
		var original := definition.resolve(storage.instance_at(index))
		var higher := definition.resolve(_changed(storage.instance_at(index), "level", 100))
		_record(higher != null and higher.bonuses == original.bonuses
			and higher.requirements == original.requirements and higher.requirements == {&"strength": 25}
			and definition.damage == Vector2i(12, 20) and definition.armor == 4 and definition.attack_speed == 1.25,
			"%s keeps damage, armor, speed, requirements and effects at levels 3 and 100" % definition.id)

	var grant := flanged.resolve(_copy(&"self_grant", strike.inherent, [_roll(&"strength", 5)]))
	var reduced := flanged.resolve(_copy(&"explicit_reduction", strike.inherent, [_roll(&"lighter_grip", 5)]))
	var stats := Stats.create()
	_record(grant != null and reduced != null and stats.set_base(&"strength", 20)
		and grant.bonuses.get(&"strength") == 5
		and stats.set_modifier(Stats.EQUIPMENT, &"self_grant", {&"strength": grant.bonuses[&"strength"]})
		and stats.effective(&"strength") == 25 and grant.requirements == {&"strength": 25}
		and not stats.meets_requirements(grant.requirements, &"self_grant")
		and reduced.requirements == {&"strength": 20} and not reduced.bonuses.has(&"strength")
		and stats.meets_requirements(reduced.requirements, &"self_grant"),
		"An explicit requirement reduction can qualify at 20 Strength, while a copy's own +5 cannot")


func _check_resistances() -> void:
	var definition := _equipment(&"resistance_item")
	definition.inherent_property = _property(&"inherent_fire", [&"fire_resistance"], 12, 12)
	definition.magical_properties = [
		_property(&"fire", [&"fire_resistance"], 18, 19), _property(&"cold", [&"cold_resistance"], 15, 31),
	]
	definition.unique_properties[&"tempered"] = PackedStringArray(["fire", "cold"])
	var ordinary := _copy(&"ordinary_resistance", _roll(&"inherent_fire", 12), [_roll(&"fire", 18), _roll(&"cold", 15)])
	var effects := definition.resolve(ordinary)
	var text := definition.inventory_text(1, ordinary)
	_record(effects != null and effects.bonuses == {&"fire_resistance": 30, &"cold_resistance": 15}
		and definition.rarity(ordinary) == ItemDefinition.Rarity.MAGIC
		and text.contains("Inherent · +12% Fire Res.") and text.contains("Magical · +18% Fire Res.")
		and text.contains("Magical · +15% Cold Res."),
		"Inherent Fire and two magical resistance rolls sum by element and keep their percent units")
	var unique := _changed(ordinary, "unique_id", &"tempered")
	var combined := definition.resolve(unique)
	var both_at_cap := _changed(unique, "magical", [_roll(&"fire", 18), _roll(&"cold", 30)])
	_record(combined != null and combined.bonuses == {&"fire_resistance": 30, &"cold_resistance": 15}
		and definition.resolve(both_at_cap) != null and definition.rarity(unique) == ItemDefinition.Rarity.UNIQUE,
		"An authored Unique can reach 30 independently in both elements")
	for candidate: Dictionary in [ordinary, unique]:
		var fire_excess := _changed(candidate, "magical", [_roll(&"fire", 19), _roll(&"cold", 15)])
		var cold_excess := _changed(candidate, "magical", [_roll(&"fire", 18), _roll(&"cold", 31)])
		_record(definition.resolve(fire_excess) == null and definition.resolve(cold_excess) == null,
			"Reject %s equipment with 31 in either element" % ("Unique" if candidate.has("unique_id") else "ordinary"))

	var npc := CharacterDefinition.new()
	npc.id = &"weakness_test_npc"
	npc.fire_resistance = -15
	npc.holy_resistance = -25
	var stats := Stats.create(npc)
	_record(stats != null and stats.effective(&"fire_resistance") == -15 and stats.effective(&"holy_resistance") == -25,
		"Authored NPC Fire and Holy weaknesses remain valid")


func _check_rarity() -> void:
	var definition := _equipment(&"rarity_item")
	definition.inherent_property = _property(&"edge", [&"damage_percent"], 5, 5)
	var attributes: Array[StringName] = []
	attributes.assign(Stats.ATTRIBUTES)
	var properties: Array[ItemProperty] = [_property(&"all_attributes", attributes, 2, 2)]
	for stat: StringName in attributes + [&"max_health"]:
		properties.append(_property(stat, [stat], 2, 2))
	definition.magical_properties = properties
	var rolls: Array = []
	for property in properties:
		rolls.append(_roll(property.id, 2))
	var expected := {0: ItemDefinition.Rarity.NORMAL, 1: ItemDefinition.Rarity.MAGIC, 2: ItemDefinition.Rarity.MAGIC,
		3: ItemDefinition.Rarity.RARE, 6: ItemDefinition.Rarity.RARE}
	for count: int in expected:
		var details := _copy(&"rarity_copy", _roll(&"edge", 5), rolls.slice(0, count))
		_record(definition.resolve(details) != null and definition.rarity(details) == expected[count],
			"%d magical properties yield the agreed ordinary rarity, regardless of inherent Damage" % count)
	var all_attributes := _copy(&"all_stats_copy", _roll(&"edge", 5), [rolls[0]])
	var effects := definition.resolve(all_attributes)
	var shown := definition.inventory_text(1, all_attributes)
	_record(effects != null and effects.bonuses == {&"damage_percent": 5, &"strength": 2, &"dexterity": 2,
		&"vitality": 2, &"intelligence": 2, &"willpower": 2} and definition.rarity(all_attributes) == ItemDefinition.Rarity.MAGIC
		and shown.count("Magical ·") == 1 and shown.contains("Magical · +2 All attributes"),
		"One all-attribute roll grants each of the five bonuses and uses one compact magical line")
	_record(definition.resolve(_copy(&"seven_properties", _roll(&"edge", 5), rolls)) == null,
		"Seven distinct eligible rolls are invalid on an ordinary copy")


func _equipment(id: StringName) -> ItemDefinition:
	var definition := ItemDefinition.new()
	definition.id = id
	definition.name = String(id).capitalize()
	definition.individual = true
	definition.damage = Vector2i(12, 20)
	definition.armor = 4
	definition.attack_speed = 1.25
	definition.requirements[&"strength"] = 25
	return definition


func _property(id: StringName, stats: Array[StringName], minimum: int, maximum: int) -> ItemProperty:
	var property := ItemProperty.new()
	property.id = id
	property.stats = stats
	property.tiers[&"minor"] = Vector2i(minimum, maximum)
	return property


func _roll(id: StringName, value: int, tier := &"minor") -> Dictionary:
	return {"id": id, "tier": tier, "value": value}


func _copy(id: StringName, inherent: Dictionary, magical: Array) -> Dictionary:
	return {"instance_id": id, "level": 3, "identified": true, "inherent": inherent, "magical": magical}


func _check_blank_definitions() -> void:
	for id: StringName in [&"", &"  "]:
		var definition := ItemDefinition.new()
		definition.id = id
		definition.individual = true
		var items := Samples.items.duplicate()
		items[id] = definition
		var bag := Inventory.new(2, items)
		bag.add(&"coins", 3)
		var events: Array[String] = []
		bag.committed.connect(func() -> void: events.append("commit"))
		bag.changed.connect(func() -> void: events.append("change"))
		var before := bag.snapshot()
		var details := _copy(&"empty_base", {}, [])
		var candidate := [[&"coins", 7], [id, 1, details]]
		_record(not bag.add_instance(id, details) and not Inventory.valid_slots(candidate, 2, items)
			and not bag.restore(candidate) and bag.snapshot() == before and events.is_empty(),
			"Reject an individual definition with a %s base ID even in a caller-supplied catalog"
			% ("blank" if id.is_empty() else "whitespace"))


func _check_value_ownership() -> void:
	var bag := Inventory.new(CAPACITY, Samples.items)
	var supplied: Dictionary = Samples.KNOWN.duplicate(true)
	var candidate := _example_slots().duplicate(true)
	var independent := Inventory.new(CAPACITY, Samples.items)
	if not _record(bag.add_instance(_sword, supplied) and independent.restore(candidate), "Prepare independent copies from add and restore"):
		return
	supplied.inherent.value = 6
	supplied.magical[0].value = 3
	candidate[0][2].inherent.value = 7
	candidate[2][2].magical[0].tier = &"minor"
	var inspection := bag.instance_at(0)
	inspection.inherent.value = 8
	inspection.magical.clear()
	inspection.instance_id = &"edited"
	var exported := independent.snapshot()
	exported[0][2].magical[0].value = 1
	exported[2][2].inherent.clear()
	_record(_matches(bag, 0, Samples.KNOWN) and independent.snapshot() == _example_slots()
		and _matches(independent, 2, Samples.UNIDENTIFIED),
		"Editing submitted data, inspected rolls or a snapshot cannot rewrite either live copy")


func _check_legacy_slots() -> void:
	var old_count: int = Samples.items[&"coins"].stack_limit + 19
	var legacy := [null, [&"coins", old_count], [&"rope", 1], null, [&"chest_key", 1]]
	var bag := Inventory.new(CAPACITY, Samples.items)
	_record(bag.restore(legacy) and bag.snapshot() == legacy and bag.used() == 3
		and bag.quantity_at(1) == old_count and bag.has_item(&"chest_key") and bag.instance_at(4).is_empty(),
		"Legacy stacks, an above-limit quantity and a key keep their original slots and shape")
	var invalid := legacy.duplicate(true)
	invalid[4][1] = 2
	_record(not bag.restore(invalid) and bag.snapshot() == legacy and bag.add(&"coins", 2) == 2
		and bag.quantity_at(1) == old_count and bag.quantity_at(0) == 2,
		"Reject stacked keys and keep using the ordinary add API without topping up an above-limit stack")


func _check_codec() -> void:
	var folder := ProjectSettings.globalize_path("user://item-instances-%d-%d" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	if not _record(DirAccess.make_dir_absolute(folder) == OK, "Create a private directory for the codec test"):
		return
	var checkpoint := folder.path_join("items.doe")
	if _run_child("write", checkpoint):
		_run_child("read", checkpoint)
	for file in ["items.doe", "write.log", "read.log"]:
		var path := folder.path_join(file)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)


func _run_child(stage: String, checkpoint: String) -> bool:
	var log_path := checkpoint.get_base_dir().path_join(stage + ".log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--fixed-fps", "60", "--quit-after", "2000", "--log-file", log_path,
		"--script", get_script().resource_path, "--", stage, checkpoint])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _record(pid > 0, "Start a separate Godot process to %s the codec fixture" % stage):
		return false
	var deadline := Time.get_ticks_msec() + CHILD_TIMEOUT_MS
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var output := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var result := SuiteResult.new(output, code)
	for line in output.split("\n", false):
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_record(line.begins_with("PASS "), line.substr(5))
	for diagnostic in result.diagnostics:
		print("Codec %s diagnostic: %s" % [stage, diagnostic])
	var status := "timeout" if timed_out else result.error
	return _record(not timed_out and result.error.is_empty(),
		"The codec %s process exits cleanly (%s)" % [stage, "exit 0" if status.is_empty() else status])


func _write_checkpoint(path: String) -> void:
	var bag := Inventory.new(CAPACITY, Samples.items)
	if not _record(bag.restore(_example_slots()), "Prepare a sparse mixed inventory for encoding"):
		return
	var data := _envelope(bag.snapshot())
	var error := Snapshot.write_new(path, data)
	_record(error.is_empty(), "Checkpoint codec writes and verifies the value-only fixture (%s)"
		% ("OK" if error.is_empty() else error))


func _read_checkpoint(path: String) -> void:
	var data := {}
	if not _record(Snapshot.read(path, data).is_empty() and data == _envelope(_example_slots()),
		"Fresh process decodes exact mixed slots from native values"):
		return
	var bag := Inventory.new(CAPACITY, Samples.items)
	var another := Inventory.new(CAPACITY, Samples.items)
	_record(bag.restore(data.bag) and bag.transfer_to(2, bag, 1) == 1 and bag.restore(data.bag)
		and another.restore(data.bag) and _matches(bag, 0, Samples.KNOWN) and _matches(another, 0, Samples.KNOWN)
		and _matches(bag, 2, Samples.UNIDENTIFIED) and _matches(another, 2, Samples.UNIDENTIFIED)
		and bag.used() == 3 and another.snapshot() == bag.snapshot() and data.bag == _example_slots(),
		"Repeated restore and fresh storage reuse the original IDs and exact slots")
	_record(not bag.add_instance(_sword, Samples.KNOWN) and bag.snapshot() == _example_slots(),
		"A restored identity stays reserved within its owner")
	var saved := Snapshot.new()
	_record(not saved.decode(data, CAPACITY, MAPS).is_empty(), "The live checkpoint decoder rejects sample-only gear in version 15")
	var legacy_slots := [null, [&"coins", Samples.items[&"coins"].stack_limit + 19], [&"rope", 1], null, [&"chest_key", 1]]
	_record(saved.decode(_envelope(legacy_slots), CAPACITY, MAPS).is_empty() and saved.bag == legacy_slots,
		"The live checkpoint decoder preserves sparse version 15 stacks and their quantities")


func _matches(bag: Inventory, slot: int, details: Dictionary) -> bool:
	return bag.item_at(slot) == _sword and bag.definition_at(slot) == Samples.IRON_SWORD \
		and bag.quantity_at(slot) == 1 and bag.instance_at(slot) == details


func _example_slots() -> Array:
	return [[_sword, 1, Samples.KNOWN], null, [_sword, 1, Samples.UNIDENTIFIED], null, [&"chest_key", 1]]


func _envelope(slots: Array) -> Dictionary:
	return {"version": 15, "location": [&"ashwick", &"item_test", &"ground", Vector2i.ZERO],
		"bag": slots, "changes": {}, "return_point": []}


func _changed(details: Dictionary, key: String, value: Variant) -> Dictionary:
	var edited := details.duplicate(true)
	edited[key] = value
	return edited


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
