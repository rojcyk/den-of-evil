extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- character_stats.

const Stats := preload("res://game/characters/character_stats.gd")
const Definition := preload("res://game/characters/character_definition.gd")
const World := preload("res://game/world/world_simulation.gd")
const STR := &"strength"
const DEX := &"dexterity"
const RING := &"ring"
const CANDIDATE := &"breastplate"
const HOLY := &"holy_resistance"
const FIRE := &"fire_resistance"

var _passing := 0
var _failing := 0


func _initialize() -> void:
	_requirements()
	_source_ownership()
	_npc_and_secondary_values()
	_player_defenses()
	_target_defenses()
	print("Character statistics tests: %d passed, %d failed" % [_passing, _failing])
	quit(1 if _failing else 0)


func _requirements() -> void:
	var stats := Stats.create()
	var requirement := {STR: 50}
	_record(stats.set_base(STR, 40) and stats.effective(STR) == 40
		and not stats.meets_requirements(requirement, CANDIDATE), "Base Strength 40 fails a requirement of 50")
	_record(stats.set_modifier(Stats.EQUIPMENT, RING, {STR: 10})
		and stats.effective(STR) == 50 and stats.qualifying(STR, CANDIDATE) == 50
		and stats.meets_requirements(requirement, CANDIDATE),
		"A separate equipped ring makes the breastplate requirement pass at exactly 50")
	_record(stats.remove_modifier(Stats.EQUIPMENT, RING) and stats.effective(STR) == 40
		and not stats.meets_requirements(requirement, CANDIDATE), "Removing the ring returns Strength and eligibility to baseline")
	_record(stats.set_modifier(Stats.TEMPORARY, &"potion", {STR: 10}) and stats.effective(STR) == 50
		and stats.qualifying(STR, CANDIDATE) == 40 and not stats.meets_requirements(requirement, CANDIDATE),
		"A potion raises effective Strength to 50 but supplies none toward the requirement")
	_record(stats.remove_modifier(Stats.TEMPORARY, &"potion") and stats.effective(STR) == 40
		and stats.set_modifier(Stats.EQUIPMENT, CANDIDATE, {STR: 10}) and stats.effective(STR) == 50
		and stats.qualifying(STR, CANDIDATE) == 40 and not stats.meets_requirements(requirement, CANDIDATE),
		"A candidate breastplate cannot use its own bonus to qualify")
	_record(stats.set_modifier(Stats.PERMANENT, &"training", {STR: 9})
		and stats.qualifying(STR, CANDIDATE) == 49 and not stats.meets_requirements(requirement, CANDIDATE)
		and stats.set_modifier(Stats.PERMANENT, &"training", {STR: 10})
		and stats.qualifying(STR, CANDIDATE) == 50 and stats.meets_requirements(requirement, CANDIDATE),
		"Permanent training counts with the candidate excluded and crosses the boundary from 49 to 50")
	_record(stats.remove_modifier(Stats.EQUIPMENT, CANDIDATE) and stats.remove_modifier(Stats.PERMANENT, &"training")
		and stats.effective(STR) == 40 and not stats.meets_requirements(requirement, CANDIDATE),
		"Removing the candidate and training leaves the original base and eligibility")


func _source_ownership() -> void:
	var stats := Stats.create()
	var edits: Array[bool] = []
	stats.changed.connect(func() -> void: edits.append(true))
	var bundle := {STR: 3, DEX: 2}
	_record(stats.set_modifier(Stats.PERMANENT, &"training", bundle) and edits.size() == 1
		and stats.set_modifier(Stats.PERMANENT, &"training", bundle) and edits.size() == 1
		and stats.contribution(Stats.PERMANENT, STR) == 3,
		"One new source emits once and repeating it adds neither a bonus nor an event")
	bundle[STR] = 900
	_record(stats.set_modifier(Stats.PERMANENT, &"second_lesson", {STR: 2})
		and stats.contribution(Stats.PERMANENT, STR) == 5
		and stats.set_modifier(Stats.PERMANENT, &"training", {STR: 4})
		and stats.contribution(Stats.PERMANENT, STR) == 6 and stats.contribution(Stats.PERMANENT, DEX) == 0
		and stats.base(DEX) == stats.definition.dexterity and edits.size() == 3,
		"Source inputs are detached and a replacement removes omitted properties without touching other sources")
	var saved := stats.snapshot()
	var restored := Stats.create()
	_record(restored.restore(saved) and restored.snapshot() == saved,
		"A standalone restore preserves the exact base and source bundles")
	saved.permanent[&"training"][STR] = 42
	_record(stats.snapshot() == restored.snapshot() and stats.contribution(Stats.PERMANENT, STR) == 6,
		"Editing a checkpoint after capture and restore cannot mutate either statistics object")
	var invalid := stats.snapshot()
	var before := stats.snapshot()
	invalid.base[STR] = 999
	invalid.temporary[&"bad"] = {STR: 2.5}
	_record(not stats.restore(invalid) and not stats.set_modifier(Stats.PERMANENT, &"", {STR: 1})
		and not stats.set_base(STR, -1) and stats.snapshot() == before and edits.size() == 3,
		"An invalid source or base changes neither data nor signals, even after valid fields in the same restore")


func _npc_and_secondary_values() -> void:
	var authored := Definition.new()
	authored.id = &"test_guard"
	authored.strength = 18
	authored.dexterity = 12
	authored.vitality = 6
	authored.intelligence = 4
	authored.willpower = 8
	authored.max_health = 21
	authored.max_mana = 11
	authored.health_per_vitality = 7
	authored.mana_per_intelligence = 4
	authored.armor = 9
	authored.fire_resistance = -12
	var world := World.new({}, {}, {}, [], Rect2i(0, 0, 2, 1))
	var first := world.add_actor(Vector2i.ZERO)
	var second := world.add_actor(Vector2i.RIGHT)
	if not _record(first and second and not first.inventory and not second.inventory,
			"Register two actors without an inventory in a small simulation"):
		world.shutdown()
		return
	first.stats = Stats.create(authored)
	second.stats = Stats.create(authored)
	if not _record(first.stats and second.stats and first.stats != second.stats
			and first.stats.definition == authored and second.stats.definition == authored,
			"Two NPCs create independent statistics from the same authored Resource"):
		world.shutdown()
		return
	var one := first.stats
	var two := second.stats
	_record(one.effective(STR) == 18 and one.effective(DEX) == 12 and one.effective(&"vitality") == 6
		and one.effective(&"intelligence") == 4 and one.effective(&"willpower") == 8,
		"An NPC starts with all five authored attributes")
	var effect := {STR: 5, &"vitality": 2, &"intelligence": 3, &"armor": -4, &"fire_resistance": 120}
	_record(one.set_modifier(Stats.TEMPORARY, &"boon", effect)
		and one.effective(STR) == 23 and two.effective(STR) == 18 and authored.strength == 18
		and not first.inventory and not second.inventory
		and not one.set_modifier(Stats.EQUIPMENT, RING, {STR: 10}),
		"An NPC can gain a bonus independently without equipment, inventory or a definition edit")
	_record(one.effective(&"max_health") == 77 and two.effective(&"max_health") == 63
		and one.effective(&"max_mana") == 39 and two.effective(&"max_mana") == 27
		and one.effective(&"armor") == 5 and two.effective(&"armor") == 9,
		"Health, mana and armor use the authored tuning and the current modifiers")
	_record(one.effective(&"fire_resistance") == 75 and two.effective(&"fire_resistance") == -12
		and one.set_modifier(Stats.PERMANENT, &"penalty", {&"fire_resistance": -50})
		and one.effective(&"fire_resistance") == 58
		and one.remove_modifier(Stats.TEMPORARY, &"boon")
		and one.effective(&"fire_resistance") == -62 and one.effective(&"max_health") == 63,
		"Signed resistances sum before the 75 percent cap and removing a boon restores derived values")
	world.shutdown()


func _player_defenses() -> void:
	var authored := Stats.PLAYER.duplicate() as Definition
	authored.holy_resistance = 20
	_record(Stats.create(authored) == null, "Reject authored player Holy resistance")
	authored.holy_resistance = 0
	authored.damage_immunities.append(HOLY)
	_record(Stats.create(authored) == null, "Reject authored player Holy immunity")
	authored.damage_immunities.assign([FIRE])
	var stats := Stats.create(authored)
	if not _record(stats != null and stats.effective(FIRE) == 90,
			"An explicit player immunity to a supported element still grants 90%"):
		return
	var revisions: Array[bool] = []
	stats.changed.connect(func() -> void: revisions.append(true))
	for kind: StringName in Stats.KINDS:
		var before := stats.snapshot()
		var events := revisions.size()
		var invalid := before.duplicate(true)
		invalid[kind][RING] = {STR: 4, HOLY: 20}
		var rejected := not stats.restore(invalid) and not stats.set_modifier(kind, RING, {HOLY: 20}) \
			and not stats.set_modifier(kind, RING, {STR: 4, HOLY: 20})
		_record(rejected and stats.snapshot() == before and revisions.size() == events
			and stats.base(HOLY) == 0 and stats.effective(HOLY) == 0 and stats.contribution(kind, HOLY) == 0,
			"Player %s rejects Holy-only and mixed bonuses without storing a total or emitting changes" % kind)
		_record(stats.set_modifier(kind, RING, {STR: 4}) and stats.contribution(kind, STR) == 4
			and revisions.size() == events + 1, "The same player %s source can supply Strength" % kind)


func _target_defenses() -> void:
	var human := Definition.new()
	human.id = &"human_guard"
	human.holy_resistance = 50
	var stats := Stats.create(human)
	_record(stats != null and stats.base(HOLY) == 50 and stats.effective(HOLY) == 50,
		"An authored Human NPC has 50% Holy resistance")
	if stats == null:
		return
	_record(stats.set_modifier(Stats.PERMANENT, &"ward", {HOLY: 100}) and stats.effective(HOLY) == 75
		and stats.set_modifier(Stats.TEMPORARY, &"curse", {HOLY: -90}) and stats.effective(HOLY) == 60,
		"Ordinary overcap bonuses never grant immunity and signed totals apply before the cap")
	var exceptional := human.duplicate() as Definition
	exceptional.damage_immunities.append(HOLY)
	var immune := Stats.create(exceptional)
	_record(immune != null and immune.effective(HOLY) == 90
		and immune.set_modifier(Stats.PERMANENT, &"ward", {HOLY: 100}) and immune.effective(HOLY) == 90
		and immune.set_modifier(Stats.TEMPORARY, &"curse", {HOLY: -20}) and immune.effective(HOLY) == 70,
		"Explicit Holy immunity on a target starts at 90% and remains reducible without counting extra bonuses")


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passing += 1
		print("PASS ", label)
	else:
		_failing += 1
		printerr("FAIL ", label)
	return passed
