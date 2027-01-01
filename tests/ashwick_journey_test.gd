extends SceneTree
## Travel through the playable catalog, exercise the cellar and migrate existing saves.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Ground := preload("res://game/world/ground.gd")
const Catalog := preload("res://game/world/maps.tres")
const Placement := preload("res://game/world/map_placement.gd")
const Door := preload("res://game/world/door.gd")
const Woods := preload("res://game/world/village/ashwick_woods.gd")
const DoorView := preload("res://game/world/door_view.gd")
const ItemSession := preload("res://game/items/item_session.gd")
const Chest := preload("res://game/world/chest.gd")
const Passage := preload("res://game/world/passage.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const GraphicsFixture := preload("res://tests/graphics_fixture.gd")
const LightFixture := preload("res://tests/village_light_fixture.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const MapGround := preload("res://game/world/map_ground.gd")
const Gear := preload("res://game/world/previews/equipment_catalog.gd")
const PlayerFigure := preload("res://game/characters/player_figure.gd")
const CharacterRig := preload("res://tests/character_rig_fixture.gd")
const SKELETONS := [
	&"skeleton_unarmed", &"skeleton_priest", &"skeleton_mage", &"skeleton_archer",
	&"skeleton_sword_shield", &"skeleton_two_handed_mace", &"skeleton_knight",
]
const VILLAGERS := [&"blacksmith", &"merchant", &"priest"]
const ZOMBIES := [&"zombie_fresh", &"zombie_decayed", &"zombie_crawler"]

const GARMENT_PARTS := {
	"headgear": [&"headgear", &"Hood", [&"BodyHair"], []],
	"armor": [&"body_armor", &"Tunic", [&"BodyTorso"], []],
	"gloves": [&"gloves", &"Gloves", [&"BodyHands"], [&"Hand.L", &"Hand.R"]],
	"belts": [&"belt", &"Belt", [], [&"Hips"]],
	"pants": [&"pants", &"Trousers", [&"BodyWrap", &"BodyLegs"], []],
	"boots": [&"boots", &"Boots", [&"BodyFeet"], [&"Foot.L", &"Foot.R"]],
}

const ASHWICK := &"ashwick"
const GALLERY := &"asset_map"
const BASEMENT := &"undercroft"
const CRYPT := &"abandoned_crypt"
const MARIAN_VIGIL := "res://game/world/crypt/marian_vigil.tscn"
const CRYPT_SEEPAGE := "res://game/world/crypt/seepage.tscn"
const RETIRED_CRYPT_MODELS := [
	"pall_bell", "grasp_slab", "funeral_bell", "urn_reliquary", "lamp_wisp", "wall_bells", "wall_seals",
]
const CRYPT_DOORS := [&"crypt_door_toll", &"crypt_door_thorns", &"crypt_door_ossuary"]
const CAVE := &"dirty_cave"
const MASSACRE := &"massacre"
const MASSACRE_WING := &"massacre_wing"
const SCENE_PREVIEWS := [BASEMENT, MASSACRE, CRYPT, CAVE, &"forest", &"houses", &"equipment"]
const THEMED_PREVIEWS := SCENE_PREVIEWS + [&"npcs", &"loot"]
const MAP_CHOICES := [ASHWICK, &"graveyard", GALLERY] + SCENE_PREVIEWS
const CELLAR := &"ashwick_cellar"
const CELLAR_LINK := &"cellar_steps"
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const TREES := [&"birch", &"blackpine", &"ash", &"ash_with_rope", &"windpine", &"cedar"]
const ROPE_ASH := "res://game/world/village/ash_with_rope.tscn"
const ROPE_MODEL := "res://game/world/village/hangmans_rope.glb"
const ASH_MODEL := "res://game/world/village/ash.glb"
const ROPE_ASH_SAMPLE := Vector2i(4, -24)
const CART_MODEL := "res://game/world/village/abandoned_cart.glb"
const BUSHES := [&"juniper", &"hazel", &"thorn", &"briar"]
const GRASS := [&"grass_bent", &"grass_short", &"rushes", &"grass_dry", &"grass_seed",
	&"grass_thick", &"grass_edge", &"grass_corner"]
const ROOFS := [&"chapel_roof", &"cottage_roof", &"cottage_roof_patch", &"cottage_roof_slate",
	&"cottage_roof_abandoned", &"cottage_roof_byre", &"cottage_roof_spinney", &"cellar_ceiling"]
const PLANK_WALLS := [&"plank_corner", &"plank_post", &"plank_wall", &"plank_shutter"]
const STONE_WALLS := [&"stone_corner", &"stone_post", &"stone_wall", &"stone_shutter"]
const DAUB_PANELS := [&"daub_wall", &"daub_wall_mended", &"shutter_wall", &"shutter_wall_boarded"]
const CROFT_PANELS := [&"croft_corner", &"croft_post", &"croft_wall", &"daub_wall_abandoned",
	&"croft_shutter", &"shutter_wall_abandoned"]
const CHURCH_WALLS := [&"quoin", &"buttress", &"barred_wall", &"lancet_wall",
	&"chapel_wing", &"chapel_front", &"chapel_wall", &"chapel_partition", &"chapel_partition_end"]
const REMOVED_GALLERY := [&"house_door", &"door", &"vault_west", &"vault_east"]
const GRAVES := [&"headstone", &"headstone_leaning", &"headstone_sunken", &"headstone_ivy"]
const DOORS := [&"plank_door", &"cottage_door", &"croft_door", &"cottage_door_abandoned", &"chapel_door",
	&"stone_door", &"bedroom_door"]
const BASEMENT_DOORS := [&"door_oak", &"door_grille", &"door_wicket"]
const FURNITURE := [&"bed", &"bed_quilt", &"chair", &"table_small", &"table", &"table_long",
	&"table_abandoned", &"pew", &"hearth", &"altar"]
const SMITHY_TOOLS := [&"forge", &"anvil", &"crates"]
const RETIRED := [&"test_yard", &"toll_fork", &"watch_vault", &"west_vault", &"east_vault"]
const PRIEST_ROOM := Vector2i(3, -17)
const STEP := 1.0 / 60.0

var _game: Game
var _folder: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = ProjectSettings.globalize_path("user://ashwick-journey-%d-%d" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate the village journey profile"):
		_mount()
		await process_frame
		await process_frame
		if _check(_playing(ASHWICK) and _game.walk.tile == Vector2i.ZERO
			and _game.yard.entrances[&"square"] == _game.walk.tile,
			"A fresh game without a selector starts in Ashwick's square"):
			await _check_village()
			await _check_priest_room()
			await _check_smithy()
			await _check_bedroom_saves()
			await _check_woodland()
			await _check_gallery()
			await _check_basement()
			await _check_crypt()
			await _check_cave()
			await _check_cellar()
		await _unmount()
		await _check_legacy_saves()
		_clean()
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE),
		"All ambience assets are released after leaving Ashwick")
	print("Ashwick journey tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _mount(directory := "") -> void:
	_game = Main.instantiate() as Game
	_game.saves.directory = _folder if directory.is_empty() else directory
	_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	_game.set_process(false)
	_game.set_physics_process(false)


func _unmount() -> void:
	_game.queue_free()
	_game = null
	await process_frame
	paused = false


func _clean() -> void:
	for filename in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(filename))
	_check(DirAccess.remove_absolute(_folder) == OK, "Remove the isolated village journey profile")


func _playing(map_id: StringName) -> bool:
	return _game.phase == Game.Phase.PLAYING and _game.yard and _game.yard.definition.map_id == map_id


func _check_village() -> void:
	_check(RETIRED.all(func(id: StringName) -> bool:
			return (Catalog.path_for(id).is_empty() and not Catalog.dungeons.has(id)
				and not _game.manager.visit_map(id).is_empty())),
		"The retired layouts and dungeon links cannot be visited through the production catalog")
	_check(not _game.manager.visit_map(CELLAR).is_empty()
		and not _game.manager.visit_map(CELLAR_LINK).is_empty(),
		"The storage room is accessed through its stairs instead of as a Maps destination")
	var roofs: Array[Placement] = []
	var beds: Array[Placement] = []
	var stones: Array[Placement] = []
	var grave_models := {}
	var overgrowth := {}
	var tree_count := 0
	var outer_tree_count := 0
	var contains_ruin := false
	for p: Placement in _game.yard.definition.placements:
		var model := StringName(p.model_path.get_file().get_basename())
		if p.kind == Placement.Kind.ROOF and not p.open_air and p.id != &"belfry":
			roofs.append(p)
		elif model in [&"bed", &"bed_quilt"]:
			beds.append(p)
		elif model in GRAVES:
			stones.append(p)
			grave_models[model] = true
		elif model in GRASS:
			overgrowth[p.tile] = true
		elif model in TREES:
			tree_count += 1
			if _game.ground.coverage.at(p.tile) != &"commons":
				outer_tree_count += 1
		contains_ruin = contains_ruin or model == &"burnt_rafters"
	var church: Placement = _game.yard.placements[&"belfry"]
	_check(church.size.x > 7 and church.size.y > 9, "The old 7 × 9 church footprint is larger in both dimensions")
	_check(roofs.size() == 5 and not contains_ruin, "Ashwick has five standing cottages and the unfinished house is gone")
	var spaced := true
	var furnished := true
	var roof_models := {}
	for roof in roofs:
		roof_models[roof.model_path] = true
		for other in roofs:
			if roof != other and roof.footprint().grow(1).intersects(other.footprint()):
				spaced = false
		furnished = furnished and beds.any(func(bed: Placement) -> bool:
			return roof.footprint().encloses(bed.footprint()))
	_check(spaced and roof_models.size() == roofs.size(), "Cottages have separated footprints and varied roofs")
	_check(furnished, "Each of the five cottages has a bed under its own roof")
	_check(stones.size() == 13 and grave_models.size() == 4 and stones.filter(
		func(stone: Placement) -> bool: return overgrowth.has(stone.tile)).size() >= 2,
		"The cemetery keeps thirteen headstones in four variants and grass on some graves")
	_check(stones.any(func(stone: Placement) -> bool:
		return stone.tile == Vector2i(-13, -12) and stone.facing == Placement.Facing.SOUTH),
		"The fresh grave keeps its leaning headstone facing the plot")
	_check_fresh_grave(Vector2i(-13, -10), Vector2i(-13, -12), "churchyard")
	_check(_game.ground.bounds.size.x > 65 and _game.ground.bounds.size.y > 65
		and tree_count > 539 and outer_tree_count > 0 and not _game.world.grid.is_region_loaded(&"north_wood"),
		"The larger woods extend beyond the village and distant trees begin off-screen")
	await _check_ash_with_rope(&"church_ash", Vector2i(6, -4))
	_check_understory()
	_check_village_cart()
	await _check_relocated_scenery()
	await _check_square_and_lanes()
	_check_abandoned_croft()


func _check_relocated_scenery() -> void:
	var grid := _game.world.grid
	var shrubs := _game.yard.definition.placements.filter(func(p: Placement) -> bool:
		return (StringName(p.model_path.get_file().get_basename()) in BUSHES
			and p.tile in [Vector2i(-2, -6), Vector2i(3, -6)]))
	_check(_has_scenery("marian_shrine", Vector2i(2, -6)) and shrubs.size() == 1
		and shrubs[0].tile == Vector2i(-2, -6) and shrubs[0].model_path.ends_with("/briar.glb")
		and not grid.has_floor(Vector2i(-2, -6)) and grid.has_floor(Vector2i(3, -6))
		and grid.connected(Vector2i(0, -5), Vector2i(0, -6)),
		"The shrine and briar flank the church door and leave the middle approach open")
	_check(grid.has_floor(Vector2i(-2, 19)) and grid.connected(Vector2i(-1, 18), Vector2i(-1, 19))
		and grid.connected(Vector2i(-1, 19), Vector2i(-1, 20)),
		"The old shrine tile and the road through the village entrance are walkable")
	var well_tile := Vector2i(-3, 10)
	var ash := _game.yard.definition.placements.any(func(p: Placement) -> bool:
		return p.tile == Vector2i(-4, 8) and p.model_path.ends_with("/ash.glb"))
	_check(_has_scenery("well", well_tile) and ash and grid.has_floor(Vector2i(2, -1))
		and await _walk_to(well_tile + Vector2i.UP) and await _walk_to(_game.yard.spawn),
		"The well stands by the ash near the timber house, with a clear approach and return")


func _check_abandoned_croft() -> void:
	var roof := _game.yard.placements.get(&"croft_roof") as Placement
	var door := _game.yard.placements.get(&"croft_entry") as Placement
	var wall_models := {}
	for p: Placement in _game.yard.definition.placements:
		if p.roof_id == &"croft_roof":
			wall_models[p.model_path.get_file()] = true
	_check(roof and roof.model_path.ends_with("/cottage_roof_abandoned.glb")
		and roof.footprint() == Rect2i(12, -16, 5, 7) and door and door.tile == Vector2i(14, -10)
		and door.model_path.ends_with("/cottage_door_abandoned.glb")
		and wall_models.size() == 4 and wall_models.has_all([
			"croft_corner.glb", "croft_post.glb", "daub_wall_abandoned.glb", "shutter_wall_abandoned.glb"]),
		"The abandoned croft keeps its footprint and doorway, with weatherboard walls, shutters, posts, and corners")


func _check_priest_room() -> void:
	var roof := _scenery_models().get("res://game/world/village/chapel_roof.glb") as Node3D
	var roof_placement := _game.yard.placements.get(&"belfry") as Placement
	var chapel := _game.yard.targets_by_id.get(&"chapel_entry") as Door
	var door := _game.yard.targets_by_id.get(&"priest_door") as Door
	var door_placement := _game.yard.placements.get(&"priest_door") as Placement
	var grid := _game.world.grid
	if not _check(chapel and door and not chapel.is_open and not door.is_open and not door.locked
			and door.is_edge and door.tile == Vector2i(3, -16) and door.facing == Vector2i.UP
			and grid.gate(door.tile, PRIEST_ROOM) == door
			and door_placement and door_placement.model_path.ends_with("/bedroom_door.glb")
			and roof_placement and roof_placement.footprint() == Rect2i(-5, -19, 11, 13)
			and GraphicsFixture.roof_matches(roof, false),
			"The plain backroom door sits entirely inside the original church footprint"):
		return
	var solid_partition := true
	for x in range(-4, 5):
		solid_partition = solid_partition and grid.has_floor(Vector2i(x, door.tile.y)) == (x == door.tile.x)
	var approach := door.tile - door.facing
	var sill_height := _game.ground.height_at(Vector2(door.tile))
	_check(solid_partition and grid.has_floor(approach) and grid.has_floor(PRIEST_ROOM)
		and absf(_game.ground.height_at(Vector2(approach)) - sill_height) < 0.02
		and absf(_game.ground.height_at(Vector2(PRIEST_ROOM)) - sill_height) < 0.02,
		"The partition fills the tiles beside the door and leaves both sides of the doorway level and clear")
	var bookshelf := _game.yard.definition.placements.any(func(p: Placement) -> bool:
		return (p.kind == Placement.Kind.SCENERY and p.footprint() == Rect2i(-1, -18, 2, 1)
			and p.model_path.ends_with("/shelf_archive.glb")))
	_check(bookshelf and not grid.has_floor(Vector2i(-1, -18)) and not grid.has_floor(Vector2i(0, -18))
		and grid.connected(Vector2i(-1, -17), Vector2i(0, -17)),
		"The two-tile bookshelf blocks its own footprint and leaves the aisle in front clear")
	var blank_walls := _game.yard.definition.placements.filter(func(p: Placement) -> bool:
		return p.roof_id == &"belfry" and p.model_path.ends_with("/chapel_wall.glb"))
	var tiles := blank_walls.map(func(p: Placement) -> Vector2i: return p.tile)
	_check(tiles.size() == 3 and [Vector2i(-5, -18), Vector2i(5, -18), Vector2i(-1, -19)].all(
			func(tile: Vector2i) -> bool: return tile in tiles),
		"Three solid church walls close the window behind the bookshelf and the two by the partition")
	if not _check(await _walk_to(PRIEST_ROOM) and chapel.is_open and door.is_open
			and _game.ground.sheltered and GraphicsFixture.roof_matches(roof, true),
			"Walking from the square opens both doors and reveals the room under the cutaway roof"):
		return
	_check(await _walk_to(Vector2i(4, -17)) and await _walk_to(Vector2i(-4, -17)),
		"Walk across the full width of the backroom past the bookshelf and bed")
	_check(await _walk_to(_game.yard.spawn) and not _game.ground.sheltered
		and GraphicsFixture.roof_matches(roof, false),
		"Walk back through the church to the square and restore the roof")


func _check_village_cart() -> void:
	var carts := _game.yard.definition.placements.filter(func(p: Placement) -> bool:
		return p.model_path == CART_MODEL)
	var fence := _game.yard.placements.get(&"pale_fence_4_5_0") as Placement
	var cart := carts[0] as Placement if carts.size() == 1 else null
	_check(cart != null and cart.kind == Placement.Kind.SCENERY and fence != null
		and not cart.footprint().intersects(fence.footprint())
		and cart.footprint().grow(1).intersects(fence.footprint()),
		"The village has one static cart beside the fence southeast of the square")
	var model := _scenery_models().get(CART_MODEL) as Node3D
	var points := [Vector3.ZERO, Vector3.LEFT * 0.4, Vector3.RIGHT * 0.4,
		Vector3.FORWARD * 0.4, Vector3.BACK * 0.4]
	_check(model != null and points.all(func(offset: Vector3) -> bool:
		var point := model.to_global(offset)
		return absf(point.y - _game.ground.height_at(Vector2(point.x, point.z))) < 0.01),
		"The village cart's local ground plane follows the slope beneath the model")


func _has_scenery(model: String, tile: Vector2i, facing: Placement.Facing = Placement.Facing.SOUTH) -> bool:
	var path := "res://game/world/village/%s.glb" % model
	var matches := _game.yard.definition.placements.filter(func(p: Placement) -> bool:
		return p.model_path == path)
	if matches.size() != 1:
		return false
	var placement: Placement = matches[0]
	return placement.kind == Placement.Kind.SCENERY and placement.facing == facing \
		and placement.footprint() == Rect2i(tile, Vector2i.ONE) \
		and not _game.world.grid.has_floor(tile) and _scenery_models().has(path)


func _check_square_and_lanes() -> void:
	var vegetation := {}
	for p: Placement in _game.yard.definition.placements:
		var model := StringName(p.model_path.get_file().get_basename())
		if model in GRASS or model in BUSHES:
			var footprint := p.footprint()
			for z in range(footprint.position.y, footprint.end.y):
				for x in range(footprint.position.x, footprint.end.x):
					vegetation[Vector2i(x, z)] = model

	var square_leaks: Array[Vector2i] = []
	for z in range(-3, 4):
		for x in range(-3, 4):
			var tile := Vector2i(x, z)
			if not _bare_lane_tile(tile, vegetation):
				square_leaks.append(tile)
	_check(square_leaks.is_empty(), "Grass and brush stay out of the cleared village square %s" % [square_leaks])
	var nearby_tufts := 0
	for z in range(-6, 6):
		for x in range(-7, 9):
			if not _bare_lane_tile(Vector2i(x, z), vegetation):
				nearby_tufts += 1
	_check(nearby_tufts <= 5, "The surroundings of the square retain only sparse plants")

	var byre := [Vector2i(-1, 6), Vector2i(-5, 7), Vector2i(-6, 8),
		Vector2i(-7, 10), Vector2i(-7, 12), Vector2i(-7, 14)]
	var lanes := {
		"church": [Vector2i(0, -4), Vector2i(0, -5), Vector2i(0, -6)],
		"western cottage": [Vector2i(-4, 1), Vector2i(-5, 1), Vector2i(-6, 1), Vector2i(-7, 1)],
		"weaver cottage": [Vector2i(4, 0), Vector2i(5, -1), Vector2i(6, -1),
			Vector2i(7, -1), Vector2i(8, -1)],
		"timber cottage": byre,
		"stone cottage": [Vector2i(2, 2), Vector2i(3, 3), Vector2i(3, 7), Vector2i(4, 8),
			Vector2i(5, 9), Vector2i(6, 9), Vector2i(7, 10), Vector2i(8, 10)],
		"croft": [Vector2i(3, 0), Vector2i(5, -2), Vector2i(6, -2), Vector2i(9, -5),
			Vector2i(12, -8), Vector2i(13, -8), Vector2i(14, -9)],
		"graveyard gate": [Vector2i(-3, -3), Vector2i(-6, -3), Vector2i(-9, -6),
			Vector2i(-10, -6), Vector2i(-10, -7), Vector2i(-11, -9)],
		"southern lane": [Vector2i(0, 4), Vector2i(-1, 5), Vector2i(-1, 6), Vector2i(-1, 7),
			Vector2i(-1, 8), Vector2i(-1, 9)],
	}
	for route: String in lanes:
		var tiles: Array = lanes[route]
		var obstructions := tiles.filter(func(tile: Vector2i) -> bool:
			return not _bare_lane_tile(tile, vegetation) or not _game.world.grid.has_floor(tile))
		var endpoint: Vector2i = tiles.back()
		var outward := await _bare_route(endpoint, vegetation)
		var home := await _bare_route(_game.yard.spawn, vegetation)
		_check(obstructions.is_empty() and outward and home,
			"The route between the square and the %s stays bare and walkable %s" % [route, obstructions])

	var trail := [Vector2i(0, 12), Vector2i(-1, 17), Vector2i(0, 21), Vector2i(-1, 23),
		Vector2i(-2, 25), Vector2i(-3, 28), Vector2i(-3, 31), Vector2i(-3, 35), Vector2i(0, 37)]
	_check(await _follow_trail(trail, vegetation) and _game.world.grid.is_region_loaded(&"south_wood"),
		"The worn trail between the two southern houses stays clear into the streamed woods")
	trail.pop_back()
	trail.reverse()
	trail.append(_game.yard.spawn)
	_check(await _follow_trail(trail, vegetation),
		"The southern trail leads back through the village to the square")


func _follow_trail(trail: Array, vegetation: Dictionary) -> bool:
	for goal: Vector2i in trail:
		if not await _bare_route(goal, vegetation):
			printerr("Trail obstructed on the way to ", goal)
			return false
	return true


func _bare_route(goal: Vector2i, vegetation: Dictionary) -> bool:
	if not _game.actor.move_to(goal):
		return false
	var path := _game.walk.remaining_route(true)
	var bare := not path.is_empty() and path.all(func(tile: Vector2i) -> bool:
		return _bare_lane_tile(tile, vegetation))
	await _settle()
	return bare and _game.walk.tile == goal


func _bare_lane_tile(tile: Vector2i, vegetation: Dictionary) -> bool:
	return not vegetation.has(tile) and Woods.GROUND[tile.y + 48][tile.x + 48] == "."


func _check_fresh_grave(center: Vector2i, reference: Vector2i, label: String) -> void:
	var plots := _game.yard.definition.placements.filter(func(p: Placement) -> bool:
		return p.model_path.get_file() == "fresh_grave.glb")
	if not _check(plots.size() == 1 and plots[0].kind == Placement.Kind.SCENERY
		and plots[0].footprint() == Rect2i(center - Vector2i.ONE, Vector2i(3, 3)),
		"The %s has a three-tile-wide open grave plot" % label):
		return
	var grid := _game.world.grid
	var blocked := true
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			blocked = blocked and not grid.has_floor(center + Vector2i(dx, dz))
	var open_side := grid.has_floor(center + Vector2i.DOWN * 2)
	_check(blocked and open_side, "The %s grave blocks the pit and leaves the path beside it walkable" % label)
	var depth := _game.ground.height_at(Vector2(reference)) - _game.ground.height_at(Vector2(center))
	_check(depth > 1.0 and depth < 1.6, "The %s grave is sunk into its terrain" % label)


func _check_smithy() -> void:
	var props: Array[Placement] = _game.yard.definition.placements
	var covers := props.filter(func(p: Placement) -> bool:
		return p.model_path.get_file() == "pergola.glb")
	if not _check(covers.size() == 1 and covers[0].kind == Placement.Kind.ROOF and covers[0].open_air,
			"The weaver's outdoor smithy has an open pergola overhead"):
		return
	var footprint: Rect2i = covers[0].footprint()
	var tally := {"forge.glb": 0, "anvil.glb": 0, "crates.glb": 0, "cask.glb": 0,
		"pergola_post.glb": 0}
	var blocked := true
	for prop in props:
		var file := prop.model_path.get_file()
		var occupied := prop.footprint()
		if not tally.has(file) or not footprint.encloses(occupied):
			continue
		tally[file] += 1
		for x in range(occupied.position.x, occupied.end.x):
			for z in range(occupied.position.y, occupied.end.y):
				blocked = blocked and not _game.world.grid.has_floor(Vector2i(x, z))
	_check(blocked and tally == {"forge.glb": 1, "anvil.glb": 1, "crates.glb": 1, "cask.glb": 2,
		"pergola_post.glb": 4}, "The forge, anvil, crates, casks and supports fit under the pergola and block their own tiles")
	var roof := _scenery_models().get(covers[0].model_path) as Node3D
	_check(GraphicsFixture.roof_matches(roof, false) and await _walk_to(Vector2i(11, 3))
		and GraphicsFixture.roof_matches(roof, true) and not _game.ground.sheltered
		and await _walk_to(Vector2i(11, 4)) and GraphicsFixture.roof_matches(roof, true)
		and await _walk_to(Vector2i(11, 6)) and GraphicsFixture.roof_matches(roof, false),
		"The outdoor pergola cuts away at the forge and anvil and returns beyond the posts")
	_check(_has_scenery("proving_tree", Vector2i(14, 8), Placement.Facing.NORTH),
		"One proving tree blocks its own tile at the woodland edge and faces the smithy")
	var grid := _game.world.grid
	_check(grid.connected(Vector2i(11, 7), Vector2i(11, 8))
		and grid.connected(Vector2i(11, 8), Vector2i(11, 9))
		and await _walk_to(Vector2i(11, 8)) and await _walk_to(Vector2i(11, 9)),
		"The yard stays walkable from the smithy toward the stone house")
	_check(await _walk_to(Vector2i(14, 7)), "The player can reach the scarred side of the proving tree")
	_check(await _walk_to(_game.yard.spawn), "The smithy lane leads back to the square")


func _check_bedroom_saves() -> void:
	var doors := {&"byre_bedroom": Vector2i(-12, 10), &"spinney_bedroom": Vector2i(13, 15)}
	for id: StringName in doors:
		var door := _game.yard.targets_by_id.get(id) as Door
		if not _check(door != null and not door.is_open and await _walk_to(doors[id]) and door.is_open,
			"The bedroom door %s opens on approach during the save journey" % id):
			return

	var manager := _game.manager
	var path := _folder.path_join("bedrooms.doe")
	var snapshot := manager.snapshot()
	var records: Dictionary = snapshot.changes.get([ASHWICK, &""], {})
	var saved := manager.write_snapshot(path).is_empty()
	var reloaded := saved and manager.load_snapshot(path).is_empty()
	_check(reloaded and _playing(ASHWICK) and manager.snapshot() == snapshot
		and _game.walk.tile == doors[&"spinney_bedroom"] and _game.ground.sheltered,
		"Reloading the bedroom save restores the standing tile, cutaway and checkpoint exactly")
	for id: StringName in doors:
		var door := _game.yard.targets_by_id.get(id) as Door
		var record: Dictionary = records.get(id, {})
		_check(reloaded and door != null and door.is_open and not door.swinging() and record.get("is_open") == true,
			"Reloading settles the saved %s door in its open state" % id)
	_check(await _walk_to(_game.yard.spawn), "A player restored in the bedroom can return to the square")


func _check_understory() -> void:
	var commons := _game.ground.regions[&"commons"]
	var model: Node3D
	for child: Node in commons.get_children():
		if child.scene_file_path.ends_with("/forest_floor.tscn"):
			model = child as Node3D
			break
	if not _check(model != null, "Ashwick's commons owns its forest-floor grass batches"):
		return
	var marks := {&"Thick": "+", &"Edge": "v>^<", &"Corner": "1234"}
	var expected := {}
	var walkable := {}
	for z in range(commons.bounds.position.y, commons.bounds.end.y):
		for x in range(commons.bounds.position.x, commons.bounds.end.x):
			var mark: String = Woods.GROUND[z + 48][x + 48]
			for name: StringName in marks:
				if mark in String(marks[name]):
					expected[name] = expected.get(name, 0) + 1
					if _game.world.grid.has_floor(Vector2i(x, z)):
						walkable[name] = true
					break

	# The headless renderer retains batch sizes but returns identity
	# transforms for instances. Compare each populated mesh to its authored
	# coverage, including walkable woodland cells.
	var coverage_matches := walkable.size() == marks.size()
	var patches := model.find_children("*", "MultiMeshInstance3D", true, false)
	for name: StringName in marks:
		var sample := model.get_node(NodePath(name)).find_children("*", "MeshInstance3D").front() as MeshInstance3D
		var count := 0
		for patch: MultiMeshInstance3D in patches:
			if patch.multimesh.mesh == sample.mesh:
				count += patch.multimesh.instance_count
		coverage_matches = coverage_matches and count > 0 and count == expected.get(name, 0)
	_check(coverage_matches, "Thick, edge and corner batches match authored coverage on woodland tiles")


func _check_woodland() -> void:
	var approached := await _walk_to(Vector2i(-15, -27))
	if approached:
		for tick in 240:
			if _game.world.grid.is_region_loaded(&"north_wood"):
				break
			_game.manager.stream()
			OS.delay_usec(1000)
			await process_frame
	var crossed := approached and await _walk_to(Vector2i(-15, -38))
	_check(crossed and _game.world.grid.is_region_loaded(&"north_wood")
		and _game.yard.surface.map_id == ASHWICK,
		"Walking from the square crosses into the streamed woods on the same map")
	if crossed:
		_check_woodland_heights()
	_check(await _walk_to(Vector2i(-15, -27)) and await _walk_to(_game.yard.spawn),
		"The loaded woodland route leads back into the village square")


func _check_woodland_heights() -> void:
	var commons: Ground = _game.ground.regions[&"commons"]
	var woods := _game.ground.regions.get(&"north_wood") as Ground
	if not _check(woods != null, "The north woods have arrived for the terrain checks"):
		return
	var z := woods.bounds.end.y - 0.5
	var seam_matches := true
	for x in range(commons.bounds.position.x, commons.bounds.end.x):
		var edge := Vector2(x, z)
		seam_matches = seam_matches and absf(woods.height_at(edge) - commons.height_at(edge)) < 0.002
	_check(seam_matches, "The commons and north woods share the same heights along their seam")
	var low := INF
	var high := -INF
	for sample_x in range(-27, 21, 2):
		for sample_z in range(-45, -35, 2):
			var height := woods.height_at(Vector2(sample_x, sample_z))
			low = minf(low, height)
			high = maxf(high, height)
	var standing_height := woods.height_at(Vector2(_game.walk.tile))
	_check(high - low > 0.15 and absf(_game.player.position.y - standing_height) < 0.005,
		"The streamed woods undulate and the player follows their height")


func _walk_to(tile: Vector2i) -> bool:
	if not _game.actor.move_to(tile):
		return false
	await _settle()
	return _game.walk.tile == tile


func _check_gallery() -> void:
	var yaw := _game.camera._yaw
	if not _check(await _select_map(GALLERY) and _playing(GALLERY),
			"The Maps menu includes each standalone example and selects the gallery"):
		return
	_check(is_zero_approx(_game.camera._yaw), "The gallery aligns its display rows with the camera on arrival")
	_check_gallery_inventory(&"gallery", ["village", "obstacles"])
	_check_gallery_cart()
	var pavers := [&"pavers", &"pavers_split", &"pavers_worn"]
	_check(_dedicated_row(pavers, [&"aisle"]) and _space_between_models(pavers),
		"The three paver variants have a clear horizontal display row apart from the aisle entrance")
	_check(_dedicated_row([&"waypoint"]),
		"The walkable waypoint has its own Asset Map row")
	_check_gallery_characters()
	_check(REMOVED_GALLERY.all(func(id: StringName) -> bool: return not _game.yard.placements.has(id))
		and _game.yard.doors.size() == DOORS.size()
		and _row([&"cellar_cover", &"cellar_steps", &"cellar_exit"]) != null,
		"The starting gallery shows seven village doors, the cellar cover, hatch and ladder without historical doors or arches")
	_check(_row(PLANK_WALLS + [&"plank_partition"]) != null and _row(STONE_WALLS + [&"stone_partition"]) != null
		and _row(CHURCH_WALLS) != null and _dedicated_row(ROOFS, [], true),
		"Plank, stone and church walls, both partitions and all eight roofs have horizontal displays with clear gaps")
	_check_gallery_partitions()
	var daub_row := _row(DAUB_PANELS)
	_check(daub_row and daub_row.tile.y == 29 and _space_between_models(DAUB_PANELS),
		"The plaster walls and shutters remain on the cottage panel row with two clear tiles between samples")
	var croft_row := _row(CROFT_PANELS)
	_check(croft_row and croft_row.tile.y == 32 and croft_row.footprint().end.x == -16
		and _game.yard.placements[CROFT_PANELS[0]].tile.x == -40 and _space_between_models(CROFT_PANELS)
		and CROFT_PANELS.all(func(id: StringName) -> bool:
			return _game.yard.placements[id].model_path.get_file().get_basename() == String(id)),
		"All six croft weatherboard samples share the west row in order, with two clear tiles between models")
	_check(LightFixture.local_lights(_game, _game.yard, 9, 7),
		"The gallery runs the same native fire and lantern lighting as the world")
	await _check_gallery_flames()
	var trees := TREES + [&"proving_tree"]
	await _check_ash_with_rope(&"ash_with_rope", ROPE_ASH_SAMPLE)
	_check(_dedicated_row(trees) and _dedicated_row(BUSHES) and _dedicated_row(GRASS),
		"Trees, bushes and grass have separate rows with two clear tiles between rows and samples")
	_check(_has_scenery("proving_tree", Vector2i(22, -24)),
		"The Asset Map displays the same south-facing proving tree")
	_check(_space_between_models(trees) and _space_between_models(BUSHES)
		and _space_between_models(ROOFS), "Branches and roof eaves leave two clear tiles between exhibits")
	_check(_dedicated_row(DOORS, [&"chapel_door_sill"]),
		"The seven door exhibits have an entire row to themselves")
	var croft_door := _game.yard.placements.get(&"croft_door") as Placement
	_check(croft_door and croft_door.tile == Vector2i(-7, -3) and croft_door.model_path.ends_with("/croft_door.glb"),
		"The repaired croft door uses its own model between the cottage and abandoned doors")
	_check(_row(FURNITURE) != null
		and _row([&"provisions", &"grain_sacks", &"cask", &"chest", &"personal_stash"]) != null,
		"Furniture and storage items each share one grouped row")
	var grave_samples := GRAVES + [&"fresh_grave"]
	_check(_row(grave_samples, true) != null and _space_between_models(grave_samples),
		"The fresh grave joins the grave marker row with two clear tiles between samples")
	_check_fresh_grave(Vector2i(11, 8), Vector2i(11, 10), "Asset Map")
	await _check_display_doors(DOORS)
	await _check_smithy_gallery()
	await _check_east_wing()
	await _check_crypt_wing()
	await _check_cave_wing()
	var equipment_wing := await _check_equipment_wing()
	var lights := _game.yard.find_children("*", "OmniLight3D", true, false)
	var gallery_light := weakref(null if lights.is_empty() else lights.front()) as WeakRef
	var returning := await _select_map(ASHWICK)
	_check(returning and _playing(ASHWICK) and _game.walk.tile == _game.yard.spawn
		and is_equal_approx(_game.camera._yaw, yaw), "Returning from the gallery restores the previous camera orbit")
	await process_frame
	_check(gallery_light != null and gallery_light.get_ref() == null, "Leaving the gallery releases its imported light nodes")
	_check(equipment_wing and equipment_wing.get_ref() == null, "Leaving the gallery releases the fitted displays")


func _cross_gallery_boundary(id: StringName, approach: Vector2i, entry: Vector2i) -> bool:
	if not _check(await _walk_to(approach),
			"Follow the display aisle toward %s" % id):
		return false
	for tick in 240:
		if _game.world.grid.is_region_loaded(id):
			break
		_game.manager.stream()
		OS.delay_usec(1000)
		await process_frame
	return _check(await _walk_to(entry), "Cross into the streamed gallery region %s" % id)


func _check_east_wing() -> void:
	if not await _cross_gallery_boundary(&"east_wing", Vector2i(36, 0), Vector2i(46, 0)):
		return
	_check_gallery_inventory(&"east_wing", ["undercroft"])
	var damaged_walls := [&"wall_split", &"wall_scoured", &"wall_slump", &"wall_breach"]
	_check(_dedicated_row(damaged_walls) and _space_between_models(damaged_walls),
		"The damaged church walls share a row with two clear tiles between samples")
	_check(LightFixture.local_lights(_game, _game.yard, 15, 7),
		"The east wing adds the wall torches and candles from the basement")
	_check(_row(BASEMENT_DOORS + [&"arch_lancet"]) != null
		and _row([&"corner_font", &"corner_drain", &"corner_ashlar", &"corner_seep", &"corner_cluster",
			&"corner_shored", &"corner_tee", &"corner_cross", &"pier_cluster"]) != null,
		"The doors and corner pieces have spaced horizontal rows")
	var shelves := [&"shelf_archive", &"shelf_stripped", &"shelf_provisions"]
	var models := _scenery_models()
	var centered := true
	for id: StringName in shelves:
		var shelf := _game.yard.placements.get(id) as Placement
		var model := models.get(shelf.model_path) as Node3D if shelf else null
		if not model:
			centered = false
			continue
		var position := model.global_position
		var center := Vector2(shelf.tile) + (Vector2(shelf.size) - Vector2.ONE) * 0.5
		centered = centered and Vector2(position.x, position.z).is_equal_approx(center)
	_check(centered and _row(shelves) != null and _space_between_models(shelves),
		"The three basement shelf samples remain centred and spaced in their gallery row")
	await _check_display_doors(BASEMENT_DOORS)
	var massacre_sample := await _check_massacre_wing()
	await _cross_gallery_boundary(&"gallery", Vector2i(46, 0), Vector2i(36, 0))
	if massacre_sample != null:
		for frame in 240:
			if massacre_sample.get_ref() == null:
				break
			_game.manager.stream()
			await process_frame
		_check(massacre_sample.get_ref() == null and not _game.world.grid.is_region_loaded(MASSACRE_WING),
			"Returning west streams out the Massacre wing and frees its scenery")


func _check_massacre_wing() -> WeakRef:
	if not await _cross_gallery_boundary(MASSACRE_WING, Vector2i(80, 0), Vector2i(90, 0)):
		return null
	_check_gallery_inventory(MASSACRE_WING, ["massacre"])
	var models := _scenery_models()
	for fixture in ["torch_basket", "torch_pitch", "votive_stand", "tallow_dip"]:
		var intact := models.get("res://game/world/undercroft/%s.tscn" % fixture) as Node3D
		var damaged := models.get("res://game/world/massacre/%s.tscn" % fixture) as Node3D
		var bright := intact.get_node_or_null("Firelight") as OmniLight3D if intact else null
		var dim := damaged.get_node_or_null("Firelight") as OmniLight3D if damaged else null
		_check(bright and dim and dim.light_energy > 0.0 and dim.light_energy < bright.light_energy
			and dim.omni_range < bright.omni_range,
			"The Massacre %s still burns with less light and a shorter reach" % fixture)
	var doors := [&"massacre_door_oak", &"massacre_door_oak_dry", &"massacre_door_grille",
		&"massacre_door_grille_dry", &"massacre_door_wicket"]
	var shelves := [&"massacre_shelf_archive", &"massacre_shelf_archive_dry",
		&"massacre_shelf_stripped", &"massacre_shelf_provisions"]
	var blood := [&"massacre_drag_trail", &"massacre_blood_pool", &"massacre_bloody_prints"]
	_check(_row(doors + [&"massacre_arch_lancet"]) != null
		and _dedicated_row(shelves) and _space_between_models(shelves),
		"The Massacre wing gives the damaged doors and shelves clear display rows")
	var casualties := [&"massacre_fallen_clerk", &"massacre_fallen_binder", &"massacre_fallen_cellarer"]
	var reached := _game.world.grid.reachable(_game.walk.tile)
	for row: Array in [blood, casualties]:
		_check(_dedicated_row(row, [], true) and _space_between_models(row)
			and row.all(func(id: StringName) -> bool:
				var p: Placement = _game.yard.placements[id]
				return p.kind == Placement.Kind.DECORATION and reached.has(p.footprint().get_center())),
			"The %s exhibits share a spaced and walkable row" % row[0])
	await _check_display_doors(doors)
	var trail := models.get("res://game/world/massacre/drag_trail.glb") as Node3D
	var sample: WeakRef = weakref(trail) if _check(trail != null, "The Massacre gallery loads the drag trail scenery") else null
	await _cross_gallery_boundary(&"east_wing", Vector2i(90, 0), Vector2i(80, 0))
	return sample


func _check_crypt_wing() -> void:
	if not _check(await _walk_to(_game.yard.spawn), "Return to the central gallery aisle"):
		return
	if not await _cross_gallery_boundary(&"crypt_wing", Vector2i(-36, 0), Vector2i(-46, 0)):
		return
	_check_gallery_inventory(&"crypt_wing", ["crypt"])
	_check(LightFixture.local_lights(_game, _game.yard, 14, 7),
		"The west wing adds the wall lights, floor candles and Marian vigil candles")
	await _check_crypt_dressing("The crypt display")
	_check(_dedicated_row([&"crypt_urn_silt", &"crypt_urn_clay", &"crypt_urn_shards"])
		and _dedicated_row([&"crypt_shelf_vigils", &"crypt_shelf_slumped"])
		and _dedicated_row([&"crypt_table_register", &"crypt_table_washing"])
		and _dedicated_row([&"crypt_chair_mourner", &"crypt_chair_sexton"]),
		"The crypt urns, bookshelves, tables and chairs each have a separate display row")
	var turns := [&"crypt_corner_chains", &"crypt_corner_spout", &"crypt_corner_dressed",
		&"crypt_corner_tide", &"crypt_corner_roots", &"crypt_corner_springer", &"crypt_corner_tee",
		&"crypt_corner_cross", &"crypt_pier_vault", &"crypt_pier_broken"]
	_check(_row(CRYPT_DOORS + [&"crypt_arch_round"]) != null and _row(turns) != null
		and _space_between_models(turns), "The crypt doors and corner pieces have spaced horizontal rows")
	var walls := [&"crypt_wall_dressed", &"crypt_wall_tide", &"crypt_wall_loculi", &"crypt_wall_skulls",
		&"crypt_wall_crosses", &"crypt_wall_roots", &"crypt_wall_springer",
		&"crypt_wall_effigy", &"crypt_wall_collapse"]
	_check(_row(walls) != null, "All long crypt walls share a display row with two free tiles between panels")
	await _check_display_doors(CRYPT_DOORS)
	await _cross_gallery_boundary(&"gallery", Vector2i(-46, 0), Vector2i(-36, 0))


func _check_crypt_dressing(label: String) -> WeakRef:
	var placements := _game.yard.definition.placements
	_check(placements.all(func(p: Placement) -> bool:
		if p.model_path.get_base_dir() != CRYPT_SEEPAGE.get_base_dir():
			return true
		return not p.model_path.get_file().get_basename() in RETIRED_CRYPT_MODELS \
			and p.model_path != CRYPT_SEEPAGE.get_basename() + ".glb"),
		"%s drops the retired props and uses the animated seepage scene" % label)
	var models := _scenery_models()
	var shrine := models.get(MARIAN_VIGIL) as Node3D
	var has_candle_flame := false
	if shrine:
		for mesh: MeshInstance3D in shrine.find_children("*", "MeshInstance3D", true, false):
			var flame: Variant = mesh.get_instance_shader_parameter(&"flame")
			if flame is Vector3 and flame.y > 0.0 and flame.z > 0.0:
				has_candle_flame = true
				break
	_check(has_candle_flame and not shrine.find_children("*", "OmniLight3D", true, false).is_empty(),
		"%s shows the Marian vigil with lit candles" % label)

	var seepage := models.get(CRYPT_SEEPAGE) as Node3D
	var player := seepage.get_node_or_null("AnimationPlayer") as AnimationPlayer if seepage else null
	if not _check(player and player.is_playing(), "%s starts the shared seepage animation" % label):
		return null
	var clip := player.get_animation(player.current_animation)
	var initial_time := player.current_animation_position
	for frame in 8:
		await process_frame
	var animation_time := player.current_animation_position
	_check(clip and clip.get_track_count() > 0 and clip.loop_mode != Animation.LOOP_NONE
		and not is_equal_approx(animation_time, initial_time),
		"%s advances a looping seepage animation" % label)
	paused = true
	for frame in 8:
		await process_frame
	paused = false
	_check(is_equal_approx(player.current_animation_position, animation_time),
		"%s freezes the seepage animation while paused" % label)
	return weakref(player)


func _check_cave_wing() -> void:
	if not await _cross_gallery_boundary(&"cave_wing", Vector2i(0, 41), Vector2i(0, 46)):
		return
	_check_gallery_inventory(&"cave_wing", ["cave"])
	_check(LightFixture.local_lights(_game, _game.yard, 13, 7),
		"The south wing adds the two wall lamps, a brazier and a glowcap")
	var turns := [&"cave_corner_canted", &"cave_corner_sump", &"cave_corner_shale",
		&"cave_corner_seep", &"cave_corner_teeth", &"cave_corner_roots", &"cave_corner_tee",
		&"cave_corner_cross", &"cave_pier_stone", &"cave_pier_broken"]
	var openings := [&"cave_bars_fixed", &"cave_bars_breached", &"cave_arch_shored",
		&"cave_arch_shale", &"cave_trestle_pit"]
	_check(_row(openings) != null and _row(turns) != null and _space_between_models(turns),
		"The bars, arches and corner pieces have spaced horizontal rows")
	var walls := [&"cave_wall_shale", &"cave_wall_iron", &"cave_wall_seep", &"cave_wall_teeth",
		&"cave_wall_roots", &"cave_wall_mould", &"cave_wall_scree", &"cave_wall_rift",
		&"cave_wall_fold", &"cave_wall_collapse"]
	_check(_row(walls) != null, "All long cave walls share a display row with two free tiles between panels")
	var crags := [&"cave_cliff_fault", &"cave_cliff_wedge", &"cave_cliff_blade"]
	_check(_row(crags) != null and _space_between_models(crags),
		"The large outcrops leave two clear tiles between their widest faces")
	_check(_gallery_placements(&"cave_wing").all(func(p: Placement) -> bool:
		return p.kind not in [Placement.Kind.STONE_DOOR, Placement.Kind.EDGE_DOOR]),
		"The cave exhibits add no interactive doors")



func _check_equipment_wing() -> WeakRef:
	if not _check(await _walk_to(_game.yard.spawn), "Return to the central gallery before entering the equipment wing"):
		return null
	if not await _cross_gallery_boundary(&"equipment_wing", Vector2i(2, -40), Vector2i(2, -47)):
		return null
	var models := _scenery_models()
	var rows := Gear.display_rows()
	for i in rows.size():
		var ids: Array[StringName] = []
		for path: String in rows[i]:
			ids.append(StringName("gear_" + path.get_file().get_basename()))
		var row := _row(ids)
		if not _check(row and _dedicated_row(ids) and _space_between_models(ids),
				"The equipment row %s has separate figures and clear aisles" % str(ids)):
			continue
		# Stop within view of each batch before checking its render layers.
		if i % 8 == 0:
			_check(await _walk_to(Vector2i(2, row.tile.y)), "Walk the equipment aisle to row Z = %d" % row.tile.y)
		for path: String in rows[i]:
			var id := StringName("gear_" + path.get_file().get_basename())
			var placement := _game.yard.placements[id] as Placement
			var display := models.get(path) as Node3D
			if not _check(placement.kind == Placement.Kind.SCENERY and placement.facing == Placement.Facing.NORTH
					and display and Vector2(display.position.x, display.position.z).is_equal_approx(Vector2(placement.tile)),
					"%s has a separate traveller on its gallery tile" % id):
				continue
			if path.get_base_dir().get_file() == "weapons":
				_check_gallery_grip(path, display)
			else:
				_check_gallery_garment(path, display as PlayerFigure)
	_check(await _walk_to(Vector2i(2, -171)), "The equipment aisle stays open past the final shield row")
	return weakref(_game.ground.regions.get(&"equipment_wing"))


func _check_gallery_garment(path: String, figure: PlayerFigure) -> void:
	var id := path.get_file().get_basename()
	var folder := path.get_base_dir().get_file()
	var spec: Array = GARMENT_PARTS[folder]
	var part: StringName = spec[1]
	var source := figure.get(spec[0]) as PackedScene if figure else null
	var gear := figure.find_child(part, true, false) as MeshInstance3D if figure else null
	var glb := path.get_basename() + ".glb"
	if not _check(figure and CharacterRig.is_skinned_humanoid(figure) and gear and source and source.resource_path == glb,
			"%s fits its %s on one weighted humanoid rig" % [id, part]):
		return
	var bones: Array[StringName] = []
	bones.assign(spec[3])
	var bare_arms := folder in ["pants", "gloves"]
	_check(_visible_paint(gear) and gear.mesh.resource_path.begins_with(glb + "::")
			and gear.find_blend_shape_by_name(&"Seated") >= 0 and gear.find_blend_shape_by_name(&"Reclining") >= 0
			and (bones.is_empty() or CharacterRig.weights_bones(gear, bones))
			and figure.find_child("Tunic", true, false).visible != bare_arms
			and figure.find_child("BodyTorso", true, false).visible == bare_arms
			and figure.find_child("Trousers", true, false).visible and figure.find_child("Boots", true, false).visible,
		"%s shows its fitted, painted mesh with both rest poses" % id)
	var covered: Array = spec[2]
	var is_visible := func(name: StringName) -> bool: return figure.find_child(name, true, false).visible
	var fitting := not covered.any(is_visible)
	figure.set_garment_visible(part, false)
	var removed := not gear.visible and covered.all(is_visible)
	if part == &"Belt":
		removed = removed and figure.find_child("Tunic", true, false).visible and figure.find_child("Trousers", true, false).visible
	figure.set_garment_visible(part, true)
	_check(fitting and removed and gear.visible and not covered.any(is_visible),
		"%s toggles without exposing anything it covers while worn" % id)


func _check_gallery_grip(path: String, display: Node3D) -> void:
	var id := path.get_file().get_basename()
	var pose := "main"
	if id.ends_with("_shield"):
		pose = "off"
	elif id.ends_with("_two_handed_sword"):
		pose = "two_handed_sword"
	elif "_two_handed_" in id or id.ends_with("_spear"):
		pose = "two_handed"
	var side := "L" if pose == "off" else "R"
	var traveller := display.get_node_or_null("Traveller") as Node3D
	var grip := display.get_node_or_null("Grip") as BoneAttachment3D
	var item := display.get_node_or_null("Grip/Item") as Node3D
	if not _check(traveller and CharacterRig.is_skinned_humanoid(traveller)
			and traveller.scene_file_path == "res://game/characters/weapons/grip_%s.glb" % pose
			and grip and grip.bone_name == "Grip." + side and grip.bone_idx >= 0
			and grip.get_child_count() == 1 and item and item.scene_file_path == path.get_basename() + ".glb",
			"%s attaches one reusable item to the intended hand" % id):
		return
	var skeleton := traveller.find_child("Skeleton3D", true, false) as Skeleton3D
	var socket := skeleton.global_transform * skeleton.get_bone_global_pose(grip.bone_idx)
	_check(skeleton.get_bone_parent(grip.bone_idx) == skeleton.find_bone("Hand." + side)
			and item.global_transform.is_equal_approx(socket), "%s keeps its authored grip transform" % id)
	if pose in ["two_handed", "two_handed_sword"]:
		var support := skeleton.find_bone("Grip.L")
		if _check(support >= 0 and skeleton.get_bone_parent(support) == skeleton.find_bone("Hand.L"),
				"%s has a support grip on the left hand" % id):
			var anchor := skeleton.to_global(skeleton.get_bone_global_pose(support).origin)
			# The left hand sits behind the right on swords and further up on long shafts.
			var separation := -0.16 if pose == "two_handed_sword" else 0.34
			_check(item.to_local(anchor).distance_to(Vector3.UP * separation) < 0.005,
				"%s aligns with both hands" % id)
	var mesh := item.find_child("Shield" if pose == "off" else "Weapon", true, false) as MeshInstance3D
	_check(_visible_paint(mesh) and not mesh.skin, "%s shows its rigid mesh with the Pixel finish" % id)


func _visible_paint(mesh: MeshInstance3D) -> bool:
	if not mesh or not mesh.mesh or not mesh.is_visible_in_tree() or mesh.layers == 0:
		return false
	var paint := mesh.get_active_material(0) as ShaderMaterial
	return paint and paint.shader in [MapGround.PAINT, MapGround.PAINT_DOUBLE]


func _check_display_doors(ids: Array) -> void:
	for id in ids:
		var door := _game.yard.targets_by_id.get(id) as Door
		var point_and_click: bool = id in [&"plank_door", &"croft_door", &"cottage_door_abandoned",
			&"stone_door", &"bedroom_door"]
		var opened := false
		if door != null and not door.is_open:
			opened = await _click_gallery_leaf(door) if point_and_click else _game.actor.interact(door, &"Open")
		if not _check(opened, "%s starts closed and accepts %s" % [
				id, "a viewport click on the leaf" if point_and_click else "a normal Open action"]):
			continue
		await _settle()
		_check(door.is_open and is_equal_approx(door.progress, 1.0), "%s opens after the player approaches" % id)
		var closing := _game.actor.interact(door, &"Close")
		await _settle()
		_check(closing and not door.is_open and is_zero_approx(door.progress),
			"%s can close again and returns to the closed pose" % id)


func _check_gallery_characters() -> void:
	var enemies := SKELETONS + ZOMBIES
	_check(_dedicated_row(VILLAGERS) and _space_between_models(VILLAGERS),
		"Allied NPCs have their own horizontal row with two clear tiles between figures")
	_check(_dedicated_row(enemies) and _space_between_models(enemies),
		"Skeletons and zombies have their own horizontal row with two clear tiles between figures")
	var models := _scenery_models()
	for id: StringName in VILLAGERS + enemies:
		var path := "res://game/characters/%s.glb" % id
		var placement := _game.yard.placements.get(id) as Placement
		var model := models.get(path) as Node3D
		var skinned := CharacterRig.is_skinned_crawler(model) if id == &"zombie_crawler" \
			else CharacterRig.is_skinned_humanoid(model)
		_check(placement and placement.kind == Placement.Kind.SCENERY and placement.model_path == path and skinned,
			"%s displays its weighted rig through the live gallery placement" % id)
		if id in enemies:
			_check(model and model.find_children("*", "AnimationPlayer", true, false).is_empty(),
				"%s displays a static pose without an animation player" % id)


func _check_gallery_cart() -> void:
	var cart := _game.yard.placements.get(&"abandoned_cart") as Placement
	var fence := _game.yard.placements.get(&"pale_fence") as Placement
	_check(cart != null and cart.kind == Placement.Kind.SCENERY and cart.model_path == CART_MODEL
		and fence != null and cart.tile.y <= fence.tile.y and fence.tile.y < cart.footprint().end.y
		and _space_between_models([&"abandoned_cart", &"pale_fence"]),
		"The Asset Map displays the village cart in the outdoor row with two clear tiles beside it")
	var shrine := _game.yard.placements.get(&"marian_shrine") as Placement
	_check(_has_scenery("marian_shrine", Vector2i(-21, 20)) and cart != null and shrine != null
		and cart.tile.y <= shrine.tile.y and shrine.tile.y < cart.footprint().end.y
		and _space_between_models([&"marian_shrine", &"abandoned_cart"]),
		"The Asset Map displays the same south-facing shrine in the outdoor row with two clear tiles beside it")


func _check_gallery_partitions() -> void:
	var samples := {&"plank_partition": Vector2i(-24, 29), &"stone_partition": Vector2i(39, 29)}
	var grid := _game.world.grid
	for id: StringName in samples:
		var panel := _game.yard.placements.get(id) as Placement
		var tile: Vector2i = samples[id]
		var far := tile + Vector2i.DOWN
		_check(panel != null and panel.model_path.get_file() == "%s.glb" % id
			and panel.tile == tile and panel.facing == Placement.Facing.SOUTH
			and panel.kind == Placement.Kind.EDGE_WALL and panel.roof_id.is_empty() and not panel.interior_wall
			and grid.has_floor(tile) and grid.has_floor(far) and not grid.connected(tile, far),
			"The Asset Map displays %s as a standalone panel with a walkable tile on each side" % id)


func _check_smithy_gallery() -> void:
	var cover := _game.yard.placements.get(&"pergola") as Placement
	var clearance := cover != null and _row(SMITHY_TOOLS) != null \
		and _space_between_models([&"pergola"] + SMITHY_TOOLS)
	var center := Vector2i.ZERO
	if cover:
		center = cover.tile + cover.size / 2
	var roof := _scenery_models().get(cover.model_path) as Node3D if cover else null
	_check(clearance and GraphicsFixture.roof_matches(roof, false) and _game.world.grid.has_floor(center)
		and await _walk_to(center) and GraphicsFixture.roof_matches(roof, true) and not _game.ground.sheltered
		and await _walk_to(center + Vector2i(0, 2)) and GraphicsFixture.roof_matches(roof, false),
		"The smithy display keeps clear gaps and cuts away only beneath the pergola")


func _click_gallery_leaf(door: Door) -> bool:
	# Leave room for the approach after the click while keeping the leaf in view.
	if not await _walk_to(door.tile + 2 * door.facing):
		return false
	var leaf: MeshInstance3D
	for view: DoorView in _game.yard.find_children("*", "StaticBody3D", true, false).filter(
			func(node: Node) -> bool: return node is DoorView):
		if view.target == door:
			leaf = view.model.get_node_or_null("Leaf") as MeshInstance3D
			break
	if not leaf:
		return false
	await physics_frame
	var center := leaf.to_global(leaf.get_aabb().get_center())
	for height in [0.0, 0.3, 0.5]:
		var screen := _game.camera.unproject_position(center + Vector3.UP * height)
		var selection := _game._pick(screen)
		if selection != null and selection.primary == door and root.get_visible_rect().has_point(screen):
			Inputs.click(root, screen)
			return true
	return false


func _gallery_placements(wing: StringName) -> Array[Placement]:
	return _game.yard.definition.placements.filter(func(p: Placement) -> bool:
		return _game.yard.ground.coverage.at(p.tile) == wing)


func _check_gallery_inventory(wing: StringName, folders: Array) -> void:
	var exports := {}
	for p: Placement in _gallery_placements(wing):
		if not p.model_path.is_empty():
			exports[p.model_path] = true
		elif p.kind == Placement.Kind.CHEST:
			exports[_game.yard._model_path(p)] = true
	# Count child instances of a composed exhibit only when present in the live gallery.
	for model: Node3D in _game.yard.find_children("*", "Node3D", true, false):
		if model.scene_file_path.get_extension() != "tscn" or not exports.has(model.scene_file_path):
			continue
		for child: Node in model.find_children("*", "Node", true, false):
			if not child.scene_file_path.is_empty():
				exports[child.scene_file_path] = true
			# An inherited scene can add a light directly to its source GLB.
			if child is MeshInstance3D and child.mesh:
				var source: String = child.mesh.resource_path.get_slice("::", 0)
				if source.get_extension() == "glb":
					exports[source] = true
	var terrain := {}
	for map_id in [ASHWICK, GALLERY, CELLAR] + THEMED_PREVIEWS:
		for region in Catalog.definition_for(map_id).regions:
			terrain[region.terrain_path] = true
			for surface in region.surfaces:
				terrain[surface.terrain_path] = true
	var missing := PackedStringArray()
	for folder: String in folders:
		var directory := "res://game/world".path_join(folder)
		for file in DirAccess.get_files_at(directory):
			var path: String = directory.path_join(file)
			if file.get_extension() == "glb" and not terrain.has(path) and not exports.has(path):
				missing.append(file)
	_check(missing.is_empty(), "The %s region includes all reusable models in %s (missing models %s)"
		% [wing, ", ".join(folders), ", ".join(missing)])
	_check(exports.keys().all(func(path: String) -> bool:
		return not terrain.has(path) and not path.begins_with("res://tests/")),
		"No terrain or historical test fixtures appear as exhibits")


func _check_gallery_flames() -> void:
	for filename: String in ["hearth.glb", "altar.glb", "forge.glb", "table_small.glb", "table.glb", "table_long.glb"]:
		var model: Node3D
		for candidate: Node3D in _game.yard.find_children("*", "Node3D", true, false):
			if candidate.scene_file_path.get_file() == filename:
				model = candidate
				break
		if not _check(model != null, "Load %s into the gallery" % filename):
			continue
		var lights := model.find_children("*", "OmniLight3D", true, false)
		var mesh: MeshInstance3D
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var flame: Variant = part.get_instance_shader_parameter(&"flame")
			if flame is Vector3 and flame.y > 0.0:
				mesh = part
				break
		var expects_light := filename != "forge.glb"
		if not _check(mesh != null and expects_light != lights.is_empty(),
			"%s has an animated flame surface and the expected light count" % filename):
			continue
		if expects_light and filename != "hearth.glb":
			var flame_count := 6 if filename == "altar.glb" else 1
			_check(_has_candle_geometry(mesh.mesh as ArrayMesh, flame_count),
				"%s has %d separately tagged candle flames and untagged solid geometry" % [filename, flame_count])
		var light := lights.front() as OmniLight3D if expects_light else null
		var before: Vector3 = mesh.get_instance_shader_parameter(&"flame")
		var energy := light.light_energy if light else 0.0
		for i in 12:
			await process_frame
		var during: Vector3 = mesh.get_instance_shader_parameter(&"flame")
		var changed_energy := light.light_energy if light else 0.0
		_check(during.x > before.x
			and (not light or (changed_energy > 0.0 and not is_equal_approx(changed_energy, energy))),
			"The %s flame advances with its light when present" % filename)
		paused = true
		for i in 12:
			await process_frame
		_check(during == mesh.get_instance_shader_parameter(&"flame")
			and (not light or changed_energy == light.light_energy),
			"The %s flame and any light stop changing during pause" % filename)
		paused = false
		await process_frame
		await process_frame
		var resumed: Vector3 = mesh.get_instance_shader_parameter(&"flame")
		_check(resumed.x > during.x, "The %s flame resumes after unpausing" % filename)


func _has_candle_geometry(mesh: ArrayMesh, flame_count: int) -> bool:
	if not mesh:
		return false
	var phases := {}
	var has_body := false
	for surface in mesh.get_surface_count():
		var data := MeshDataTool.new()
		if data.create_from_surface(mesh, surface) != OK:
			return false
		for face in data.get_face_count():
			var a := data.get_vertex_uv2(data.get_face_vertex(face, 0)).y
			var b := data.get_vertex_uv2(data.get_face_vertex(face, 1)).y
			var c := data.get_vertex_uv2(data.get_face_vertex(face, 2)).y
			if a <= 0.0 and b <= 0.0 and c <= 0.0:
				has_body = true
			elif a > 0.0 and a == b and a == c:
				# The shader uses one positive phase for each flame and untagged vertices for the wax.
				if not data.get_face_normal(face).is_zero_approx():
					phases[a] = true
			else:
				return false
	return has_body and phases.size() == flame_count


func _scenery_models() -> Dictionary[String, Node3D]:
	# Scenery is parented directly to its terrain region. Ignore the child
	# ash instance in the composed variant when looking up the original ash.
	var models: Dictionary[String, Node3D] = {}
	for region: Node3D in _game.ground.regions.values():
		for child in region.get_children():
			if child is Node3D and not child.scene_file_path.is_empty():
				models[child.scene_file_path] = child
	return models


func _check_ash_with_rope(id: StringName, tile: Vector2i) -> void:
	var placement := _game.yard.placements.get(id) as Placement
	var related := _game.yard.definition.placements.filter(func(p: Placement) -> bool:
		return p.model_path in [ROPE_ASH, ROPE_MODEL])
	_check(placement and related.size() == 1 and placement.model_path == ROPE_ASH
		and placement.kind == Placement.Kind.SCENERY and placement.facing == Placement.Facing.NORTH
		and placement.footprint() == Rect2i(tile, Vector2i.ONE) and not _game.world.grid.has_floor(tile),
		"%s has a single north-facing tree and rope placement with one blocked tile" % id)
	var model := _scenery_models().get(ROPE_ASH) as Node3D
	var ash := model.get_node_or_null("Ash") as Node3D if model else null
	var rope := model.get_node_or_null("HangmansRope") as Node3D if model else null
	var center := model.global_position if model else Vector3.ZERO
	if _check(model and model.get_class() == "Node3D" and model.get_child_count() == 2
		and Vector2(center.x, center.z).is_equal_approx(Vector2(tile))
		and ash and ash.scene_file_path == ASH_MODEL
		and rope and rope.scene_file_path == ROPE_MODEL and model.global_basis.z.is_equal_approx(Vector3.FORWARD)
		and model.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"%s displays separate tree and rope model instances without extra collision" % id):
		await _check_rope_sway(rope, id)


func _check_rope_sway(rope: Node3D, id: StringName) -> void:
	var player := rope.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not _check(player and player.is_playing(), "%s starts its rope animation automatically" % id):
		return
	var clip := player.get_animation(player.current_animation)
	var initial_time := player.current_animation_position
	for frame in 8:
		await process_frame
	if not _check(clip and clip.loop_mode != Animation.LOOP_NONE
			and not is_equal_approx(player.current_animation_position, initial_time),
			"%s advances a looping rope animation" % id) or id != &"church_ash":
		return

	var hanging := rope.get_node_or_null("HangingLoop") as MeshInstance3D
	var support := rope.get_node_or_null("HangmansRope") as MeshInstance3D
	if not _check(hanging and support, "The rope has separate hanging and supported geometry"):
		return
	# Both placements share this mesh and clip. Measure the sway once across the cycle.
	var before_seek := player.current_animation_position
	player.seek(0.0, true)
	var support_transform := support.global_transform
	var pivot := hanging.global_position
	var bounds := hanging.get_aabb()
	var tip := bounds.get_center()
	tip.y = bounds.position.y
	var reference := hanging.to_global(tip)
	var excursion := 0.0
	var fixed := true
	for sample in range(1, 12):
		player.seek(clip.length * sample / 12.0, true)
		var offset := hanging.to_global(tip) - reference
		excursion = maxf(excursion, Vector2(offset.x, offset.z).length())
		fixed = fixed and support.global_transform.is_equal_approx(support_transform) \
			and hanging.global_position.is_equal_approx(pivot)
	_check(fixed and excursion > 0.01 and excursion < bounds.size.y * 0.2,
		"The hanging loop sways slightly while its pivot and attachment stay fixed")
	player.seek(clip.length * 0.99, true)
	player.advance(clip.length * 0.02)
	_check(player.is_playing() and player.current_animation_position < clip.length,
		"The rope keeps playing through the end of its cycle")
	player.seek(before_seek, true)

	Inputs.click(root, _game.hud.gear.get_global_rect().get_center())
	await process_frame
	var paused_time := player.current_animation_position
	var paused_pose := hanging.transform
	for frame in 8:
		await process_frame
	_check(paused and _game.hud.panel.visible and is_equal_approx(player.current_animation_position, paused_time)
		and hanging.transform.is_equal_approx(paused_pose), "Opening Settings freezes the rope")
	_tap_key(KEY_ESCAPE)
	for frame in 8:
		await process_frame
	_check(not paused and not is_equal_approx(player.current_animation_position, paused_time)
		and not hanging.transform.is_equal_approx(paused_pose), "Closing Settings resumes the rope's sway")


func _space_between_models(ids: Array) -> bool:
	var models := _scenery_models()
	var right := -INF
	for id in ids:
		var placement := _game.yard.placements.get(id) as Placement
		var model := models.get(placement.model_path) as Node3D if placement else null
		if not model:
			return false
		var low := INF
		var high := -INF
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var bounds := mesh.global_transform * mesh.get_aabb()
			low = minf(low, bounds.position.x)
			high = maxf(high, bounds.end.x)
		if low == INF or low - right < 1.99:
			return false
		right = high
	return true


func _row(ids: Array, compare_centres := false) -> Placement:
	var previous: Placement
	for id in ids:
		var placement := _game.yard.placements.get(id) as Placement
		if not placement:
			return null
		if previous:
			var row_distance := float(placement.tile.y - previous.tile.y)
			if compare_centres:
				row_distance += (placement.size.y - previous.size.y) * 0.5
			if not is_zero_approx(row_distance) or placement.tile.x - previous.footprint().end.x < 2:
				return null
		previous = placement
	return previous


func _dedicated_row(ids: Array, companions: Array = [], compare_centres := false) -> bool:
	var row := _row(ids, compare_centres)
	if not row:
		return false
	var row_z := row.footprint().get_center().y if compare_centres else row.tile.y
	for placement: Placement in _gallery_placements(_game.yard.ground.coverage.at(row.tile)):
		if placement.id in ids or placement.id in companions:
			continue
		var footprint := placement.footprint().grow(2)
		if footprint.position.y <= row_z and row_z < footprint.end.y:
			return false
	return true


func _tap_key(keycode: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.pressed = pressed
		root.push_input(key)


func _select_map(id: StringName) -> bool:
	_tap_key(KEY_M)
	await process_frame
	var menu := _game.hud.map_menu
	if not menu.visible or menu._buttons.size() != MAP_CHOICES.size() or not menu._buttons.has_all(MAP_CHOICES) \
			or menu._row_buttons.size() != THEMED_PREVIEWS.size() or not menu._row_buttons.has_all(THEMED_PREVIEWS):
		return false
	var choice := menu._buttons[id] as Button
	menu._scroll.ensure_control_visible(choice)
	await process_frame
	Inputs.click(root, choice.get_global_rect().get_center())
	await process_frame
	return not menu.visible and not paused


func _check_basement() -> void:
	if not _check(await _select_map(BASEMENT) and _playing(BASEMENT),
			"Reach the standalone church basement from Maps"):
		return
	var shelves := [&"shelf_archive", &"catalogues", &"west_stack", &"stacks", &"shelf_stripped",
		&"shelf_wet", &"shelf_provisions", &"east_provisions"]
	_check(shelves.all(func(id: StringName) -> bool:
		var shelf := _game.yard.placements.get(id) as Placement
		return shelf != null and shelf.offset.dot(Vector2(Placement.DIRECTIONS[shelf.facing])) < -0.25),
		"The assembled basement backs all eight shelves toward their walls")
	var doors := [&"chantry", &"screen", &"stores"]
	var route := [Vector2i(-5, -3), Vector2i(5, -3), Vector2i(5, 3)]
	for i in doors.size():
		var door := _game.yard.targets_by_id.get(doors[i]) as Door
		_check(door and not door.is_open and await _walk_to(route[i]) and door.is_open,
			"Walk through the %s door in the fixed basement layout" % doors[i])
	_check(await _walk_to(_game.yard.spawn), "Return to the archive through the open arch")
	var path := _folder.path_join("undercroft.doe")
	var snapshot := _game.manager.snapshot()
	_check(_game.manager.write_snapshot(path).is_empty() and _game.manager.load_snapshot(path).is_empty()
		and _playing(BASEMENT) and _game.manager.snapshot() == snapshot
		and doors.all(func(id: StringName) -> bool: return _game.yard.targets_by_id[id].is_open),
		"Reload the archive and all three open doors without changing the saved layout")
	_check(await _select_map(ASHWICK) and _playing(ASHWICK), "Leave the basement preview through Maps")


func _check_crypt() -> void:
	if not _check(await _select_map(CRYPT) and _playing(CRYPT),
			"Reach the standalone abandoned crypt from Maps"):
		return
	var seepage := await _check_crypt_dressing("The abandoned crypt")
	_check(_game.world.grid.has_floor(Vector2i(8, 6)),
		"Removing the grasping slab leaves walkable ground at its former position")
	var doors := [&"vestry", &"floodgate", &"toll"]
	var route := [Vector2i(-8, 4), Vector2i(8, 4), _game.yard.spawn]
	for i in doors.size():
		if doors[i] == &"toll":
			_check(await _walk_to(Vector2i(8, -5)) and await _walk_to(Vector2i(0, -5)),
				"Go through the open arch in the flooded aisle and approach the Marian vigil")
		var door := _game.yard.targets_by_id.get(doors[i]) as Door
		_check(door and not door.is_open and await _walk_to(route[i]) and door.is_open,
			"Walk through the %s door in the fixed crypt layout" % doors[i])
	var path := _folder.path_join("abandoned_crypt.doe")
	var snapshot := _game.manager.snapshot()
	_check(_game.manager.write_snapshot(path).is_empty() and _game.manager.load_snapshot(path).is_empty()
		and _playing(CRYPT) and _game.manager.snapshot() == snapshot
		and doors.all(func(id: StringName) -> bool: return _game.yard.targets_by_id[id].is_open),
		"Reload the crypt and all three open doors without changing the saved layout")
	await process_frame
	_check(seepage != null and seepage.get_ref() == null,
		"Reloading the crypt releases the previous seepage animation")
	var reloaded_seepage := _scenery_models().get(CRYPT_SEEPAGE) as Node3D
	var player := reloaded_seepage.get_node_or_null("AnimationPlayer") as AnimationPlayer \
		if reloaded_seepage else null
	_check(player and player.is_playing(), "Reloading the crypt restarts its ambient seepage animation")
	seepage = weakref(player)
	_check(await _select_map(ASHWICK) and _playing(ASHWICK), "Leave the crypt preview through Maps")
	await process_frame
	_check(seepage != null and seepage.get_ref() == null, "Leaving the crypt frees its seepage animation")


func _check_cave() -> void:
	if not _check(await _select_map(CAVE) and _playing(CAVE),
			"Reach the standalone dirty cave from Maps"):
		return
	var grid := _game.world.grid
	_check(_game.yard.doors.is_empty() and not grid.has_floor(Vector2i(-4, 3))
		and not grid.has_floor(Vector2i(-4, 5)) and not grid.has_floor(Vector2i(-9, -4))
		and not grid.has_floor(Vector2i(-7, -4)), "Fixed iron bars block both sides of each gap without doors")
	_check(await _walk_to(Vector2i(-4, 4)) and await _walk_to(Vector2i(-8, 4)),
		"Walk through the broken bars into the camp")
	_check(await _walk_to(Vector2i(-8, -4)) and await _walk_to(Vector2i(-8, -7)),
		"Pass between the remaining iron bars into the crushed drift")
	_check(await _walk_to(Vector2i(-2, -7)) and await _walk_to(Vector2i(0, -6))
		and await _walk_to(Vector2i(0, -4)), "Leave the collapse through the timber arch and pass under the trestle")
	_check(await _walk_to(Vector2i(9, -3)) and await _walk_to(Vector2i(7, 5))
		and await _walk_to(_game.yard.spawn), "Reach both muddy crossings and return to the start")
	var path := _folder.path_join("dirty_cave.doe")
	var snapshot := _game.manager.snapshot()
	_check(_game.manager.write_snapshot(path).is_empty() and _game.manager.load_snapshot(path).is_empty()
		and _playing(CAVE) and _game.manager.snapshot() == snapshot
		and _game.yard.doors.is_empty(),
		"Reload the cave with the same layout and no door state")
	_check(await _select_map(ASHWICK) and _playing(ASHWICK), "Leave the cave preview through Maps")


func _check_cellar() -> void:
	if not _playing(ASHWICK):
		return
	var manager := _game.manager
	var stairs := CellarFixture.reveal(_game)
	if not _check(stairs != null and await _walk_to(_game.yard.spawn) and _game.actor.interact(stairs, &"Enter"),
			"Reveal the stairs with the lever, then request cellar entry from the square"):
		return
	var departures: Array[StringName] = []
	manager.map_changed.connect(func() -> void: departures.append(_game.yard.definition.map_id))
	_advance(12)
	var before := _game.yard
	var redirected := _game.actor.move_to(Vector2i(-2, 1))
	await _settle()
	_check(redirected and _game.walk.tile == Vector2i(-2, 1) and _game.yard == before
		and departures.is_empty(), "A new walk cancels the queued cellar approach")
	if not _check(await _use_passage(stairs, CELLAR) and departures == [CELLAR]
		and _game.yard.surface.instance_id == CELLAR_LINK and _game.walk.tile == _game.yard.spawn,
		"Retry enters the cellar once at its assigned landing"):
		return
	_check(LightFixture.local_lights(_game, _game.yard, 1, 2),
		"The cellar has one ladder light and two shelf lanterns")
	var chest := _game.yard.targets_by_id.get(&"stores_chest") as Chest
	if not _check(chest != null and _game.actor.interact(chest, &"Open"), "Approach the cellar storage chest"):
		return
	await _settle()
	var bag := _game.items.bag
	var original_bag := bag.snapshot()
	if not _check(_game.items.container == chest and chest.contents.used() == 2
		and chest.contents.item_at(0) == &"coins" and chest.contents.quantity_at(0) == 3
		and chest.contents.item_at(1) == &"rope" and chest.contents.quantity_at(1) == 1,
		"A fresh cellar chest contains three coins and one rope"):
		return
	if not _check(_game.items.take_all() == 4 and chest.contents.used() == 0,
		"Take All moves the complete starting stock out of the cellar chest"):
		return
	var empty_path := _folder.path_join("cellar-empty.doe")
	var empty_snapshot := manager.snapshot()
	if not _check(manager.write_snapshot(empty_path).is_empty(), "Save the emptied cellar chest"):
		return
	# Reset the isolated bag to exercise the exact deposit from the existing round trip.
	if not _check(bag.restore(original_bag), "Reset the bag for the deposit scenario"):
		return
	if not _check(_game.items.container == chest and bag.add(&"coins", 11) == 11
		and _game.items.transfer(bag, 0, chest.contents, 0) == 11,
		"Store one stack using the cellar's live inventory"):
		return
	var exit := _game.yard.targets_by_id.get(&"stairs") as Passage
	var snapshot := manager.snapshot()
	var path := _folder.path_join("cellar.doe")
	if not _check(manager.write_snapshot(path).is_empty() and snapshot.return_point == [ASHWICK, &"cellar_return"],
		"Saving in the cellar records its Ashwick return entrance"):
		return
	var cellar_contact := _contact_stamp()
	var surface_contacts: Array[Dictionary] = []
	var capture_contacts := func() -> void: surface_contacts.append(_contact_stamp())
	manager.map_changed.connect(capture_contacts, CONNECT_ONE_SHOT)
	var left := await _use_passage(exit, ASHWICK)
	_check(left and _game.walk.tile == _game.yard.entrances[&"cellar_return"]
		and departures == [CELLAR, ASHWICK], "The cellar's Exit returns once to the cottage")
	_check(left and surface_contacts.size() == 1 and not surface_contacts[0].is_empty()
		and not cellar_contact.is_empty() and surface_contacts[0] != cellar_contact,
		"Ashwick's first frame after the cellar already has its own furniture contact mask")
	if not _check(manager.load_snapshot(path, true).is_empty() and _playing(ASHWICK),
			"Checking the cellar save leaves the running village alone"):
		return
	var restored := manager.load_snapshot(path).is_empty()
	var reloaded := _game.yard.targets_by_id.get(&"stores_chest") as Chest
	_check(restored and _playing(CELLAR) and manager.snapshot() == snapshot
		and reloaded != null and reloaded.contents.quantity_at(0) == 11 and bag.used() == 0
		and not _game.items.container, "Restoring reconstructs the same cellar and stack exactly once")
	manager.map_changed.connect(capture_contacts, CONNECT_ONE_SHOT)
	_check(await _use_passage(_game.yard.targets_by_id.get(&"stairs") as Passage, ASHWICK)
		and _game.walk.tile == _game.yard.entrances[&"cellar_return"],
		"A restored cellar still has a functioning Exit")
	_check(surface_contacts.size() == 2 and not surface_contacts[0].is_empty()
		and surface_contacts[0] == surface_contacts[1],
		"Returning after a reload immediately restores the same surface mask and bounds")
	var empty_restored := manager.load_snapshot(empty_path).is_empty()
	var empty_chest := _game.yard.targets_by_id.get(&"stores_chest") as Chest
	_check(empty_restored and _playing(CELLAR) and manager.snapshot() == empty_snapshot
		and empty_chest != null and empty_chest.contents.used() == 0
		and bag.quantity_at(0) == 3 and bag.item_at(1) == &"rope" and bag.quantity_at(1) == 1,
		"Restoring an emptied cellar chest keeps its exact stock in the bag without duplicating it")


func _contact_stamp() -> Dictionary:
	var texture := _game.grid.get_shader_parameter(&"contact_mask") as ImageTexture
	if not texture:
		return {}
	var mask := texture.get_image()
	if not mask or mask.is_empty():
		return {}
	var pixels := mask.get_data()
	if pixels.count(0) == pixels.size() or float(_game.grid.get_shader_parameter(&"contact_strength")) <= 0.0:
		return {}
	return {"bounds": _game.grid.get_shader_parameter(&"contact_bounds"),
		"size": mask.get_size(), "pixels": pixels}


func _check_legacy_saves() -> void:
	var profile := _folder.path_join("checkpoint-0000000000000001.save")
	var ashwick_change := [ASHWICK, &""]
	var retired_yard := [&"test_yard", &""]
	var data: Dictionary = {
		"version": 3,
		"location": [&"watch_vault", &"west_vault", &"ground", Vector2i(0, 3)],
		"return_point": [&"test_yard", &"west_return"],
		"bag": [[&"coins", 37]],
		"changes": {
			ashwick_change: {&"chapel_entry": {
				"kind": Placement.Kind.STONE_DOOR, "removed": false, "locked": false,
				"is_open": true, "slots": []}},
			retired_yard: {[&"ground", Vector2i(0, 1)]: [[&"coins", 4]]},
		},
	}
	data.bag.resize(ItemSession.STARTER_SLOTS)
	if not _check(Snapshot.write_new(profile, data).is_empty(), "Write an isolated checkpoint from the retired vault"):
		return
	var saved_bytes := FileAccess.get_file_as_bytes(profile)
	_mount()
	if not _check(_playing(ASHWICK) and _game.walk.tile == _game.yard.spawn
		and _game.manager.relocated_on_load and _game.items.bag.quantity_at(0) == 37,
		"Startup migrates a retired vault checkpoint to the square with its inventory"):
		await _unmount()
		return
	var manager := _game.manager
	var migrated := manager.snapshot()
	_check(migrated.return_point.is_empty() and migrated.changes.keys() == [ashwick_change]
		and migrated.changes[ashwick_change] == data.changes[ashwick_change]
		and saved_bytes == FileAccess.get_file_as_bytes(profile),
		"Migration keeps Ashwick door state and original file while discarding retired map state")
	var published := true
	for generation in 3:
		published = published and _game.saves.commit(manager).is_empty()
	_check(published and FileAccess.file_exists(profile + ".keep")
		and saved_bytes == FileAccess.get_file_as_bytes(profile),
		"Three newer saves preserve the byte-identical retired checkpoint")

	var blocked := data.duplicate(true)
	var old_tile := Vector2i(0, -19)
	var reserved_tile := Vector2i(0, -20)
	blocked.location = [ASHWICK, &"old_commons", &"ground", old_tile]
	blocked.return_point = []
	blocked.changes[ashwick_change][[&"ground", old_tile]] = [[&"coins", 9]]
	blocked.changes[ashwick_change][[&"ground", reserved_tile]] = [[&"rope", 1]]
	var original := blocked.duplicate(true)
	var restored := manager.restore(blocked).is_empty()
	var result := manager.snapshot()
	var records: Dictionary = result.changes.get(ashwick_change, {})
	var coin_stacks := records.keys().filter(func(address: Variant) -> bool:
		return address is Array and records[address] == [[&"coins", 9]])
	_check(restored and blocked == original and _game.walk.tile == _game.yard.spawn
		and _game.manager.relocated_on_load, "A new church wall displaces the older actor to the square")
	_check(coin_stacks.size() == 1 and coin_stacks[0][1] != old_tile and
		_game.world.grid.has_floor(coin_stacks[0][1]) and
		records.get([&"ground", reserved_tile]) == [[&"rope", 1]],
		"An old drop under the church wall moves once while an unobstructed drop stays")

	var available := data.duplicate(true)
	available.location = [ASHWICK, &"old_commons", &"ground", Vector2i(-2, 1)]
	available.return_point = []
	_check(manager.restore(available).is_empty() and _game.walk.tile == Vector2i(-2, 1)
		and not manager.relocated_on_load, "A valid old location in Ashwick stays in place")
	var v1 := data.duplicate(true)
	v1.version = 1
	v1.location = [&"test_yard", &"older_yard", &"bridge", Vector2i(58, 9)]
	v1.erase("return_point")
	_check(manager.restore(v1).is_empty() and _game.walk.tile == _game.yard.spawn
		and _game.items.bag.quantity_at(0) == 37,
		"A version 1 bridge checkpoint can resume in Ashwick's square")
	var v2 := data.duplicate(true)
	v2.version = 2
	v2.location = [&"toll_fork", &"older_fork", &"ground", Vector2i(1, 2)]
	v2.return_point = []
	_check(manager.restore(v2).is_empty() and _game.walk.tile == _game.yard.spawn
		and _game.items.bag.quantity_at(0) == 37,
		"A version 2 Toll Fork checkpoint can resume in Ashwick's square")
	var before := manager.snapshot()
	var invalid := data.duplicate(true)
	invalid.return_point = [&"test_yard", &"east_return"]
	_check(not manager.restore(invalid).is_empty() and manager.snapshot() == before,
		"A mismatched retired dungeon return does not replace the live session")
	invalid = available.duplicate(true)
	invalid.location[0] = &"unknown"
	_check(not manager.restore(invalid).is_empty() and manager.snapshot() == before,
		"An unrecognized legacy destination is rejected")
	invalid = data.duplicate(true)
	invalid.version = Snapshot.VERSION
	invalid.stats = before.stats
	invalid.stash = before.stash
	invalid.run_id = before.run_id
	invalid.routes = before.routes
	invalid.pools = before.pools
	invalid.combat = before.combat
	_check(not manager.restore(invalid).is_empty() and manager.snapshot() == before,
		"An obsolete destination in a new checkpoint does not invoke legacy migration")
	_check_first_expansion_checkpoints(data.bag)
	for version in [6, 7, 8, 9, 10, 11, 12]:
		_check_layout_checkpoints(data.bag, version)
	await _unmount()
	await _check_folder_warning(data)
	await _check_same_map_notice(data.bag)
	await _check_gallery_checkpoints(data.bag)
	await _check_gallery_checkpoints(data.bag, 5, ROPE_ASH_SAMPLE)
	await _check_gallery_checkpoints(data.bag, 6, Vector2i(-3, -24))


func _check_first_expansion_checkpoints(bag: Array) -> void:
	var gallery_key := [GALLERY, &""]
	var edge_open := {"kind": Placement.Kind.EDGE_DOOR, "removed": false,
		"locked": false, "is_open": true, "slots": []}
	var stone_open := edge_open.duplicate()
	stone_open.kind = Placement.Kind.STONE_DOOR
	var old_gallery := {
		"version": 4,
		"location": [GALLERY, &"first_gallery", &"ground", Vector2i.ZERO],
		"return_point": [],
		"bag": bag.duplicate(true),
		"changes": {gallery_key: {&"house_door": edge_open.duplicate(),
			&"door": stone_open, &"cottage_door": edge_open.duplicate()}},
	}
	var manager := _game.manager
	var source := old_gallery.duplicate(true)
	var restored := manager.restore(old_gallery).is_empty()
	var moved := manager.snapshot()
	var records: Dictionary = moved.changes.get(gallery_key, {})
	_check(restored and _playing(GALLERY) and moved.location == source.location
		and moved.bag == bag and moved.return_point.is_empty() and old_gallery == source
		and records == {&"cottage_door": edge_open},
		"A version 4 gallery keeps its surviving door state when the outer doors are retired")
	var invalid := old_gallery.duplicate(true)
	invalid.changes[gallery_key][&"unknown_gallery_door"] = edge_open.duplicate()
	_check(not manager.restore(invalid).is_empty() and manager.snapshot() == moved,
		"Version 4 gallery migration still rejects an unrelated unknown door record")

	var latest := old_gallery.duplicate(true)
	latest.version = Snapshot.VERSION
	latest.stats = moved.stats
	latest.stash = moved.stash
	latest.run_id = moved.run_id
	latest.routes = moved.routes
	latest.pools = moved.pools
	latest.combat = moved.combat
	_check(not manager.restore(latest).is_empty() and manager.snapshot() == moved,
		"The retired door records are rejected when presented as a current checkpoint")
	_check(moved.version == Snapshot.VERSION and manager.restore(moved).is_empty() and manager.snapshot() == moved,
		"The migrated gallery saves and reloads in the current version without replaying migration")
	var blocked_gallery := old_gallery.duplicate(true)
	blocked_gallery.location[3] = Vector2i(-6, 3)
	_check(manager.restore(blocked_gallery).is_empty() and _playing(GALLERY)
		and _game.walk.tile == _game.yard.spawn and manager.relocated_on_load,
		"A version 4 gallery player covered by the new small table moves to the entrance")

	var old_tile := Vector2i(-19, 4)
	var village_key := [ASHWICK, &""]
	var old_village := old_gallery.duplicate(true)
	old_village.location = [ASHWICK, &"first_village", &"ground", old_tile]
	old_village.changes = {village_key: {[&"ground", old_tile]: [[&"coins", 19]]}}
	var returned := manager.restore(old_village).is_empty()
	var now := manager.snapshot()
	_check(returned and _playing(ASHWICK) and _game.walk.tile == _game.yard.spawn
		and now.bag == bag and manager.relocated_on_load,
		"A version 4 player covered by new woodland resumes with their inventory in the square")
	var ground_changes: Dictionary = now.changes.get(village_key, {})
	var coin_stacks := ground_changes.keys().filter(func(address: Variant) -> bool:
		return address is Array and ground_changes[address] == [[&"coins", 19]])
	_check(coin_stacks.size() == 1 and coin_stacks[0][1] != old_tile
		and _game.world.grid.has_floor(coin_stacks[0][1]),
		"A version 4 drop covered by new woodland moves intact to a walkable tile")
	var current := old_village.duplicate(true)
	current.version = Snapshot.VERSION
	current.stats = now.stats
	current.stash = now.stash
	current.run_id = now.run_id
	current.routes = now.routes
	current.pools = now.pools
	current.combat = now.combat
	_check(not manager.restore(current).is_empty() and manager.snapshot() == now,
		"A blocked current checkpoint is rejected without migrating or replacing the live session")


func _check_layout_checkpoints(bag: Array, version: int) -> void:
	# Each changed tile was open in the given version. The controls were already blocked.
	var cases := [
		[ASHWICK, Vector2i(11, 2), 1, Vector2i(12, 2), "Ashwick forge"],
		[GALLERY, Vector2i(25, 20), 1, Vector2i(-6, 3), "Asset Map forge"],
		[ASHWICK, Vector2i(-14, 8), 1, Vector2i(-11, 16), "rotated byre"],
		[ASHWICK, Vector2i(13, 17), 1, Vector2i(14, 8), "spinney bedroom table"],
		[ASHWICK, Vector2i(-13, -10), 4, Vector2i(-14, -11), "churchyard grave"],
		[GALLERY, Vector2i(11, 8), 4, Vector2i(-6, 3), "Asset Map grave"],
	]
	if version == 8:
		cases = [
			[ASHWICK, Vector2i(6, 4), 1, Vector2i(11, 2), "Ashwick cart"],
			[GALLERY, Vector2i(-15, 20), 1, Vector2i(25, 20), "Asset Map cart"],
		]
	elif version == 9:
		cases = [
			[GALLERY, Vector2i(-21, 20), 1, Vector2i(-15, 20), "Asset Map shrine"],
			[GALLERY, Vector2i(22, -24), 1, Vector2i(-15, 20), "Asset Map proving tree"],
			[GALLERY, Vector2i(-2, -7), 1, Vector2i(-15, 20), "Asset Map allied row"],
		]
	elif version == 10:
		cases = [
			[GALLERY, Vector2i(-10, -11), 1, Vector2i(-21, 20), "Asset Map enemy row"],
		]
	elif version == 11:
		cases = [
			[GALLERY, Vector2i(-2, -7), 1, Vector2i(-21, 20), "Asset Map allied row"],
			[GALLERY, Vector2i(-10, -11), 1, Vector2i(-21, 20), "Asset Map enemy row"],
			[GALLERY, Vector2i(-6, -19), 1, Vector2i(-21, 20), "Asset Map bush row"],
			[GALLERY, ROPE_ASH_SAMPLE, 1, Vector2i(-21, 20), "Asset Map tree row"],
		]
	elif version == 12:
		cases = [
			[GALLERY, Vector2i(-18, -11), 1, Vector2i(-10, -11), "Asset Map unarmed skeleton"],
			[GALLERY, Vector2i(-14, -11), 1, Vector2i(-10, -11), "Asset Map skeleton priest"],
			[GALLERY, Vector2i(18, -11), 1, Vector2i(14, -11), "Asset Map relocated crawler"],
		]
	var manager := _game.manager
	for scenario: Array in cases:
		var map: StringName = scenario[0]
		var tile: Vector2i = scenario[1]
		var nearest_distance: int = scenario[2]
		var already_blocked: Vector2i = scenario[3]
		var label: String = scenario[4]
		var scope := [map, &""]
		var old := {
			"version": version,
			"location": [map, &"before_layout_update", &"ground", tile],
			"return_point": [],
			"bag": bag.duplicate(true),
			"changes": {scope: {[&"ground", tile]: [[&"coins", 23]]}},
		}
		var original := old.duplicate(true)
		var loaded := manager.restore(old).is_empty()
		var current := manager.snapshot()
		if not _check(loaded and _playing(map) and _game.walk.tile == _game.yard.spawn
			and manager.relocated_on_load and current.version == Snapshot.VERSION
			and current.bag == bag and old == original,
			"A version %d player covered by the %s resumes at the entrance with their bag" % [version, label]):
			continue
		var drops: Dictionary = current.changes.get(scope, {})
		var keys := drops.keys()
		_check(keys.size() == 1 and keys[0] is Array and keys[0][1].distance_squared_to(tile) == nearest_distance
			and _game.world.grid.has_floor(keys[0][1]) and drops[keys[0]] == [[&"coins", 23]],
			"A version %d drop covered by the %s moves once to a nearest open tile" % [version, label])
		_check(manager.restore(current).is_empty() and manager.snapshot() == current
			and not manager.relocated_on_load,
			"The player and drop displaced by the %s can reload without replaying migration" % label)

		var stale_position := old.duplicate(true)
		stale_position.version = Snapshot.VERSION
		stale_position.stats = current.stats
		stale_position.stash = current.stash
		stale_position.run_id = current.run_id
		stale_position.routes = current.routes
		stale_position.pools = current.pools
		stale_position.combat = current.combat
		stale_position.changes = {}
		_check(not manager.restore(stale_position).is_empty() and manager.snapshot() == current,
			"A current save rejects a player on the blocked %s tile without replacing the live session" % label)
		var stale_drop := old.duplicate(true)
		stale_drop.version = Snapshot.VERSION
		stale_drop.stats = current.stats
		stale_drop.stash = current.stash
		stale_drop.run_id = current.run_id
		stale_drop.routes = current.routes
		stale_drop.pools = current.pools
		stale_drop.combat = current.combat
		stale_drop.location[3] = _game.yard.spawn
		_check(not manager.restore(stale_drop).is_empty() and manager.snapshot() == current,
			"A current save rejects a drop on the blocked %s tile without replacing the live session" % label)

		var previously_invalid := old.duplicate(true)
		previously_invalid.location[3] = already_blocked
		previously_invalid.changes = {}
		_check(not manager.restore(previously_invalid).is_empty() and manager.snapshot() == current,
			"Version %d still rejects players at already blocked locations during the %s check" % [version, label])
		var invalid_drop := old.duplicate(true)
		invalid_drop.location[3] = _game.yard.spawn
		invalid_drop.changes = {scope: {[&"ground", already_blocked]: [[&"coins", 23]]}}
		_check(not manager.restore(invalid_drop).is_empty() and manager.snapshot() == current,
			"Version %d still rejects drops at already blocked locations during the %s check" % [version, label])


func _check_folder_warning(data: Dictionary) -> void:
	var original := _folder.path_join("original")
	var pointer := original + ".location"
	var checkpoint := original.path_join("checkpoint-0000000000000001.save")
	if not _check(DirAccess.make_dir_absolute(original) == OK
		and DirAccess.make_dir_absolute(pointer) == OK and Snapshot.write_new(checkpoint, data).is_empty(),
		"Isolate a legacy original save with an unreadable folder reference"):
		return
	_mount(original)
	await process_frame
	if _check(_game.phase == Game.Phase.LOAD_FAILED and _game.hud.use_original_folder.is_visible_in_tree(),
			"The unreadable folder reference offers the original folder"):
		_game.hud.use_original_folder.pressed.emit()
		_check(_game.phase == Game.Phase.CONFIRM_ORIGINAL, "Confirm switching to the old original save")
		_game.hud.save_secondary.pressed.emit()
		_check(_game.phase == Game.Phase.LOADED and paused and _game.hud.save_secondary.text == "Return to game",
			"The original load reports the folder warning while the game stays paused")
		_game.hud.save_secondary.pressed.emit()
		_check(_playing(ASHWICK) and not paused and _game._notice.contains("Ashwick"),
			"Returning from the folder warning still shows the Ashwick relocation notice")
	await _unmount()
	DirAccess.remove_absolute(checkpoint)
	DirAccess.remove_absolute(pointer)
	DirAccess.remove_absolute(original)


func _check_same_map_notice(bag: Array) -> void:
	var directory := _folder.path_join("same-map")
	var file := directory.path_join("checkpoint-0000000000000001.save")
	if not _check(DirAccess.make_dir_absolute(directory) == OK, "Isolate older Ashwick checkpoints"):
		return
	for scenario in [[3, false], [3, true], [4, false]]:
		var version: int = scenario[0]
		var retired_items: bool = scenario[1]
		var old_tile := Vector2i(0, -19) if version == 3 else Vector2i(-19, 4)
		var changes := {}
		if retired_items:
			changes[[&"test_yard", &""]] = {[&"ground", Vector2i(0, 1)]: [[&"coins", 4]]}
		var data := {
			"version": version, "location": [ASHWICK, &"earlier_visit", &"ground", old_tile],
			"return_point": [], "bag": bag.duplicate(true), "changes": changes,
		}
		if not _check(Snapshot.write_new(file, data).is_empty(), "Create a version %d Ashwick checkpoint" % version):
			continue
		_mount(directory)
		var message := _game._notice.to_lower()
		_check(_playing(ASHWICK) and _game.walk.tile == _game.yard.spawn and _game.manager.blocked_on_load
			and message.contains("square") and message.contains("retired maps") == retired_items,
			"Version %d startup describes the move within Ashwick and acknowledges any retired possessions" % version)
		await _unmount()
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)


func _check_gallery_checkpoints(bag: Array, version := 5, exhibit_tile := Vector2i(12, 34)) -> void:
	var gallery_key := [GALLERY, &""]
	var drop_key := [&"ground", exhibit_tile]
	for carries_drop in [false, true]:
		var label := "drop" if carries_drop else "player"
		var directory := _folder.path_join("earlier-gallery-" + label)
		var record_path := directory.path_join("checkpoint-0000000000000001.save")
		var map := ASHWICK if carries_drop else GALLERY
		var position := Vector2i.ZERO if carries_drop else exhibit_tile
		var changes := {gallery_key: {drop_key: [[&"coins", 17]]}} if carries_drop else {}
		var data := {
			"version": version, "location": [map, &"earlier_visit", &"ground", position],
			"return_point": [], "bag": bag.duplicate(true), "changes": changes,
		}
		var saved := DirAccess.make_dir_absolute(directory) == OK and Snapshot.write_new(record_path, data).is_empty()
		if not _check(saved, "Write a version %d checkpoint with a %s on the later exhibit tile %s"
				% [version, label, exhibit_tile]):
			continue
		var original := FileAccess.get_file_as_bytes(record_path)
		var migrated: Dictionary
		for generation in 3:
			_mount(directory)
			if not _check(_playing(map), "Load the gallery %s checkpoint for resume %d" % [label, generation + 1]):
				await _unmount()
				break
			var current := _game.manager.snapshot()
			if generation == 0:
				var valid: bool = _game.walk.tile == _game.yard.spawn and current.bag == bag
				_check(valid and current.version == Snapshot.VERSION,
					"The older checkpoint resumes in the right map with its bag and upgrades format")
				if carries_drop:
					var records: Dictionary = current.changes.get(gallery_key, {})
					var keys := records.keys()
					_check(keys.size() == 1 and keys[0] is Array
						and keys[0][1].distance_squared_to(exhibit_tile) == 1
						and records[keys[0]] == [[&"coins", 17]],
						"The original gallery drop moves intact to a nearest adjacent open tile")
				else:
					_check(_game.manager.relocated_on_load and current.changes.is_empty(),
						"The blocked version %d player resumes at the gallery entrance" % version)
				migrated = current
				_check_strict_gallery_checkpoints(data, carries_drop)
			else:
				_check(current == migrated and not _game.manager.relocated_on_load,
					"The migrated gallery %s stays intact after save and reload %d" % [label, generation])
			if generation < 2:
				_check(_game.saves.commit(_game.manager).is_empty(),
					"Save the migrated gallery %s checkpoint generation %d" % [label, generation + 1])
			await _unmount()
		_check(FileAccess.file_exists(record_path + ".keep")
			and FileAccess.get_file_as_bytes(record_path) == original,
			"The original gallery %s checkpoint remains protected and byte-identical" % label)
		for filename in DirAccess.get_files_at(directory):
			DirAccess.remove_absolute(directory.path_join(filename))
		DirAccess.remove_absolute(directory)


func _check_strict_gallery_checkpoints(data: Dictionary, carries_drop: bool) -> void:
	var before := _game.manager.snapshot()
	var current := data.duplicate(true)
	current.version = Snapshot.VERSION
	current.stats = before.stats
	current.stash = before.stash
	current.run_id = before.run_id
	current.routes = before.routes
	current.pools = before.pools
	current.combat = before.combat
	_check(not _game.manager.restore(current).is_empty() and _game.manager.snapshot() == before,
		"A current save rejects the blocked exhibit position without changing the live session")
	var old_tile := Vector2i(-6, 3)
	var other := data.duplicate(true)
	if carries_drop:
		other.changes[[GALLERY, &""]] = {[&"ground", old_tile]: [[&"coins", 17]]}
	else:
		other.location[3] = old_tile
	_check(not _game.manager.restore(other).is_empty() and _game.manager.snapshot() == before,
		"Version %d still rejects unrelated blocked gallery positions" % data.version)


func _use_passage(stairs: Passage, destination: StringName) -> bool:
	if not stairs or not _game.actor.interact(stairs, stairs.action):
		return false
	for tick in 1800:
		_advance(1)
		if _game.yard.definition.map_id == destination:
			return true
		if tick % 8 == 0:
			OS.delay_usec(1000)
			await process_frame
	return false


func _settle() -> void:
	for tick in 1200:
		_advance(1)
		if tick % 16 == 0:
			await process_frame
		if tick >= 20 and not _game.walk.is_moving():
			_advance(16)
			return


func _advance(count: int) -> void:
	for tick in count:
		_game.manager.stream()
		_game.manager.advance(STEP)
		_game._place_player(_game.walk.position)


func _check(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
