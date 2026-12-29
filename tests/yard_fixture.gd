extends RefCounted
## Preserve the original unkeyed layout for tests of unrelated yard behavior.
## Persistence and progression tests should use the authored yard and actions.

const Map := preload("res://game/world/map_instance.gd")
const Layout := preload("res://game/world/map_definition.gd")
const Game := preload("res://game/main.gd")
const Target := preload("res://game/world/interactable.gd")
const YARD := preload("res://tests/fixtures/test_yard_layout.tres")
const CHEST_KEY := &"chest_key"
const HOUSE_KEY := &"house_key"
const STEP := 1.0 / 60.0


static func unkeyed_layout() -> Layout:
	var layout := YARD.duplicate_deep() as Layout
	for index in range(layout.placements.size() - 1, -1, -1):
		var placement := layout.placements[index]
		if placement.id == &"courtyard_chest_key":
			layout.placements.remove_at(index)
		elif placement.id in [&"courtyard_chest", &"house_door"]:
			placement.starts_locked = false
			placement.required_key = &""
			placement.starting_items.clear()
	return layout


static func unkeyed_map() -> Map:
	return Map.new(unkeyed_layout())


static func add_unkeyed_yard(game: Game) -> Map:
	var map := unkeyed_map()
	map.name = "Map"
	game.get_node("WorldManager").add_child(map)
	return map


# Use the normal command and wait for its own result. Tests can use this
# between SceneTree ticks without counting rendering frames.
static func resolve(game: Game, target: Target, action: StringName) -> bool:
	if not target:
		return false
	var responses: Array[bool] = []
	var capture := func(resolved: Target, performed: StringName, result: Target.Result) -> void:
		if resolved == target and performed == action:
			responses.append(result.success)
	var actor := game.actor
	actor.resolved.connect(capture)
	if actor.interact(target, action):
		for i in 420:
			if not responses.is_empty():
				break
			game.manager.advance(STEP)
	if actor.resolved.is_connected(capture):
		actor.resolved.disconnect(capture)
	return responses == [true]


static func carry_yard_chest_key(game: Game) -> bool:
	var bag := game.items.bag
	if bag.has_item(CHEST_KEY):
		return true
	var pickup := game.yard.targets_by_id.get(&"courtyard_chest_key") as Target
	if not resolve(game, pickup, &"Take"):
		return false
	# Keep slot zero available for the coins used by the save/transfer checks.
	var last := bag.capacity - 1
	if not bag.item_at(last).is_empty():
		return bag.item_at(last) == CHEST_KEY
	for index in bag.capacity:
		if bag.item_at(index) == CHEST_KEY:
			return bag.transfer_to(index, bag, last) == 1
	return false


static func open_yard_chest(game: Game) -> bool:
	var chest := game.yard.chest
	return chest and (not chest.locked or (carry_yard_chest_key(game)
		and resolve(game, chest, &"Unlock"))) and resolve(game, chest, &"Open")
