extends "res://game/world/interactable_view.gd"

const Door := preload("res://game/world/door.gd")
const MODEL := "res://game/world/village/chapel_door.glb"
const HOUSE_MODEL := "res://game/world/village/cottage_door.glb"

var _open: bool
var _lamps: Dictionary[SpotLight3D, float] = {}
var _draught: Tween
var _rattle: Tween


func _init(state: Door, scene: PackedScene = null) -> void:
	super(state, scene if scene else load(HOUSE_MODEL if state.is_edge else MODEL))


func _ready() -> void:
	var door := target as Door
	_open = door.is_open
	door.lock_resisted.connect(_try_latch)
	for child in model.get_children():
		var light := child as SpotLight3D
		if light:
			_lamps[light] = light.light_energy
	super()


func _apply_state() -> void:
	var door := target as Door
	# A permanently released leaf must not intercept floor or item picks.
	if door.primary_action().is_empty():
		collision_layer = 0
	var lock := model.get_node("Leaf/Lock") as Node3D
	lock.visible = door.locked
	if not door.locked and _rattle:
		_rattle.kill()
		_rattle = null
		lock.position.z = 0.0
	_pose(&"Open", door.progress)
	if _open != door.is_open:
		_open = door.is_open
		if _open and not _lamps.is_empty():
			if _draught:
				_draught.kill()
			_draught = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
			for light in _lamps:
				var dim := _lamps[light] * 0.77
				_draught.tween_property(light, "light_energy", dim, 0.07)
				_draught.tween_property(light, "light_energy", _lamps[light], 0.21).from(dim).set_delay(0.07)


func _try_latch() -> void:
	if not is_inside_tree():
		return
	if _rattle:
		_rattle.kill()
	_rattle = create_tween()
	_rattle.tween_method(_move_lock, 0.0, 0.045, 0.045)
	_rattle.tween_method(_move_lock, 0.045, -0.02, 0.055)
	_rattle.tween_method(_move_lock, -0.02, 0.0, 0.08)


func _move_lock(offset: float) -> void:
	model.get_node("Leaf/Lock").position.z = offset
	_sync()
