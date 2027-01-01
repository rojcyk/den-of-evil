extends SceneTree
## Preview entrances and fitting use the same world, input and save paths as play.

const Main := preload("res://game/main.tscn")
const EquipmentPreview := preload("res://game/ui/equipment_preview.gd")
const Game := preload("res://game/main.gd")
const Catalog := preload("res://game/world/maps.tres")
const Placement := preload("res://game/world/map_placement.gd")
const Door := preload("res://game/world/door.gd")
const Target := preload("res://game/world/interactable.gd")
const Station := preload("res://game/world/previews/fitting_station.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Gear := preload("res://game/world/previews/equipment_catalog.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const MassacreKit := preload("res://game/world/massacre/kit.gd")
const MASSACRE := &"massacre"
const WINGS := {
	&"undercroft": &"east_wing",
	MASSACRE: &"massacre_wing",
	&"abandoned_crypt": &"crypt_wing",
	&"dirty_cave": &"cave_wing",
}
const SCENE_THEMES := [&"undercroft", MASSACRE, &"abandoned_crypt", &"dirty_cave", &"forest", &"houses", &"equipment"]
const ROWS_ONLY := [&"npcs", &"loot"]
const DETACHED_OUTDOORS := [&"forest", &"houses"]
const HOMES := [&"spinney", &"weaver", &"cottage", &"croft", &"byre", &"croft_repaired"]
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
const NPC_ROWS := {"skeleton": -8, "zombie": -13}
const HOUSE_OUTDOORS := [&"abandoned_cart", &"pale_fence"]
const HOUSE_SMITHY := [&"anvil", &"forge", &"cask", &"crates"]
const HOUSE_ROWS := [-17, -3, 0, 3, 8, 12, 16, 20, 24, 29, 32, 34, 37]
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
		_mount()
		await _frames()
		if _check(_playing(&"ashwick"), "Begin with a clean live world"):
			await _maps()
			_inventory()
			_massacre_kit()
			await _houses()
			await _resume_massacre()
			await _resume_rows()
			_migrate_previews()
			await _equipment()
		_game.queue_free()
		await _frames()
		paused = false
		for file in DirAccess.get_files_at(_folder):
			DirAccess.remove_absolute(_folder.path_join(file))
		_check(DirAccess.remove_absolute(_folder) == OK, "Remove the isolated preview profile")
	print("Preview tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _mount() -> void:
	_game = Main.instantiate() as Game
	_game.saves.directory = _folder
	_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	root.add_child(_game)
	_game.set_physics_process(false)


func _maps() -> void:
	var bag := _game.items.bag
	bag.add(&"coins", 29)
	var slots := bag.snapshot()
	for id: StringName in SCENE_THEMES:
		if not _check(await _select_map(id), "Reach %s Scene through Maps" % id):
			continue
		var source: WeakRef = weakref(_game.yard)
		var scene_tile: Vector2i = _game.walk.tile
		var scene_region := _game.yard.ground.coverage.at(scene_tile)
		if id == &"forest":
			_check_forest(_game.yard.ground.coverage.by_id[scene_region])
		if _check(await _select_map(id, true) and _game.walk.tile != scene_tile
				and source.get_ref() == null, "Reach %s Rows and release the old view" % id):
			var rows_region := _game.yard.ground.coverage.at(_game.walk.tile)
			if id in DETACHED_OUTDOORS:
				_check(rows_region != scene_region and not _game.world.grid.is_region_loaded(scene_region),
					"%s Rows loads independently of the scene region" % id)
			_check(await _select_map(id) and _game.walk.tile == scene_tile and bag.snapshot() == slots,
				"Return to %s Scene with the same bag" % id)
			if id in DETACHED_OUTDOORS:
				_check(not _game.world.grid.is_region_loaded(rows_region),
					"%s Scene loads independently of the rows region" % id)
	for id: StringName in ROWS_ONLY:
		var menu := _game.hud.map_menu
		var rows := menu._row_buttons.get(id) as Button
		_check(rows != null and rows.text == "Rows" and rows.get_parent().get_child_count() == 1
			and not menu._buttons.has(id), "%s offers one Rows action in Maps" % id)
		_check(await _select_map(id, true) and _game.yard.definition.spawn_id == &"rows"
			and not _game.yard.entrances.has(&"scene") and bag.snapshot() == slots,
			"Reach %s Rows at its default entrance with the same bag" % id)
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


func _check_forest(bounds: Rect2i) -> void:
	var grid := _game.world.grid
	var reached := grid.reachable(_game.walk.tile)
	var isolated: Array[Vector2i] = []
	for x in range(bounds.position.x, bounds.end.x):
		for z in range(bounds.position.y, bounds.end.y):
			var tile := Vector2i(x, z)
			if grid.has_floor(tile) and not reached.has(tile):
				isolated.append(tile)
	_check(isolated.is_empty() and reached.has_all([Vector2i(-3, 26), Vector2i(10, 28)]),
		"Both woodland trails and every possible save or drop tile connect to the fork")


func _inventory() -> void:
	var gallery := Catalog.definition_for(&"asset_map")
	for id: StringName in WINGS:
		var wing: StringName = WINGS[id]
		var preview := Catalog.definition_for(id)
		if not preview:
			_check(false, "Load the %s preview definition" % id)
			continue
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
	_check(VEGETATION.all(func(id: StringName) -> bool:
		return (forest.has(id) and forest[id].model_path == exhibits[id].model_path
			and forest[id].tile == exhibits[id].tile + Vector2i(0, -8)))
		and forest.has(&"row_rock") and forest[&"row_rock"].model_path == exhibits[&"rock"].model_path
		and forest[&"row_rock"].tile.y == -27, "All Forest exhibits sit on the tree, brush and grass display lines")
	var people := _index(Catalog.definition_for(&"npcs").placements)
	_check(PEOPLE.all(func(id: StringName) -> bool:
		if not people.has(id) or people[id].model_path != exhibits[id].model_path:
			return false
		var family := String(id).get_slice("_", 0)
		return people[id].tile.y == NPC_ROWS.get(family, -3)) and people.size() == PEOPLE.size() + 1,
		"NPCs align every villager, skeleton and zombie on three display lines")
	var loot := _index(Catalog.definition_for(&"loot").placements)
	_check(LOOT.all(func(id: StringName) -> bool:
		return (loot.has(id) and loot[id].model_path == exhibits[id].model_path
			and loot[id].kind == Placement.Kind.DECORATION
			and loot[id].tile.y == (-5 if String(id).ends_with("_key") else -2)))
		and loot.size() == LOOT.size() + 1, "Loot shows all five floor models on two display lines without creating collectibles")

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
	_check(missing.is_empty() and expected == 117 and roster.size() == expected,
		"All 117 fitted samples are available (missing %s)" % str(missing))
	_check(equipment.values().all(func(p: Placement) -> bool:
		return p.kind == Placement.Kind.ENTRANCE or p.id == &"fitting_station" or roster.has(p.model_path)),
		"Equipment displays the fitting station and gear without loose workshop props")
	_check(not FileAccess.file_exists("res://game/characters/mannequin.glb")
		and not FileAccess.file_exists("res://art/blender/characters/mannequin.blend")
		and exhibits.values().all(func(p: Placement) -> bool: return not p.model_path.ends_with("/mannequin.glb")),
		"The placeholder character is removed from the Asset Map, model assets and Blender sources")


func _massacre_kit() -> void:
	var original := Catalog.definition_for(&"undercroft")
	var massacre := Catalog.definition_for(MASSACRE)
	if not _check(original and massacre and massacre.spawn_id == original.spawn_id,
			"The Massacre and Church Basement scenes start at the same archive entrance"):
		return
	var counterparts := _index(massacre.placements)
	var missing := PackedStringArray()
	for source: Placement in original.placements:
		if source.id == &"rows" or String(source.id).begins_with("row_"):
			continue
		var copy: Placement = counterparts.get(source.id)
		var model := source.model_path.replace("/undercroft/", "/massacre/")
		var dry := MassacreKit.model_path(source.model_path)
		if (not copy or copy.footprint() != source.footprint() or copy.facing != source.facing
				or copy.kind != source.kind or copy.roof_id != source.roof_id or copy.model_path not in [model, dry]
				or (not model.is_empty() and not ResourceLoader.exists(copy.model_path, "PackedScene"))):
			missing.append(String(source.id))
	_check(missing.is_empty(), "Every scene placement keeps its footprint and uses its own variant (mismatches %s)"
		% str(missing))

	var gallery := Catalog.definition_for(&"asset_map")
	var samples := _index(gallery.placements)
	var pairs := 0
	missing.clear()
	for source: Placement in gallery.placements:
		if source.model_path.get_base_dir().get_file() != "undercroft":
			continue
		var model := source.model_path.replace("/undercroft/", "/massacre/")
		var sample: Placement = samples.get(StringName("massacre_" + source.id))
		if not sample or sample.kind != source.kind or sample.model_path != model:
			missing.append(String(source.id))
			continue
		var dry := MassacreKit.model_path(source.model_path)
		if dry != model:
			pairs += 1
			var other: Placement = samples.get(StringName("massacre_" + source.id + "_dry"))
			if (not other or other.model_path != dry or other.kind != sample.kind or other.size != sample.size
					or other.facing != sample.facing or other.tile.y != sample.tile.y):
				missing.append(String(source.id) + "_dry")
	_check(pairs == 23 and counterparts[&"east_pall"].model_path.ends_with("pall_banner_dry.glb")
		and counterparts[&"west_pall"].model_path.ends_with("pall_banner.glb"),
		"The 23 interchangeable pairs include both single models and lit compositions")
	_check(missing.is_empty(), "Every Church Basement exhibit has a Massacre variant (mismatches %s)"
		% str(missing))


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
	var scene_region := _game.yard.ground.coverage.at(_game.walk.tile)
	var exhibits := _index(Catalog.definition_for(&"asset_map").placements)
	var row_samples := {}
	var street_models := {}
	var occupied_bands := {}
	var all_aligned := true
	for p: Placement in _game.yard.definition.placements:
		if p.kind == Placement.Kind.ENTRANCE:
			continue
		if _game.yard.ground.coverage.at(p.tile) == scene_region:
			street_models[p.model_path] = true
			continue
		row_samples[p.id] = p
		var center_z := p.tile.y + (p.footprint().size.y - 1) * 0.5
		# The posts surround the pergola on the outdoor row.
		var band := 20 if String(p.id).begins_with("pergola_post") else roundi(center_z)
		occupied_bands[band] = true
		all_aligned = all_aligned and band in HOUSE_ROWS
	_check(all_aligned and occupied_bands.has_all(HOUSE_ROWS),
		"Every Houses display line has samples and every sample belongs to a line")
	_check(HOUSE_OUTDOORS.all(func(id: StringName) -> bool:
		var p := row_samples.get(id) as Placement
		var source := exhibits[id]
		return p != null and p.model_path == source.model_path and not street_models.has(source.model_path)),
		"The fence and cart display on Houses rows away from the street")
	_check(HOUSE_SMITHY.all(func(id: StringName) -> bool:
		var p := row_samples.get(id) as Placement
		return p != null and p.model_path == exhibits[id].model_path and p.tile.y == 16),
		"The forge, anvil and storage props share a dedicated Houses display line")
	for site: StringName in HOMES:
		var door := _game.yard.targets_by_id.get(StringName(site + "_entry")) as Door
		var roof := _game.yard.placements.get(StringName(site + "_roof")) as Placement
		if not _check(door != null, "Find the %s entrance door" % site):
			continue
		if site == &"croft_repaired":
			var byre := _game.yard.placements.get(&"byre_entry") as Placement
			_check(roof and roof.model_path.ends_with("/cottage_roof_slate.glb") and byre and door.tile.x > byre.tile.x,
				"The repaired croft uses the original slate roof at the east end of the preview street")
			var entry := _game.yard.placements.get(&"croft_repaired_entry") as Placement
			_check(entry and entry.model_path.ends_with("/croft_door.glb") and not door.locked,
				"The repaired croft uses its own unlocked front door")
			var walls := {}
			for placement: Placement in _game.yard.definition.placements:
				if placement.roof_id == &"croft_repaired_roof":
					walls[placement.model_path.get_file()] = true
			_check(walls.size() == 4 and walls.has_all([
				"croft_corner.glb", "croft_post.glb", "croft_wall.glb", "croft_shutter.glb"]),
				"The repaired croft uses weatherboards on all of its walls, shutters, posts, and corners")
		var outside := door.tile + door.facing
		var paved := _game.yard.definition.placements.any(func(p: Placement) -> bool:
			return (p.tile == outside and p.kind == Placement.Kind.DECORATION
				and p.model_path.get_file().begins_with("pavers") and Placement.DIRECTIONS[p.facing] == door.facing))
		_check(paved, "The %s front approach has walkable pavers in the Houses preview" % site)
		if not _check(door and roof and roof.footprint().has_point(door.tile) and await _move(outside),
				"Walk to the furnished %s from the shared street" % site):
			continue
		_check(await _move(door.tile) and door.is_open and await _move(outside), "Enter and leave %s through its front door" % site)
	_check(await _select_map(&"houses", true) and _game.yard.targets_by_id.has(&"cottage_door")
			and _game.yard.targets_by_id.has(&"chair"), "House comparisons retain working doors and furnishings")


func _resume_massacre() -> void:
	if not _check(await _select_map(MASSACRE), "Start in the Massacre archive"):
		return
	var route := [Vector2i(-5, -3), Vector2i(5, -3), Vector2i(5, 3)]
	var doors := [&"chantry", &"screen", &"stores"]
	for i in doors.size():
		var door := _game.yard.targets_by_id.get(doors[i]) as Door
		if not _check(door and not door.is_open and await _move(route[i]) and door.is_open,
				"The Massacre %s door opens as the player walks through" % doors[i]):
			return
	_check(await _move(_game.yard.spawn), "The Massacre route returns to the archive through the open arch")
	if _check(await _select_map(MASSACRE, true), "Leave the Massacre scene for its display rows"):
		var sample := _game.yard.targets_by_id.get(&"row_massacre_door_oak") as Door
		_check(sample and not sample.is_open and not _game.yard.targets_by_id.has(&"chantry"),
			"The detached rows keep their own closed door and unload the scene")
	if _check(await _select_map(&"undercroft"), "Visit the original Church Basement after the Massacre"):
		var original := _game.yard.targets_by_id.get(&"chantry") as Door
		_check(original and not original.is_open, "The original chantry does not inherit the Massacre door state")

	if not _check(await _select_map(MASSACRE) and await _move(route[0]),
			"Return to the Massacre and reach the chantry"):
		return
	var resume_door := _game.yard.targets_by_id.get(&"chantry") as Door
	if not _check(resume_door and resume_door.is_open, "The Massacre chantry stays open on re-entry"):
		return
	var snapshot := _game.manager.snapshot()
	if not _check(_game.saves.commit(_game.manager).is_empty(), "Save at the open Massacre chantry door"):
		return
	_game.queue_free()
	await _frames()
	_mount()
	await _frames()
	if _check(_playing(MASSACRE), "Restart in the saved Massacre preview"):
		var restored := _game.yard.targets_by_id.get(&"chantry") as Door
		_check(restored and restored.is_open and is_equal_approx(restored.progress, 1.0)
			and _game.manager.snapshot() == snapshot and _game.get_node("Cues").get_child_count() == 0,
			"Restart restores the open door and inventory without replaying the latch")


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


func _migrate_previews() -> void:
	var manager := _game.manager
	var house_scope := [&"houses", &""]
	var forest_scope := [&"forest", &""]
	var old_street := Vector2i(0, -32)
	var new_street := Vector2i(0, -76)
	var old_rows := Vector2i(-28, 43)
	var new_rows := Vector2i(0, -25)
	var open_door := {"kind": Placement.Kind.EDGE_DOOR, "removed": false,
		"locked": false, "is_open": true, "slots": []}
	var legacy := {
		"version": 13,
		"location": [&"houses", &"migration_test", &"ground", old_street],
		"return_point": [],
		"bag": _game.items.bag.snapshot(),
		"changes": {
			house_scope: {&"cottage_entry": open_door, [&"ground", old_street]: [[&"coins", 4]]},
			forest_scope: {[&"ground", old_rows]: [[&"rope", 1]]},
		},
	}
	var original := legacy.duplicate(true)
	var restored := manager.restore(legacy).is_empty()
	var updated := manager.snapshot()
	_check(restored and _playing(&"houses") and _game.walk.tile == new_street
		and updated.version == Snapshot.VERSION and updated.bag == original.bag and legacy == original,
		"Version 13 Houses street save moves to the detached scene with its inventory")
	_check(restored and updated.changes.get(house_scope) == {
		&"cottage_entry": open_door, [&"ground", new_street]: [[&"coins", 4]]},
		"Houses keeps the open cottage door and moves its street drop once")
	_check(restored and updated.changes.get(forest_scope) == {[&"ground", new_rows]: [[&"rope", 1]]},
		"The inactive Forest map moves its existing comparison-row drop")
	_check(restored and manager.restore(updated).is_empty() and manager.snapshot() == updated,
		"The translated Houses checkpoint reloads without replaying the migration")

	legacy = original.duplicate(true)
	legacy.location = [&"forest", &"migration_test", &"ground", old_rows]
	restored = manager.restore(legacy).is_empty()
	updated = manager.snapshot()
	_check(restored and _playing(&"forest") and _game.walk.tile == new_rows
		and updated.changes.get(forest_scope) == {[&"ground", new_rows]: [[&"rope", 1]]},
		"Version 13 Forest rows save moves the player and drop into the detached rows")
	var stale := legacy.duplicate(true)
	stale.version = Snapshot.VERSION
	stale.stats = updated.stats
	stale.stash = updated.stash
	stale.run_id = updated.run_id
	stale.routes = updated.routes
	stale.pools = updated.pools
	stale.combat = updated.combat
	stale.changes = {}
	_check(not manager.restore(stale).is_empty() and manager.snapshot() == updated,
		"A current save rejects the retired Forest rows tile without replacing the live session")

	var old_birch := Vector2i(-2, 34)
	legacy.location[3] = old_birch
	_check(not manager.restore(legacy).is_empty() and manager.snapshot() == updated,
		"A tile blocked in both versions of the Forest cannot be a saved arrival")
	legacy.location[3] = old_rows
	legacy.changes = {forest_scope: {[&"ground", old_birch]: [[&"coins", 7]]}}
	_check(not manager.restore(legacy).is_empty() and manager.snapshot() == updated,
		"A drop beneath the old birch fails validation rather than being relocated")

	var old_edge := Vector2i(31, 40)
	legacy.location[3] = old_edge
	legacy.changes = {forest_scope: {[&"ground", old_edge]: [[&"coins", 7]]}}
	restored = manager.restore(legacy).is_empty()
	updated = manager.snapshot()
	var drops: Dictionary = updated.changes.get(forest_scope, {})
	var addresses := drops.keys()
	_check(restored and _playing(&"forest") and _game.walk.tile == _game.yard.spawn
		and manager.relocated_on_load, "A removed Forest trail tile sends a version 13 player to the scene entrance")
	_check(restored and addresses.size() == 1 and addresses[0] is Array and addresses[0][1] != old_edge
		and _game.world.grid.has_floor(addresses[0][1]) and drops[addresses[0]] == [[&"coins", 7]],
		"A drop on the removed Forest trail moves intact to a walkable tile")


func _equipment() -> void:
	if not _check(await _select_map(&"equipment"), "Reach the fitting shop"):
		return
	_check(_game.hud.map_menu._buttons[&"equipment"].text == "Anvil", "Maps names the fitting station shortcut")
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
	await _mouse_fitting(picker)
	var fitted_yaw := picker.figure.rotation.y
	var fitted_size: float = picker._camera.size
	var changed := await _choose_slot(picker.slots["Headgear"], 2)
	_check(changed
		and is_equal_approx(picker.figure.rotation.y, fitted_yaw)
		and is_equal_approx(picker._camera.size, fitted_size),
		"Changing headgear preserves the mouse-adjusted view")
	_check(await _choose_slot(picker.slots["Shields"], 4) and picker.slots["Two-handed"].selected == 0,
		"Choosing a shield clears the two-handed axe")
	await _check_swords_and_spears(picker, grip)
	_check(_game.manager.snapshot() == snapshot and player_hat.mesh == world_hat,
		"Fitting and rotation leave inventory, world state and the live traveller untouched")

	root.size = Vector2i(320, 568)
	await _frames()
	_check(picker.get_global_rect().end.x <= root.size.x and picker.reset.is_visible_in_tree(),
		"Resizing the fitting window to phone width keeps the controls on screen")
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


func _mouse_fitting(picker: EquipmentPreview) -> void:
	var portrait := picker._view.get_global_rect()
	var start := portrait.get_center()
	var across := start + Vector2(70, 0)
	var outside := picker.turn_right.get_global_rect().get_center()
	var yaw := picker.figure.rotation.y
	var camera_size: float = picker._camera.size
	var world_camera := _game.camera.transform
	Inputs.mouse_button(root, start, MOUSE_BUTTON_LEFT, true)
	_mouse_motion(across, across - start, MOUSE_BUTTON_MASK_LEFT)
	_mouse_motion(outside, outside - across, MOUSE_BUTTON_MASK_LEFT)
	Inputs.mouse_button(root, outside, MOUSE_BUTTON_LEFT, false)
	await _frames()
	var turned := picker.figure.rotation.y
	_check(not is_equal_approx(turned, yaw), "Dragging the portrait rotates the fitted figure")
	_mouse_motion(start, start - outside)
	_check(is_equal_approx(picker.figure.rotation.y, turned), "Releasing the drag outside the portrait stops rotation")

	Inputs.click(root, outside, MOUSE_BUTTON_WHEEL_UP)
	_check(is_equal_approx(picker._camera.size, camera_size), "Scrolling outside the portrait leaves its framing alone")
	Inputs.click(root, start, MOUSE_BUTTON_WHEEL_UP)
	var close_size: float = picker._camera.size
	_check(close_size < camera_size and _game.camera.transform.is_equal_approx(world_camera),
		"Scrolling up over the portrait zooms in only the equipment camera")
	Inputs.click(root, start, MOUSE_BUTTON_WHEEL_DOWN)
	_check(picker._camera.size > close_size, "Scrolling down over the portrait zooms out")
	Inputs.mouse_button(root, start, MOUSE_BUTTON_WHEEL_UP, true, 50.0)
	Inputs.mouse_button(root, start, MOUSE_BUTTON_WHEEL_UP, false, 50.0)
	var smallest_size: float = picker._camera.size
	Inputs.click(root, start, MOUSE_BUTTON_WHEEL_UP)
	_check(smallest_size > 0.0 and smallest_size < close_size
		and is_equal_approx(picker._camera.size, smallest_size), "Zoom-in has a finite close limit")
	Inputs.mouse_button(root, start, MOUSE_BUTTON_WHEEL_DOWN, true, 50.0)
	Inputs.mouse_button(root, start, MOUSE_BUTTON_WHEEL_DOWN, false, 50.0)
	_check(is_equal_approx(picker._camera.size, camera_size), "Zoom-out stops at the original full-figure framing")
	Inputs.click(root, start, MOUSE_BUTTON_WHEEL_UP)
	await _frames()


func _mouse_motion(point: Vector2, delta: Vector2, buttons: MouseButtonMask = 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = delta
	event.screen_relative = delta
	event.button_mask = buttons
	root.push_input(event, true)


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
