@tool
extends "res://game/world/village/village_plan.gd"
## Two worn tracks meet below a bare ash. The west bank is heavy with conifers,
## the east with birch and rushes. Low scrub behind the fork leaves a sightline
## from the camera to the traveller.

const Gallery := preload("res://game/world/previews/central_rows.gd")
const Woods := preload("res://game/world/village/ashwick_woods.gd")

# Northwest corner (-20, 23). Ashwick's planting key, plus R for exposed rock.
const GROVE := [
	".B..j....W...b.BjCtg.C....B.W.jjbCh..I...",
	".....C...g..C.gbRjh.R...W..s.gebjrrC...W.",
	"..Bb....B.....W.de....Bt.b..I......j.....",
	"......W....t...bs..B.j....W...he..I..I.j.",
	".C.h......C..B......j...B.g..j..I.h.b....",
	"....W..Bee....b....t.I..b...d....h.I...W.",
	"....j......W..C....b..g...A...gr.Br......",
	".C.h..C..B....g....h.ttI.b.....g...I..I..",
	"....B...j....RRh.......gh....h.j..b......",
	".....t..W...B.b....j.de.W.....t.....Bj.I.",
	".B........j...Cb..sI..tb....e.h....j.....",
	"....t.B...W.h..e..h.bA.R.....h...Ih..W...",
	"...C.j...t..B.b....d.egd..sj...b...B.....",
	".Wj....Wb....hBj..........e.rrj....b..I..",
	"...t.B....C.s...gs.......hr..h....I.h....",
	"..C.......b..B.b..g....sI....Ir.....W....",
	".....h..B.....j.g..s..e.g..b..gW.g.....I.",
	"....B..j...C...W.b.g..h.h...rB....C.b....",
	".C.j...W.....b..h.b.g.....j....Ih.....C..",
	"......b...B..W.h..RR..b.C....j.....B.g...",
	"....C....j......C.de...h....W..tW..t.....",
	".B..b...W..bB....j...b....h......j..C..W.",
	".....B..h....g.B.....g..C...j.B..C...j...",
	"....t.....C.....b..j...h...B....b.....B..",
	"..W....C..h..j...W.bj..B....g.....W......",
	"....j...b....C.t..h......C....C....b.....",
]


func _init() -> void:
	_place(&"scene", Placement.Kind.ENTRANCE, 0, 37)
	_place(&"rows", Placement.Kind.ENTRANCE, 0, -20)
	var samples := Gallery.samples()
	for sample in samples.values():
		if Gallery.is_plant(sample.id):
			var plant := sample.duplicate() as Placement
			plant.tile.y -= 8
			placements.append(plant)
	var rock := _place(&"row_rock", Placement.Kind.SCENERY, 10, -27)
	rock.model_path = samples[&"rock"].model_path

	# The cropped Ashwick terrain uses the same world coordinates as its
	# grass mask. One region-owned batch scene dresses both banks.
	var cover := _place(&"ground_cover", Placement.Kind.DECORATION, 0, 35)
	cover.model_path = "res://game/world/village/forest_floor.tscn"
	for row in GROVE.size():
		var line: String = GROVE[row]
		for column in line.length():
			var symbol := line[column]
			if symbol == ".":
				continue
			var x := column - 20
			var z := row + 23
			var turn := posmod(7 * x + 3 * z + (x * z >> 2), 4) as Placement.Facing
			if symbol == "R":
				_place(&"", Placement.Kind.SCENERY, x, z, turn).model_path = rock.model_path
				continue
			var p := _prop(Woods.MODELS[symbol], x, z, turn)
			if symbol in ["s", "d", "r", "g", "e"]:
				p.kind = Placement.Kind.DECORATION
	_name_scenery()
