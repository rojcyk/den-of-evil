extends RefCounted
## Synthetic inputs through the same viewport routing as player input.


static func click(viewport: Viewport, point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	mouse_button(viewport, point, button, true)
	mouse_button(viewport, point, button, false)


static func mouse_button(viewport: Viewport, point: Vector2, button: MouseButton, down: bool,
		factor := 1.0) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.pressed = down
	event.factor = factor
	viewport.push_input(event, true)


static func touch(viewport: Viewport, point: Vector2, down: bool, index := 0,
		long_press := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	event.long_press = long_press
	viewport.push_input(event, true)


static func hover(viewport: Viewport, point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	viewport.push_input(event, true)
