extends SceneTree
## Preview entrances and fitting use the same world, input and save paths as play.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Catalog := preload("res://game/world/maps.tres")
const Placement := preload("res://game/world/map_placement.gd")
const Door := preload("res://game/world/door.gd")
const Target := preload("res://game/world/interactable.gd")
const Station := preload("res://game/world/previews/fitting_station.gd")
const EquipmentPreview := preload("res://game/ui/equipment_preview.gd")
const Gear := preload("res://game/world/previews/equipment_catalog.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const WINGS := {&"undercroft": &"east_wing", &"abandoned_crypt": &"crypt_wing", &"dirty_cave": &"cave_wing"}
const THEMES := [&"undercroft", &"abandoned_crypt", &"dirty_cave", &"forest", &"houses", &"npcs", &"loot", &"equipment"]
const HOMES := [&"spinney", &"weaver", &"cottage", &"croft", &"byre"]
const VEGETATION := [
	&"birch", &"blackpine", &"ash", &"ash_with_rope", &"windpine", &"cedar", &"proving_tree",
	&"juniper", &"hazel", &"thorn", &"briar",
	&"grass_bent", &"grass_short", &"rushes", &"grass_dry", &"grass_seed", &"grass_thick", &"grass_edge",
	&"grass_corner",
]
const PEOPLE := [
	&"blacksmith", &"merchant", &"priest", &"skeleton_unarmed", &"skeleton_priest", &"skeleton_mage",
	&"skeleton_archer", &"skeleton_sword_shield", &"skeleton_two_handed_mace", &"skeleton_knight",
	&"zombie_fresh", &"zombie_decayed", &"zombie_crawler",
]
const LOOT := [&"house_key", &"chest_key", &"rope", &"loot_bag", &"coins"]
const ACTION := &"Preview equipment"
const STEP := 1.0 / 60.0

var _game: Game
var _folder: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = ProjectSettings.globalize_path("user://preview-suite-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate preview profiles"):
		root.size = Vector2i(1280, 720)
		_game = Main.instantiate() as Game
		_game.saves.directory = _folder
		_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
		root.add_child(_game)
		_game.set_physics_process(false)
		await _frames()
		if _check(_playing(&"ashwick"), "Begin with a clean live world"):
			await _maps()
			_inventory()
			await _houses()
			await _resume_rows()
			await _equipment()
		_game.queue_free()
		await _frames()
		paused = false
		for file in DirAccess.get_files_at(_folder):
			DirAccess.remove_absolute(_folder.path_join(file))
		_check(DirAccess.remove_absolute(_folder) == OK, "Remove the isolated preview profile")
	print("Preview tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _maps() -> void:
	var bag := _game.items.bag
	bag.add(&"coins", 29)
	var slots := bag.snapshot()
	for id: StringName in THEMES:
		if not _check(await _select_map(id), "Reach %s Scene through Maps" % id):
			continue
		var source: WeakRef = weakref(_game.yard)
		var scene_tile: Vector2i = _game.walk.tile
		if _check(await _select_map(id, true) and _game.walk.tile != scene_tile
				and source.get_ref() == null, "Reach %s Rows and release the old view" % id):
			_check(await _select_map(id) and _game.walk.tile == scene_tile and bag.snapshot() == slots,
				"Return to %s Scene with the same bag" % id)
	var before := _game.manager.snapshot()
	_check(not _game.manager.visit_map(&"not_a_map", &"rows").is_empty()
		and not _game.manager.visit_map(&"ashwick", &"rows").is_empty()
		and not _game.manager.visit_map(&"forest", &"not_an_entrance").is_empty()
		and _game.manager.snapshot() == before, "Reject unknown maps and entrances without changing the source")

	root.min_size = Vector2i.ZERO
	root.size = Vector2i(320, 568)
	_press(KEY_M)
	await _frames()
	var menu := _game.hud.map_menu
	var button := menu._row_buttons[&"undercroft"]
	menu._scroll.ensure_control_visible(button)
	await _frames()
	var scroll_before := menu._scroll.scroll_vertical
	await _swipe(button.get_global_rect().get_center(), Vector2(0, -9))
	_check(menu.visible and paused and menu._scroll.scroll_vertical > scroll_before
		and _game.manager.snapshot() == before, "Swiping over a Maps jump scrolls without travelling")
	menu._scroll.ensure_control_visible(button)
	await _frames()
	await _tap(button.get_global_rect().get_center())
	_check(_playing(&"undercroft") and _game.walk.tile == _game.yard.entrances[&"rows"]
		and not paused and not menu.visible, "Touch tap takes the Maps jump at 320 by 568")
	if menu.visible:
		_press(KEY_ESCAPE)
	root.size = Vector2i(1280, 720)
	await _frames()


func _inventory() -> void:
	var gallery := Catalog.definition_for(&"asset_map")
	for id: StringName in WINGS:
		var wing: StringName = WINGS[id]
		var preview := Catalog.definition_for(id)
		var models: Dictionary[StringName, Placement] = _index(preview.placements)
		var bounds := Rect2i()
		for region in gallery.regions:
			if region.id == wing:
				bounds = region.bounds
		var good := bounds.has_area()
		var count := 0
		for original in gallery.placements:
			if not bounds.has_point(original.tile):
				continue
			count += 1
			var sample: Placement = models.get(StringName("row_" + original.id))
			good = good and sample != null and sample.tile == original.tile and sample.size == original.size \
				and sample.kind == original.kind and sample.model_path == original.model_path and sample.facing == original.facing
		_check(good and count > 0, "The complete %s wing keeps its authored display and interactions" % id)

	var forest := _index(Catalog.definition_for(&"forest").placements)
	var exhibits := _index(gallery.placements)
	var forest_rows := [&"birch", &"juniper", &"grass_bent"]
	_check(VEGETATION.all(func(id: StringName) -> bool:
		return (forest.has(id) and forest[id].model_path == exhibits[id].model_path
			and forest[id].tile.y in [forest[forest_rows[0]].tile.y, forest[forest_rows[1]].tile.y, forest[forest_rows[2]].tile.y]))
		and forest[&"row_rock"].model_path == exhibits[&"rock"].model_path, "Forest rows include every grass, shrub, tree and rock")
	var people := _index(Catalog.definition_for(&"npcs").placements)
	_check(PEOPLE.all(func(id: StringName) -> bool:
		if not people.has(id) or people[id].model_path != exhibits[id].model_path:
			return false
		var family := String(id).get_slice("_", 0)
		var first := &"skeleton_unarmed" if family == "skeleton" else (&"zombie_fresh" if family == "zombie" else &"blacksmith")
		return people[id].tile.y == people[first].tile.y),
		"NPCs align every villager, skeleton and zombie by type")
	var loot := _index(Catalog.definition_for(&"loot").placements)
	_check(LOOT.all(func(id: StringName) -> bool:
		var spill: Placement = loot.get(StringName("spill_" + id))
		return (loot.has(id) and spill and loot[id].model_path == exhibits[id].model_path
			and spill.model_path == loot[id].model_path and loot[id].kind == Placement.Kind.DECORATION
			and spill.kind == Placement.Kind.DECORATION)), "Loot shows all five floor samples without creating collectibles")

	var equipment := _index(Catalog.definition_for(&"equipment").placements)
	var roster := {}
	for group: String in Gear.GROUPS:
		for path: String in Gear.GROUPS[group]:
			roster[path] = true
	var rows := Gear.display_rows()
	var row_paths := {}
	var families := {}
	for i in rows.size():
		var paths: Array = rows[i]
		var family := _equipment_row_family(paths.front()) if not paths.is_empty() else ""
		var separate := not family.is_empty() and not families.has(family)
		families[family] = true
		var z := -56 - 3 * i - (3 if i >= 9 else 0)
		var x := -4 * floori(paths.size() / 2.0)
		for path: String in paths:
			separate = separate and roster.has(path) and not row_paths.has(path) and _equipment_row_family(path) == family
			row_paths[path] = true
			var id := StringName("gear_" + path.get_file().get_basename())
			for placements: Dictionary in [equipment, exhibits]:
				var sample := placements.get(id) as Placement
				separate = separate and sample and sample.model_path == path and sample.kind == Placement.Kind.SCENERY \
					and sample.facing == Placement.Facing.NORTH and sample.footprint() == Rect2i(x, z, 1, 1)
			x += 4
		_check(separate, "Both galleries give %s a separate row at Z = %d" % [family, z])
	_check(rows.size() == 38 and row_paths.size() == roster.size(),
		"All fitted options occupy 38 dedicated rows shared by the two galleries")
	var missing := PackedStringArray()
	var expected := 0
	for folder in ["headgear", "armor", "gloves", "belts", "pants", "boots", "weapons"]:
		var dir := "res://game/characters/".path_join(folder)
		for file in DirAccess.get_files_at(dir):
			if file.get_extension() != "tscn" or file == "preview.tscn" or file.begins_with("grip_"):
				continue
			expected += 1
			if not roster.has(dir.path_join(file)):
				missing.append(file)
	_check(missing.is_empty() and expected == 117 and roster.size() == expected
			and equipment.has(&"mannequin") and equipment[&"mannequin"].model_path.ends_with("/mannequin.glb"),
		"The 117 fitted samples and the mannequin are all available (missing %s)" % str(missing))


func _equipment_row_family(path: String) -> String:
	var name := path.get_file().get_basename()
	var material := name.get_slice("_", 0)
	var folder := path.get_base_dir().get_file()
	if folder != "weapons":
		return "%s %s" % [material, folder]
	# Match the longest names first so one- and two-handed items stay separate.
	for kind: String in [
			"two_handed_axe", "two_handed_sword", "two_handed_hammer", "large_shield", "small_shield",
			"axe", "sword", "club", "dagger", "spear"]:
		if name.ends_with("_" + kind):
			return "%s %s" % [material, kind]
	return ""


func _index(samples: Array[Placement]) -> Dictionary[StringName, Placement]:
	var result: Dictionary[StringName, Placement] = {}
	for p in samples:
		result[p.id] = p
	return result


func _houses() -> void:
	if not _check(await _select_map(&"houses"), "Start on the house street"):
		return
	for site: StringName in HOMES:
		var door := _game.yard.targets_by_id.get(StringName(site + "_entry")) as Door
		var roof := _game.yard.placements.get(StringName(site + "_roof")) as Placement
		if not _check(door != null, "Find the %s entrance door" % site):
			continue
		var outside := door.tile + door.facing
		if not _check(door and roof and roof.footprint().has_point(door.tile) and await _move(outside),
				"Walk to the furnished %s from the shared street" % site):
			continue
		_check(await _move(door.tile) and door.is_open and await _move(outside), "Enter and leave %s through its front door" % site)
	_check(await _select_map(&"houses", true) and _game.yard.targets_by_id.has(&"cottage_door")
			and _game.yard.targets_by_id.has(&"chair"), "House comparisons retain working doors and furnishings")


func _resume_rows() -> void:
	if not _check(await _select_map(&"undercroft"), "Revisit the original basement layout"):
		return
	var route := Vector2i(-5, -3)
	var door := _game.yard.targets_by_id.get(&"chantry") as Door
	if not _check(await _move(route) and door and door.is_open and await _select_map(&"undercroft", true),
			"Open the basement scene door, then jump to its detached rows"):
		return
	var snapshot := _game.manager.snapshot()
	var path := _folder.path_join("at-rows.doe")
	var success := _game.manager.write_snapshot(path).is_empty() and await _select_map(&"ashwick") \
		and _game.manager.load_snapshot(path).is_empty()
	await _frames()
	_check(success and _game.manager.snapshot() == snapshot and not _game.yard.targets_by_id.has(&"chantry"),
		"Resume at detached rows with the same snapshot and the scene unloaded")
	_check(await _select_map(&"undercroft") and (_game.yard.targets_by_id.get(&"chantry") as Door).is_open,
		"The scene door keeps its state when leaving, saving and returning from Rows")


func _equipment() -> void:
	if not _check(await _select_map(&"equipment"), "Reach the fitting shop"):
		return
	var station := _game.yard.targets_by_id.get(&"fitting_station") as Station
	var prompt := _game.hud.fitting_prompt
	if not _check(station and prompt.visible, "The fitting shop exposes a clickable anvil prompt"):
		return
	var results: Array[bool] = []
	var observe := func(target: Target, action: StringName, result: Target.Result) -> void:
		if target == station and action == ACTION:
			results.append(result.success)
	_game.actor.resolved.connect(observe)
	_click(prompt)
	_check(_game.walk.is_moving() and not _game.hud.equipment_preview,
		"Clicking the fitting prompt starts the approach before opening the window")
	var away := _game.walk.tile + Vector2i(1, 0)
	_check(await _move(away) and not _game.hud.equipment_preview and results.is_empty(),
		"Redirecting the approach cancels the unsatisfied fitting action")
	_click(prompt)
	await _advance_until_still()
	var picker := _game.hud.equipment_preview
	if not _check(picker and paused and results == [true] and picker.slots.size() == Gear.GROUPS.size(),
			"Retry opens one paused window with all nine independent selectors"):
		return
	_game.actor.resolved.disconnect(observe)
	var snapshot := _game.manager.snapshot()
	var player_hat := _game.figure.get_node("Model/Rig/Skeleton3D/Hood") as MeshInstance3D
	var world_hat := player_hat.mesh
	var grip := "Model/Rig/Skeleton3D/"
	var bare_sword := await _choose_slot(picker.slots["One-handed"], 8)
	var bare_shield := await _choose_slot(picker.slots["Shields"], 4)
	var hands := picker.figure.get_node(grip + "BodyHands") as MeshInstance3D
	_check(bare_sword and bare_shield and picker.slots["Gloves"].selected == 0
		and hands.mesh.resource_path.begins_with("res://game/characters/weapons/grip_pair_hands.glb")
		and picker.figure.has_node(grip + "Grip_R/Item") and picker.figure.has_node(grip + "Grip_L/Item"),
		"The bare hands grip the sword and shield together")
	var gloves := 3
	var first := await _choose_slot(picker.slots["Headgear"], 4)
	var second := await _choose_slot(picker.slots["Armor"], 1)
	var third := await _choose_slot(picker.slots["Gloves"], gloves)
	var sword := await _choose_slot(picker.slots["One-handed"], 8)
	var shield := await _choose_slot(picker.slots["Shields"], 4)
	var held_main := picker.figure.get_node_or_null(grip + "Grip_R/Item") as Node3D
	var held_off := picker.figure.get_node_or_null(grip + "Grip_L/Item") as Node3D
	_check(first and second and third and sword and shield and held_main and held_off
		and held_main.scene_file_path.ends_with("/iron_sword.glb") and held_off.scene_file_path.ends_with("/iron_wall_large_shield.glb")
		and picker.slots["Headgear"].selected == 4 and picker.slots["Armor"].selected == 1
		and picker.slots["Gloves"].selected == gloves, "Mouse dropdowns combine garments, an iron sword and a wall shield")
	_check(await _choose_slot(picker.slots["Two-handed"], 2) and picker.slots["One-handed"].selected == 0
		and picker.slots["Shields"].selected == 0 and not picker.figure.has_node(grip + "Grip_L/Item"),
		"Choosing the two-handed axe releases both conflicting hand slots")
	var yaw: float = picker.figure.rotation.y
	_click(picker.turn_right)
	_check(not is_equal_approx(picker.figure.rotation.y, yaw), "The turn control rotates only the preview")
	_check(await _choose_slot(picker.slots["Shields"], 4) and picker.slots["Two-handed"].selected == 0,
		"Choosing a shield clears the two-handed axe")
	await _check_swords_and_spears(picker, grip)
	_check(_game.manager.snapshot() == snapshot and player_hat.mesh == world_hat,
		"Fitting and rotation leave inventory, world state and the live traveller untouched")

	root.size = Vector2i(320, 568)
	await _frames()
	var slot: OptionButton = picker.slots["Headgear"]
	var popup := slot.get_popup()
	var openings := [0]
	popup.about_to_popup.connect(func() -> void: openings[0] += 1)
	var scroll := picker._fields.get_parent() as ScrollContainer
	scroll.ensure_control_visible(slot)
	await _frames()
	var prior := slot.selected
	var scroll_before := scroll.scroll_vertical
	await _swipe(slot.get_global_rect().get_center(), Vector2(0, -9))
	_check(scroll.scroll_vertical > scroll_before and openings[0] == 0 and not popup.visible and slot.selected == prior
		and _game.manager.snapshot() == snapshot, "A vertical swipe over an equipment slot only scrolls the picker")
	scroll.ensure_control_visible(slot)
	await _frames()
	await _tap(slot.get_global_rect().get_center())
	_check(popup.visible and openings[0] == 1 and slot.selected == prior, "A tap on the slot opens its native popup at phone width")
	popup.hide()
	await _frames()
	_click(picker.reset)
	_check(_all_default() and not picker.figure.has_node(grip + "Grip_L/Item")
		and not picker.figure.has_node(grip + "Grip_R/Item"), "Reset removes the selected equipment")
	_press(KEY_ESCAPE)
	await _frames()
	_check(not _game.hud.equipment_preview and not paused, "Escape closes and releases the preview window")
	root.size = Vector2i(1280, 720)
	await _frames()
	_click(prompt)
	await _advance_until_still()
	_check(_all_default(), "Reopening the fitting shop starts with a fresh outfit")
	_check(await _select_map(&"asset_map") and not _game.hud.equipment_preview and not paused,
		"Maps can leave the equipment preview without keeping the fitted state")


func _check_swords_and_spears(picker: EquipmentPreview, rig: String) -> void:
	var choices := picker.slots["Two-handed"]
	_check(await _choose_slot(picker.slots["Gloves"], 0) and choices.item_count == 10,
		"The selector adds the four new two-handed options and can preview them with bare hands")
	var outfits := {
		6: ["iron_two_handed_sword", "two_handed_sword"],
		7: ["wooden_two_handed_sword", "two_handed_sword"],
		8: ["iron_spear", "two_handed"],
		9: ["wooden_spear", "two_handed"],
	}
	for index: int in outfits:
		var selected := await _choose_slot(choices, index)
		var expected: Array = outfits[index]
		var weapons := "res://game/characters/weapons/"
		var socket := picker.figure.get_node_or_null(rig + "Grip_R") as BoneAttachment3D
		var item := picker.figure.get_node_or_null(rig + "Grip_R/Item") as Node3D
		var hands := picker.figure.get_node(rig + "BodyHands") as MeshInstance3D
		_check(selected and socket and socket.bone_name == &"Hand.R"
				and item and item.scene_file_path == weapons + expected[0] + ".glb"
				and hands and hands.mesh and hands.mesh.resource_path.begins_with(weapons + "grip_" + expected[1] + ".glb")
				and picker.slots["One-handed"].selected == 0 and picker.slots["Shields"].selected == 0
				and not picker.figure.has_node(rig + "Grip_L/Item"),
			"The fitting window shows %s with the right two-handed pose and no off-hand item" % expected[0])


func _all_default() -> bool:
	var picker := _game.hud.equipment_preview
	if not picker:
		return false
	return picker.slots.values().all(func(slot: OptionButton) -> bool: return slot.selected == 0)


func _choose_slot(slot: OptionButton, index: int) -> bool:
	_click(slot)
	await _frames()
	var popup := slot.get_popup()
	if not popup.visible:
		return false
	var position := Vector2(popup.position) + Vector2(popup.size.x / 2.0,
		popup.size.y * (index + 0.5) / slot.item_count)
	Inputs.click(root, position)
	await _frames()
	return not popup.visible and slot.selected == index


func _playing(id: StringName) -> bool:
	return _game.phase == Game.Phase.PLAYING and _game.yard and _game.yard.definition.map_id == id


func _select_map(id: StringName, rows := false) -> bool:
	var menu := _game.hud.map_menu
	if not menu.visible:
		_press(KEY_M)
		await _frames()
	var button := (menu._row_buttons if rows else menu._buttons).get(id) as Button
	if not menu.visible or not button or button.disabled:
		return false
	menu._scroll.ensure_control_visible(button)
	await _frames()
	_click(button)
	await _frames()
	if not _playing(id):
		return false
	var entry := &"rows" if rows else _game.yard.definition.spawn_id
	return not menu.visible and not paused and _game.walk.tile == _game.yard.entrances.get(entry)


func _move(tile: Vector2i) -> bool:
	if not _game.actor.move_to(tile):
		return false
	await _advance_until_still()
	return _game.walk.tile == tile


func _advance_until_still() -> void:
	for tick in 960:
		if paused:
			break
		_game.manager.stream()
		_game.manager.advance(STEP)
		_game._place_player(_game.walk.position)
		if tick % 16 == 0:
			await process_frame
		if not _game.walk.is_moving() and tick >= 20:
			break
	await _frames()


func _swipe(start: Vector2, delta: Vector2) -> void:
	_touch(start, true)
	await _frames(1)
	var point := start
	for i in 11:
		point += delta
		var drag := InputEventScreenDrag.new()
		drag.position = point
		drag.relative = delta
		drag.screen_relative = delta
		Input.parse_input_event(drag)
		await _frames(1)
	_touch(point, false)
	await _frames(8)


func _tap(point: Vector2) -> void:
	_touch(point, true)
	await _frames(1)
	_touch(point, false)
	await _frames()


func _touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = down
	Input.parse_input_event(event)


func _click(control: Control) -> void:
	Inputs.click(root, control.get_global_rect().get_center())


func _press(keycode: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.pressed = down
		root.push_input(key)


func _frames(count := 3) -> void:
	for i in count:
		await process_frame
		await physics_frame


func _check(passed: bool, label: String) -> bool:
	print(("PASS " if passed else "FAIL ") + label)
	if passed:
		_passed += 1
	else:
		_failed += 1
	return passed
