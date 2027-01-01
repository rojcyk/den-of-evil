extends Control
## A visual companion to the active player controller. Never rolls damage
## or changes equipment. The model and collider belong to the world.

const Game := preload("res://game/main.gd")
const Hit := preload("res://game/combat/damage_hit.gd")
const Cut := preload("res://game/characters/animations/traveller_melee.glb")

@onready var health: ProgressBar = $Health
@onready var outcome: Label = $Outcome
var game: Game
var retry: Button
var view: Game.InteractableView
var _cut: AnimationPlayer
var _victim: Game.Interactable
var _feedback := 0.0


func bind(scene: Game, tracked: Game.InteractableView = null, reset: Button = null) -> void:
	game = scene
	retry = reset
	view = tracked
	_victim = null
	_feedback = 0.0
	if not _cut:
		var library := AnimationLibrary.new()
		library.add_animation(&"Cut", Cut.get_animation(&"Cut").duplicate())
		_cut = animate(game.figure.get_node("Model"), library, &"Cut")
		game.equipment.grip_changed.connect(_match_grip)
		game.equipment.set_practice(true)
	game.actor.melee.resolved.connect(_show_result)
	_process(0.0)


func _exit_tree() -> void:
	if is_instance_valid(game) and is_instance_valid(game.figure):
		game.equipment.grip_changed.disconnect(_match_grip)
		game.equipment.set_practice(false)
	if is_instance_valid(_cut):
		_cut.queue_free()


func _match_grip() -> void:
	# Only the local Cut changes. The fitted arms follow the animated torso
	# without the mixer writing over their authored bone poses.
	var fixed := game.equipment.fixed_grip_bones()
	var clip := _cut.get_animation(&"Cut")
	var source := Cut.get_animation(&"Cut")
	for index in clip.get_track_count():
		var path := clip.track_get_path(index)
		if path.get_subname_count():
			clip.track_set_enabled(index, source.track_is_enabled(index) and path.get_subname(0) not in fixed)
	_cut.clear_caches()
	_cut.seek(_cut.current_animation_position, true)


func _process(delta: float) -> void:
	if not game or not game.actor:
		clear()
		return
	_cut.seek(game.actor.melee.progress(), true)
	_feedback = maxf(0.0, _feedback - delta)
	var selected := game.actor.melee.target
	if _victim and (not game.world.has_target(_victim) or (selected and selected != _victim)):
		_feedback = 0.0
	if _feedback <= 0.0:
		_victim = selected
	if _victim:
		_update_marker(_victim)
	elif is_instance_valid(view) and game.world.has_target(view.target):
		_update_marker(view.target)
	elif game.yard.practice_target and game.world.has_target(game.yard.practice_target):
		_update_marker(game.yard.practice_target)
	else:
		clear()


func clear() -> void:
	_victim = null
	_feedback = 0.0
	health.hide()
	outcome.hide()


static func animate(root: Node3D, library: AnimationLibrary, clip: StringName) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	root.add_child(player)
	player.add_animation_library(&"", library)
	player.play(clip)
	return player


func _show_result(target: Game.Interactable, result: Hit.Result) -> void:
	_victim = target
	_feedback = 0.54
	var loss := "−" + String.num(result.removed, 2).trim_suffix(".0")
	if result.miss == Hit.Miss.NO_CONTACT:
		outcome.text = tr("Miss")
	elif result.miss == Hit.Miss.EVADED:
		outcome.text = tr("Evaded")
	elif result.blocked:
		outcome.text = tr("Blocked  {damage}").format({"damage": loss if result.removed > 0 else "0"})
	elif result.removed <= 0.0:
		outcome.text = tr("No damage")
	else:
		outcome.text = tr("Critical  {damage}").format({"damage": loss}) if result.critical else loss
	outcome.reset_size()


func _update_marker(target: Game.Interactable) -> void:
	var center := target.center
	var point := view.position if is_instance_valid(view) and target == view.target else Vector3(center.x, game.ground.height_at(center), center.y)
	var camera := game.camera
	var screen := get_viewport_rect()
	var feet := camera.unproject_position(point)
	if camera.is_position_behind(point) or not screen.has_point(feet) or game.hud.action_menu.visible:
		health.hide()
		outcome.hide()
		return
	var pools := target.damage_owner
	health.max_value = pools.max_health
	health.value = pools.health
	var label := health.get_node("Text") as Label
	label.text = tr("{target}   {hp}").format({"target": target.display_title(), "hp": ceili(pools.health)})
	health.size.x = maxf(162.0, label.get_minimum_size().x + 14.0)
	var head := camera.unproject_position(point + Vector3.UP * 1.95)
	var body := Rect2(head, feet - head).abs().grow_individual(36.0, 0.0, 36.0, 6.0)
	var player_head := camera.unproject_position(game.player.position + Vector3.UP * 1.95)
	var player_feet := camera.unproject_position(game.player.position)
	var traveller := Rect2(player_head, player_feet - player_head).abs().grow(28.0)
	var extra := outcome.size.y + 15.0 if _feedback > 0.0 else 0.0
	var group := health.size + Vector2(0, extra)
	var left: float = game.hud.get_node("Strip").size.x + 5.0
	var limit := screen.end - group - Vector2(5, 5)
	var above := head - Vector2(group.x * 0.5, group.y + 3.0)
	# In short landscape views both heads may be close to the status row.
	# Try the open corner before moving the group below the opponent.
	for anchor: Vector2 in [above, Vector2(body.position.x - group.x, head.y - extra),
			Vector2(body.end.x, head.y - extra), Vector2(limit.x - 8.0, 12.0),
			Vector2(above.x, body.end.y)]:
		var rect := Rect2(anchor.clamp(Vector2(left, 5.0), limit), group)
		if body.intersects(rect) or traveller.intersects(rect) or _overlaps_hud(rect):
			continue
		health.position = rect.position + Vector2(0, extra)
		outcome.position = health.position + Vector2((health.size.x - outcome.size.x) * 0.5,
			-outcome.size.y - 4.0 - 20.0 * (0.54 - _feedback))
		health.show()
		outcome.visible = _feedback > 0.0
		return
	health.hide()
	outcome.hide()


func _overlaps_hud(rect: Rect2) -> bool:
	var hud := game.hud
	for control: Control in [retry, game.elevation, game.fps_label, hud.action_hint, hud.vitals, hud.character_panel,
			hud.items.bag, hud.items.inventory, hud.items.container]:
		if control and control.is_visible_in_tree() and control.get_global_rect().intersects(rect):
			return true
	return hud.items.detail_overlaps(rect)
