extends SceneTree
## Fixed individual items exercise the storage model and native checkpoint codec.

const Inventory := preload("res://game/items/inventory.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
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
		"malformed properties": [_sword, 1, _changed(Samples.KNOWN, "properties", [&"strength", 2])],
		"malformed property ID": [_sword, 1, _changed(Samples.KNOWN, "properties", {"strength": 2})],
		"ineligible property": [_sword, 1, _changed(Samples.KNOWN, "properties", {&"unknown": 2})],
		"malformed property value": [_sword, 1, _changed(Samples.KNOWN, "properties", {&"strength": "two"})],
		"unknown Unique ID": [_sword, 1, _changed(Samples.KNOWN, "unique_id", &"unknown")],
		"duplicate ID with different rolls": [_sword, 1, _changed(Samples.KNOWN, "instance_id", Samples.UNIDENTIFIED.instance_id)],
	}
	for label: String in invalid:
		# A valid earlier slot must never be applied if a later record fails.
		var candidate := [[&"coins", 7], [_sword, 1, Samples.UNIDENTIFIED], null, null, invalid[label]]
		_record(not Inventory.valid_slots(candidate, CAPACITY, Samples.items) and not bag.restore(candidate)
			and bag.snapshot() == before and events.is_empty(), "Reject %s without changing or notifying the bag" % label)
	var next := _changed(Samples.KNOWN, "instance_id", &"item_instance_control")
	var bad_roll := _changed(next, "properties", {&"dexterity": false})
	_record(not bag.add_instance(_sword, bad_roll) and not bag.add_instance(&"coins", Samples.KNOWN)
		and not bag.add_instance(&"unknown_sword", Samples.KNOWN) and bag.add(_sword, 1) == 0
		and bag.snapshot() == before and events.is_empty(),
		"Add rejects malformed or unsupported forms without consuming the next valid insertion")
	_record(bag.add_instance(_sword, next) and _matches(bag, 1, next)
		and events == ["commit", "change"], "Valid insertion succeeds after refusals")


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
		var details := _changed(Samples.KNOWN, "properties", {})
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
	supplied.properties[&"strength"] = 20
	candidate[0][2].properties[&"strength"] = 25
	candidate[2][2]["identified"] = true
	var inspection := bag.instance_at(0)
	inspection.properties[&"strength"] = 30
	inspection["instance_id"] = &"edited"
	var exported := independent.snapshot()
	exported[0][2].properties[&"strength"] = 35
	exported[2][2].properties.clear()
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
