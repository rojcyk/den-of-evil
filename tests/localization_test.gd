extends SceneTree
## Exercise game presentation with a translation installed only in this process.

const Catalog := preload("res://game/items/catalog.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const Door := preload("res://game/world/door.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const EquipmentCatalog := preload("res://game/world/previews/equipment_catalog.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Character := preload("res://game/ui/character_panel.tscn")
const MapMenu := preload("res://game/ui/map_menu.tscn")
const ResourceParser := preload("res://addons/game_translations/resource_parser.gd")
const MAPS := preload("res://game/world/maps.tres")
const ASHWICK_PATH := "res://game/world/ashwick.tres"
const TEST_LOCALE := "qaa" # Private-use language code.

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var original := TranslationServer.get_locale()
	var translation := Translation.new()
	translation.locale = TEST_LOCALE
	translation.add_message("Character", "Testcharacterpanel")
	translation.add_message("Strength", "Might")
	translation.add_message("For gear {value}", "{value} for equipment")
	translation.add_message("Coins", "Test tokens")
	translation.add_message("Gold coins stamped with a star.", "Test mint.")
	translation.add_message("{item}  × {count}\n{description}", "{count} units of {item}\n{description}")
	translation.add_message("Iron sword", "Test blade")
	translation.add_message("Weapon", "Armament")
	translation.add_message("Unidentified", "Unknown")
	translation.add_message("{item} · {status}", "{status}: {item}")
	translation.add_message("Took {item} × {count} · {left} left\nBag full",
		"{left} remain. Moved {count} of {item}.\nNo room in the pack.")
	translation.add_message("House key", "Oak Key")
	translation.add_message("Unlock with {key}", "{key} opens this lock")
	translation.add_message("You need the {key}.", "{key} is required.")
	translation.add_message("+{value} {stat}", "{stat} [{value}]")
	translation.add_plural_message("{count} tile", ["{count} test square", "{count} test squares"])
	translation.add_message("Ashwick graveyard", "Test graveyard")
	TranslationServer.add_translation(translation)
	TranslationServer.set_locale(TEST_LOCALE)

	_check_item_details()
	_check_ground_and_lock()
	await _check_character()
	await _check_map_choice()
	_check_template_sources()

	TranslationServer.set_locale(original)
	TranslationServer.remove_translation(translation)
	print("Localization tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check_item_details() -> void:
	var bag := Inventory.new(3)
	var sword_id := Catalog.IRON_SWORD.id
	if not _check(bag.add(&"coins", 3) == 3 and bag.add_instance(sword_id, Samples.KNOWN)
			and bag.add_instance(sword_id, Samples.UNIDENTIFIED), "Store an authored stack and the two sword samples"):
		return
	var saved := bag.snapshot()
	var coins := bag.definition_at(0)
	_check(coins.inventory_text(bag.quantity_at(0), bag.instance_at(0)) == "3 units of Test tokens\nTest mint.",
		"Stack inspection translates resource fields and reorders name and count")
	var known := bag.definition_at(1).inventory_text(1, bag.instance_at(1))
	_check(known == "Test blade · Armament\nInherent · +5% Damage\nMagical · Might [2]\nThe edge bears old nicks.",
		"Known gear translates stats and uses English for messages missing from the catalog")
	var unknown := bag.definition_at(2).inventory_text(1, bag.instance_at(2))
	_check(unknown == "Test blade · Armament\nUnknown\nThe edge bears old nicks.",
		"Translated unidentified gear keeps its Unique name, item level and rolls hidden")
	_check(bag.snapshot() == saved and coins.id == &"coins" and coins.name == "Coins"
		and Catalog.IRON_SWORD.id == &"iron_sword" and Catalog.IRON_SWORD.name == "Iron sword",
		"Inspection leaves inventory records, content IDs and authored fields intact")


func _check_ground_and_lock() -> void:
	var ground := GroundItem.new(GroundItem.Entry.new(&"floor", Vector2i.ZERO,
		[[&"iron_sword", 1, Samples.UNIDENTIFIED]]), 0)
	var inspected := ground.perform(&"Examine")
	var recovered := Inventory.new(1)
	var taken := ground.perform_for(&"Take", recovered)
	_check(inspected.success and inspected.message == "Unknown: Test blade\nThe edge bears old nicks."
		and taken.success and recovered.snapshot() == [[&"iron_sword", 1, Samples.UNIDENTIFIED]],
		"Ground Examine keeps a Unique hidden and Take transfers its complete record")

	var coin_stack := GroundItem.new(GroundItem.Entry.new(&"floor", Vector2i.ZERO, [[&"coins", 3]]), 0)
	var nearly_full := Inventory.new(1)
	nearly_full.add(&"coins", Catalog.COINS.stack_limit - 1)
	var partial := coin_stack.perform_for(&"Take", nearly_full)
	_check(partial.success and partial.message == "2 remain. Moved 1 of Test tokens.\nNo room in the pack."
		and coin_stack.contents.quantity_at(0) == 2 and nearly_full.quantity_at(0) == Catalog.COINS.stack_limit,
		"Partial pickup reorders moved and remaining quantities without losing any coins")

	var door := Door.new(Vector2i.ZERO, Vector2i.DOWN, false, Catalog.HOUSE_KEY, true)
	var bag := Inventory.new(1)
	var hint := door.hint()
	var refusal := door.perform_for(&"Unlock", bag)
	_check(hint == "Oak Key opens this lock" and refusal.message == "Oak Key is required."
		and not refusal.success and refusal.refusal == &"Locked" and door.locked,
		"Translated lock feedback preserves key capitalization and the locked refusal")
	bag.add(Catalog.HOUSE_KEY.id, 1)
	_check(door.perform_for(&"Unlock", bag).success and not door.locked and bag.has_item(Catalog.HOUSE_KEY.id),
		"The original Unlock action uses the stable key ID")


func _check_character() -> void:
	var stats := Stats.create()
	var saved := stats.snapshot()
	var panel := Character.instantiate()
	root.add_child(panel)
	panel.bind(stats)
	panel.show()
	await process_frame
	var title: Label = panel.get_node("Rows/Header/Drag/Title")
	_check(title.text == "Character" and title.atr(title.text) == "Testcharacterpanel"
		and title.get_total_character_count() == "Testcharacterpanel".length(),
		"Godot translates the scene title during shaping and keeps the source text")
	var attribute: Label = panel.get_node("%Attributes/strength/Name")
	var qualifying: Label = panel.get_node("%Attributes/strength/Qualifying")
	_check(attribute.atr(attribute.text) == "Might" and qualifying.atr(qualifying.text) == "10 for equipment",
		"The Character panel translates the live attribute label and gear requirement")
	var sight: Label = panel.get_node("%Exploration/sight_distance/Value")
	var plural := sight.atr(sight.text)
	var changed := stats.set_modifier(Stats.TEMPORARY, &"short_sight", {&"sight_distance": -7})
	_check(plural == "8 test squares" and changed and sight.atr(sight.text) == "1 test square",
		"Live sight distance chooses the locale's plural and singular forms")
	if changed:
		stats.remove_modifier(Stats.TEMPORARY, &"short_sight")
	_check(stats.snapshot() == saved,
		"Translated labels read the same stat IDs and values as the simulation")
	panel.queue_free()
	await process_frame


func _check_map_choice() -> void:
	var menu := MapMenu.instantiate()
	root.add_child(menu)
	menu.populate(MAPS)
	var button := menu.get_node_or_null("Rows/Scroll/Choices/graveyard") as Button
	if _check(button and button.atr(button.text) == "Test graveyard",
			"Maps displays the translated caption for an authored entrance"):
		var chosen: Array = []
		menu.chosen.connect(func(id: StringName, entrance: StringName) -> void: chosen.append([id, entrance]))
		button.pressed.emit()
		_check(chosen == [[&"ashwick", &"graveyard"]],
			"The translated map choice still emits the authored map and entrance IDs")
	menu.queue_free()
	await process_frame


func _check_template_sources() -> void:
	var sword_path := Catalog.IRON_SWORD.resource_path
	var sources: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations_pot_files")
	_check(sword_path in sources and MAPS.resource_path in sources and ASHWICK_PATH in sources,
		"The Godot template includes authored item, map catalog and placement sources")
	var plugins: PackedStringArray = ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray())
	var template := FileAccess.get_file_as_string("res://game/locale/messages.pot").replace("\r\n", "\n")
	_check("res://addons/game_translations/plugin.cfg" in plugins and 'msgid "Oathkeeper"' in template
		and 'msgid "Strength"' in template and 'msgid_plural "{count} tiles"' in template
		and 'msgctxt "Audio volume"' in template,
		"The generated template includes game resources, scripted labels, plurals and scene contexts")
	var merged := ["Waypoint", "Activate", "Deactivate", "Basement Massacre", "Grave watchman",
		"Main hand", "{min}–{max} damage · {rate} attacks/s", "{action} {target}", "Saving was interrupted."]
	_check(_has_template_messages(template, merged),
		"The template includes titles, actions and formatted text added by the merged features")
	var fitting_labels := ["Default", "None", "Preview only"]
	for group in EquipmentCatalog.GROUPS:
		fitting_labels.append(EquipmentCatalog.SLOT_LABELS.get(group, group))
		for path: String in EquipmentCatalog.GROUPS[group]:
			fitting_labels.append(path.get_file().get_basename().capitalize())
	_check(_has_template_messages(template, fitting_labels),
		"The template includes every equipment preview group and model caption")
	var sword := _messages(sword_path)
	var maps := _messages(MAPS.resource_path)
	var ashwick := _messages(ASHWICK_PATH)
	var has_letter := ashwick.any(func(message: String) -> bool:
		return message.begins_with("Father,") and "\n— The sexton" in message)
	_check("Iron sword" in sword and "Oathkeeper" in sword and "Ashwick graveyard" in maps and has_letter,
		"Resource extraction includes authored names, a map entrance and a whole multiline letter")
	_check("iron_sword" not in sword and "oathkeeper" not in sword and "graveyard" not in maps
		and "church_chest" not in ashwick and not (sword + maps + ashwick).any(
			func(message: String) -> bool: return message.begins_with("res://")),
		"Resource extraction omits persistent IDs and asset paths")


func _messages(path: String) -> Array[String]:
	var messages: Array[String] = []
	for entry in ResourceParser.messages_for(path):
		messages.append(entry[0])
	return messages


func _has_template_messages(template: String, messages: Array) -> bool:
	for message: String in messages:
		if not ('msgid "%s"\n' % message) in template:
			printerr("Missing template message ", message)
			return false
	return true


func _check(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
