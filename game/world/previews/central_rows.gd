extends RefCounted
## Working samples from the centre of the Asset Map, indexed without loading models.

const Definition := preload("res://game/world/map_definition.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Woods := preload("res://game/world/village/ashwick_woods.gd")


static func samples() -> Dictionary[StringName, Placement]:
	var result: Dictionary[StringName, Placement] = {}
	var gallery := load("res://game/world/asset_map.tres") as Definition
	for region in gallery.regions:
		if region.id == &"gallery":
			for p in gallery.placements:
				if region.bounds.has_point(p.tile) and p.kind != Placement.Kind.ENTRANCE:
					result[p.id] = p
			break
	return result


static func is_plant(id: StringName) -> bool:
	return id in Woods.MODELS.values() or id in [&"ash_with_rope", &"proving_tree",
			&"grass_thick", &"grass_edge", &"grass_corner"]
