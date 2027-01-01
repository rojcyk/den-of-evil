extends "res://game/world/interactable_view.gd"

const LiddedContainer := preload("res://game/world/lidded_container.gd")
const Chest := preload("res://game/world/chest.gd")
const MODEL := "res://game/world/obstacles/chest.glb"

const DUST := preload("res://game/world/village/rim_dust.tscn")

var _open: bool
var _dust: CPUParticles3D


func _init(state: LiddedContainer, scene: PackedScene = null) -> void:
	super(state, scene if scene else load(MODEL))
	_open = state.is_open


func _apply_state() -> void:
	var chest := target as LiddedContainer
	_pose(&"Open", chest.progress)
	if _open == chest.is_open:
		return
	_open = chest.is_open
	if is_instance_valid(_dust):
		_dust.queue_free()
	if _open and chest is Chest:
		_dust = _burst(DUST, Vector3(0, 0.48, 0.33))
