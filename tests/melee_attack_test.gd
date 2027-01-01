extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- melee_attack.

const World := preload("res://game/world/world_simulation.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const Melee := preload("res://game/combat/melee.gd")
const Target := preload("res://game/world/interactable.gd")
const Mobile := preload("res://game/combat/melee_target.gd")
const Hit := preload("res://game/combat/damage_hit.gd")
const Door := preload("res://game/world/door.gd")
const Game := preload("res://game/main.gd")
const GraveWatch := preload("res://game/combat/grave_watch.tscn")
const Inputs := preload("res://tests/viewport_input.gd")
const SuiteResult := preload("res://tests/suite_result.gd")

const STEP := 1.0 / 60.0
const BOUNDS := Rect2i(-5, -4, 12, 9)
const RATE := 1.8
const WATCH := Vector2i(-11, -7)
const PREFS := "settings.cfg"
const BEFORE := "windup.save"
const AFTER := "recovery.save"
const NO_DOORS: Dictionary[Vector2i, Door] = {}


class WideTarget extends Target:
	func _init() -> void:
		super(Vector2i.ZERO, Vector2i.DOWN, "Wide target", {
			Vector2i.ZERO: true, Vector2i.RIGHT: true, Vector2i(2, 0): true,
		})
		placement_id = &"wide"
		damage_owner = Health.object(160)

	func actions() -> Array[StringName]:
		return with_attack([EXAMINE])

	func action_cells(_action: StringName) -> Array[Vector2i]:
		return [Vector2i.DOWN]


class Exercise:
	var world: World
	var attacker: Actor
	var victim: Actor
	var proxy: Mobile
	var positions: Array[Vector2i] = []
	var outcomes: Array[Hit.Result] = []
	var draws := Hit.Rolls.new()

	func player(at: Vector2i) -> void:
		attacker = world.add_actor(at)
		attacker.pools = Target.Health.character(Hit.Stats.create())
		attacker.melee.hit = Hit.new(&"practice", Hit.Action.MELEE).add(Hit.Type.PHYSICAL, 7.0)
		attacker.melee.hit.can_crit = false
		attacker.melee.period = 1.0 / RATE
		attacker.melee.commit = resolve
		attacker.melee.resolved.connect(record)

	func opponent(id: StringName, at: Vector2i) -> Mobile:
		var actor := world.add_actor(at)
		var definition := Hit.Stats.Definition.new()
		definition.id = id
		definition.max_health = 1000
		actor.stats = Hit.Stats.create(definition)
		var mobile := Mobile.new(id, at, actor.pools, String(id))
		world.bind_mobile(actor, mobile)
		if id == &"target":
			victim = actor
			proxy = mobile
		return mobile

	func resolve(owner: Target.Health, hit: Hit, contact: Hit.Contact) -> Hit.Result:
		# Standalone tests use the shared calculation. The scene tests exercise WorldManager's commit.
		var placement: MapPlacement
		if not owner.stats:
			placement = MapPlacement.new()
			placement.kind = MapPlacement.Kind.CHEST
			placement.max_health = owner.max_health
		var result := hit.calculate(true, owner.stats, placement, contact, draws)
		if result and result.total > 0.0:
			result.removed = owner.damage(result.total)
			result.depleted = owner.health == 0.0
		return result

	func record(victim_target: Target, result: Hit.Result) -> void:
		outcomes.append(result)
		positions.append(attacker.walk.direction)
		result.target_id = victim_target.placement_id

	func advance(ticks: int) -> void:
		for tick in ticks:
			world.advance(STEP)

	func release() -> void:
		world.shutdown()


class Clock extends Node:
	var exercise: Exercise
	var ticks := 0
	var frames := 0
	var starts: Array[int] = []

	func _ready() -> void:
		exercise.attacker.melee.started.connect(func() -> void: starts.append(ticks))

	func _physics_process(delta: float) -> void:
		ticks += 1
		exercise.world.advance(delta)

	func _process(_delta: float) -> void:
		frames += 1


var _passes := 0
var _fails := 0
var _scenario: Node
var _game: Game
var _folder: String
var _outcomes: Array[Hit.Result] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "cadence":
		await _cadence_trial(args[1])
	elif args.size() == 2 and args[0] == "resume":
		_folder = args[1]
		await _mount()
		_check_restart_files()
		await _unmount()
	else:
		_check_reach()
		_check_contact_revalidation()
		_check_neutral_actions()
		_check_cancellation()
		_check_removal()
		_folder = ProjectSettings.globalize_path("user://melee-attack-%s-%s" % [
			OS.get_process_id(), Time.get_ticks_usec()])
		if _check(DirAccess.make_dir_absolute(_folder) == OK, "Create isolated melee test files"):
			_compare_render_rates()
			await _mount()
			await _check_mouse_path()
			_check_pause_and_damage()
			_check_lethal()
			_check_overlapping_checkpoints()
			_check_checkpoints()
			await _unmount()
			_fresh_process()
			_check_cleanup(_folder)
	print("Melee attack tests: %d passed, %d failed" % [_passes, _fails])
	quit(1 if _fails else 0)


func _exercise(attack_tile := Vector2i.ZERO, target_tile := Vector2i.RIGHT,
		blockers := {}, gates := {}, bounds := BOUNDS) -> Exercise:
	var result := Exercise.new()
	var passages: Dictionary[Vector2i, Door] = {}
	passages.assign(gates)
	result.world = World.new(blockers, passages, {}, [], bounds)
	result.player(attack_tile)
	result.opponent(&"target", target_tile)
	return result


func _check_reach() -> void:
	for x in range(-1, 2):
		for z in range(-1, 2):
			var side := Vector2i(x, z)
			if side == Vector2i.ZERO:
				continue
			var practice := _exercise(side, Vector2i.ZERO)
			var accepted := practice.attacker.interact(practice.proxy, &"Attack")
			practice.advance(20)
			_check(accepted and practice.outcomes.size() == 1
				and practice.outcomes[0].removed == 7.0 and practice.positions == [-side]
				and practice.attacker.walk.tile == side, "Strike from adjacent direction %s" % side)
			practice.release()

	var wide := WideTarget.new()
	var exercise := Exercise.new()
	exercise.world = World.new({}, NO_DOORS, {}, [wide], BOUNDS)
	exercise.player(Vector2i(3, 0))
	var accepted := exercise.attacker.interact(wide, &"Attack")
	exercise.advance(20)
	_check(accepted and exercise.attacker.walk.tile == Vector2i(3, 0)
		and exercise.outcomes.size() == 1 and exercise.outcomes[0].removed == 7.0
		and exercise.positions == [Vector2i.LEFT], "Attack reaches the occupied edge of a three-tile target")
	exercise.release()

	var barrier := Door.new(Vector2i.ZERO, Vector2i.RIGHT, true)
	var sealed := _exercise(Vector2i.ZERO, Vector2i.RIGHT, {}, {Vector2i.ZERO: barrier}, Rect2i(0, 0, 2, 1))
	_check(not sealed.world.grid.melee_link(Vector2i.ZERO, Vector2i.RIGHT, 0, false),
		"A shut unlocked gate never qualifies as melee contact")
	sealed.release()

	var around := _exercise(Vector2i.ZERO, Vector2i.ONE, {Vector2i.RIGHT: &"blocked", Vector2i.DOWN: &"blocked"},
		{}, Rect2i(0, 0, 2, 2))
	_check(not around.attacker.interact(around.proxy, &"Attack"), "A blocked diagonal rejects Attack")
	around.advance(60)
	_check(around.outcomes.is_empty() and around.attacker.walk.tile == Vector2i.ZERO, "No contact sneaks past a corner")
	around.release()
	_check_stacked_surfaces()


func _check_stacked_surfaces() -> void:
	var coverage := World.Region.Index.new(Rect2i(-3, -3, 7, 7))
	var deck := World.Region.Surface.new()
	deck.id = &"deck"
	deck.bounds = Rect2i(0, -1, 1, 3)
	deck.joins = {Vector2i(0, -1): Vector2i(0, -2)}
	if not _check(coverage.add_surface(&"standalone", deck).is_empty(), "Create overlapping connected surfaces"):
		return
	var exercise := Exercise.new()
	exercise.world = World.new({}, NO_DOORS, {}, [], BOUNDS,
		World.Location.Surface.new(&"standalone", &"stacked", &"ground"), coverage)
	exercise.player(Vector2i.ZERO)
	var layer := exercise.world.surfaces.get_surface(&"deck")
	var above := exercise.world.add_actor_at(layer.at(Vector2i.ZERO))
	if _check(above != null, "Put the second actor on the upper surface"):
		var definition := Hit.Stats.Definition.new()
		definition.id = &"raised"
		above.stats = Hit.Stats.create(definition)
		var proxy := Mobile.new(&"raised", Vector2i.ZERO, above.pools, "Upstairs")
		var installed := exercise.world.bind_mobile(above, proxy)
		_check(installed and not exercise.attacker.interact(proxy, &"Attack"),
			"An upper-floor target at the same coordinates cannot be attacked from below")
		exercise.advance(50)
		_check(exercise.outcomes.is_empty(), "The blocked floor attack never reaches the resolver")
	exercise.release()


func _check_contact_revalidation() -> void:
	var practice := _exercise(Vector2i.ZERO, Vector2i.RIGHT)
	practice.victim.walk.speed = 16.0
	var accepted := practice.attacker.interact(practice.proxy, &"Attack")
	practice.advance(1)
	var moving := practice.victim.move_to(Vector2i(3, 0))
	practice.advance(18)
	_check(accepted and moving and practice.outcomes.size() == 1 and practice.outcomes[0].miss == Hit.Miss.NO_CONTACT
		and practice.outcomes[0].removed == 0.0, "Leaving reach after wind-up produces one miss")
	practice.advance(180)
	_check(practice.attacker.walk.tile != Vector2i.ZERO and practice.outcomes.any(func(res: Hit.Result) -> bool:
		return res.miss == Hit.Miss.NONE and res.target_id == &"target"), "Follow the same original mobile target")
	practice.release()


func _check_neutral_actions() -> void:
	var practice := _exercise(Vector2i(0, -3), Vector2i.RIGHT)
	practice.proxy.hostile = false
	practice.proxy.description = "Quiet bones."
	var observed: Array = []
	practice.attacker.resolved.connect(func(target: Target, action: StringName, result: Target.Result) -> void:
		observed.append([target.placement_id, action, result.success, result.message]))
	var available := practice.proxy.actions()
	var accepted := practice.attacker.interact(practice.proxy, practice.proxy.primary_action())
	practice.victim.walk.speed = 7.0
	practice.victim.move_to(Vector2i(3, 0))
	practice.advance(160)
	_check(accepted and available == [&"Examine", &"Attack"]
		and observed == [[&"target", &"Examine", true, "Quiet bones."]]
		and practice.attacker.walk.tile in practice.proxy.action_cells(&"Examine")
		and practice.proxy.damage_owner.health == practice.proxy.damage_owner.max_health
		and practice.outcomes.is_empty(), "Examine follows a moving neutral without damage, and Attack stays explicit")
	accepted = practice.attacker.interact(practice.proxy, &"Attack")
	practice.advance(20)
	_check(accepted and practice.outcomes.size() == 1 and practice.outcomes[0].removed == 7.0,
		"Deliberate Attack on the neutral remains available")
	practice.release()

	var door := Door.new(Vector2i.ZERO, Vector2i.RIGHT, true)
	door.damage_owner = Target.Health.object(30)
	var room := Exercise.new()
	var doors: Dictionary[Vector2i, Door] = {Vector2i.ZERO: door}
	room.world = World.new({}, doors, {}, [], BOUNDS)
	room.player(Vector2i.RIGHT)
	var opened := room.attacker.interact(door, door.primary_action())
	room.advance(25)
	_check(opened and door.is_open and door.damage_owner.health == 30.0 and room.outcomes.is_empty(),
		"The ordinary default opens a damageable door without attacking it")
	room.release()


func _check_cancellation() -> void:
	var practice := _exercise()
	var attacker := practice.attacker
	attacker.interact(practice.proxy, &"Attack")
	practice.advance(4)
	var retreat := attacker.move_to(Vector2i(-1, 0))
	practice.advance(50)
	_check(retreat and practice.outcomes.is_empty() and attacker.melee.target == null
		and attacker.walk.tile == Vector2i(-1, 0), "Movement during preparation cancels without a hit")
	practice.release()

	practice = _exercise()
	attacker = practice.attacker
	attacker.interact(practice.proxy, &"Attack")
	practice.advance(17)
	var gate := attacker.melee.cooldown
	var tick := [17]
	var starts: Array[int] = []
	attacker.melee.started.connect(func() -> void: starts.append(tick[0]))
	# Moving to the present tile is a valid new command that cancels recovery.
	var replaced := attacker.move_to(attacker.walk.tile)
	var retargeted := attacker.interact(practice.proxy, &"Attack")
	for n in 42:
		tick[0] += 1
		practice.advance(1)
	_check(replaced and retargeted and gate > 0.0 and not starts.is_empty()
		and starts[0] >= ceili(17.0 + gate / STEP - Melee.EPSILON)
		and practice.outcomes.size() == 2, "Replacing recovery cannot advance the earliest next swing")
	practice.release()

	practice = _exercise()
	practice.attacker.interact(practice.proxy, &"Attack")
	practice.advance(4)
	practice.attacker.melee.restricted = true
	practice.advance(80)
	practice.attacker.melee.restricted = false
	practice.advance(80)
	_check(practice.outcomes.is_empty() and practice.attacker.melee.target == null,
		"An action restriction cancels the command and clearing it does not resume a swing")
	practice.release()


func _check_removal() -> void:
	var practice := _exercise(Vector2i.ZERO, Vector2i(4, 0))
	var other := practice.opponent(&"nearby", Vector2i(-1, 0))
	var accepted := practice.attacker.interact(practice.proxy, &"Attack")
	practice.advance(7)
	practice.world.remove_actor(practice.victim)
	practice.advance(120)
	_check(accepted and practice.attacker.melee.target == null and practice.outcomes.is_empty()
		and other.damage_owner.health == other.damage_owner.max_health, "Removing the approached target never auto-selects a neighbor")
	practice.release()

	var door := Door.new(Vector2i(2, 0), Vector2i.RIGHT, true)
	door.perform(&"Open")
	door.advance(1.0)
	practice = _exercise(Vector2i.ZERO, Vector2i(4, 0), {}, {Vector2i(2, 0): door}, Rect2i(-1, 0, 7, 1))
	accepted = practice.attacker.interact(practice.proxy, &"Attack")
	practice.advance(1)
	door.perform(&"Close")
	door.advance(1.0)
	door.perform(&"Lock")
	practice.advance(180)
	_check(accepted and door.locked and practice.outcomes.is_empty() and practice.attacker.melee.target == null,
		"A newly locked door blocking every approach stops the original attack")
	practice.release()


func _cadence_trial(output: String) -> void:
	var practice := _exercise()
	var clock := Clock.new()
	clock.exercise = practice
	root.add_child(clock)
	_check(practice.attacker.interact(practice.proxy, &"Attack"), "Start cadence fixture")
	for i in 720:
		if clock.starts.size() >= 8:
			break
		await process_frame
	var file := FileAccess.open(output, FileAccess.WRITE)
	if _check(clock.starts.size() == 8 and file != null, "Record eight starts at the fixed physics rate"):
		file.store_var({"ticks": clock.starts, "frames": clock.frames})
		file.close()
	clock.free()
	practice.release()


func _compare_render_rates() -> void:
	var records: Array[Dictionary] = []
	for fps in [30, 144]:
		var output := _folder.path_join("cadence-%d.bin" % fps)
		if _child(fps, ["cadence", output], "cadence-%d" % fps):
			var file := FileAccess.open(output, FileAccess.READ)
			if _check(file != null, "Read recorded starts at %d render FPS" % fps):
				records.append(file.get_var())
				file.close()
	if records.size() < 2:
		return
	var starts: Array = records[0].ticks
	_check(records[0].ticks == records[1].ticks and records[1].frames > records[0].frames,
		"30 and 144 render FPS produce the same physics ticks for attack starts")
	var correct := true
	for index in starts.size():
		if absf(float(starts[index] - starts[0]) - float(index) * 60.0 / RATE) >= 1.0:
			correct = false
	_check(is_equal_approx(Melee.attacks_per_second(1.2, [20.0, 30.0]), RATE) and correct,
		"Additive attack speed yields 1.8 starts per second without tick drift")


func _mount() -> void:
	_scenario = GraveWatch.instantiate()
	var game := _scenario.get_node("Game") as Game
	game.get_node("HUD").settings_path = _folder.path_join(PREFS)
	game.autosave_interval = 0.0
	root.size = Vector2i(1280, 720)
	root.add_child(_scenario)
	current_scene = _scenario
	_game = game
	_game.set_physics_process(false)
	await physics_frame
	await process_frame
	_check(game.phase == Game.Phase.PLAYING and game.yard.definition.map_id == &"grave_watch",
		"Load the real Grave Watch scene and its isolated profile")


func _unmount() -> void:
	current_scene = null
	_scenario.queue_free()
	_scenario = null
	_game = null
	await process_frame
	await process_frame


func _watch() -> Mobile:
	return _scenario.get("watch") as Mobile


func _fight() -> Melee:
	return _game.actor.melee


func _retry() -> void:
	_scenario.call("reset")
	_outcomes.clear()
	_fight().resolved.connect(_remember)


func _remember(_target: Target, result: Hit.Result) -> void:
	_outcomes.append(result)


func _step(count: int) -> void:
	for tick in count:
		_game.manager.advance(STEP)


func _next_phase(phase: Melee.Phase, limit := 150) -> bool:
	for tick in limit:
		if _fight().phase == phase:
			return true
		_step(1)
	return _fight().phase == phase


func _check_mouse_path() -> void:
	_retry()
	await physics_frame
	await process_frame
	await physics_frame
	await process_frame
	var model := _scenario.get("view") as Node3D
	var aim := _game.camera.unproject_position(model.global_position + Vector3.UP)
	var pick := _game._pick(aim)
	if not _check(pick != null and pick.primary == _watch(), "A real viewport ray picks the hostile watchman"):
		return
	Inputs.hover(root, aim)
	Inputs.click(root, aim, MOUSE_BUTTON_LEFT)
	_step(60)
	_check(_outcomes.size() > 0 and _outcomes[0].target_id == _watch().placement_id
		and _watch().damage_owner.health < 100.0,
		"The normal mouse action routes to an actual attack and committed HP loss")


func _check_pause_and_damage() -> void:
	_retry()
	var victim := _watch().damage_owner
	var player := _game.actor.pools
	var accepted := _game.actor.interact(_watch(), &"Attack")
	if not _check(accepted and _next_phase(Melee.Phase.WINDUP), "Start the Grave Watch wind-up"):
		return
	var state := _fight().snapshot()
	var wound := Hit.new().add(Hit.Type.TRUE, 1.0)
	var received := _game.manager.resolve_hit(victim, player, wound)
	_check(received != null and received.removed == 1.0 and player.health == player.max_health - 1
		and _fight().snapshot() == state, "Ordinary damage to the traveller preserves the current preparation")
	var before := _game.manager.snapshot()
	paused = true
	_step(90)
	_check(_game.manager.snapshot() == before and _outcomes.is_empty(),
		"Pause freezes wind-up, patrol and RNG with no hit")
	paused = false
	_check(_next_phase(Melee.Phase.RECOVERY) and _outcomes.size() == 1,
		"Unpausing commits the original strike once")
	var after := _game.manager.snapshot()
	paused = true
	_step(90)
	_check(_game.manager.snapshot() == after and _outcomes.size() == 1, "Pause freezes spent contact and its recovery")
	paused = false


func _check_lethal() -> void:
	_retry()
	var victim := _watch()
	var pools := victim.damage_owner
	pools.damage(pools.health - 6.0)
	var ready := _game.actor.interact(victim, &"Attack")
	_check(ready and _next_phase(Melee.Phase.RECOVERY) and _outcomes.size() == 1
		and _outcomes[0].depleted and _outcomes[0].removed == 6.0 and _fight().progress() >= Melee.CONTACT,
		"A lethal contact commits once and preserves its spent swing for recovery")
	_step(85)
	_check(_outcomes.size() == 1 and _fight().target == null and pools.health == 0.0 and not victim.allows(&"Attack"),
		"The depleted target cannot receive another swing and the recovery expires")

	_retry()
	victim = _watch()
	var accepted := _game.actor.interact(victim, &"Attack")
	if not _check(accepted and _next_phase(Melee.Phase.WINDUP), "Prepare the external-depletion case"):
		return
	var origin := _game.manager.session.combat.origin
	victim.damage_owner.damage(victim.damage_owner.health)
	var immediate := _game.manager.snapshot()
	_check(_fight().target == null and _fight().phase == Melee.Phase.IDLE and not victim.allows(&"Attack")
		and immediate.combat.melee.attack.target == &"" and _game.manager.restore(immediate, true).is_empty()
		and _game.manager.snapshot() == immediate,
		"External depletion clears the attack immediately and permits a checkpoint before the next tick")
	_step(85)
	_check(_outcomes.is_empty() and _game.manager.session.combat.origin == origin
		and _fight().target == null and not victim.allows(&"Attack"),
		"External depletion between ticks cancels the queued strike with no melee result")
	victim.damage_owner.heal(6.0)
	_step(85)
	_check(_outcomes.is_empty() and _game.manager.session.combat.origin == origin
		and _fight().target == null and victim.damage_owner.health == 6.0 and victim.allows(&"Attack"),
		"Healing the original target restores eligibility without restoring its discarded command")

	_retry()
	victim = _watch()
	accepted = _game.actor.interact(victim, &"Attack")
	if not _check(accepted and _next_phase(Melee.Phase.WINDUP), "Prepare the traveller-depletion case"):
		return
	var before := victim.damage_owner.health
	var player := _game.actor.pools
	var lethal := Hit.new().add(Hit.Type.TRUE, player.health)
	var inflicted := _game.manager.resolve_hit(victim.damage_owner, player, lethal)
	var after := _game.manager.session.combat.origin
	_step(85)
	_check(inflicted != null and inflicted.depleted and player.health == 0.0 and victim.damage_owner.health == before
		and _outcomes.is_empty() and _fight().target == null and _game.manager.session.combat.origin == after,
		"Traveller depletion cancels preparation without granting a final swing")


func _check_overlapping_checkpoints() -> void:
	_retry()
	_game.hud.actor_collision.button_pressed = false
	var patrol := _game.manager.patrol
	var player := _game.actor
	var accepted := player.move_to(WATCH)
	var parked := false
	for i in 72:
		_step(1)
		if (player.walk.tile == WATCH and not player.walk.is_moving()
				and patrol.actor.walk.tile == WATCH and not patrol.actor.walk.is_moving()):
			parked = true
			break
	if _check(accepted and not player.walk.block_actors and parked, "Debug collision allows a standing overlap"):
		_check_round_trip("standing-overlap")

	_retry()
	_game.hud.actor_collision.button_pressed = false
	patrol = _game.manager.patrol
	player = _game.actor
	var approach := Vector2i(-10, -6)
	_check(player.move_to(approach), "Approach the watchman's next destination with collision off")
	for i in 140:
		_step(1)
		if player.walk.tile == approach and not player.walk.is_moving() and patrol.actor.walk.is_moving():
			break
	accepted = patrol.actor.walk.tile == WATCH and patrol.actor.walk.is_moving() and player.move_to(Vector2i(-10, -7))
	var reserved := false
	for i in 40:
		_step(1)
		if (player.walk.tile == Vector2i(-10, -7) and not player.walk.is_moving()
				and patrol.actor.walk.is_moving() and patrol.actor.walk.tile == WATCH):
			reserved = true
			break
	if _check(accepted and reserved, "Debug collision allows entering the watchman's reserved destination"):
		_check_round_trip("reserved-destination")
	_game.hud.actor_collision.button_pressed = true


func _check_round_trip(label: String) -> void:
	var path := _folder.path_join(label + ".save")
	var before := _game.manager.snapshot()
	var wrote := _game.manager.write_snapshot(path)
	if not _check(wrote.is_empty(), "Write the %s checkpoint" % label):
		return
	_check(_game.manager.verify_checkpoint(path).is_empty() and _game.manager.load_snapshot(path, true).is_empty()
		and _game.manager.snapshot() == before, "Verify %s without replacing the live session" % label)
	var loaded := _game.manager.load_snapshot(path)
	_check(loaded.is_empty() and _game.manager.snapshot() == before, "Restore %s exactly %s" % [label, loaded])


func _check_checkpoints() -> void:
	_retry()
	var command := _game.actor.interact(_watch(), &"Attack")
	if not _check(command and _next_phase(Melee.Phase.WINDUP), "Prepare a checkpoint before contact"):
		return
	_step(3)
	var before := _game.manager.snapshot()
	var path := _folder.path_join(BEFORE)
	if not _check(_game.manager.write_snapshot(path).is_empty(), "Write the in-progress wind-up"):
		return
	if not _check(_next_phase(Melee.Phase.RECOVERY) and _outcomes.size() == 1,
			"The uninterrupted swing commits once"):
		return
	var result := _outcomes[0]
	var result_values := _result_values(result)
	var after := _game.manager.snapshot()
	if not _check(_game.manager.write_snapshot(_folder.path_join(AFTER)).is_empty(), "Write the completed contact and its recovery"):
		return
	var evidence := FileAccess.open(_folder.path_join("expected.bin"), FileAccess.WRITE)
	if not _check(evidence != null, "Record the reference contact and next roll"):
		return
	evidence.store_var([before, after, result_values, _game.manager.session.combat.unit()])
	evidence.close()
	var malformed := before.duplicate(true)
	malformed.combat.melee.attack.phase = -1
	var live := _game.manager.snapshot()
	_check(not _game.manager.restore(malformed).is_empty() and _game.manager.snapshot() == live,
		"Reject an invalid melee phase without replacing live state")
	_check_restart_files()


func _check_restart_files() -> void:
	var file := FileAccess.open(_folder.path_join("expected.bin"), FileAccess.READ)
	if not _check(file != null, "Read the recorded checkpoint evidence"):
		return
	var evidence: Array = file.get_var()
	file.close()
	for attempt in range(1, 3):
		var path := _folder.path_join(BEFORE)
		var old_actor := _game.actor
		if not _check(_game.manager.load_snapshot(path).is_empty() and _game.actor != old_actor
				and old_actor.walk.grid == null, "Unload the previous controller and resume wind-up %d" % attempt):
			return
		_outcomes.clear()
		_fight().resolved.connect(_remember)
		_check(_game.manager.snapshot() == evidence[0] and _next_phase(Melee.Phase.RECOVERY)
			and _outcomes.size() == 1 and _result_values(_outcomes[0]) == evidence[2]
			and _game.manager.snapshot() == evidence[1] and _game.manager.session.combat.unit() == evidence[3],
			"Resume restores timing and commits the same contact once, with the same next draw")
		path = _folder.path_join(AFTER)
		old_actor = _game.actor
		if not _check(_game.manager.load_snapshot(path).is_empty() and _game.actor != old_actor
				and old_actor.walk.grid == null, "Unload the previous controller and resume recovery %d" % attempt):
			return
		_outcomes.clear()
		_fight().resolved.connect(_remember)
		var exact: bool = _game.manager.snapshot() == evidence[1]
		var same_draw: bool = _game.manager.session.combat.unit() == evidence[3]
		_step(1)
		_check(exact and same_draw and _outcomes.is_empty() and _fight().phase == Melee.Phase.RECOVERY,
			"Post-contact restore keeps its damage and never replays the strike or result signal")


func _result_values(result: Hit.Result) -> Array:
	return [result.source_id, result.target_id, result.map_id, result.instance_id, result.attack_id, result.origin,
		result.action, result.miss, result.critical, result.blocked, result.amounts, result.total, result.removed, result.depleted]


func _fresh_process() -> void:
	_child(60, ["resume", _folder], "fresh-resume")


func _child(fps: int, parameters: Array, label: String) -> bool:
	var path := _folder.path_join(label + ".log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--fixed-fps", str(fps), "--log-file", path, "--quit-after", "10000", "--script",
		get_script().resource_path, "--"])
	args.append_array(parameters)
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Launch " + label):
		return false
	var deadline := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var log := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var result := SuiteResult.new(log, code)
	if _check(not timed_out and result.error.is_empty(), "%s passes %d checks" % [label, result.passed]):
		return true
	print(log)
	return false


func _check_cleanup(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	_check(DirAccess.remove_absolute(folder) == OK, "Remove only the isolated test output")


func _check(condition: bool, message: String) -> bool:
	if condition:
		_passes += 1
	else:
		_fails += 1
	print("PASS " if condition else "FAIL ", message)
	return condition
