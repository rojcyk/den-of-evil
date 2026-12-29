extends "res://game/world/interactable_view.gd"

const Door := preload("res://game/world/door.gd")
const MODEL := "res://game/world/village/chapel_door.glb"
const HOUSE_MODEL := "res://game/world/village/cottage_door.glb"


func _init(state: Door, scene: PackedScene = null) -> void:
	super(state, scene if scene else load(HOUSE_MODEL if state.is_edge else MODEL))


func _apply_state() -> void:
	var door := target as Door
	model.get_node("Leaf/Lock").visible = door.locked
	_pose(&"Open", door.progress)
