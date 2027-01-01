extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- combat_hit.

const Hit := preload("res://game/combat/damage_hit.gd")
const Manager := preload("res://game/world/world_manager.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Yard := preload("res://tests/fixtures/test_yard_layout.tres")
const SuiteResult := preload("res://tests/suite_result.gd")

const T := Hit.Type
const A := Hit.Action
const YARD := &"test_yard"
const FORK := &"toll_fork"
const GUARD := &"a_guard"
const WARDEN := &"z_warden"
const DOOR := &"house_door"
const FIRE := &"fire_resistance"
const BEFORE := "before.save"
const AFTER := "after.save"
const EVIDENCE := "outcome.bin"


class FixedRolls extends Hit.Rolls:
	var values: Array[float] = []
	var draws := 0

	func use(next: Array[float]) -> void:
		values.assign(next)
		draws = 0

	func unit() -> float:
		var index := draws
		draws += 1
		return values[index] if index < values.size() else 0.99


var _manager: Manager
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_install_fixture()
	_manager = Manager.new()
	root.add_child(_manager)
	if args.size() == 3 and args[0] == "read":
		_check(OS.get_process_id() != args[2].to_int(), "Read checkpoints in a fresh Godot process")
		_read_checkpoints(args[1])
	else:
		_check_contact_and_evasion()
		_check_eligibility()
		_check_critical_and_damage_ranges()
		if _ok(_manager.start(), "Mount the yard combat fixture"):
			var fresh := _manager.snapshot()
			_check_attribute_rolls(fresh)
			_check_area()
			if _ok(_manager.restore(fresh), "Reset before checking penetration"):
				_check_penetration()
			if _ok(_manager.restore(fresh), "Reset before checking hit order"):
				_check_hit_order()
			if _ok(_manager.restore(fresh), "Reset before checking invalid actions"):
				_check_rejections()
			if _ok(_manager.restore(fresh), "Reset before checking the combat save format"):
				_check_save_validation()
				_check_checkpoints()
	_manager.free()
	await process_frame
	await process_frame
	print("Combat hit tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _install_fixture() -> void:
	YardCatalog.install()
	var layout := Yard as Manager.MapInstance.Definition
	var guard := _character(GUARD, 20, 45, -25)
	var warden := _character(WARDEN, 0, 100)
	warden.damage_immunities.append(FIRE)
	layout.npcs[GUARD] = guard
	layout.npcs[WARDEN] = warden
	for placement in layout.placements:
		if placement.id == DOOR:
			placement.max_health = 100
			placement.armor = 10
			placement.resistances[FIRE] = -25


func _character(id: StringName, armor := 0, fire := 0, holy := 0) -> Stats.Definition:
	var definition := Stats.Definition.new()
	definition.id = id
	definition.name = String(id)
	definition.max_health = 1000
	definition.armor = armor
	definition.fire_resistance = fire
	definition.holy_resistance = holy
	return definition


func _check_contact_and_evasion() -> void:
	var stats := Stats.create(_character(GUARD, 20))
	var hit := Hit.new(&"swing", A.MELEE).add_range(T.PHYSICAL, 10, 15)
	hit.accuracy = 8.0
	var contact := Hit.Contact.new()
	contact.evasion = 20.0
	contact.block_chance = 50.0
	var rolls := FixedRolls.new()
	contact.connected = false
	var result := hit.calculate(true, stats, null, contact, rolls)
	_check(_miss(result, Hit.Miss.NO_CONTACT) and rolls.draws == 0,
		"Failed contact skips evasion, damage ranges, critical and block")
	contact.connected = true
	rolls.use([0.119])
	result = hit.calculate(true, stats, null, contact, rolls)
	_check(_miss(result, Hit.Miss.EVADED) and rolls.draws == 1, "An 11.9% roll evades at 20 evasion minus 8 accuracy")
	rolls.use([0.12, 0.5, 0.5])
	result = hit.calculate(true, stats, null, contact, rolls)
	_check(result != null and result.miss == Hit.Miss.NONE and result.amounts == {T.PHYSICAL: 0.0}
		and result.total == 0.0 and rolls.draws == 3,
		"A 12% roll connects, and armor stopping all damage still counts as a hit")
	hit.accuracy = 30.0
	rolls.use([0.0, 0.5])
	result = hit.calculate(true, stats, null, contact, rolls)
	_check(result != null and result.miss == Hit.Miss.NONE and rolls.draws == 2, "Accuracy floors effective evasion at zero")
	contact.evasion = 200.0
	rolls.use([0.749])
	_check(_miss(hit.calculate(true, stats, null, contact, rolls), Hit.Miss.EVADED) and rolls.draws == 1,
		"A 74.9% roll evades even with an overcap defense")
	rolls.use([0.75, 0.5, 0.5])
	result = hit.calculate(true, stats, null, contact, rolls)
	_check(result != null and result.miss == Hit.Miss.NONE and rolls.draws == 3, "Evasion caps at 75%")


func _check_attribute_rolls(fresh: Dictionary) -> void:
	var source := _manager.session.pools
	var target := _manager.active_map.pools_for(GUARD)
	var attacker := source.stats
	var defender := target.stats
	var rolls := FixedRolls.new()
	_manager.session.combat = rolls
	var contact := Hit.Contact.new()
	var hit := Hit.new(&"dexterity_trial", A.MELEE).add(T.PHYSICAL, 40)
	attacker.set_base(&"dexterity", 20)
	defender.set_base(&"dexterity", 20)
	_check(attacker.effective(&"accuracy") == 2 and defender.effective(&"evasion") == 2
		and attacker.effective(&"critical_chance") == 6, "Provisional DEX 20 yields 2 accuracy, 2 evasion and 6% critical chance")

	contact.evasion = 10.0
	defender.set_base(&"dexterity", 10)
	_compare_rolls(hit, contact, target, rolls, [0.09, 0.055], Hit.Miss.NONE, true, 40.0,
		"At +2 attacker accuracy, 9% lands at 8% evasion and 5.5% critically strikes")
	_compare_rolls(hit, contact, target, rolls, [0.07, 0.99], Hit.Miss.EVADED, false, 0.0,
		"At +2 attacker accuracy, 7% still evades at 8% instead of passing doubled accuracy")
	_compare_rolls(hit, contact, target, rolls, [0.09, 0.065], Hit.Miss.NONE, false, 20.0,
		"6.5% is above the once-derived 6% chance and would crit if added twice")

	attacker.set_base(&"dexterity", 10)
	defender.set_base(&"dexterity", 20)
	_compare_rolls(hit, contact, target, rolls, [0.11, 0.99], Hit.Miss.EVADED, false, 0.0,
		"Defender DEX evades 11% at 12% rather than 10%")
	_compare_rolls(hit, contact, target, rolls, [0.13, 0.99], Hit.Miss.NONE, false, 20.0,
		"Defender DEX permits 13% at 12% rather than evading at a doubled 14%")

	attacker.set_base(&"dexterity", 20)
	defender.set_base(&"dexterity", 10)
	attacker.set_base(&"strength", 90)
	defender.set_modifier(Stats.TEMPORARY, &"unsteady", {&"evasion": -10})
	contact.evasion = 15.0
	_compare_rolls(hit, contact, target, rolls, [0.08, 0.99], Hit.Miss.NONE, false, 20.0,
		"Signed target evasion reduces 15% contact evasion to 3% after precision; Strength adds no damage")
	_compare_rolls(hit, contact, target, rolls, [0.02, 0.99], Hit.Miss.EVADED, false, 0.0,
		"Signed target evasion still leaves a 3% evasion boundary")
	defender.remove_modifier(Stats.TEMPORARY, &"unsteady")
	attacker.set_modifier(Stats.TEMPORARY, &"blurred", {&"accuracy": -8})
	hit.accuracy = 10.0
	_compare_rolls(hit, contact, target, rolls, [0.08, 0.99], Hit.Miss.EVADED, false, 0.0,
		"Negative precision reduces local accuracy to 4% so 8% evades at 11%")
	_compare_rolls(hit, contact, target, rolls, [0.12, 0.99], Hit.Miss.NONE, false, 20.0,
		"12% clears the 11% evasion derived from signed precision")
	hit.accuracy = 1.0
	contact.evasion = 0.0
	_compare_rolls(hit, contact, target, rolls, [0.0, 0.99], Hit.Miss.NONE, true, 40.0,
		"Clamp negative combined accuracy to zero without inventing target evasion")
	_ok(_manager.restore(fresh), "Reset the fixed rolls, sources and damage before other combat cases")


func _compare_rolls(hit: Hit, contact: Hit.Contact, target: Manager.Pools, rolls: FixedRolls,
		values: Array[float], miss: Hit.Miss, critical: bool, damage: float, label: String) -> void:
	var source := _manager.session.pools
	var before := target.health
	var sequence := rolls.snapshot()
	rolls.use(values)
	var preview := hit.calculate(true, target.stats, null, contact, rolls, source.stats)
	var preview_draws := rolls.draws
	rolls.use(values)
	var preview_only := target.health == before and rolls.snapshot() == sequence
	var committed := _manager.resolve_hit(source, target, hit, contact)
	_check(preview_only and preview != null and committed != null and preview.miss == miss
		and preview.critical == critical and preview.total == damage and committed.miss == preview.miss
		and committed.critical == preview.critical and committed.amounts == preview.amounts
		and committed.total == damage and committed.removed == damage and target.health == before - damage
		and rolls.draws == preview_draws and rolls.origin == sequence.origin + 1, label)


func _check_eligibility() -> void:
	var stats := Stats.create(_character(GUARD))
	var contact := Hit.Contact.new()
	contact.evasion = 75.0
	contact.block_chance = 200.0
	contact.block_amount = 200.0
	var rolls := FixedRolls.new()
	for kind: Hit.Action in [A.MELEE, A.RANGED, A.WEAPON_ABILITY]:
		var hit := Hit.new(&"weapon", kind).add(T.PHYSICAL, 20)
		rolls.use([0.2])
		_check(_miss(hit.calculate(true, stats, null, contact, rolls), Hit.Miss.EVADED) and rolls.draws == 1,
			"%s checks evasion" % A.keys()[kind])
		rolls.use([0.8, 0.5, 0.749])
		var result := hit.calculate(true, stats, null, contact, rolls)
		_check(result != null and result.blocked and result.total == 0.0 and rolls.draws == 3,
			"%s blocks after mitigation and caps Block Amount at 100%%" % A.keys()[kind])
		hit.evadable = false
		hit.blockable = false
		rolls.use([0.5])
		result = hit.calculate(true, stats, null, contact, rolls)
		_check(result != null and result.miss == Hit.Miss.NONE and not result.blocked and result.total == 20.0
			and rolls.draws == 1, "%s respects explicit evasion and block eligibility" % A.keys()[kind])
	var spell := Hit.new(&"burst", A.SPELL).add(T.FIRE, 20)
	rolls.use([0.01])
	var result := spell.calculate(true, stats, null, contact, rolls)
	_check(result != null and result.critical and not result.blocked and result.total == 30.0 and rolls.draws == 1,
		"A spell critically strikes without evasion or block by default")
	contact.block_spells = true
	contact.block_amount = 50.0
	rolls.use([0.01, 0.749])
	result = spell.calculate(true, stats, null, contact, rolls)
	_check(result != null and result.critical and result.blocked and result.total == 15.0 and rolls.draws == 2,
		"An opted-in defender blocks a spell once")
	rolls.use([0.01, 0.75])
	result = spell.calculate(true, stats, null, contact, rolls)
	_check(result != null and not result.blocked and result.total == 30.0 and rolls.draws == 2, "Block Chance caps at 75%")
	for kind: Hit.Action in [A.CONNECTED, A.HAZARD, A.TICK]:
		rolls.use([])
		var hit := Hit.new(&"fixed", kind).add(T.PHYSICAL, 20)
		result = hit.calculate(true, stats, null, contact, rolls)
		_check(result != null and result.miss == Hit.Miss.NONE and not result.critical and not result.blocked
			and result.total == 20.0 and rolls.draws == 0, "%s bypasses statistical checks by default" % A.keys()[kind])
	var tick := Hit.new(&"special_tick", A.TICK).add(T.FIRE, 20)
	tick.can_crit = true
	rolls.use([0.01])
	result = tick.calculate(true, stats, null, contact, rolls)
	_check(result != null and result.critical and result.total == 30.0 and rolls.draws == 1,
		"An explicit periodic crit opt-in still bypasses evasion and block")


func _check_critical_and_damage_ranges() -> void:
	var stats := Stats.create(_character(GUARD, 10))
	var hit := Hit.new(&"variable", A.RANGED).add_range(T.PHYSICAL, 10, 30).add_range(T.PHYSICAL, 0, 20).add(T.FIRE, 10)
	hit.increase(T.PHYSICAL, 20).increase(T.PHYSICAL, 30)
	var rolls := FixedRolls.new()
	rolls.use([0.5, 0.25, 0.049])
	var result := hit.calculate(true, stats, null, null, rolls)
	_check(result != null and result.critical and result.amounts == {T.PHYSICAL: 46.25, T.FIRE: 15.0}
		and rolls.draws == 3, "Roll base and flat additions, add +20% and +30%, then share one 150% crit")
	rolls.use([0.5, 0.25, 0.05])
	result = hit.calculate(true, stats, null, null, rolls)
	_check(result != null and not result.critical and result.amounts == {T.PHYSICAL: 27.5, T.FIRE: 10.0}
		and rolls.draws == 3, "A 5% roll lies outside the default critical chance")
	hit.critical_chance = 140.0
	rolls.use([0.5, 0.25, 1.0])
	result = hit.calculate(true, stats, null, null, rolls)
	_check(result != null and result.critical and result.total == 61.25 and rolls.draws == 3,
		"100% effective critical chance succeeds at the top roll with the same multiplier")
	var contact := Hit.Contact.new()
	contact.block_chance = 75.0
	contact.block_amount = 100.0
	contact.incoming_percent = 80.0
	var fixed := Hit.new(&"pure_true", A.MELEE).add(T.TRUE, 40).increase(T.TRUE, 50)
	rolls.use([])
	result = fixed.calculate(true, stats, null, contact, rolls)
	_check(result != null and not result.critical and not result.blocked and result.total == 40.0 and rolls.draws == 0,
		"Pure True damage bypasses increases, critical, defenses, block and incoming damage")


func _check_area() -> void:
	var player := _manager.session.pools
	var guard := _manager.active_map.pools_for(GUARD)
	var warden := _manager.active_map.pools_for(WARDEN)
	var rolls := FixedRolls.new()
	_manager.session.combat = rolls
	var contact := Hit.Contact.new()
	var spell := Hit.new(&"area", A.SPELL).add(T.FIRE, 20).add(T.TRUE, 4)
	rolls.use([0.03, 0.79])
	var reverse := _manager.resolve_hits(player, spell, {warden: contact, guard: contact})
	if not _check(reverse.size() == 2, "Resolve an area against two independent target IDs"):
		return
	_check(reverse[0].target_id == GUARD and reverse[1].target_id == WARDEN and reverse[0].critical
		and not reverse[1].critical and reverse[0].amounts == {T.FIRE: 16.5, T.TRUE: 4.0}
		and reverse[1].amounts == {T.FIRE: 2.0, T.TRUE: 4.0} and rolls.draws == 2,
		"Stable target order assigns one separate roll per victim")
	_check(reverse[0].origin == reverse[1].origin and reverse[0].attack_id == &"area"
		and reverse[0].action == A.SPELL and reverse[0].source_id == player.owner_id
		and reverse[0].map_id == YARD and reverse[0].instance_id == _manager.active_map.surface.instance_id,
		"Both results identify their targets and the same attack, origin and live map")
	rolls.use([0.03, 0.79])
	var forward := _manager.resolve_hits(player, spell, {guard: contact, warden: contact})
	_check(forward.size() == 2 and forward[0].amounts == reverse[0].amounts and forward[1].amounts == reverse[1].amounts
		and forward[0].origin != reverse[0].origin and rolls.draws == 2,
		"Reversing the input order leaves rolls and outcomes assigned to the same targets")


func _check_penetration() -> void:
	var player := _manager.session.pools
	var guard := _manager.active_map.pools_for(GUARD)
	var warden := _manager.active_map.pools_for(WARDEN)
	var door := _manager.active_map.pools_for(DOOR)
	var fire := Hit.new(&"fire", A.SPELL).add(T.FIRE, 100)
	fire.can_crit = false
	guard.stats.set_modifier(Stats.PERMANENT, &"ward", {FIRE: 75})
	fire.penetration[T.FIRE] = 30.0
	var defense := guard.stats.snapshot()
	var result := _manager.resolve_hit(player, guard, fire)
	_check(_total(result, 55.0) and guard.stats.snapshot() == defense and guard.stats.effective(FIRE) == 75,
		"100 Fire against +120% uses the 75% cap before applying 30 penetration")
	warden.stats.set_modifier(Stats.TEMPORARY, &"curse", {FIRE: -20})
	fire.penetration[T.FIRE] = 15.0
	defense = warden.stats.snapshot()
	result = _manager.resolve_hit(player, warden, fire)
	_check(_total(result, 45.0) and warden.stats.snapshot() == defense and warden.stats.effective(FIRE) == 70,
		"100 Fire against 90% minus 20 reduction then 15 penetration deals 45")
	fire.penetration.clear()
	result = _manager.resolve_hit(guard, warden, fire)
	_check(_total(result, 30.0) and result.source_id == GUARD, "Another attacker sees the same reduction with no penetration")
	fire.penetration[T.FIRE] = 5.0
	var contact := Hit.Contact.new()
	contact.evasion = 75.0
	contact.block_chance = 75.0
	contact.block_amount = 100.0
	var rolls := FixedRolls.new()
	_manager.session.combat = rolls
	var strike := Hit.new(&"door_strike", A.MELEE).add(T.FIRE, 100)
	strike.can_crit = false
	strike.penetration.assign(fire.penetration)
	result = _manager.resolve_hit(player, door, strike, contact)
	_check(_total(result, 130.0) and result.removed == 100.0 and result.depleted and rolls.draws == 0,
		"A breakable object ignores evasion and block and takes 130 against -25% with 5 penetration")
	var physical := Hit.new().add(T.PHYSICAL, 10)
	physical.armor_penetration = 30.0
	_check(_total(_manager.resolve_hit(player, guard, physical), 10.0) and guard.stats.effective(&"armor") == 20,
		"Armor penetration cannot leave negative armor or change later defense")


func _check_hit_order() -> void:
	var player := _manager.session.pools
	var guard := _manager.active_map.pools_for(GUARD)
	var door := _manager.active_map.pools_for(DOOR)
	var rolls := FixedRolls.new()
	_manager.session.combat = rolls
	var high_block := Hit.Contact.new()
	high_block.block_chance = 50.0
	high_block.block_amount = 50.0
	var swing := Hit.new(&"rear_swing", A.MELEE).add(T.PHYSICAL, 40).add(T.FIRE, 20)
	swing.armor_penetration = 10.0
	swing.penetration[T.FIRE] = 5.0
	var changes: Array[float] = []
	var nested: Array[Hit.Result] = []
	var watch := func() -> void:
		changes.append(guard.health)
		nested.append(_manager.resolve_hit(player, door, swing, high_block))
	guard.changed.connect(watch)
	rolls.use([0.01, 0.01])
	var result := _manager.resolve_hit(player, guard, swing, high_block)
	guard.changed.disconnect(watch)
	_check(_total(result, 34.0) and result.amounts == {T.PHYSICAL: 25.0, T.FIRE: 9.0}
		and result.critical and result.blocked and rolls.draws == 2 and result.removed == 34.0,
		"The supplied rear strike crits, penetrates defenses and blocks down to 34")
	_check(changes == [guard.max_health - 34.0] and nested == [null] and door.health == 100.0,
		"One HP change fires per hit and a listener cannot start another synchronous hit")
	high_block.incoming_percent = 50.0
	rolls.use([0.01, 0.01])
	result = _manager.resolve_hit(player, guard, swing, high_block)
	_check(_total(result, 51.0) and result.amounts == {T.PHYSICAL: 37.5, T.FIRE: 13.5},
		"+50% incoming damage applies after block")
	swing.add(T.TRUE, 40)
	rolls.use([0.01, 0.01])
	result = _manager.resolve_hit(player, guard, swing, high_block)
	_check(_total(result, 91.0) and result.amounts == {T.PHYSICAL: 37.5, T.FIRE: 13.5, T.TRUE: 40.0}
		and result.removed == 91.0 and result.amounts.is_read_only() and rolls.draws == 2,
		"Adding 40 True yields 91 and a single read-only record of the final typed damage")
	var mark := Hit.Contact.new()
	mark.smited = true
	var marked := Hit.new().add(T.PHYSICAL, 40).add(T.FIRE, 20)
	_check(_manager.resolve_hit(player, guard, marked, mark).amounts == {T.HOLY: 50.0, T.FIRE: 11.0},
		"Smited replaces Physical with Holy before defeating armor and leaves Fire alone")
	_check(_manager.resolve_hit(guard, player, marked, mark).amounts == {T.PHYSICAL: 40.0, T.FIRE: 20.0},
		"A supplied Smited mark cannot grant Holy damage to an NPC")


func _check_rejections() -> void:
	var player := _manager.session.pools
	var guard := _manager.active_map.pools_for(GUARD)
	var warden := _manager.active_map.pools_for(WARDEN)
	var rolls := _manager.session.combat
	rolls.rng.seed = 987654
	var before := _manager.snapshot()
	var contact := Hit.Contact.new()
	var spell := Hit.new(&"burst", A.SPELL).add_range(T.FIRE, 20, 40)
	var holy := Hit.new(&"holy", A.MELEE).add(T.FIRE, 5).add(T.HOLY, 8)
	var missing := Hit.Contact.new()
	missing.connected = false
	var no_contact := _manager.resolve_hit(player, guard, spell, missing)
	_check(_miss(no_contact, Hit.Miss.NO_CONTACT) and rolls.rng.state == before.combat.state
		and _manager.snapshot().pools == before.pools, "A combat miss keeps HP and the next random draw intact")
	before = _manager.snapshot()
	_check(holy.valid_for(true) and not holy.valid_for(false) and _manager.resolve_hit(guard, player, holy) == null,
		"Definition validation and execution both reject mixed Holy damage from NPCs")
	var invalid := Hit.Contact.new()
	invalid.evasion = INF
	_check(_manager.resolve_hits(player, spell, {guard: contact, warden: invalid}).is_empty()
		and _manager.snapshot() == before, "Malformed contact rejects a whole area before rolling")
	var stale := Manager.Pools.character(Stats.create(_character(&"detached")))
	_check(_manager.resolve_hits(player, spell, {guard: contact, stale: contact}).is_empty()
		and _manager.resolve_hit(stale, guard, spell) == null and _manager.snapshot() == before,
		"Unowned pools cannot cause an earlier live victim or the RNG to change")
	var overflow := Hit.new(&"overflow", A.SPELL).add_range(T.FIRE, 1.0e307, 2.0e307)
	invalid.evasion = 0.0
	invalid.incoming_percent = 100000.0
	var guard_updates: Array[bool] = []
	var watch := func() -> void: guard_updates.append(true)
	guard.changed.connect(watch)
	_check(_manager.resolve_hits(player, overflow, {guard: contact, warden: invalid}).is_empty()
		and _manager.snapshot() == before and guard_updates.is_empty(),
		"Overflow on the last victim rolls back earlier random draws and publishes no HP changes")
	guard.changed.disconnect(watch)
	var reference := RandomNumberGenerator.new()
	reference.seed = before.combat.seed
	reference.state = before.combat.state
	_check(rolls.unit() == reference.randf(), "A failed action leaves the very next random draw unchanged")


func _check_save_validation() -> void:
	var current := _manager.snapshot()
	_check(current.version == Snapshot.VERSION and current.combat.keys().size() == 3,
		"The current checkpoint stores the combat stream and origin")
	var before := current.duplicate(true)
	var stream := _manager.session.combat
	_check(_manager.restore(current, true).is_empty() and _manager.session.combat == stream
		and _manager.snapshot() == before and current == before, "Check-only validation preserves live stream, HP and input")
	var malformed := current.duplicate(true)
	malformed.erase("combat")
	_check(not _manager.restore(malformed).is_empty() and _manager.snapshot() == before,
		"The current envelope must have combat data")
	for bad in [{}, {"seed": 1.5, "state": 1, "origin": 0}, {"seed": 1, "state": "1", "origin": 0},
			{"seed": 1, "state": 1, "origin": -1}, {"seed": 1, "state": 1, "origin": Hit.Rolls.LAST_ORIGIN + 1}]:
		malformed.combat = bad
		_check(_manager.restore(malformed).contains("combat") and _manager.snapshot() == before,
			"Reject malformed combat state %s without replacing the live sequence" % str(bad))
	var previous := current.duplicate(true)
	previous.version = 23
	var next := _manager.session.combat.unit()
	_check(_manager.restore(previous).is_empty() and _manager.snapshot() == current
		and _manager.session.combat.unit() == next, "Version 23 restores the exact combat stream and next draw")
	var legacy := current.duplicate(true)
	legacy.version = 22
	legacy.erase("combat")
	var expected := Hit.Rolls.new()
	expected.rng.seed = Hit.Rolls.LEGACY_SEED
	for attempt in 2:
		_check(_manager.restore(legacy).is_empty() and _manager.snapshot().combat == expected.snapshot()
			and _manager.snapshot().pools == current.pools, "Legacy v22 supplies the same initial combat stream on restore %d" % (attempt + 1))
		_manager.session.combat.unit()


func _check_checkpoints() -> void:
	var folder := ProjectSettings.globalize_path("user://combat-hit-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if not _check(DirAccess.make_dir_absolute(folder) == OK, "Create an isolated checkpoint directory"):
		return
	_manager.session.combat.rng.seed = 3487291
	_manager.session.combat.unit()
	var before := _manager.snapshot()
	if _ok(_manager.write_snapshot(folder.path_join(BEFORE)), "Write the pre-hit checkpoint"):
		var result := _random_hit()
		var after := _manager.snapshot()
		if _check(result != null and result.removed > 0.0 and after.combat.state != before.combat.state,
				"Commit a randomized hit after saving the partially advanced sequence") \
				and _ok(_manager.write_snapshot(folder.path_join(AFTER)), "Write the post-hit checkpoint"):
			var oracle := FileAccess.open(folder.path_join(EVIDENCE), FileAccess.WRITE)
			if _check(oracle != null, "Open the fresh process evidence file"):
				oracle.store_var({"outcome": _result_values(result), "next": _manager.session.combat.unit()})
				oracle.close()
				_check_travel()
				_read_checkpoints(folder)
				_check_fresh_reader(folder)
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _random_hit() -> Hit.Result:
	var hit := Hit.new(&"seeded_attack", A.RANGED).add_range(T.FIRE, 20, 50).add(T.TRUE, 0.25)
	hit.critical_chance = 60.0
	return _manager.resolve_hit(_manager.session.pools, _manager.active_map.pools_for(GUARD), hit)


func _check_travel() -> void:
	var before := _manager.snapshot()
	var stream := _manager.session.combat
	var guard := _manager.active_map.pools_for(GUARD)
	if _ok(_manager.replace_map(FORK), "Travel to unload the wounded combat target"):
		var away := _manager.snapshot()
		_check(away.combat == before.combat and _manager.session.combat == stream
			and _manager.resolve_hit(_manager.session.pools, guard, Hit.new().add(T.FIRE, 1)) == null
			and _manager.snapshot() == away, "Travel preserves combat state and rejects a stale target without consuming rolls")
		if _ok(_manager.replace_map(YARD), "Return to the same wounded combat target"):
			_check(_manager.snapshot().combat == before.combat and _manager.snapshot().pools == before.pools,
				"The same sequence and journaled wounds survive the return")


func _read_checkpoints(folder: String) -> void:
	var file := FileAccess.open(folder.path_join(EVIDENCE), FileAccess.READ)
	if not _check(file != null, "Read recorded damage and next roll"):
		return
	var expected: Dictionary = file.get_var()
	file.close()
	var after := {}
	if not _ok(Snapshot.read(folder.path_join(AFTER), after), "Read the saved post-hit state"):
		return
	for attempt in range(1, 3):
		if _ok(_manager.load_snapshot(folder.path_join(AFTER)), "Load the post-hit save (%d/2)" % attempt):
			_check(_manager.snapshot() == after and _manager.session.combat.unit() == expected.next,
				"Post-hit save keeps wounds and the next draw without replaying the attack")
		if _ok(_manager.load_snapshot(folder.path_join(BEFORE)), "Load the pre-hit save (%d/2)" % attempt):
			var result := _random_hit()
			_check(result != null and _result_values(result) == expected.outcome and _manager.snapshot() == after
				and _manager.session.combat.unit() == expected.next,
				"Reissuing the same hit reproduces its identity, typed outcome, health and next roll")


func _check_fresh_reader(folder: String) -> void:
	var log_path := folder.path_join("reader.log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path,
		"--fixed-fps", "60", "--quit-after", "10000", "--script", get_script().resource_path,
		"--", "read", folder, str(OS.get_process_id())])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Launch the checkpoint reader"):
		return
	var deadline := Time.get_ticks_msec() + 30000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var result := SuiteResult.new(log, code)
	if not _check(not timed_out and result.error.is_empty(), "Fresh process passes %d checkpoint checks" % result.passed):
		print("Reader diagnostic %s\n%s" % [result.error, log])


func _result_values(result: Hit.Result) -> Array:
	return [result.source_id, result.target_id, result.map_id, result.instance_id, result.attack_id, result.origin,
		result.action, result.miss, result.critical, result.blocked, result.amounts, result.total, result.removed, result.depleted]


func _miss(result: Hit.Result, reason: Hit.Miss) -> bool:
	return result != null and result.miss == reason and result.amounts.is_empty() and result.total == 0.0 \
		and result.removed == 0.0 and not result.critical and not result.blocked and not result.depleted


func _total(result: Hit.Result, total: float) -> bool:
	return result != null and result.miss == Hit.Miss.NONE and result.total == total


func _ok(error: String, label: String) -> bool:
	return _check(error.is_empty(), label if error.is_empty() else label + " — " + error)


func _check(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
	return condition
