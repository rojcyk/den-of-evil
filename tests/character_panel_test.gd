extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- character_panel.

const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const CharacterPanel := preload("res://game/ui/character_panel.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const Yard := preload("res://tests/yard_fixture.gd")
const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Passage := preload("res://game/world/passage.gd")
const STR := &"strength"
const CORRUPTION := &"corruption_resistance"
const ASHWICK := &"ashwick"
const GOLD_FIND := &"gold_find"
const DESKTOP := Vector2i(1280, 720)

var _game: Game
var _panel: CharacterPanel
var _settings: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings = "user://character-panel-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _mount()
	_key(KEY_C)
	await _ticks()
	_fixed_copy_values()
	_click(_panel.close)
	await _live_values()
	await _layouts_and_drag()
	await _travel_and_restore()
	await _unmount()
	YardCatalog.install()
	await _mount(true)
	await _preferences_and_routing()
	await _containers()
	await _unmount()
	if FileAccess.file_exists(_settings):
		DirAccess.remove_absolute(_settings)
	print("Character panel tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _fixed_copy_values() -> void:
	var stats := _game.manager.session.stats
	var starting := _game.manager.snapshot()
	var rows := _rows()
	var world := _world_stamp()
	var copy := [&"iron_sword", 1, Samples.KNOWN]
	stats.set_modifier(Stats.TEMPORARY, &"potion", {STR: 20})
	_check(stats.set_gear([copy]) and not stats.gear_active(Samples.KNOWN.instance_id)
		and _strength("30", "10") and _sources() == "Base 10 Permanent 0 Gear 0 Temporary +20"
		and _no_hidden_values(),
		"The open panel keeps the identified sword dormant below qualifying Strength")
	stats.set_modifier(Stats.PERMANENT, &"training", {STR: 15})
	stats.set_modifier(Stats.EQUIPMENT, &"utility", {&"walking_speed": 25, &"sight_distance": 3,
		&"light_radius": 4, &"light_duration": 5, &"magic_find": 6, &"gold_find": 7, &"item_quantity": 77})
	var active := _game.manager.snapshot()
	_check(stats.gear_active(Samples.KNOWN.instance_id) and _strength("47", "27")
		and _sources() == "Base 10 Permanent +15 Gear +2 Temporary +20" and _utility_values()
		and stats.effective(&"item_quantity") == 77 and _no_hidden_values(),
		"Qualifying the sword updates the open source breakdown while utility stats keep their units and hide quantity")
	_check(stats.set_gear([]) and _strength("45", "25") and _utility_values() and _rows() == rows
		and _world_stamp() == world, "Removing the fixed copy removes only its own bonus without recreating rows")
	for attempt in 2:
		_check(_game.manager.restore(active).is_empty() and _game.manager.session.stats.gear_active(Samples.KNOWN.instance_id)
			and _strength("47", "27") and _utility_values() and _rows() == rows and _no_hidden_values(),
			"Restore %d rebinds visible fixed-copy values once without exposing internal rows" % (attempt + 1))
	_check(_game.manager.restore(starting).is_empty() and _strength("10", "10"),
		"Reset the fixed-copy scenario before the prior panel cases")


func _utility_values() -> bool:
	return _value(&"walking_speed").text == "125%" and _value(&"sight_distance").text == "11 tiles" \
		and _value(&"light_radius").text == "+4%" and _value(&"light_duration").text == "+5%" \
		and _value(&"magic_find").text == "+6%" and _value(GOLD_FIND).text == "+7%"


func _no_hidden_values() -> bool:
	for label in _panel.find_children("*", "Label", true, false):
		var text: String = label.text.to_lower()
		if "holy" in text or "item quantity" in text or "item level" in text or "dormant" in text or "77" in text:
			return false
	return true


func _live_values() -> void:
	var stats := _game.manager.session.stats
	var world := _world_stamp()
	_click(_game.hud.character)
	if not _check(_panel.visible and _strength("10", "10") and not paused and _world_stamp() == world,
			"Clicking Character shows the default values and leaves the world running"):
		return
	var strip: Button = _game.hud.get_node("Maps")
	_check(_game.hud.character.get_global_rect().position.y >= strip.get_global_rect().end.y
		and _game.hud.character.theme_type_variation == &"ToolbarButton"
		and _panel.theme_type_variation == &"WindowFrame" and _panel.close.theme_type_variation == &"WindowClose",
		"Character sits below Maps and uses the shared toolbar, window and close styles")
	var revisions: Array[bool] = []
	var changed := func() -> void: revisions.append(true)
	stats.changed.connect(changed)
	stats.set_base(STR, 40)
	stats.set_modifier(Stats.PERMANENT, &"training", {STR: 4, &"vitality": 3, &"cold_resistance": -20})
	stats.set_modifier(Stats.EQUIPMENT, &"ring", {STR: 10, &"intelligence": 2, &"armor": 9, &"fire_resistance": 100})
	var rows := _rows()
	var before := stats.snapshot()
	revisions.clear()
	stats.set_modifier(Stats.TEMPORARY, &"potion", {STR: 7})
	_check(_strength("61", "54") and _sources() == "Base 40 Permanent +4 Gear +10 Temporary +7"
		and revisions.size() == 1 and _listener_count(stats) == 1 and _rows() == rows,
		"One added source updates Strength once and keeps the existing rows")
	var expected := ["61", "10", "13", "12", "10", "115", "56", "9", "+75%", "-20%", "0%", "0%", "0%",
		"0%", "0%", "5%", "100%", "8 tiles", "0%", "0%", "0%", "0%"]
	var names := ["Strength", "Dexterity", "Vitality", "Intelligence", "Willpower", "Max Health", "Max Mana",
		"Armor", "Fire", "Cold", "Lightning", "Poison", "Corruption", "Accuracy", "Evasion", "Critical Chance",
		"Walking Speed", "Sight Distance", "Light Radius", "Light Duration", "Magic Find", "Gold Find"]
	_check(rows.size() == 22 and _row_names() == names and _values() == expected
		and _panel.get_node_or_null("%Resistances/holy_resistance") == null and _visible_row(CORRUPTION),
		"The expanded panel shows attributes, vitals, resistances, combat, exploration and loot")
	_check(stats.remove_modifier(Stats.TEMPORARY, &"potion") and _strength("54", "54")
		and _sources() == "Base 40 Permanent +4 Gear +10 Temporary 0"
		and revisions.size() == 2 and _listener_count(stats) == 1 and _rows() == rows and stats.snapshot() == before,
		"One removal restores the effective value and leaves qualifying Strength and other sources intact")
	stats.changed.disconnect(changed)
	_click(_panel.close)
	_check(not _panel.visible and _listener_count(stats) == 0 and _world_stamp() == world,
		"Close disconnects the reader without changing stats, movement or zoom")
	_key(KEY_C)
	_check(_panel.visible and _listener_count(stats) == 1 and _strength("54", "54") and _rows() == rows
		and stats.snapshot() == before, "Reopening subscribes once and preserves the exact rows and stats")


func _layouts_and_drag() -> void:
	if not _panel.visible:
		_key(KEY_C)
	var world := _world_stamp()
	await _resize(Vector2i(400, 480))
	var scroll := _panel.scroll
	var point := scroll.get_global_rect().get_center()
	_check(_fits(_value(STR)) and _fits(_panel.close), "Strength and Close fit at narrow desktop size")
	Inputs.click(root, point)
	for step in 30:
		if _visible_row(CORRUPTION):
			break
		Inputs.mouse_button(root, point, MOUSE_BUTTON_WHEEL_DOWN, true)
		Inputs.mouse_button(root, point, MOUSE_BUTTON_WHEEL_DOWN, false)
		await _ticks()
	_check(scroll.scroll_vertical > 0 and _visible_row(CORRUPTION) and _fits(_panel.close) and _world_stamp() == world,
		"The mouse wheel reaches Corruption with Close available and leaves route and zoom unchanged")
	_click(_panel.close)
	await _resize(Vector2i(320, 568))
	await _tap(_game.hud.character)
	await _ticks()
	var attributes := _panel.get_node("%Attributes")
	var separator: HSeparator
	for child in attributes.get_children():
		if child is HSeparator and scroll.get_global_rect().encloses(child.get_global_rect()):
			separator = child
			break
	if _check(separator != null and _fits(_value(STR)) and _fits(_panel.close),
			"A visible attribute separator, Strength and Close fit in portrait"):
		var before := scroll.scroll_vertical
		await _swipe(separator.get_global_rect().get_center(), -9)
		_check(scroll.scroll_vertical > before and _world_stamp() == world,
			"A portrait touch swipe starting directly on an attribute divider scrolls without world input")
	await _resize(Vector2i(568, 320))
	_check(_panel.visible and _fits(_panel.close), "The open panel and Close stay reachable after rotation")
	for attempt in 6:
		if _visible_row(CORRUPTION):
			break
		var area := scroll.get_global_rect()
		await _swipe(area.position + area.size * Vector2(0.55, 0.83), -11)
	_check(_visible_row(CORRUPTION) and _fits(_panel.close) and _world_stamp() == world,
		"Landscape touch scrolling reaches Corruption with Close in view and no world input")
	for attempt in 6:
		if _visible_row(GOLD_FIND):
			break
		var area := scroll.get_global_rect()
		await _swipe(area.position + area.size * Vector2(0.55, 0.83), -11)
	_check(_visible_row(GOLD_FIND) and _fits(_panel.close) and _world_stamp() == world,
			"Landscape touch scrolling reaches Gold Find with no world input")
	await _tap(_panel.close)
	_check(not _panel.visible and _world_stamp() == world, "Touch Close returns to the same tile, route and zoom")
	await _resize(Vector2i(320, 568))
	_key(KEY_C)
	await _ticks()
	var stats := _game.manager.session.stats
	var grab := _start_drag(Vector2(-4, 5))
	var dragged := _panel.position
	stats.set_modifier(Stats.TEMPORARY, &"during_drag", {STR: 7})
	await _ticks()
	_check(_panel.header.dragging and _panel.position == dragged and _strength("61", "54")
		and _fits(_panel.close), "Changing a source during a compact header drag updates values without displacing the grip")
	Inputs.mouse_button(root, grab, MOUSE_BUTTON_LEFT, false)
	stats.remove_modifier(Stats.TEMPORARY, &"during_drag")
	await _resize(DESKTOP)
	grab = _start_drag(Vector2(-110, 30))
	Inputs.mouse_button(root, grab, MOUSE_BUTTON_LEFT, false)
	await _ticks()
	var saved := _saved_position()
	_check(saved == _panel.position and saved == _panel.header.preferred,
		"Releasing the title bar saves the committed position")
	grab = _start_drag(Vector2(-60, -20))
	root.focus_exited.emit()
	Inputs.mouse_button(root, grab, MOUSE_BUTTON_LEFT, false)
	_check(not _panel.header.dragging and _panel.position == saved and _saved_position() == saved,
		"Losing focus cancels a drag and preserves its last committed position")


func _travel_and_restore() -> void:
	var stairs := CellarFixture.reveal(_game)
	if not _check(stairs != null, "Reveal the cellar stairs before starting the drag"):
		return
	var manager := _game.manager
	var stats := manager.session.stats
	var rows := _rows()
	var saved := manager.snapshot()
	var grab := _start_drag(Vector2(-45, -12))
	var preferred := _panel.header.preferred
	if _check(await _passage(stairs, &"ashwick_cellar"), "Enter the actual Ashwick storage cellar"):
		Inputs.mouse_button(root, grab, MOUSE_BUTTON_LEFT, false)
		_check(not _panel.header.dragging and _panel.header.preferred == preferred and _saved_position() == preferred
			and manager.session.stats == stats and _panel.visible and _strength("54", "54")
			and _rows() == rows and _listener_count(stats) == 1,
			"Cellar entry cancels the drag and keeps current rows, sources and one listener")
		var exit := _game.yard.targets_by_id.get(&"stairs") as Passage
		_check(await _passage(exit, ASHWICK) and _strength("54", "54") and _rows() == rows
			and _listener_count(stats) == 1, "Returning through the cellar stairs keeps the same values and rows")
	else:
		Inputs.mouse_button(root, grab, MOUSE_BUTTON_LEFT, false)
	var restored := saved.duplicate(true)
	restored.stats.base[STR] = 45
	for attempt in 2:
		var old := manager.session.stats
		if not _check(manager.restore(restored).is_empty() and manager.session.stats != old
				and _strength("59", "59") and _rows() == rows and _listener_count(old) == 0
				and _listener_count(manager.session.stats) == 1, "Restore %d rebinds the open panel to one new stats object" % (attempt + 1)):
			return
		old.set_base(STR, 95)
		_check(_strength("59", "59") and manager.snapshot() == restored, "Changing an old stats object leaves restored values alone")
	var live := manager.session.stats
	var malformed := restored.duplicate(true)
	malformed.stats.base[STR] = "invalid"
	_check(not manager.restore(malformed).is_empty() and manager.session.stats == live and _strength("59", "59")
		and _listener_count(live) == 1 and _rows() == rows, "A rejected restore leaves the reader bound to the live session")
	var legacy := restored.duplicate(true)
	legacy.version = 16
	legacy.erase("stats")
	legacy.erase("stash")
	legacy.erase("run_id")
	legacy.erase("routes")
	legacy.erase("pools")
	legacy.erase("combat")
	_check(manager.restore(legacy).is_empty() and _strength("10", "10") and _rows() == rows,
		"A compatible version 16 checkpoint shows documented default attributes")


func _preferences_and_routing() -> void:
	var hud := _game.hud
	var world := _world_stamp()
	var pointer = _game.get_node("WorldPointer")
	var point := Vector2(360, 390)
	Inputs.touch(root, point, true)
	_check(pointer._touch != null and not pointer._hold.is_stopped(), "A world tap and hold is pending before the shortcut")
	_key(KEY_C)
	Inputs.touch(root, point, false)
	await _ticks()
	_check(_panel.visible and pointer._touch == null and pointer._hold.is_stopped()
		and not hud.action_menu.visible and _world_stamp() == world, "C cancels the unfinished world tap and hold")
	_check(_panel.position == _saved_position(), "The committed panel position is restored in a fresh scene")
	_key(KEY_C, true)
	_check(_panel.visible, "A native C repeat leaves the panel open")
	_click(hud.gear)
	_key(KEY_C)
	_check(not hud.character.visible and not _panel.visible and hud.character.button_pressed and paused,
		"Settings hides Character and the shortcut cannot toggle it while hidden")
	_click(hud.gear)
	_check(_panel.visible and not paused, "Closing Settings restores the open panel and resumes the world")
	_click(hud.items.backpack)
	_check(hud.items.bag.visible and not _panel.visible and not hud.character.button_pressed, "Backpack replaces Character")
	var bindings := InputMap.action_get_events(&"toggle_character")
	InputMap.action_erase_events(&"toggle_character")
	var replacement := InputEventKey.new()
	replacement.keycode = KEY_V
	InputMap.action_add_event(&"toggle_character", replacement)
	_key(KEY_C)
	var ignored := not _panel.visible
	_key(KEY_V)
	_check(ignored and _panel.visible and not hud.items.bag.visible, "Native shortcut follows the action binding and hides Backpack")
	InputMap.action_erase_events(&"toggle_character")
	for binding in bindings:
		InputMap.action_add_event(&"toggle_character", binding)
	_key(KEY_C)
	_check(not _panel.visible and not paused, "Restoring the original C binding dismisses Character")


func _containers() -> void:
	var hud := _game.hud.items
	if not _check(Yard.open_yard_chest(_game), "Open the test yard chest with the real interaction command"):
		return
	var chest := _game.yard.chest
	var snapshot := chest.contents.snapshot()
	var bag := _game.items.bag.snapshot()
	var openings: Array[bool] = []
	hud.opened.connect(func() -> void: openings.append(true))
	var world := _world_stamp()
	_key(KEY_C)
	_check(_panel.visible and not hud.bag.visible and not hud.container.visible
		and _game.items.container == chest and chest.is_open and _world_stamp() == world,
		"Character hides both inventory windows while retaining chest access")
	_check(Yard.resolve(_game, chest, &"Examine") and not Yard.resolve(_game, chest, &"Open")
		and _panel.visible and not hud.container.visible and openings.is_empty(),
		"Examine and an unavailable Open leave the hidden inventory windows alone")
	_check(Yard.resolve(_game, chest, &"Search") and openings.size() == 1
		and _game.items.container == chest and hud.bag.visible and hud.container.visible and not _panel.visible
		and chest.contents.snapshot() == snapshot and _game.items.bag.snapshot() == bag
		and _game.walk.tile == chest.tile + chest.facing and not _game.walk.is_moving(),
		"Successful Search restores both windows once and leaves both sets of slots intact")
	var loot := _game.world.spawn_loot(_game.actor.location, [[&"coins", 5]])
	if not _check(loot != null and Yard.resolve(_game, loot, &"Open"), "Open a one-slot-of-loot bag"):
		return
	var contents := loot.contents.snapshot()
	_key(KEY_C)
	openings.clear()
	_check(_panel.visible and not hud.container.visible and _game.items.container == loot
		and Yard.resolve(_game, loot, &"Open") and openings.size() == 1 and not _panel.visible
		and hud.bag.visible and hud.container.visible and loot.contents.snapshot() == contents,
		"Reopening the same held loot bag restores both windows once without transferring an item")
	_key(KEY_C)
	_game.world.remove_target(loot)
	_click(_panel.close)
	_check(not _panel.visible and not hud.container.visible and _game.items.container == null,
		"Closing Character cannot revive access after the held target is removed")


func _passage(target: Passage, destination: StringName) -> bool:
	if not target or not _game.actor.interact(target, target.action):
		return false
	for tick in 1800:
		if _game.yard.definition.map_id == destination:
			return true
		if tick % 8 == 0:
			OS.delay_usec(1000)
		await physics_frame
	return false


func _listener_count(stats: Stats) -> int:
	return stats.changed.get_connections().filter(func(connection: Dictionary) -> bool:
		return connection.callable.get_object() == _panel).size()


func _rows() -> Array[Node]:
	var result: Array[Node] = []
	for group in ["%Attributes", "%Vitals", "%Resistances", "%Combat", "%Exploration", "%Loot"]:
		for child in _panel.get_node(group).get_children():
			if child is HFlowContainer:
				result.append(child)
	return result


func _row_names() -> Array[String]:
	var result: Array[String] = []
	for row in _rows():
		result.append(row.get_node("Name").text)
	return result


func _values() -> Array[String]:
	var result: Array[String] = []
	for row in _rows():
		result.append(row.get_node("Value").text)
	return result


func _strength(effective: String, qualifying: String) -> bool:
	var row := _value(STR).get_parent()
	return _value(STR).text == effective and row.get_node("Qualifying").text == "For gear " + qualifying


func _value(stat: StringName) -> Label:
	for row in _rows():
		if row.name == stat:
			return row.get_node("Value") as Label
	return null


func _visible_row(stat: StringName) -> bool:
	var row := _value(stat).get_parent() as Control
	return row.is_visible_in_tree() and _fits(row) and _panel.scroll.get_global_rect().encloses(row.get_global_rect())


func _sources() -> String:
	var label: Label = _panel.get_node("%Attributes/strength_sources")
	return " ".join(label.text.replace("\u00a0", " ").split(" ", false))


func _world_stamp() -> Array:
	return [_game.actor.location.key(), _game.actor.destination.key(), _game.walk.route_revision,
		_game.walk.is_moving(), _game.camera._zoom, _game.camera.global_rotation_degrees]


func _fits(control: Control) -> bool:
	return root.get_visible_rect().encloses(control.get_global_rect())


func _saved_position() -> Vector2:
	var config := ConfigFile.new()
	if config.load(_settings) != OK:
		return Vector2.INF
	return config.get_value("display", "character_position", Vector2.INF)


func _mount(yard := false) -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _settings
	if yard:
		Yard.add_unkeyed_yard(_game)
	root.add_child(_game)
	current_scene = _game
	_panel = _game.hud.character_panel
	await _resize(DESKTOP)


func _unmount() -> void:
	current_scene = null
	_game.queue_free()
	await _ticks(4)
	paused = false


func _resize(dimensions: Vector2i) -> void:
	root.min_size = Vector2i.ZERO
	root.size = dimensions
	await _ticks(5)


func _start_drag(delta: Vector2) -> Vector2:
	var start := _panel.header.get_global_rect().get_center()
	Inputs.hover(root, start)
	Inputs.mouse_button(root, start, MOUSE_BUTTON_LEFT, true)
	Inputs.hover(root, start + delta)
	return start + delta


func _click(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	Inputs.hover(root, center)
	Inputs.click(root, center)


func _tap(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	_touch(center, true)
	await _ticks()
	_touch(center, false)
	await _ticks()


func _touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	Input.parse_input_event(event)


func _swipe(start: Vector2, step: float) -> void:
	_touch(start, true)
	await _ticks()
	var point := start
	for index in 11:
		var event := InputEventScreenDrag.new()
		event.relative = Vector2(0, step)
		event.screen_relative = event.relative
		point += event.relative
		event.position = point
		Input.parse_input_event(event)
		await _ticks()
	_touch(point, false)
	await _ticks(12)


func _key(code: Key, echo := false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		event.echo = echo and down
		root.push_input(event, true)


func _ticks(count := 1) -> void:
	for tick in count:
		await physics_frame
		await process_frame


func _check(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
