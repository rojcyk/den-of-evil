@tool
extends "res://game/world/village/village_plan.gd"
## Timber has been cut back along two crossing trails. The glade opens west
## into the comparison rows. Keep both paths free of solid brush and trunks.

const Gallery := preload("res://game/world/previews/central_rows.gd")
const Woods := preload("res://game/world/village/ashwick_woods.gd")
# Northwest corner (-3, 33). Use Ashwick's planting key.
const GROVE := [
	"..................................",
	".I......B...C......A..B.....I...C.",
	"...h.....j....b.I...t....C.......j",
	".......I..W..h.........C...j..B...",
	"..B.......b....B...I......h..r....",
	"...d....t....s...g....j....I...s..",
	"..................................",
	"..................................",
	".......e....b....r...h......t.....",
	"..j......h...d.t....j....h....t...",
	"...........h.....b........b.e.....",
	".j......t.......j.....b....r....h.",
	"...b.......b.......e.....t....h...",
	".......h......h......j.........I..",
	"..C.....s........t.....j...r....j.",
	"..................................",
]


func _init() -> void:
	_place(&"scene", Placement.Kind.ENTRANCE, 1, 39)
	_place(&"rows", Placement.Kind.ENTRANCE, -28, 43)
	var samples := Gallery.samples()
	for sample in samples.values():
		if Gallery.is_plant(sample.id):
			var plant := sample.duplicate() as Placement
			plant.tile += Vector2i(-28, 60)
			plant.align_to_ground = plant.kind == Placement.Kind.DECORATION
			placements.append(plant)
	var rock := samples[&"rock"].duplicate() as Placement
	rock.tile = Vector2i(6, 37)
	placements.append(rock)
	var stone := _place(&"row_rock", Placement.Kind.SCENERY, -18, 41)
	stone.model_path = rock.model_path

	for row in GROVE.size():
		var line: String = GROVE[row]
		for column in line.length():
			var x := column - 3
			var z := row + 33
			var symbol := line[column]
			var turn := posmod(7 * x + 3 * z + (x * z >> 2), 4) as Placement.Facing
			if symbol != ".":
				var p := _prop(Woods.MODELS[symbol], x, z, turn)
				if symbol in ["s", "d", "r", "g", "e"]:
					p.kind = Placement.Kind.DECORATION
			if x < 0 or x > 3:
				_border(x, z, turn)
	_name_scenery()


func _border(x: int, z: int, turn: Placement.Facing) -> void:
	if z in [33, 39, 40, 48] or x == -3 or x == 30:
		return
	var model := "grass_thick"
	var edge := z in [38, 41]
	var corner := x in [-1, 4]
	if edge and corner:
		model = "grass_corner"
		turn = (SOUTH if x < 0 else WEST) if z == 38 else (EAST if x < 0 else NORTH)
	elif edge:
		model = "grass_edge"
		turn = SOUTH if z == 38 else NORTH
	elif corner:
		model = "grass_edge"
		turn = EAST if x < 0 else WEST
	var patch := _prop(model, x, z, turn)
	patch.kind = Placement.Kind.DECORATION
	patch.align_to_ground = true
