@tool
extends "res://game/world/village/cottage_plan.gd"
## All five fronts open south onto one street. Each house retains its furniture,
## doors and roof cutaway, with the loose building kit on the far side of the road.

const Gallery := preload("res://game/world/previews/central_rows.gd")


func _init() -> void:
	_place(&"scene", Placement.Kind.ENTRANCE, 0, -32)
	_place(&"rows", Placement.Kind.ENTRANCE, 0, 0)
	_cottage("spinney", Vector2i(-23, -38), SOUTH)
	_cottage("weaver", Vector2i(-11, -38), SOUTH)
	_cottage("cottage", Vector2i(0, -38), SOUTH)
	_cottage("croft", Vector2i(11, -38), SOUTH)
	_cottage("byre", Vector2i(23, -38), SOUTH)
	for door in [-23, -11, 0, 11, 23]:
		_prop("pavers", door, -34).kind = Placement.Kind.DECORATION
	_prop("well", -6, -34, SOUTH, 2)
	_prop("pale_fence", -18, -35, SOUTH, 3)
	_prop("cask", 3, -35, WEST)
	_prop("grain_sacks", 8, -35)
	_prop("abandoned_cart", 15, -36, WEST, 2, 3)
	_name_scenery()

	for sample in Gallery.samples().values():
		if Gallery.is_plant(sample.id) or sample.model_path.begins_with("res://game/characters/"):
			continue
		if sample.id in [&"chest_key", &"house_key", &"coins", &"rope", &"loot_bag", &"rock"]:
			continue
		# Move the roof comparison into the foreground. Leave the grave
		# exactly on its sculpted recess and keep both door approaches open.
		if sample.kind == Placement.Kind.ROOF and not sample.open_air:
			sample = sample.duplicate() as Placement
			sample.id = "row_" + sample.id
			sample.tile.y += 17
		placements.append(sample)


func _hatch() -> void:
	# The real return link belongs to Ashwick.
	_prop("cellar_steps", 1, -2)
