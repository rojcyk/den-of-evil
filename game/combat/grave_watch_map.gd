extends "res://game/world/map_definition.gd"
## An isolated copy of the commons, without the two dungeon links. Share
## existing models, placements and terrain. Never edit Ashwick's resources.

const Village := preload("res://game/world/ashwick.tres")
const Hit := preload("res://game/combat/damage_hit.gd")


func _init() -> void:
	map_id = &"grave_watch"
	spawn_id = &"churchyard"
	var village := Village as MapDefinition
	regions = [village.regions[0]]
	music = village.music
	ambience_path = village.ambience_path
	shared_cues = village.shared_cues
	audio_cues = village.audio_cues
	for feature in village.placements:
		if feature.kind in [Placement.Kind.STAIRS, Placement.Kind.PRACTICE_TARGET] \
				or not regions[0].bounds.encloses(feature.footprint()):
			continue
		if feature.kind == Placement.Kind.HEARTH and feature.lever:
			# This copy has no cellar stairs to uncover.
			feature = feature.duplicate()
			feature.lever = null
			feature.light_observations = null
		if feature.id in [&"church_chest", &"chapel_entry", &"cottage_entry"]:
			feature = feature.duplicate()
			feature.max_health = 40
			feature.armor = 4
		placements.append(feature)
	var spawn := Placement.new()
	spawn.kind = Placement.Kind.ENTRANCE
	spawn.id = spawn_id
	spawn.tile = Vector2i(-10, -5)
	placements.append(spawn)

	var watcher := Stats.Definition.new()
	watcher.id = &"watchman"
	watcher.name = "Grave watchman"
	watcher.description = "Bare bones keep watch over a freshly dug grave."
	watcher.armor = 9
	npcs[watcher.id] = watcher
	encounter = Encounter.new()
	encounter.id = watcher.id
	encounter.start = Vector2i(-11, -7)
	encounter.end = Vector2i(-9, -7)
	encounter.evasion = 15
	encounter.block_chance = 20
	encounter.block_amount = 50
	encounter.hit = Hit.new(&"sword_cut", Hit.Action.MELEE).add_range(Hit.Type.PHYSICAL, 6, 22)
	encounter.rate = 1.2
	encounter.bonuses = [20.0, 30.0]
	encounter.seed = 293
