@tool
extends "res://game/world/village/village_plan.gd"
## The well is the common way back. Follow the main lane north to the church,
## the break in the western palings to the graves or the east fork up the hill.

const Woods := preload("res://game/world/village/ashwick_woods.gd")


func _init() -> void:
	_place(&"square", Placement.Kind.ENTRANCE, 0, 0)
	_place(&"village_well", Placement.Kind.SCENERY, 2, -1, SOUTH, "well")
	_church()
	_churchyard()
	_house("cottage", Vector2i(-11, 1), EAST, "cottage_roof_patch", "daub_wall_mended", "shutter_wall")
	_house("weaver", Vector2i(12, -1), WEST, "cottage_roof", "daub_wall", "shutter_wall_boarded")
	_house("croft", Vector2i(14, -13), SOUTH, "cottage_roof_slate", "daub_wall_mended", "shutter_wall_boarded")
	_house("byre", Vector2i(-11, 14), EAST, "cottage_roof_byre",
			"plank_wall", "plank_shutter", "plank_post", "plank_corner", "plank_door", -1, "plank_partition")
	_house("spinney", Vector2i(8, 14), NORTH, "cottage_roof_spinney",
			"stone_wall", "stone_shutter", "stone_post", "stone_corner", "stone_door", 1, "stone_partition")
	_smithy()
	_lanes()
	_planting()
	_name_scenery()


func _church() -> void:
	_place(&"belfry", Placement.Kind.ROOF, -5, -19, SOUTH, "chapel_roof").size = Vector2i(11, 13)
	_place(&"chapel_sill", Placement.Kind.WALL, 0, -7)
	_place(&"chapel_entry", Placement.Kind.STONE_DOOR, 0, -7, SOUTH, "chapel_door")
	var ash := _place(&"church_ash", Placement.Kind.SCENERY, 6, -4, NORTH)
	ash.model_path = "res://game/world/village/ash_with_rope.tscn"
	for x in [-5, 5]:
		var outside := WEST if x < 0 else EAST
		_wall(&"belfry", "chapel_wing", -5 if x < 0 else 4, -7, SOUTH, 2)
		_wall(&"belfry", "chapel_front", -3 if x < 0 else 1, -7, NORTH if x < 0 else SOUTH, 3)
		_wall(&"belfry", "quoin", x, -19, NORTH)
		for z in [-18, -14, -10]:
			_wall(&"belfry", "barred_wall" if z == -14 else "lancet_wall", x, z, outside, 3)
		for z in [-15, -11]:
			_wall(&"belfry", "buttress", x, z, outside)
	for x in [-4, -1, 2]:
		_wall(&"belfry", "lancet_wall" if x == -1 else "barred_wall", x, -19, NORTH, 3)
	_place(&"high_altar", Placement.Kind.ALTAR, -1, -18, SOUTH, "altar").size = Vector2i(3, 1)
	for z in [-15, -13, -11, -9]:
		_prop("pew", -3, z, NORTH, 2)
		_prop("pew", 2, z, NORTH, 2)
	_prop("runner", 0, -12).kind = Placement.Kind.DECORATION


func _churchyard() -> void:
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


## The door is at (3, 0) in cottage coordinates. Keep the centre clear
## and align the hearth with the chimney even when the house is rotated.
func _house(site: String, centre: Vector2i, front: Placement.Facing,
		roof: String, wall: String, shutter: String,
		post := "daub_post", corner := "oak_corner", door := "cottage_door",
		wing := 0, partition := "") -> void:
	var start := placements.size()
	var cover := StringName(site + "_roof")
	var canopy := _place(cover, Placement.Kind.ROOF, -3, -2, SOUTH, roof)
	canopy.size = Vector2i(7, 5)
	if wing != 0:
		var hall := canopy.footprint()
		var room := Rect2i(-3, -6 if wing < 0 else 3, 4, 4)
		var envelope := hall.merge(room)
		canopy.tile = envelope.position
		canopy.size = envelope.size
		canopy.roof_sections = [hall, room]
	_place(site + "_entry", Placement.Kind.EDGE_DOOR, 3, 0, EAST, door)
	# Slide the window into the other bay when a chimney needs a solid wall.
	var hearth := _furnish(site).footprint()
	for z in [-2, 2]:
		var side := NORTH if z < 0 else SOUTH
		var fire_at_front := hearth.has_point(Vector2i(1, z))
		var window := "shutter_wall" if z > 0 and shutter == "shutter_wall_boarded" else shutter
		if site == "weaver" and z == -2:
			window = wall  # Solid infill behind the smithy's hearth.
		if z == wing * 2:
			# The doorway swings into the hall, leaving the bedroom clear.
			for x in [-3, -2, 0]:
				_wall(cover, partition, x, z, side, 1, true).interior_wall = true
			_place(site + "_bedroom", Placement.Kind.EDGE_DOOR, -1, z, side, "bedroom_door")
			_wall(cover, wall if fire_at_front else window, 1, z, side, 3, true)
			_wall(cover, shutter, -3, wing * 6, side, 3, true)
			_wall(cover, post, 0, wing * 6, side, 1, true)
			for x in [-3, 0]:
				var end := WEST if x < 0 else EAST
				_wall(cover, wall if x < 0 else shutter, x, mini(wing * 3, wing * 5), end, 3, true)
				_wall(cover, corner, x, wing * 6, end, 1, true)
		else:
			_wall(cover, window if fire_at_front else wall, -3, z, side, 3, true)
			_wall(cover, wall if fire_at_front else window, 0, z, side, 3, true)
			_wall(cover, post, 3, z, side, 1, true)
		_wall(cover, corner, -3, z, WEST, 1, true)
		_wall(cover, corner, 3, z, EAST, 1, true)
	_wall(cover, wall if hearth.position.x == -3 else shutter, -3, -1, WEST, 3, true)
	_wall(cover, post, 3, -1, EAST, 1, true)
	_wall(cover, post, 3, 1, EAST, 1, true)

	var along := Placement.DIRECTIONS[front]
	var across := Vector2i(-along.y, along.x)
	for i in range(start, placements.size()):
		var p := placements[i]
		var bounds := _orient(Rect2i(p.tile, p.size), along, across)
		p.tile = centre + bounds.position
		p.size = bounds.size
		p.facing = posmod(p.facing + front - EAST, 4) as Placement.Facing
	for i in canopy.roof_sections.size():
		var section := _orient(canopy.roof_sections[i], along, across)
		section.position += centre - canopy.tile
		canopy.roof_sections[i] = section


func _orient(rect: Rect2i, along: Vector2i, across: Vector2i) -> Rect2i:
	var far := rect.end - Vector2i.ONE
	var a := along * rect.position.x + across * rect.position.y
	var b := along * far.x + across * far.y
	return Rect2i(a.min(b), (b - a).abs() + Vector2i.ONE)


func _furnish(site: String) -> Placement:
	var hearth: Placement
	var table: Placement
	match site:
		"cottage":
			hearth = _prop("hearth", -2, -2, SOUTH, 2)
			_place(&"cellar_steps", Placement.Kind.STAIRS, 1, -2)
			_place(&"cellar_return", Placement.Kind.ENTRANCE, 1, -1)
			_bed("bed_quilt", -3, 1, SOUTH)
			table = _prop("table", -1, 1, NORTH, 2)
			_chair(-2, 1, EAST)
			_chair(1, 1, WEST)
			_prop("cask", 2, -2)
		"weaver":
			hearth = _prop("hearth", -2, 2, NORTH, 2)
			_bed("bed", 1, -2, WEST)
			table = _prop("table_small", -1, -1)
			_chair(-2, -1, EAST)
			_chair(0, -1, WEST)
			_prop("cask", 1, 2, NORTH)
		"croft":
			hearth = _prop("hearth", 1, -2, SOUTH, 2)
			_bed("bed_quilt", -3, 2, EAST)
			table = _prop("table", -2, 0, SOUTH, 2)
			_chair(-1, -1, SOUTH)
			_chair(-2, 1, NORTH)
			_prop("provisions", 0, 2, NORTH, 2)
			_prop("grain_sacks", -3, -2)
		"byre":
			hearth = _prop("hearth", -3, -1, EAST, 2)
			_bed("bed", 0, -6, SOUTH)
			_bed("bed_quilt", -3, -6, SOUTH)
			_prop("cask", -3, 1)
			_prop("grain_sacks", -3, 2, EAST)
			table = _prop("table_long", -1, 2, NORTH, 3)
			_chair(-1, 1, SOUTH)
			_chair(1, 1, SOUTH)
		"spinney":
			hearth = _prop("hearth", 1, 2, NORTH, 2)
			_bed("bed", -3, 6, EAST)
			var bedside := _prop("table_small", -3, 5)
			bedside.id = &"spinney_bedside"
			bedside.kind = Placement.Kind.CANDLE_TABLE
			_chair(-3, 4, SOUTH)
			_prop("crates", 0, 6, NORTH)
			table = _prop("table", 0, -1, SOUTH, 2)
			_chair(-1, -1, EAST)
			_chair(2, -1, WEST)
			_prop("cask", -3, -2)
	hearth.id = site + "_hearth"
	hearth.kind = Placement.Kind.HEARTH
	table.id = site + "_table"
	table.kind = Placement.Kind.CANDLE_TABLE
	return hearth


func _chair(x: int, z: int, facing: Placement.Facing) -> void:
	_prop("chair", x, z, facing).kind = Placement.Kind.CHAIR


func _bed(model: String, x: int, z: int, facing: Placement.Facing) -> void:
	_prop(model, x, z, facing, 1, 2).kind = Placement.Kind.BED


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
	_prop("proving_tree", 11, 8, NORTH)


func _lanes() -> void:
	_prop("pale_fence", -8, 4, SOUTH, 3)
	_prop("pale_fence", -12, 4, SOUTH, 3)
	_prop("pale_fence", 4, 5, NORTH, 3)
	_prop("abandoned_cart", 4, 3, WEST, 2, 3).align_to_ground = true
	_prop("pale_fence", 12, -5, NORTH, 3)
	_prop("pale_fence", 15, -5, NORTH, 3)
	_prop("marian_shrine", -2, 19)
	# Keep broken paving at the level thresholds and the well. The sloping
	# stretches between them are worn directly into the commons terrain.
	for tile: Vector2i in [Vector2i(-6, 1), Vector2i(-2, 1), Vector2i(1, 1),
			Vector2i(7, -1), Vector2i(-7, 14), Vector2i(8, 10), Vector2i(14, -9)]:
		_prop("pavers", tile.x, tile.y, _facing(tile.x, tile.y)).kind = Placement.Kind.DECORATION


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
			if symbol in ["s", "d", "r", "g", "e"]:
				p.kind = Placement.Kind.DECORATION


func _facing(x: int, z: int) -> Placement.Facing:
	return posmod(7 * x + 3 * z + (x * z >> 2), 4) as Placement.Facing
