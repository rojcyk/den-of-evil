extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- graveyard_practice.

const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Inputs := preload("res://tests/viewport_input.gd")
const Target := preload("res://game/world/interactable.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Hit := preload("res://game/combat/damage_hit.gd")
const Melee := preload("res://game/combat/melee.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const ASHWICK := &"ashwick"
const DESTINATION := &"graveyard"
const POST := &"graveyard_zombie"
const OWNER := &"graveyard_dead"
const LANDING := Vector2i(-11, -12)
const ZOMBIE_TILE := Vector2i(-13, -13)
const STEP := 1.0 / 60.0

class PracticeRolls extends Hit.Rolls:
	var values: Array[float] = []
	var draws := 0

	func unit() -> float:
		var index := draws
		draws += 1
		return values[index] if index < values.size() else 0.99


var _game: Game
var _folder: String
var _passes := 0
var _fails := 0
var _hits: Array[Hit.Result] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = ProjectSettings.globalize_path("user://graveyard-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate the normal village profile"):
		await _mount()
		var fresh := _game.manager.snapshot()
		await _check_maps_and_input(fresh)
		if _ok(_game.manager.restore(fresh), "Reset before the live Dexterity trial"):
			_check_dexterity_practice()
		if _ok(_game.manager.restore(fresh), "Reset the normal village before the legacy checks"):
			await _check_previous_saves(fresh)
		if _ok(_game.manager.restore(fresh), "Reset before checking attack restoration"):
			await _check_checkpoints()
		if _ok(_game.manager.restore(fresh), "Reset before checking collision and the same-map jump"):
			_check_character_collision()
			await _check_cooldown_and_feedback()
		if _ok(_game.manager.restore(fresh), "Reset before checking depleted and retired ownership"):
			await _check_reset_and_reentry()
		current_scene = null
		_game.queue_free()
		await process_frame
		await process_frame
		for file in DirAccess.get_files_at(_folder):
			DirAccess.remove_absolute(_folder.path_join(file))
		_check(DirAccess.remove_absolute(_folder) == OK, "Clean up isolated test files")
	print("Graveyard practice tests: %d passed, %d failed" % [_passes, _fails])
	quit(1 if _fails else 0)


func _mount() -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	_game.autosave_interval = 0.0
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	current_scene = _game
	_game.set_physics_process(false)
	await _input_frames()
	_check(_game.phase == Game.Phase.PLAYING and _game.yard.definition.map_id == ASHWICK
		and _game.walk.tile == Vector2i.ZERO and not _game.practice, "Normal launch opens Ashwick without a practice weapon")


func _check_maps_and_input(fresh: Dictionary) -> void:
	var menu := _game.hud.map_menu
	Inputs.click(root, _game.hud.maps.get_global_rect().get_center())
	await _input_frames()
	var button := menu.find_child("graveyard", true, false) as Button
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled,
			"The normal Maps panel has an enabled graveyard destination"):
		return
	Inputs.click(root, button.get_global_rect().get_center())
	await _input_frames()
	var zombie := _zombie()
	var arrived := _game.manager.snapshot()
	if not _check(_game.walk.tile == LANDING and _game.walk.direction == Vector2i(-1, -1) and not menu.visible
			and arrived.location[0] == ASHWICK and arrived.location[2] == fresh.location[2]
			and arrived.bag == fresh.bag and arrived.stash == fresh.stash and arrived.run_id == fresh.run_id,
			"Maps arrives facing the center of the normal cemetery with village progress intact"):
		return
	if not _check(zombie != null and zombie.tile == ZOMBIE_TILE and zombie.facing == Vector2i.RIGHT
			and zombie.placement_id == POST and zombie.damage_owner.owner_id == OWNER and _one_target()
			and _visible_sockets() == 1, "One zombie and one visible sword share the ordinary game scene"):
		return

	_watch_hits()
	var pos := _point(zombie.center, 1.12)
	var pick := _game._pick(pos)
	if not _check(pick != null and pick.primary == zombie and zombie.primary_action() == &"Attack",
			"Pick the living zombie through the actual world pointer"):
		return
	Inputs.click(root, pos)
	for iteration in 180:
		if _hits.size() >= 2:
			break
		_advance(1)
	_check(_hits.size() >= 2 and _hits[0].target_id == OWNER and _hits[1].target_id == OWNER
		and _hits[1].origin > _hits[0].origin and zombie.damage_owner.health < 100.0,
		"One click repeats, producing committed HP loss only on the chosen zombie")
	if not _check(_until_phase(Melee.Phase.WINDUP), "Start another preparation before retreat"):
		return
	await _input_frames()
	var index := _hits.size()
	var hp := zombie.damage_owner.health
	pos = _point(Vector2(LANDING), 0.01)
	pick = _game._pick(pos)
	if _check(pick != null and pick.tile == LANDING and pick.ground and not pick.primary, "Pick open retreat ground"):
		Inputs.click(root, pos)
		_advance(48)
		_check(_game.walk.tile == LANDING and not _game.actor.melee.target and _hits.size() == index
			and zombie.damage_owner.health == hp and _game.manager.snapshot().bag == fresh.bag,
			"The movement command cancels the raised attack without an extra hit or item")


func _check_dexterity_practice() -> void:
	if not _ok(_game.manager.visit_map(ASHWICK, DESTINATION), "Arrive for the live Dexterity trial"):
		return
	var near := Vector2i(-12, -13)
	if not _check(_game.actor.move_to(near), "Walk next to the ordinary practice target"):
		return
	_advance(40)
	if not _check(_game.walk.tile == near and _zombie() != null, "Start the practice rolls from the same adjacent tile"):
		return
	var ready := _game.manager.snapshot()
	_practice_roll(ready, 10, 25, [0.09], Hit.Miss.EVADED, false, 0.0, "Default DEX evades a 9% roll at 10%")
	_practice_roll(ready, 20, 25, [0.09, 0.5, 0.055], Hit.Miss.NONE, true, 16.0,
		"Practice applies DEX accuracy once to land at 9%, then crits at 5.5%")
	_practice_roll(ready, 20, 25, [0.07], Hit.Miss.EVADED, false, 0.0,
		"Practice cannot add DEX accuracy twice and pass a 7% roll")
	_practice_roll(ready, 20, 25, [0.09, 0.5, 0.065], Hit.Miss.NONE, false, 10.0,
		"Practice does not double DEX critical chance or inherit the equipped sword's scoped damage")
	_practice_roll(ready, 20, 90, [0.09, 0.5, 0.065], Hit.Miss.NONE, false, 10.0,
		"Raising Strength alone keeps the same practice damage")


func _practice_roll(ready: Dictionary, dexterity: int, strength: int, draws: Array[float],
		miss: Hit.Miss, critical: bool, removed: float, label: String) -> void:
	if not _ok(_game.manager.restore(ready), "Reset practice target and cooldown before a controlled swing"):
		return
	var zombie := _zombie()
	zombie.damage_owner.stats.set_modifier(Stats.TEMPORARY, &"evasion_fixture", {&"evasion": 10})
	var stats := _game.manager.session.stats
	stats.set_base(&"dexterity", dexterity)
	stats.set_base(&"strength", strength)
	if not _check(stats.set_gear([[&"iron_sword", 1, Samples.KNOWN]]) and stats.attack_bonus(false) == 5,
			"The fixed sword offers a real attack-local bonus to eligible equipped attacks"):
		return
	var rolls := PracticeRolls.new()
	rolls.values = draws
	_game.manager.session.combat = rolls
	_watch_hits()
	var hp := zombie.damage_owner.health
	var accepted := _game.actor.interact(zombie, &"Attack")
	_check(accepted and _until_phase(Melee.Phase.RECOVERY) and _hits.size() == 1
		and _hits[0].attack_id == &"practice_sword" and _hits[0].miss == miss and _hits[0].critical == critical
		and _hits[0].removed == removed and zombie.damage_owner.health == hp - removed
		and rolls.draws == draws.size(), label)


func _check_previous_saves(fresh: Dictionary) -> void:
	for tile: Vector2i in [LANDING, ZOMBIE_TILE]:
		var before := fresh.duplicate(true)
		before.version = 24
		before.location[3] = tile
		if _ok(_game.manager.restore(before), "Load the v24 village checkpoint at %s" % tile):
			await _input_frames()
			var after := _game.manager.snapshot()
			_check(after.version == Snapshot.VERSION and after.location == before.location
				and after.combat == before.combat and after.bag == before.bag and _game.walk.tile == tile
				and _one_target() and _visible_sockets() == 1,
				"The patch introduces no attack record or blocked arrival into an older save")
			_check(_game.actor.move_to(Vector2i(-12, -13)), "Leave the restored tile by normal pathing")
			_advance(45)
			_check(_game.walk.tile == Vector2i(-12, -13), "A valid old save directly on the zombie tile can still walk away")


func _check_checkpoints() -> void:
	if not _ok(_game.manager.visit_map(ASHWICK, DESTINATION), "Arrive at the cemetery for the save fixture"):
		return
	_watch_hits()
	_game.manager.session.combat.rng.seed = 293
	if not _check(_game.actor.interact(_zombie(), &"Attack") and _until_phase(Melee.Phase.WINDUP), "Begin a valid attack"):
		return
	_advance(2)
	var warm := _game.manager.snapshot()
	paused = true
	_advance(90)
	_check(_game.manager.snapshot() == warm and _hits.is_empty(), "Pause freezes preparation and RNG")
	paused = false
	var path := _folder.path_join("windup.save")
	if not _ok(_game.manager.write_snapshot(path), "Write actual v25 mid-wind-up data"):
		return
	var invalid := warm.duplicate(true)
	invalid.combat.attack.target = &"foreign_actor"
	_check(not _game.manager.restore(invalid).is_empty() and _game.manager.snapshot() == warm,
		"A foreign attack target fails without replacing the live command")
	invalid = warm.duplicate(true)
	invalid.version = 24
	_check(not _game.manager.restore(invalid).is_empty() and _game.manager.snapshot() == warm,
		"The old envelope rejects new attack state")
	if not _check(_until_phase(Melee.Phase.RECOVERY) and _hits.size() == 1, "Unpause commits the original strike"):
		return
	var damage := _hits[0].removed
	var spent := _game.manager.snapshot()
	paused = true
	_advance(90)
	_check(_game.manager.snapshot() == spent and _hits.size() == 1, "Pause freezes spent recovery")
	paused = false
	var recovery := _folder.path_join("recovery.save")
	if not _ok(_game.manager.write_snapshot(recovery), "Write actual v25 post-contact data"):
		return
	for iteration in 2:
		if _ok(_game.manager.load_snapshot(path), "Resume the saved preparation"):
			_watch_hits()
			_check(_game.manager.snapshot() == warm and _until_phase(Melee.Phase.RECOVERY)
				and _hits.size() == 1 and _hits[0].removed == damage and _game.manager.snapshot() == spent,
				"Restoring an unspent swing commits the same HP loss and restores the same sequence")
		if _ok(_game.manager.load_snapshot(recovery), "Resume the saved recovery"):
			_watch_hits()
			var exact := _game.manager.snapshot() == spent
			_advance(1)
			_check(exact and _hits.is_empty(), "A spent contact restores without repeating damage or feedback")


func _check_character_collision() -> void:
	if not _ok(_game.manager.visit_map(ASHWICK, DESTINATION), "Arrive for normal character collision"):
		return
	var near := Vector2i(-12, -13)
	var far := Vector2i(-14, -13)
	_game.hud.actor_collision.button_pressed = true
	_check(_game.actor.move_to(near), "Approach the exposed side of the zombie")
	_advance(40)
	if not _check(_game.walk.tile == near, "Reach the side adjacent to the zombie"):
		return
	var accepted := _game.actor.move_to(far)
	_check(accepted and ZOMBIE_TILE not in _game.walk.remaining_route(), "Ordinary navigation detours around the zombie")
	_advance(70)
	_game.hud.actor_collision.button_pressed = false
	accepted = _game.actor.move_to(near)
	_check(accepted and ZOMBIE_TILE in _game.walk.remaining_route(), "Debug Actor collision can walk through the zombie")
	_advance(40)
	_game.hud.actor_collision.button_pressed = true


func _check_cooldown_and_feedback() -> void:
	if not _ok(_game.manager.visit_map(ASHWICK, DESTINATION), "Arrive for cooldown and feedback"):
		return
	_watch_hits()
	if not _check(_game.actor.interact(_zombie(), &"Attack") and _until_phase(Melee.Phase.RECOVERY)
			and _hits.size() == 1, "Commit a visible attack and enter recovery"):
		return
	if not _check(_game.practice != null and _game.practice.get("_feedback") > 0.0, "Committed hit activates feedback"):
		return
	paused = true
	var before := _game.manager.snapshot()
	var feedback: float = _game.practice.get("_feedback")
	for tick in 55:
		await process_frame
		_advance(1)
	_check(_game.manager.snapshot() == before and _game.practice.get("_feedback") == feedback,
		"Pause freezes hit feedback and combat together")
	paused = false
	var old_actor := _game.actor
	var remaining := old_actor.melee.cooldown
	var jump := _game.manager.visit_map(ASHWICK, DESTINATION)
	_check(not jump.is_empty() and _game.actor == old_actor and _game.actor.melee.cooldown == remaining
		and _game.manager.snapshot() == before,
		"The shortcut refuses while a swing is still recovering without changing the saved state")
	_check(_game.actor.move_to(LANDING), "Issue movement to stop the repeat attack")
	_advance(55)
	_check(_game.actor.melee.cooldown == 0.0 and _game.manager.visit_map(ASHWICK, DESTINATION).is_empty(),
		"Maps accepts the same destination once the canceled swing's cooldown clears")


func _check_reset_and_reentry() -> void:
	if not _ok(_game.manager.visit_map(ASHWICK, DESTINATION), "Arrive for Reset and re-entry"):
		return
	var zombie := _zombie()
	zombie.damage_owner.damage(100.0)
	var empty := _game.manager.snapshot()
	_check(zombie.actions() == [&"Examine", &"Reset"] and zombie.damage_owner.health == 0.0
		and not _game.actor.interact(zombie, &"Attack"), "A depleted zombie still offers Examine and Reset")
	_check(_game.actor.interact(zombie, &"Reset"), "Issue the explicit Reset command via the ordinary controller")
	_advance(60)
	_check(zombie.damage_owner.health == 100.0 and not _game.actor.melee.target
		and _game.manager.snapshot().bag == empty.bag and _game.manager.snapshot().pools.player == empty.pools.player,
		"Reset restores only practice HP and does not start another attack or grant a weapon")
	zombie.damage_owner.damage(23.0)
	var outside := Vector2i(-5, -4)
	_check(_game.actor.move_to(outside), "Start walking out of the practice area")
	_advance(320)
	await _input_frames()
	_check(_game.walk.tile == outside and not _game.practice and _visible_sockets() == 0,
		"Walking away removes the borrowed sword")
	_check(_game.actor.move_to(LANDING), "Start walking back to the cemetery")
	_advance(320)
	await _input_frames()
	_check(_game.walk.tile == LANDING and _visible_sockets() == 1 and _zombie() == zombie
		and zombie.damage_owner.health == 77.0 and _game.manager.snapshot().bag == empty.bag,
		"Walking back restores exactly one sword and leaves wounds and inventory intact")
	var old := _game.actor
	var presentation: WeakRef = weakref(_game.practice)
	if not _ok(_game.manager.visit_map(&"forest"), "Unload Ashwick through a usual surface destination"):
		return
	await _input_frames()
	_check(old.walk.grid == null and presentation.get_ref() == null and _visible_sockets() == 0,
		"Departure retires the player controller and sword presentation")
	if _ok(_game.manager.visit_map(ASHWICK, DESTINATION), "Return to the same village encounter"):
		await _input_frames()
		_check(_zombie() != zombie and _one_target() and _zombie().damage_owner.health == 77.0 and _visible_sockets() == 1,
			"Returning restores exactly one new target view and weapon, with its prior damage")


func _zombie() -> Target:
	return _game.yard.targets_by_id.get(POST) as Target


func _one_target() -> bool:
	var count := 0
	for candidate: Target in _game.yard.targets_by_id.values():
		if candidate.damage_owner and candidate.damage_owner.stats:
			count += 1
	return count == 1


func _visible_sockets() -> int:
	var count := 0
	for socket: BoneAttachment3D in _game.figure.find_children("*", "BoneAttachment3D", true, false):
		if socket.is_visible_in_tree():
			count += 1
	return count


func _watch_hits() -> void:
	_hits.clear()
	_game.actor.melee.resolved.connect(func(_target: Target, result: Hit.Result) -> void: _hits.append(result))


func _point(pos: Vector2, height: float) -> Vector2:
	return _game.camera.unproject_position(Vector3(pos.x, _game.ground.height_at(pos) + height, pos.y))


func _advance(count: int) -> void:
	for tick in count:
		_game.manager.advance(STEP)


func _until_phase(phase: Melee.Phase) -> bool:
	for i in 180:
		if _game.actor.melee.phase == phase:
			return true
		_advance(1)
	return false


func _input_frames() -> void:
	for i in 3:
		await physics_frame
		await process_frame


func _ok(error: String, message: String) -> bool:
	return _check(error.is_empty(), message if error.is_empty() else message + " — " + error)


func _check(condition: bool, message: String) -> bool:
	if condition:
		_passes += 1
	else:
		_fails += 1
	print("PASS " if condition else "FAIL ", message)
	return condition
