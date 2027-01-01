extends Node3D


func _ready() -> void:
	# Offset the same loop under each leak so nearby drips fall independently.
	var player: AnimationPlayer = $AnimationPlayer
	var phase := global_position.x * 0.37 + global_position.z * 0.61
	player.seek(fposmod(phase, 1.0) * player.current_animation_length, true)
