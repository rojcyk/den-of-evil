extends RefCounted
## Use the retired maps in suites that exercise their layouts, stairs and saves.
## Each suite runs in its own process. Alter only its cached catalog resource.

const Catalog := preload("res://game/world/map_catalog.gd")
const Runtime := preload("res://game/world/maps.tres")
const Fixtures := preload("res://tests/fixtures/yard_catalog.tres")


static func install() -> void:
	var catalog := Runtime as Catalog
	if catalog.get("default_id") == Fixtures.default_id:
		return
	var layouts := Fixtures.maps.duplicate()
	for entry in catalog.maps:
		if entry.map_id == &"ashwick_cellar" or catalog.floor_entry(entry.map_id):
			layouts.append(entry)
	# Keep the original collections because preloaded properties share them.
	catalog.maps.assign(layouts)
	catalog.dungeons.merge(Fixtures.dungeons)
	catalog.default_id = Fixtures.default_id

