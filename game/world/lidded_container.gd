@abstract
extends "res://game/world/item_container.gd"
## A lid can reverse smoothly at any point. Its pose is never saved.

const LID_TIME := 0.30

var is_open := false
var progress := 0.0


func advance(delta: float) -> bool:
	var target := 1.0 if is_open else 0.0
	if progress != target:
		progress = move_toward(progress, target, delta / LID_TIME)
		changed.emit()
	return progress != target
