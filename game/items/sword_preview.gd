extends "res://game/world/world_manager.gd"
## Only the preview's fresh start creates these items. Recovery, travel
## and resume use the same persistent ownership as the main game.

const Samples := preload("res://game/items/sword_samples.gd")


func start() -> String:
	var problem := super.start()
	if not problem.is_empty():
		return problem
	var origin := session.actor.location
	var nearby := origin.surface.at(origin.tile + Vector2i.RIGHT)
	var slots := [[Samples.IRON_SWORD.id, 1, Samples.KNOWN], [Samples.IRON_SWORD.id, 1, Samples.UNIDENTIFIED]]
	if not world.spawn_loot(nearby, slots) and not world.spawn_loot(origin, slots):
		return "No room for the sample loot bag."
	return ""
