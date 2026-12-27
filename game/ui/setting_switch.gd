extends Button
## Full-row toggle with a compact indicator aligned to the right.

const GOLD := Color("efbd78")


func _ready() -> void:
	toggle_mode = true
	flat = true
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	custom_minimum_size.y = 46


func _draw() -> void:
	var center := Vector2(size.x - 26, size.y / 2)
	var offset := Vector2(9, 0)
	var track := GOLD if button_pressed else Color("495663")
	var thumb := Color("1e2832") if button_pressed else Color("c3ccd3")
	draw_line(center - offset, center + offset, track, 20, true)
	draw_circle(center - offset, 10, track, true, -1, true)
	draw_circle(center + offset, 10, track, true, -1, true)
	draw_circle(center + (offset if button_pressed else -offset), 7, thumb, true, -1, true)
