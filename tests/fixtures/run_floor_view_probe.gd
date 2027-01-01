extends Node3D
## Count even short-lived views built off-tree while validating a checkpoint.

static var constructions := 0


func _init() -> void:
	constructions += 1
