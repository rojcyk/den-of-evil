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
	_house("byre", Vector2i(-10, 13), NORTH, "cottage_roof_byre",
			"plank_wall", "plank_shutter", "plank_post", "plank_corner", "plank_door")
	_house("spinney", Vector2i(8, 14), NORTH, "cottage_roof_spinney",
			"stone_wall", "stone_shutter", "stone_post", "stone_corner", "stone_door")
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
	_grave("headstone_leaning", -13, -12, EAST)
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
		post := "daub_post", corner := "oak_corner", door := "cottage_door") -> void:
	var start := placements.size()
	var cover := StringName(site + "_roof")
	_place(cover, Placement.Kind.ROOF, -3, -2, SOUTH, roof).size = Vector2i(7, 5)
	_place(site + "_entry", Placement.Kind.EDGE_DOOR, 3, 0, EAST, door)
	# Slide the window into the other bay when a chimney needs a solid wall.
	var hearth := _furnish(site).footprint()
	for z in [-2, 2]:
		var side := NORTH if z < 0 else SOUTH
		var fire_at_front := hearth.has_point(Vector2i(1, z))
		var window := "shutter_wall" if z > 0 and shutter == "shutter_wall_boarded" else shutter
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
		var far := p.tile + p.size - Vector2i.ONE
		var a := centre + along * p.tile.x + across * p.tile.y
		var b := centre + along * far.x + across * far.y
		p.tile = a.min(b)
		p.size = (b - a).abs() + Vector2i.ONE
		p.facing = posmod(p.facing + front - EAST, 4) as Placement.Facing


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
			_bed("bed", -3, 1, SOUTH)
			_bed("bed_quilt", 1, -2, WEST)
			table = _prop("table_long", -1, 2, NORTH, 3)
			_chair(-1, 1, SOUTH)
			_chair(1, 1, SOUTH)
		"spinney":
			hearth = _prop("hearth", 1, 2, NORTH, 2)
			_bed("bed", -2, 2, EAST)
			_prop("grain_sacks", -3, 2, NORTH)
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


func _lanes() -> void:
	_prop("pale_fence", -8, 4, SOUTH, 3)
	_prop("pale_fence", -12, 4, SOUTH, 3)
	_prop("pale_fence", -6, 12, WEST, 3)
	_prop("pale_fence", 4, 5, NORTH, 3)
	_prop("pale_fence", 10, 5, NORTH, 3)
	_prop("pale_fence", 11, 10, WEST, 3)
	_prop("pale_fence", 12, -5, NORTH, 3)
	_prop("pale_fence", 15, -5, NORTH, 3)
	for tile: Vector2i in [Vector2i(-6, 1), Vector2i(-4, 1), Vector2i(-2, 1),
			Vector2i(0, -5), Vector2i(0, -3), Vector2i(1, 1), Vector2i(3, 0),
			Vector2i(5, -1), Vector2i(7, -1), Vector2i(0, 3), Vector2i(-1, 6),
			Vector2i(-10, 9), Vector2i(8, 10), Vector2i(14, -9)]:
		_prop("pavers", tile.x, tile.y, NORTH if tile.x == 0 and tile.y < 0 else _facing(tile.x, tile.y)).kind = Placement.Kind.DECORATION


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
