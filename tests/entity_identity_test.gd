extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- entity_identity.

const Entity := preload("res://game/entity_definition.gd")
const Items := preload("res://game/items/catalog.gd")
const Item := preload("res://game/items/item_definition.gd")
const Chest := preload("res://game/world/chest.gd")
const ChestType := preload("res://game/world/chest_definition.gd")
const Definition := preload("res://game/world/map_definition.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Region := preload("res://game/world/map_region.gd")
const Changes := preload("res://game/world/world_changes.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const ItemSession := preload("res://game/items/item_session.gd")
const Interaction := preload("res://game/world/interactable.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")
const FIRST := "checkpoint-0000000000000001.save"
const STEP := 1.0 / 60.0

var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_check_catalogs_and_kinds()
	_check_shared_chests()
	_check_chest_text_fallbacks()
	_check_scenery()
	await _check_previous_checkpoint()
	print("Entity identity tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_catalogs_and_kinds() -> void:
	_record(Entity.Category.keys() == ["PLAYER", "NPC", "WORLD_OBJECT", "SCENERY", "ITEM"]
		and Items.COINS.category() == Entity.Category.ITEM
		and Placement.DEFAULT_CHEST.category() == Entity.Category.WORLD_OBJECT,
		"All five design categories are present and the adapted resources report their categories")
	var saved_kinds := [
		"ENTRANCE", "WALL", "HOUSE", "STONE_DOOR", "EDGE_DOOR", "CHEST", "PILLAR", "ROCK",
		"GROUND_ITEM", "STAIRS", "SCENERY", "DECORATION", "ROOF", "EDGE_WALL", "CHAIR", "BED",
		"HEARTH", "CANDLE_TABLE", "ALTAR", "FITTING_STATION",
		"STASH", "STASH_PREVIEW",
	]
	var preserves_kinds := true
	for number in saved_kinds.size():
		preserves_kinds = preserves_kinds and Placement.Kind.get(saved_kinds[number], -1) == number
	_record(preserves_kinds, "Every previously assigned placement kind keeps its saved number")

	var item := Item.new()
	item.id = &"fixture_token"
	# Definition IDs are independent of text and of saved placement kinds.
	_record(Items.validation_error([Items.COINS, item]).is_empty() and Items.load_error.is_empty()
		and Items.items.is_read_only() and Items.items.get(&"coins") == Items.COINS,
		"A well-formed item catalog resolves stable IDs to shared definitions")
	item.id = &""
	var empty := Items.validation_error([Items.COINS, item])
	item.id = &" \t"
	_record(not empty.is_empty() and not Items.validation_error([Items.COINS, item]).is_empty(),
		"Empty and whitespace-only item definition IDs are rejected")
	item.id = &"coins"
	_record(Items.validation_error([Items.COINS, item]).contains("Duplicate"),
		"Distinct item definitions cannot claim the same ID")

	var layout := _layout()
	var first := _placement(&"first", Placement.Kind.CHEST, Vector2i(0, -1))
	var second := _placement(&"second", Placement.Kind.CHEST, Vector2i(3, -1))
	var custom := ChestType.new()
	first.chest_definition = custom
	layout.placements.append_array([first, second])
	var missing := MapInstance.new(layout)
	custom.id = &" \t"
	var blank := MapInstance.new(layout)
	_record(missing.load_error.contains("needs an ID") and blank.load_error.contains("needs an ID")
		and missing.targets.is_empty() and blank.targets.is_empty(),
		"Empty and whitespace-only chest definition IDs reject the layout before adding targets")
	missing.free()
	blank.free()
	custom.id = Placement.DEFAULT_CHEST.id
	var duplicate := MapInstance.new(layout)
	_record(duplicate.load_error.contains("Duplicate chest definition ID") and duplicate.targets.is_empty(),
		"A custom chest cannot reuse the standard definition's ID in the same map")
	duplicate.free()


func _check_shared_chests() -> void:
	var shared := ChestType.new()
	shared.id = &"fixture_coffer"
	shared.name = "Coffer"
	shared.description = "A coffer with a worn latch."
	var layout := _layout()
	var first := _placement(&"vestry_box", Placement.Kind.CHEST, Vector2i(0, -1))
	first.chest_definition = shared
	first.name_override = "Bell Keeper's Chest"
	first.description_override = "The bell keeper carved initials into the lid."
	first.starts_locked = true
	first.starting_coins = 7
	var second := _placement(&"spare_box", Placement.Kind.CHEST, Vector2i(3, -1))
	second.chest_definition = shared
	second.starts_locked = true
	second.starting_coins = 19
	layout.placements.append_array([first, second])
	var changes := Changes.new()
	var map := MapInstance.new(layout, &"fixture_visit", &"", changes)
	var a := map.targets_by_id.get(first.id) as Chest
	var b := map.targets_by_id.get(second.id) as Chest
	if not _record(a != null and b != null and a != b and a.definition == shared and b.definition == shared
			and map.ids_by_target[a] == first.id and map.ids_by_target[b] == second.id,
			"Two live placements sharing one chest resource keep their own placement IDs"):
		map.free()
		return
	_record(a.title == "Locked Bell Keeper's Chest" and a.hint() == "Bell Keeper's Chest locked"
		and a.description == first.description_override and b.title == "Locked Coffer"
		and b.description == shared.description,
		"The locked title preserves custom casing and each placement resolves its own display text")

	var world := map.create_simulation()
	var actor := world.add_actor(map.spawn)
	var session := ItemSession.new(actor)
	var events: Array = []
	actor.resolved.connect(func(target: Interaction, action: StringName, result: Interaction.Result) -> void:
		events.append([map.ids_by_target.get(target), action, result.success, result.message]))
	for action: StringName in [&"Unlock", &"Examine", &"Open"]:
		actor.interact(a, action)
		world.advance(STEP)
	world.advance(STEP)
	_record(events == [
		[first.id, &"Unlock", true, "Bell Keeper's Chest unlocked"],
		[first.id, &"Examine", true, first.description_override],
		[first.id, &"Open", true, ""],
	] and a.is_open and not a.locked and a.title == first.name_override,
		"Unlock, Examine and Open each resolve once on the selected chest with its own text")
	var took := session.take_all()
	_record(took == 7 and a.contents.used() == 0 and session.bag.quantity_at(0) == 7
		and b.locked and not b.is_open and b.contents.quantity_at(0) == 19
		and b.title == "Locked Coffer" and b.description == shared.description,
		"Withdrawing from one chest leaves the other chest's lock, contents and display untouched")
	_record(shared.id == &"fixture_coffer" and shared.name == "Coffer"
		and shared.description == "A coffer with a worn latch." and first.starts_locked and first.starting_coins == 7,
		"Commands leave the shared chest resource and authored starting state unchanged")
	world.shutdown()
	map.free()

	layout.placements.reverse()
	for visit: StringName in [&"return", &"second_return"]:
		map = MapInstance.new(layout, visit, &"", changes)
		a = map.targets_by_id.get(first.id) as Chest
		b = map.targets_by_id.get(second.id) as Chest
		_record(a != null and not a.locked and not a.is_open and a.contents.used() == 0
			and b != null and b.locked and b.contents.quantity_at(0) == 19,
			"On %s, only the changed placement restores its unlocked, empty state" % visit)
		map.free()


func _check_chest_text_fallbacks() -> void:
	var placement := _placement(&"text_fixture", Placement.Kind.CHEST, Vector2i.ZERO)
	var custom := ChestType.new()
	custom.id = &"id_only"
	placement.chest_definition = custom
	var inherited := Chest.new(placement.tile, Vector2i.DOWN, null, false, placement)
	_record(inherited.title == "Chest" and inherited.perform(&"Examine").message == "An iron-bound chest.",
		"An ID-only chest definition inherits the standard name and description")
	custom.name = "Archive Coffer"
	custom.description = " \t"
	placement.name_override = " \t"
	placement.description_override = " \n"
	inherited = Chest.new(placement.tile, Vector2i.DOWN, null, false, placement)
	_record(inherited.title == "Archive Coffer" and inherited.perform(&"Examine").message == "An iron-bound chest.",
		"Blank overrides and definition fields fall back independently")
	custom.name = " \t"
	custom.description = "Wax seals cling to the lid."
	inherited = Chest.new(placement.tile, Vector2i.DOWN, null, false, placement)
	_record(inherited.title == "Chest" and inherited.perform(&"Examine").message == custom.description,
		"A blank name does not erase the supplied description")
	var standard := Chest.new(Vector2i.ZERO)
	var closed := standard.title == "Chest" and standard.perform(&"Examine").message == "An iron-bound chest."
	var lock := standard.perform(&"Lock")
	var locked := standard.title == "Locked chest" and standard.hint() == "Chest locked" \
		and lock.success and lock.message == "Chest locked"
	var unlock := standard.perform(&"Unlock")
	_record(closed and locked and unlock.success and unlock.message == "Chest unlocked" and standard.title == "Chest",
		"The default chest preserves its closed examination, locked title and lock feedback")


func _check_scenery() -> void:
	var layout := _layout()
	var rock := _placement(&"rock", Placement.Kind.SCENERY, Vector2i(1, 0))
	rock.size = Vector2i(2, 1)
	rock.model_path = "res://game/world/obstacles/rock.glb"
	layout.placements.append(rock)
	var map := MapInstance.new(layout)
	if not _record(map.load_error.is_empty(), "Unnamed scenery loads with only its placement and model data"):
		map.free()
		return
	var world := map.create_simulation()
	var blocked := true
	for tile in [Vector2i(1, 0), Vector2i(2, 0)]:
		var selection := world.pick(tile)
		blocked = blocked and not world.grid.has_floor(tile) and selection != null \
			and not selection.ground and selection.primary == null and selection.targets.is_empty()
	_record(blocked and not map.targets_by_id.has(rock.id),
		"Both scenery footprint tiles block movement and offer no action target")
	var actor := world.add_actor(map.spawn)
	var goal := Vector2i(3, 0)
	var routed := actor.move_to(goal)
	var clear := true
	for tick in 120:
		world.advance(STEP)
		clear = clear and not rock.footprint().has_point(actor.walk.tile)
		if not actor.walk.is_moving():
			break
	_record(routed and clear and actor.walk.tile == goal and not actor.walk.is_moving(),
		"Movement reaches the far side without entering either blocked tile")
	world.shutdown()
	map.free()


func _check_previous_checkpoint() -> void:
	var folder := "user://entity-identity-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path := folder.path_join(FIRST)
	var settings := folder.path_join("settings.cfg")
	if not _record(DirAccess.make_dir_absolute(folder) == OK, "Create an isolated checkpoint folder"):
		return
	# This is the pre-step version 14 schema, with literal kinds and placement IDs.
	var bag := []
	bag.resize(20)
	bag[4] = [&"coins", 91]
	var slots := []
	slots.resize(8)
	slots[3] = [&"coins", 9]
	var saved := {
		"version": 14, "location": [&"test_yard", &"previous_visit", &"ground", Vector2i.ZERO],
		"bag": bag, "return_point": [], "changes": {
			[&"test_yard", &""]: {
				&"courtyard_chest": {"kind": 5, "removed": false, "locked": false, "is_open": false, "slots": slots},
			},
		},
	}
	var wrote := _record(Snapshot.write_new(path, saved).is_empty(), "Write a pre-step checkpoint payload")
	if wrote:
		var original := FileAccess.get_file_as_bytes(path)
		var error := Items.load_error
		Items.load_error = Items.validation_error([Items.COINS, Items.COINS])
		var game := _mount(folder, settings)
		for frame in 6:
			await process_frame
		_record(game.phase == Game.Phase.LOAD_FAILED and paused and not game.actor
			and game.saves.recovery_path.is_empty() and not game.saves.can_start_new
			and game.hud.save_primary.text == "Retry" and game.hud.save_message.text.contains("item catalog")
			and FileAccess.get_file_as_bytes(path) == original,
			"An invalid item catalog offers Retry before save recovery and preserves the checkpoint")

		Items.load_error = error
		ViewportInput.click(root, game.hud.save_primary.get_global_rect().get_center())
		for frame in 6:
			await process_frame
		var chest := game.yard.chest if game.yard else null
		_record(game.phase == Game.Phase.PLAYING and not paused and chest != null
			and game.saves.current_path == path and game.actor.location.key() == saved.location
			and game.items.bag.snapshot() == bag and chest.contents.snapshot() == slots
			and not chest.locked and not chest.is_open and chest.title == "Chest"
			and FileAccess.get_file_as_bytes(path) == original,
			"Retry after catalog repair restores the pre-step bag and chest by their existing IDs")
		game.queue_free()
		await process_frame
	paused = false
	for file in [path, settings]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(folder)


func _mount(folder: String, settings: String) -> Game:
	var game := Main.instantiate() as Game
	game.saves.directory = folder
	game.get_node("HUD").settings_path = settings
	root.size = Vector2i(1280, 720)
	root.add_child(game)
	return game


func _layout() -> Definition:
	var layout := Definition.new()
	layout.map_id = &"identity_fixture"
	layout.spawn_id = &"entry"
	var region := Region.new()
	region.id = &"yard"
	region.bounds = Rect2i(-32, -32, 65, 65)
	region.terrain_path = "res://game/world/terrain.glb"
	layout.regions = [region]
	layout.placements = [_placement(&"entry", Placement.Kind.ENTRANCE, Vector2i.ZERO)]
	return layout


func _placement(id: StringName, kind: Placement.Kind, tile: Vector2i) -> Placement:
	var placement := Placement.new()
	placement.id = id
	placement.kind = kind
	placement.tile = tile
	return placement


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
