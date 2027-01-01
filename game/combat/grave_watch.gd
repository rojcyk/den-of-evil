extends Node
## Run this scene directly. Only this process sees the encounter catalog.
## Save and Exit uses its own profile, including its alternate-folder pointer.

const Game := preload("res://game/main.gd")
const Presentation := preload("res://game/combat/melee_presentation.gd")
const MAPS := Game.MapInstance.MAPS
const Mobile := preload("res://game/combat/melee_target.gd")
const Skeleton := preload("res://game/characters/skeleton_unarmed.glb")
const Watch := preload("res://game/characters/animations/skeleton_watch.glb")

@onready var game: Game = $Game
@onready var retry: Button = $Retry
@onready var presentation := $MeleePresentation as Presentation
@onready var health: ProgressBar = $MeleePresentation/Health
@onready var outcome: Label = $MeleePresentation/Outcome
var watch: Mobile
var view: Game.InteractableView
var _catalog: Game.MapInstance.Catalog
var _watch: AnimationPlayer
var _previous_position: Vector2


func _enter_tree() -> void:
	var catalog := MAPS as Game.MapInstance.Catalog
	_catalog = catalog.duplicate(true)
	var entry := MapFile.new()
	entry.map_id = &"grave_watch"
	entry.title = "Grave watch"
	entry.path = "res://game/combat/grave_watch.tres"
	catalog.maps.assign([entry])
	catalog.dungeons.clear()
	catalog.default_id = entry.map_id
	if $Game/HUD.settings_path == "user://settings.cfg":
		$Game/HUD.settings_path = "user://grave_watch.cfg"


func _exit_tree() -> void:
	var catalog := MAPS as Game.MapInstance.Catalog
	catalog.maps.assign(_catalog.maps)
	catalog.dungeons.assign(_catalog.dungeons)
	catalog.default_id = _catalog.default_id


func _ready() -> void:
	# Save the watchman's previous position before Game advances its actors.
	process_physics_priority = -1
	# This encounter has only the ground floor. A HUD refresh (including
	# closing inventory) must not put elevation text over the combat marker.
	game.elevation.hide()
	game.elevation.visibility_changed.connect(game.elevation.hide)
	for control: Control in [retry, presentation]:
		control.reparent(game.hud, false)
		game.hud.move_child(control, 0)
	retry.pressed.connect(reset)
	game.figure.garments.assign(Game.PlayerFigure.COVERS.keys())
	game.figure.fit_garments()
	game.manager.map_changed.connect(_bind)
	_bind()


func _bind() -> void:
	var patrol := game.manager.patrol
	retry.visible = patrol != null
	presentation.clear()
	if not patrol:
		return
	watch = patrol.proxy
	watch.removed.connect(_watch_removed)
	_previous_position = patrol.actor.walk.position
	var shape := CylinderShape3D.new()
	shape.radius = 0.40
	shape.height = 1.82
	view = Game.InteractableView.new(watch, Skeleton, shape)
	game.ground.apply_paint(view)
	game.yard.add_child(view)
	_watch = Presentation.animate(view.model, Watch, &"Watch")
	_process(0.0)
	presentation.bind(game, view, retry)


func reset() -> void:
	if get_tree().paused or not game.manager.patrol:
		return
	var initial := game.manager.snapshot()
	if initial.is_empty():
		return
	var session := Game.WorldManager.PlayerSession.new()
	var encounter := game.yard.definition.encounter
	session.combat.rng.seed = encounter.seed
	initial.location[3] = game.yard.spawn
	initial.combat = session.combat.snapshot()
	initial.combat.melee = encounter.initial()
	initial.changes = {}
	initial.pools = {"player": session.pools.snapshot(), "world": {}}
	initial.stats = session.stats.snapshot()
	initial.bag = session.items.bag.snapshot()
	initial.stash = session.items.stash.snapshot()
	var problem := game.manager.restore(initial)
	if not problem.is_empty():
		push_error(problem)


func _watch_removed() -> void:
	presentation.clear()


func _physics_process(_delta: float) -> void:
	if game.manager.patrol:
		_previous_position = game.manager.patrol.actor.walk.position


func _process(_delta: float) -> void:
	var patrol := game.manager.patrol
	if not patrol:
		return
	var watching := game.world.has_target(watch) and is_instance_valid(view)
	if watching:
		var walk := patrol.actor.walk
		var pos := _previous_position.lerp(walk.position, Engine.get_physics_interpolation_fraction())
		# The pick shape and model move together. Each patrol step is one
		# whole gait cycle, including the frame that wraps back to zero.
		view.position = Vector3(pos.x, game.ground.height_at(pos), pos.y)
		view.rotation.y = atan2(walk.direction.x, walk.direction.y)
		_watch.seek(fposmod(walk.step_distance() - pos.distance_to(walk.position), 1.0), true)
