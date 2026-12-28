extends "res://game/world/interactable_view.gd"

const Chest := preload("res://game/world/chest.gd")
const MODEL := preload("res://game/world/obstacles/chest.glb")


func _init(state: Chest) -> void:
	super(state, MODEL)


func _apply_state() -> void:
	_pose(&"Open", (target as Chest).progress)
