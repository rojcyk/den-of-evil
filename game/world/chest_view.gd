extends "res://game/world/interactable_view.gd"

const Chest := preload("res://game/world/chest.gd")
const MODEL := "res://game/world/obstacles/chest.glb"


func _init(state: Chest, scene: PackedScene = null) -> void:
	super(state, scene if scene else load(MODEL))


func _apply_state() -> void:
	_pose(&"Open", (target as Chest).progress)
