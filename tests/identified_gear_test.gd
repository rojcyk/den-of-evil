extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- identified_gear.

const Stats := preload("res://game/characters/character_stats.gd")
const Pools := preload("res://game/characters/resource_pools.gd")
const Item := preload("res://game/items/item_definition.gd")
const Property := preload("res://game/items/item_property.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const World := preload("res://game/world/world_simulation.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const STEP := 1.0 / 60.0
const FIRE := &"fire_resistance"
const STR := &"strength"
const DEX := &"dexterity"
const SWORD := &"sample_iron_sword_1"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_resistance_copies()
	_resource_limits()
	_requirements_and_replacement()
	_dormant_cycle()
	_scoped_and_hidden()
	_walking_speed()
	_visibility_and_examine()
	print("Identified gear tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _resistance_copies() -> void:
	var ring := _item(&"fire_ring")
	_property(ring, &"fire", [FIRE], 30)
	_property(ring, &"magic_find", [&"magic_find"], 9)
	var catalog := {ring.id: ring}
	var first := _copy(ring, &"ring_left")
	var second := _copy(ring, &"ring_right")
	var spare := _copy(ring, &"ring_spare")
	var stats := Stats.create()
	_check(stats.set_gear([first, second], catalog) and stats.effective(FIRE) == 60
		and stats.effective(&"magic_find") == 18,
		"Two identified copies of the same ring supply +60 Fire and +18% Magic Find")
	_check(stats.set_gear([first, second, spare], catalog) and stats.effective(FIRE) == 75
		and stats.contribution(Stats.EQUIPMENT, FIRE) == 90, "Third ring caps combined Fire at +75")
	_check(stats.set_modifier(Stats.TEMPORARY, &"curse", {FIRE: -20}) and stats.effective(FIRE) == 70,
		"Subtract a curse from the uncapped sum before limiting Resistance")
	_check(stats.remove_modifier(Stats.TEMPORARY, &"curse") and stats.set_gear([second, spare], catalog)
		and stats.effective(FIRE) == 60 and stats.effective(&"magic_find") == 18 and not stats.gear_active(&"ring_left"),
		"Removing one ring restores +60 and leaves the other copies active")

	var npc := Stats.Definition.new()
	npc.id = &"immune_guard"
	npc.fire_resistance = 20
	npc.damage_immunities.append(FIRE)
	var guard := Stats.create(npc)
	_check(guard.set_modifier(Stats.PERMANENT, &"ward", {FIRE: 30}) and guard.effective(FIRE) == 90
		and not guard.set_gear([first], catalog), "NPC immunity keeps 90% and rejects equipment")
	_check(guard.set_modifier(Stats.TEMPORARY, &"curse", {FIRE: -125}) and guard.effective(FIRE) == -35,
		"NPC immunity ignores positive points but retains a signed active weakness")


func _resource_limits() -> void:
	var charm := _item(&"resource_charm")
	_property(charm, &"all", Stats.ATTRIBUTES, 2)
	_property(charm, &"health", [&"max_health"], 20)
	_property(charm, &"mana", [&"max_mana"], 10)
	var catalog := {charm.id: charm}
	var copies := [_copy(charm, &"resource_copy")]
	var stats := Stats.create()
	var pools := Pools.character(stats)
	pools.damage(20.25)
	pools.spend_mana(10.5)
	var edits: Array[bool] = []
	stats.changed.connect(func() -> void: edits.append(true))
	_check(stats.set_gear(copies, catalog) and Stats.ATTRIBUTES.all(
		func(id: StringName) -> bool: return stats.effective(id) == 12)
		and pools.max_health == 130 and pools.max_mana == 66 and pools.health == 79.75 and pools.mana == 39.5,
		"One all-attribute roll and separate HP and Mana bonuses increase only the maxima")
	var saved := stats.snapshot()
	_check(copies[0][2].magical.size() == 3 and stats.set_gear(copies, catalog) and stats.restore(saved, catalog)
		and edits.size() == 1 and pools.health == 79.75 and pools.mana == 39.5,
		"Reapplying and restoring the same records adds no event, duplicate bonus, or refill")
	pools.heal(30.0)
	var pool_changes: Array[Vector2] = []
	var observe_pools := func() -> void: pool_changes.append(Vector2(pools.health, pools.mana))
	pools.changed.connect(observe_pools)
	_check(stats.set_gear([], catalog) and pools.health == 100.0 and pools.mana == 39.5
		and pool_changes == [Vector2(100.0, 39.5)], "Removal clamps only the balance above the reduced maximum once")
	_check(stats.restore(saved, catalog) and stats.restore(saved, catalog) and edits.size() == 3
		and pools.max_health == 130 and pools.max_mana == 66 and pools.health == 100.0 and pools.mana == 39.5,
		"Two restores return maxima exactly once without healing either balance")
	pools.changed.disconnect(observe_pools)


func _requirements_and_replacement() -> void:
	var stats := Stats.create()
	var sword := [&"iron_sword", 1, Samples.KNOWN]
	var reduced := _item(&"reduced_sword", {STR: 25})
	_property(reduced, &"requirement", [], 6).reduces_requirement = STR
	_property(reduced, &"strength", [STR], 4)
	var catalog := Samples.items.duplicate()
	catalog[reduced.id] = reduced
	var second := _copy(reduced, &"reduced_copy")
	var edits: Array[Vector3i] = []
	var observe_stats := func() -> void:
		edits.append(Vector3i(stats.effective(STR), stats.qualifying(STR), stats.attack_bonus(false)))
	stats.changed.connect(observe_stats)
	_check(stats.set_base(STR, 18) and stats.set_modifier(Stats.TEMPORARY, &"potion", {STR: 25})
		and stats.set_gear([sword, second], catalog) and stats.effective(STR) == 43
		and stats.qualifying(STR) == 18 and not stats.gear_active(SWORD) and not stats.gear_active(&"reduced_copy"),
		"An item's own bonus and temporary Strength cannot activate a dormant copy")
	_check(stats.set_modifier(Stats.PERMANENT, &"training", {STR: 7}) and stats.gear_active(SWORD)
		and stats.gear_active(&"reduced_copy") and stats.effective(STR) == 56 and stats.qualifying(STR) == 31
		and stats.qualifying(STR, SWORD) == 29, "Permanent training activates both copies with self-exclusion")
	var before := stats.snapshot()
	edits.clear()
	_check(not stats.set_gear([second, [&"iron_sword", 1, Samples.UNIDENTIFIED]], catalog)
		and not stats.set_gear([second, second], catalog)
		and not stats.set_modifier(Stats.EQUIPMENT, SWORD, {STR: 4})
		and stats.snapshot() == before and edits.is_empty(),
		"Unidentified copies, duplicate IDs and conflicts with a modifier leave the active set intact")
	var malformed := before.duplicate(true)
	malformed.gear[1][2].magical[0].value = 7
	_check(not stats.restore(malformed, catalog) and stats.snapshot() == before and edits.is_empty(),
		"Reject a saved roll outside its fixed tier without changing any source")
	_check(stats.set_gear([second], catalog) and edits == [Vector3i(54, 29, 0)] and not stats.gear_active(SWORD),
		"Swap the whole set once without an intermediate removal or the old attack bonus")
	edits.clear()
	_check(stats.restore(before, catalog) and stats.restore(before, catalog) and stats.snapshot() == before
		and edits == [Vector3i(56, 31, 5)] and stats.qualifying(STR, SWORD) == 29,
		"Restore rebases effective, qualifying and scoped values from the original records once")
	stats.changed.disconnect(observe_stats)


func _dormant_cycle() -> void:
	var first := _item(&"first", {STR: 15})
	_property(first, &"dexterity", [DEX], 5)
	var second := _item(&"second", {DEX: 15})
	_property(second, &"strength", [STR], 5)
	var gear := [_copy(second, &"b"), _copy(first, &"a")]
	var catalog := {first.id: first, second.id: second}
	var stats := Stats.create()
	_check(stats.set_gear(gear, catalog) and not stats.gear_active(&"a") and not stats.gear_active(&"b"),
		"Two mutually dependent copies remain dormant without an independent qualifying source")
	_check(stats.set_modifier(Stats.PERMANENT, &"training", {STR: 5}) and stats.gear_active(&"a")
		and stats.gear_active(&"b") and stats.effective(STR) == 20 and stats.effective(DEX) == 15,
		"Independent training activates the full dependency chain even in reverse record order")
	_check(stats.remove_modifier(Stats.PERMANENT, &"training") and not stats.gear_active(&"a")
		and not stats.gear_active(&"b") and stats.qualifying(STR) == 10 and stats.effective(DEX) == 10,
		"The cycle cannot keep itself active after removing its external source")


func _scoped_and_hidden() -> void:
	var relic := _item(&"relic")
	_property(relic, &"single", [&"single_target_damage_percent"], 12)
	_property(relic, &"area", [&"area_damage_percent"], 8)
	_property(relic, &"family", [], 20).family = &"undead"
	_property(relic, &"skill", [], 2).ability = &"ward"
	_property(relic, &"quantity", [&"item_quantity"], 37)
	_property(relic, &"mixed_gold", [&"gold_find", &"item_quantity"], 13)
	var copy := _copy(relic, &"relic_copy")
	var stats := Stats.create()
	_check(stats.set_gear([copy], {relic.id: relic}) and stats.attack_bonus(false) == 12
		and stats.attack_bonus(true) == 8 and stats.attack_bonus(true, &"undead") == 28
		and stats.attack_bonus(false, &"demon") == 12 and stats.ability_ranks(&"ward") == 2
		and stats.ability_ranks(&"mend") == 0 and stats.effective(&"magic_find") == 0
		and stats.effective(&"gold_find") == 13 and stats.effective(&"item_quantity") == 50,
		"Family and attack shape bonuses, ability ranks, and loot totals stay in their own scopes")
	var inspection := relic.inventory_text(1, copy[2])
	_check("Magical · +13% Gold Find" in inspection and "Item Quantity" not in inspection
		and "37" not in inspection and "2468" not in inspection and "Magical · \n" not in inspection
		and &"item_quantity" not in Stats.PLAYER_SECONDARY and &"holy_resistance" not in Stats.PLAYER_SECONDARY,
		"Identified inspection shows the public half of a mixed roll without quantity, empty lines, or item level")


func _walking_speed() -> void:
	var boots := _item(&"walk_boots")
	_property(boots, &"speed", [&"walking_speed"], 40)
	var catalog := {boots.id: boots}
	var world := World.new({}, {}, {}, [], Rect2i(0, 0, 5, 1))
	var actor := world.add_actor()
	actor.stats = Stats.create()
	var base_speed := actor.walk.speed
	var far := Vector2i(4, 0)
	var baseline := _walk_ticks(world, actor, far)
	_check(baseline == 60 and actor.walk.tile == far, "Unmodified actor walks four flat tiles in 60 simulation ticks")
	_check(actor.stats.set_gear([_copy(boots, &"boot_copy")], catalog), "Attach one identified walking-speed source")
	var saved := actor.stats.snapshot()
	var boosted := _walk_ticks(world, actor, Vector2i.ZERO)
	_check(boosted == 43 and actor.walk.tile == Vector2i.ZERO and actor.walk.speed == base_speed,
		"+40% walking speed covers the same flat route in 43 ticks without modifying base speed")
	_check(actor.stats.set_gear([], catalog) and _walk_ticks(world, actor, far) == baseline,
		"Removing the boots returns the same route to its original duration")
	var retired := actor.stats
	actor.stats = Stats.create()
	_check(actor.stats.restore(saved, catalog) and actor.stats.restore(saved, catalog)
		and retired.set_modifier(Stats.TEMPORARY, &"retired", {&"walking_speed": 200})
		and _walk_ticks(world, actor, Vector2i.ZERO) == boosted and actor.walk.speed == base_speed,
		"Rebound and twice-restored stats reapply speed once and detach the retired source")
	world.shutdown()


func _walk_ticks(world: World, actor: Actor, goal: Vector2i) -> int:
	if not actor.move_to(goal) or actor.walk.steps_left() != 4:
		return -1
	for tick in range(1, 121):
		world.advance(STEP)
		if not actor.walk.is_moving():
			return tick if actor.walk.tile == goal and actor.walk.position == Vector2(goal) else -1
	return -1


func _visibility_and_examine() -> void:
	var door := Door.new(Vector2i(2, 0), Vector2i.RIGHT, true)
	var chest := Chest.new(Vector2i(0, 3))
	var walls := {Vector2i(-1, 0): [Vector2i.LEFT], Vector2i.ZERO: [Vector2i.UP]}
	var world := World.new({}, {door.tile: door}, walls, [chest], Rect2i(-4, -4, 10, 17))
	var actor := world.add_actor()
	actor.stats = Stats.create()
	var distant := Vector2i(3, 10)
	var past_gate := Vector2i(4, 0)
	_check(actor.can_see(Vector2i(0, 2)) and not actor.can_see(distant)
		and not actor.can_see(past_gate), "Default sight reaches near floor, but neither a distant floor nor a closed gate")
	var helmet := _item(&"sight_helmet")
	_property(helmet, &"sight", [&"sight_distance"], 4)
	_check(actor.stats.set_gear([_copy(helmet, &"helm_copy")], {helmet.id: helmet})
		and actor.stats.effective(&"sight_distance") == 12 and actor.stats.effective(&"light_radius") == 0
		and actor.can_see(distant) and not actor.can_see(Vector2i(-3, 0))
		and not actor.can_see(Vector2i(-1, -1)) and not actor.can_see(past_gate),
		"More sight changes only range and cannot see through a straight wall, diagonal corner, or closed gate")
	var opened := door.perform(&"Open").success
	for tick in 16:
		world.advance(STEP)
	_check(opened and door.is_open and not door.swinging() and actor.can_see(past_gate),
		"Opening the real gate exposes the same floor behind it")
	var closed := door.perform(&"Close").success
	for tick in 16:
		world.advance(STEP)
	_check(closed and not door.is_open and not actor.can_see(past_gate), "Closing the gate blocks the line again")
	var lamp := _item(&"carried_lamp")
	_property(lamp, &"radius", [&"light_radius"], 30)
	_property(lamp, &"duration", [&"light_duration"], 17)
	actor.stats.set_gear([_copy(helmet, &"helm_copy"), _copy(lamp, &"lamp_copy")], {helmet.id: helmet, lamp.id: lamp})
	actor.stats.set_modifier(Stats.TEMPORARY, &"shrouded", {&"sight_distance": -50})
	_check(not actor.can_see(Vector2i(0, 2)) and actor.stats.effective(&"sight_distance") == 0
		and actor.stats.effective(&"light_radius") == 30 and actor.stats.effective(&"light_duration") == 17,
		"Fixed carried light radius and duration cannot enlarge zero sight distance")
	var examined: Array[bool] = []
	actor.resolved.connect(func(target: Interactable, action: StringName, result: Interactable.Result) -> void:
		if target == chest and action == &"Examine":
			examined.append(result.success))
	var accepted := actor.interact(chest, &"Examine")
	for tick in 120:
		world.advance(STEP)
		if not examined.is_empty():
			break
	_check(accepted and examined == [true] and not chest.is_open,
		"Examine still approaches and resolves once at zero sight without opening the chest")
	world.shutdown()


func _item(id: StringName, requirements: Dictionary = {}) -> Item:
	var item := Item.new()
	item.id = id
	item.name = String(id).capitalize()
	item.individual = true
	item.requirements.assign(requirements)
	return item


func _property(item: Item, id: StringName, affected: Array, amount: int) -> Property:
	var property := Property.new()
	property.id = id
	property.stats.assign(affected)
	property.tiers[&"fixed"] = Vector2i(amount, amount)
	item.magical_properties.append(property)
	return property


func _copy(item: Item, id: StringName) -> Array:
	var rolls: Array[Dictionary] = []
	for property in item.magical_properties:
		rolls.append({"id": property.id, "tier": &"fixed", "value": property.tiers[&"fixed"].x})
	return [item.id, 1, {"instance_id": id, "level": 2468, "identified": true, "inherent": {}, "magical": rolls}]


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
