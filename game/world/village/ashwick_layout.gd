@tool
extends "res://game/world/village/cottage_plan.gd"
## From the square, follow the main lane north to the church,
## the break in the western palings to the graves or the east fork up the hill.

const Woods := preload("res://game/world/village/ashwick_woods.gd")
const ASH_LEVER := preload("res://game/world/village/ash_lever.tres")


func _init() -> void:
	_place(&"square", Placement.Kind.ENTRANCE, 0, 0)
	var waypoint := _place(&"waypoint", Placement.Kind.WAYPOINT, -1, -1)
	waypoint.size = Vector2i(3, 3)
	waypoint.model_path = "res://game/world/village/waypoint.tscn"
	_place(&"village_well", Placement.Kind.SCENERY, -3, 10, SOUTH, "well")
	_place(&"personal_stash", Placement.Kind.STASH, -4, -6, SOUTH, "personal_stash").size = Vector2i(2, 1)
	_church()
	_churchyard()
	_cottage("cottage", Vector2i(-11, 1), EAST)
	_cottage("weaver", Vector2i(12, -1), WEST)
	_cottage("croft", Vector2i(14, -13), SOUTH).starts_locked = true
	_cottage("byre", Vector2i(-11, 14), EAST)
	_cottage("spinney", Vector2i(8, 14), NORTH)
	_smithy()
	_lanes()
	_planting()
	_name_scenery()


func _furnish(site: String) -> Placement:
	var hearth := super(site)
	if site == "cottage":
		hearth.light_observations = preload("res://game/world/village/cottage_hearth.tres")
		hearth.lever = ASH_LEVER
	return hearth


func _hatch() -> void:
	var steps := _place(ASH_LEVER.gate_id, Placement.Kind.STAIRS, 1, -2)
	steps.lever = ASH_LEVER
	steps.cover_path = KIT % "cellar_cover"
	_place(&"cellar_return", Placement.Kind.ENTRANCE, 1, -1)


func _church() -> void:
	_place(&"belfry", Placement.Kind.ROOF, -5, -19, SOUTH, "chapel_roof").size = Vector2i(11, 13)
	_place(&"chapel_sill", Placement.Kind.WALL, 0, -7)
	_place(&"chapel_entry", Placement.Kind.STONE_DOOR, 0, -7, SOUTH, "chapel_door")
	_prop("marian_shrine", 2, -6)
	var ash := _place(&"church_ash", Placement.Kind.SCENERY, 6, -4, NORTH)
	ash.model_path = "res://game/world/village/ash_with_rope.tscn"
	for x in [-5, 5]:
		var outside := WEST if x < 0 else EAST
		_wall(&"belfry", "chapel_wing", -5 if x < 0 else 4, -7, SOUTH, 2)
		_wall(&"belfry", "chapel_front", -3 if x < 0 else 1, -7, NORTH if x < 0 else SOUTH, 3)
		_wall(&"belfry", "quoin", x, -19, NORTH)
		_wall(&"belfry", "chapel_wall", x, -18, outside, 3)
		for z in [-14, -10]:
			_wall(&"belfry", "barred_wall" if z == -14 else "lancet_wall", x, z, outside, 3)
		for z in [-15, -11]:
			_wall(&"belfry", "buttress", x, z, outside)
	for x in [-4, -1, 2]:
		_wall(&"belfry", "chapel_wall" if x == -1 else "barred_wall", x, -19, NORTH, 3)
	_priest_quarters()
	_place(&"high_altar", Placement.Kind.ALTAR, -1, -15, SOUTH, "altar").size = Vector2i(3, 1)
	var book := _place(&"prayer_book", Placement.Kind.SCENERY, -4, -15)
	book.size = Vector2i(3, 1)
	book.model_path = "res://game/world/undercroft/reading_table.tscn"
	book.scenery_definition = preload("res://game/world/village/prayer_book.tres")
	book.key_discovery = preload("res://game/world/village/torn_binding.tres")
	var chest := _place(&"church_chest", Placement.Kind.CHEST, 2, -15)
	chest.name_override = "Church chest"
	chest.required_key = book.key_discovery.key_id
	chest.starts_locked = true
	chest.letter = "Father, the bell is gone.\nIt tolled under my feet.\n— The sexton"
	for z in [-13, -11, -9]:
		_prop("pew", -3, z, NORTH, 2)
		if z != -13:
			_prop("pew", 2, z, NORTH, 2)
	# Keep the hatch glow on the furnishings. The commons terrain already
	# receives eight omni lights, including the western cottage hatch.
	_place(&"church_steps", Placement.Kind.STAIRS, 3, -13, WEST).light_terrain = false
	_place(&"church_return", Placement.Kind.ENTRANCE, 2, -13)
	_prop("runner", 0, -12).kind = Placement.Kind.DECORATION


func _priest_quarters() -> void:
	# Keep the entire row behind the partition clear from the door to the bed.
	_wall(&"belfry", "chapel_partition", -4, -16, NORTH, 7).interior_wall = true
	_place(&"priest_door", Placement.Kind.EDGE_DOOR, 3, -16, NORTH, "bedroom_door")
	_wall(&"belfry", "chapel_partition_end", 4, -16, NORTH).interior_wall = true
	_bed("bed", -4, -18, EAST)
	var shelf := _place(&"priest_bookshelf", Placement.Kind.SCENERY, -1, -18)
	shelf.size = Vector2i(2, 1)
	shelf.model_path = "res://game/world/undercroft/shelf_archive.glb"
	_place(&"priest_table", Placement.Kind.CANDLE_TABLE, 2, -18, SOUTH, "table_small")
	_chair(1, -18, EAST)


func _churchyard() -> void:
	_place(&"graveyard", Placement.Kind.ENTRANCE, -11, -12, NORTH)
	practice_area = Rect2i(-20, -20, 14, 16)
	practice_hit = Encounter.Hit.new(&"practice_sword", Encounter.Hit.Action.MELEE)
	practice_hit.add_range(Encounter.Hit.Type.PHYSICAL, 9.0, 15.0)
	var zombie := Stats.Definition.new()
	zombie.id = &"graveyard_dead"
	zombie.name = "Zombie"
	zombie.description = "Wet earth clings to its fingers. A nearby grave is empty."
	zombie.armor = 2
	npcs[zombie.id] = zombie
	var post := _place(&"graveyard_zombie", Placement.Kind.PRACTICE_TARGET, -13, -13, EAST)
	post.npc_id = zombie.id
	post.model_path = "res://game/characters/zombie_fresh.glb"

	# Leave the southeast entrance wide. Broken palings on the north side
	# lead to the ash path behind the chancel.
	for x in [-19, -16, -10]:
		_prop("pale_fence", x, -20, SOUTH, 3)
	for z in [-19, -16, -10]:
		_prop("pale_fence", -20, z, EAST, 3)
	for x in [-19, -16]:
		_prop("pale_fence", x, -6, NORTH, 3)
	_prop("pale_fence", -8, -18, WEST, 3)
	_prop("pale_fence", -8, -12, WEST, 3)

	_grave("headstone_sunken", -17, -18)
	_grave("headstone_leaning", -14, -17)
	_grave("headstone", -10, -18)
	_grave("headstone_ivy", -18, -14, EAST)
	_grave("headstone", -15, -14)
	_grave("headstone_sunken", -10, -15, WEST)
	_grave("headstone_leaning", -13, -12)
	_prop("fresh_grave", -14, -11, SOUTH, 3, 3)
	_grave("headstone_ivy", -17, -11)
	_grave("headstone", -10, -11)
	_grave("headstone_sunken", -15, -9)
	_grave("headstone_leaning", -18, -8)
	_grave("headstone_ivy", -12, -8)
	_grave("headstone", -9, -8)


func _grave(model: String, x: int, z: int, facing: Placement.Facing = SOUTH) -> void:
	_prop(model, x, z, facing)
	if model in ["headstone_sunken", "headstone_ivy"]:
		var tuft := _prop("grass_dry", x, z, facing)
		tuft.kind = Placement.Kind.DECORATION
		tuft.offset = Vector2(Placement.DIRECTIONS[facing]) * 0.3


func _smithy() -> void:
	# The overhead slats leave the work floor open between the four posts.
	var cover := _prop("pergola", 10, 2, SOUTH, 5, 4)
	cover.kind = Placement.Kind.ROOF
	cover.open_air = true
	for x in [10, 14]:
		for z in [2, 5]:
			_prop("pergola_post", x, z)
	_prop("forge", 11, 2, SOUTH, 2)
	_prop("anvil", 12, 4)
	_prop("crates", 13, 2)
	_prop("cask", 14, 3)
	_prop("cask", 14, 4, WEST)
	_prop("proving_tree", 14, 8, NORTH)


func _lanes() -> void:
	_prop("pale_fence", -8, 4, SOUTH, 3)
	_prop("pale_fence", -12, 4, SOUTH, 3)
	_prop("pale_fence", 4, 5, NORTH, 3)
	_prop("abandoned_cart", 4, 3, WEST, 2, 3).align_to_ground = true
	_prop("pale_fence", 12, -5, NORTH, 3)
	_prop("pale_fence", 15, -5, NORTH, 3)
	# Extend the paving one tile into the lane outside the two facing cottages.
	_pavers("pavers", -6, 1, EAST)
	_pavers("pavers", 7, -1, WEST)


func _planting() -> void:
	# Each region owns one batch of ground cover, including on a streamed return.
	for tile: Vector2i in [Vector2i.ZERO, Vector2i(-40, 0), Vector2i(0, -40),
			Vector2i(40, 0), Vector2i(0, 40)]:
		var floor_cover := _place(&"", Placement.Kind.DECORATION, tile.x, tile.y)
		floor_cover.model_path = "res://game/world/village/forest_floor.tscn"
	for row in Woods.ROWS.size():
		var line: String = Woods.ROWS[row]
		for column in line.length():
			var symbol := line[column]
			if symbol == ".":
				continue
			var x := column - 48
			var z := row - 48
			var p := _prop(Woods.MODELS[symbol], x, z, _facing(x, z))
			if symbol == "I" and p.tile == Vector2i(-1, 27):
				p.scenery_definition = preload("res://game/world/village/trailside_birch.tres")
			if symbol in ["s", "d", "r", "g", "e"]:
				p.kind = Placement.Kind.DECORATION


func _facing(x: int, z: int) -> Placement.Facing:
	return posmod(7 * x + 3 * z + (x * z >> 2), 4) as Placement.Facing
