@tool
extends "res://game/world/village/cottage_plan.gd"
## Five furnished cottages face a shared street. Only the Rows entrance
## leads to the detached building and village kit.

const Gallery := preload("res://game/world/previews/central_rows.gd")
const Woods := preload("res://game/world/village/ashwick_woods.gd")
const HOMES := {"spinney": -23, "weaver": -11, "cottage": 0, "croft": 11, "byre": 23}
const SMITHY := {&"forge": -6, &"anvil": -1, &"cask": 3, &"crates": 7}


func _init() -> void:
	_place(&"scene", Placement.Kind.ENTRANCE, 0, -76)
	for site: String in HOMES:
		var x: int = HOMES[site]
		_cottage(site, Vector2i(x, -82), SOUTH)
		_prop("pavers", x, -78).kind = Placement.Kind.DECORATION
	# A broken tree line behind the roofs keeps the street and side lanes clear.
	for offset in 12:
		var line: String = Woods.ROWS[offset + 4]
		for x in range(-39, 40):
			var mark := line[x + 48]
			if mark != ".":
				_prop(Woods.MODELS[mark], x, -101 + offset, posmod(x + offset, 4) as Placement.Facing)
	_name_scenery()

	_place(&"rows", Placement.Kind.ENTRANCE, 0, 0)
	for sample in Gallery.samples().values():
		if Gallery.is_plant(sample.id) or sample.model_path.begins_with("res://game/characters/"):
			continue
		if sample.id in [&"chest_key", &"house_key", &"coins", &"rope", &"loot_bag", &"rock"]:
			continue
		# Keep the grave over the original recess. Move only the roofs
		# and the smithy samples onto the bands freed by other previews.
		if sample.kind == Placement.Kind.ROOF and not sample.open_air:
			sample = sample.duplicate() as Placement
			sample.id = "row_" + sample.id
			sample.tile.y += 17
		elif SMITHY.has(sample.id):
			sample = sample.duplicate() as Placement
			sample.tile = Vector2i(SMITHY[sample.id], 16)
		placements.append(sample)


func _hatch() -> void:
	# The real return link belongs to Ashwick.
	_prop("cellar_steps", 1, -2)
