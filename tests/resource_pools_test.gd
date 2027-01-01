extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- resource_pools.

const Pools := preload("res://game/characters/resource_pools.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Manager := preload("res://game/world/world_manager.gd")

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_changes()
	_check_limits()
	_check_authored_starts()
	var manager := Manager.new()
	manager.session.pools = null
	root.add_child(manager)
	_check(manager.start() == "Invalid starting character statistics." and not manager.active_map
		and not manager.world and not manager.session.actor, "Invalid player statistics stop startup before mounting a world")
	manager.free()
	print("Resource pools tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_changes() -> void:
	var owner := Pools.character(Stats.create())
	var changes: Array[Vector2] = []
	var depletion: Array[int] = []
	var observe := func() -> void: changes.append(Vector2(owner.health, owner.mana))
	owner.changed.connect(observe)
	owner.depleted.connect(func() -> void: depletion.append(changes.size()))
	for tick in range(1, 5):
		_check(owner.damage(0.25) == 0.25 and owner.health == 100.0 - tick * 0.25
			and changes.size() == tick and depletion.is_empty(), "Quarter-point damage on tick %d" % tick)
	_check(owner.heal(1.75) == 1.0 and owner.health == 100.0 and owner.heal(0.5) == 0.0,
		"Healing near full reports only the point actually restored")
	_check(owner.spend_mana(22.75) == 22.75 and owner.mana == 27.25,
		"A valid cost removes its exact amount")
	var previous := changes.size()
	_check(not owner.can_spend_mana(27.5) and owner.spend_mana(27.5) == 0.0
		and owner.can_spend_mana(0.0) and owner.spend_mana(0.0) == 0.0
		and owner.mana == 27.25 and changes.size() == previous,
		"Unaffordable and free costs leave the pool and notifications alone")
	for invalid: float in [-0.5, NAN, INF, -INF]:
		_check(owner.damage(invalid) == 0.0 and owner.heal(invalid) == 0.0
			and not owner.can_spend_mana(invalid) and owner.spend_mana(invalid) == 0.0
			and owner.restore_mana(invalid) == 0.0 and owner.health == 100.0 and owner.mana == 27.25
			and changes.size() == previous and depletion.is_empty(), "Ignore invalid operations (%s)" % invalid)
	_check(owner.restore_mana(200.0) == 22.75 and owner.mana == 50.0
		and owner.restore_mana(1.0) == 0.0, "Mana restoration reports its actual change and stops at maximum")
	previous = changes.size()
	_check(owner.damage(100.5) == 100.0 and owner.health == 0.0 and owner.damage(1.0) == 0.0
		and changes.size() == previous + 1 and changes.back() == Vector2(0, 50)
		and depletion == [previous + 1], "Crossing zero signals once after the new value is observable")
	_check(owner.heal(0.5) == 0.5 and owner.damage(0.75) == 0.5
		and depletion == [previous + 1, previous + 3], "Healing allows a later independent depletion")
	owner.changed.disconnect(observe)


func _check_limits() -> void:
	var stats := Stats.create()
	stats.set_modifier(Stats.TEMPORARY, &"bonus", {&"max_health": 20, &"max_mana": 10})
	var owner := Pools.character(stats)
	_check(owner.health == 120.0 and owner.mana == 60.0, "Default authored starts use the effective maxima")
	stats.remove_modifier(Stats.TEMPORARY, &"bonus")
	_check(owner.health == 100.0 and owner.max_health == 100 and owner.mana == 50.0 and owner.max_mana == 50,
		"Removing a bonus clamps each current pool at its lower maximum")
	stats.set_modifier(Stats.TEMPORARY, &"bonus", {&"max_health": 20, &"max_mana": 10})
	_check(owner.health == 100.0 and owner.max_health == 120 and owner.mana == 50.0 and owner.max_mana == 60,
		"Returning a maximum bonus does not refill either pool")


func _check_authored_starts() -> void:
	var source := Stats.PLAYER.duplicate() as Stats.Definition
	source.starting_health = 17.25
	source.starting_mana = 70.0
	var owner := Pools.character(Stats.create(source))
	_check(owner != null and owner.health == 17.25 and owner.mana == 50.0,
		"A fractional authored start is retained and a start above maximum clamps")
	source.starting_health = 0.0
	source.starting_mana = 0.0
	owner = Pools.character(Stats.create(source))
	_check(owner != null and owner.health == 0.0 and owner.mana == 0.0,
		"Authored zero is a valid start and is not interpreted as full")
	for invalid: float in [NAN, INF, -INF, -0.5, -2.0]:
		source.starting_health = invalid
		var bad_health := Stats.create(source) == null
		source.starting_health = 0.0
		source.starting_mana = invalid
		_check(bad_health and Stats.create(source) == null, "Reject invalid authored starts (%s)" % invalid)
		source.starting_mana = 0.0
	owner = Pools.object(8)
	_check(Pools.object(0) == null and owner.stats == null and owner.max_mana == 0
		and owner.mana == 0.0 and not owner.can_spend_mana(0.0) and owner.spend_mana(1.0) == 0.0
		and owner.restore_mana(1.0) == 0.0 and owner.damage(0.25) == 0.25 and owner.health == 7.75,
		"An opted-in object accepts fractional damage and has no mana or character stats")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
