@tool
extends "res://game/world/village/village_plan.gd"
## Build the same furnished cottages on the village lanes and in the display street.

const DOORSTEPS := {
	"cottage": "pavers_split", "weaver": "pavers_worn", "croft": "pavers_split",
	"byre": "pavers_worn", "spinney": "pavers", "croft_repaired": "pavers_split",
}


## Return the front door so each map can set its own initial lock.
func _cottage(site: String, centre: Vector2i, front: Placement.Facing) -> Placement:
	match site:
		"cottage":
			return _house(site, centre, front, "cottage_roof_patch", "daub_wall_mended", "shutter_wall")
		"weaver":
			return _house(site, centre, front, "cottage_roof", "daub_wall", "shutter_wall_boarded")
		"croft":
			return _house(site, centre, front, "cottage_roof_abandoned", "daub_wall_abandoned",
					"shutter_wall_abandoned", "croft_post", "croft_corner", "cottage_door_abandoned")
		"croft_repaired":
			return _house(site, centre, front, "cottage_roof_slate", "croft_wall",
					"croft_shutter", "croft_post", "croft_corner", "croft_door")
		"byre":
			return _house(site, centre, front, "cottage_roof_byre", "plank_wall", "plank_shutter",
					"plank_post", "plank_corner", "plank_door", -1, "plank_partition")
		"spinney":
			return _house(site, centre, front, "cottage_roof_spinney", "stone_wall", "stone_shutter",
					"stone_post", "stone_corner", "stone_door", 1, "stone_partition")
	return null


func _pavers(model: String, x: int, z: int, facing: Placement.Facing) -> void:
	_place(&"", Placement.Kind.DECORATION, x, z, facing, model).floor_finish = true


func _hatch() -> void:
	# The display street has no cellar link. Ashwick supplies the working hatch.
	_prop("cellar_steps", 1, -2)


## The door is at (3, 0) in cottage coordinates. Keep the centre clear
## and align the hearth with the chimney even when the house is rotated.
func _house(site: String, centre: Vector2i, front: Placement.Facing,
		roof: String, wall: String, shutter: String,
		post := "daub_post", corner := "oak_corner", door := "cottage_door",
		wing := 0, partition := "") -> Placement:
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
	var entry := _place(site + "_entry", Placement.Kind.EDGE_DOOR, 3, 0, EAST, door)
	_pavers(DOORSTEPS[site], 4, 0, EAST)
	# Slide the window into the other bay when a chimney needs a solid wall.
	var hearth := _furnish(site).footprint()
	for z in [-2, 2]:
		var side := NORTH if z < 0 else SOUTH
		var fire_at_front := hearth.has_point(Vector2i(1, z))
		var window := "shutter_wall" if z > 0 and shutter == "shutter_wall_boarded" else shutter
		if site in ["weaver", "cottage"] and z == -2:
			window = wall  # Solid infill behind the smithy and the cellar hatch.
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
		if p.kind == Placement.Kind.DECORATION:
			p.offset = Vector2(along) * p.offset.x + Vector2(across) * p.offset.y
		p.facing = posmod(p.facing + front - EAST, 4) as Placement.Facing
	for i in canopy.roof_sections.size():
		var section := _orient(canopy.roof_sections[i], along, across)
		section.position += centre - canopy.tile
		canopy.roof_sections[i] = section
	return entry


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
			_hatch()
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
			hearth.starts_lit = false
			_bed("bed", -3, 2, EAST)
			table = _prop("table_abandoned", -2, 0, SOUTH, 2)
			table.starts_lit = false
			_chair(-2, 1, NORTH)
			for z in [-2, 2]:
				var tuft := _prop("grass_dry" if z < 0 else "grass_bent", 4, z)
				tuft.kind = Placement.Kind.DECORATION
				tuft.offset = Vector2(-0.25, 0)
		"croft_repaired":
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
