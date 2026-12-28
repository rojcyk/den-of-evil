extends Button
## Full-row toggle with a compact indicator aligned to the right.

func _ready() -> void:
	toggle_mode = true
	flat = true
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	custom_minimum_size.y = 46


func _draw() -> void:
	var center := Vector2(size.x - 26, size.y / 2)
	var offset := Vector2(9, 0)
	var track := get_theme_color(&"track_active" if button_pressed else &"track")
	var thumb := get_theme_color(&"thumb_active" if button_pressed else &"thumb")
	draw_line(center - offset, center + offset, track, 20, true)
	draw_circle(center - offset, 10, track, true, -1, true)
	draw_circle(center + offset, 10, track, true, -1, true)
	draw_circle(center + (offset if button_pressed else -offset), 7, thumb, true, -1, true)
