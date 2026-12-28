extends Control
## A persistent window commits only completed header drags.

signal dragged(origin: Vector2)
signal canceled
signal committed(origin: Vector2)

@export var grip_inset := 0

var panel: Control
var preferred := Vector2.INF
var dragging := false
var _touch := false
var _grab: Vector2
var _start: Vector2


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_MOVE
	set_process_input(false)
	hidden.connect(cancel)
	get_window().focus_exited.connect(cancel)
	get_viewport().size_changed.connect(cancel)


func restore(value: Variant) -> void:
	if value is Vector2 and value.is_finite() and value.x >= 0 and value.y >= 0:
		preferred = value


func place(origin: Vector2, toolbar_corner: Vector2) -> void:
	var limit := (get_viewport_rect().size - panel.size).max(Vector2.ZERO)
	var pos := origin.clamp(Vector2.ZERO, limit).round()
	# Slide to the nearer free side of the toolbar if the window fits there.
	var overlap := toolbar_corner - pos
	if overlap.x > 0 and overlap.y > 0:
		if limit.x >= toolbar_corner.x and (limit.y < toolbar_corner.y or overlap.x <= overlap.y):
			pos.x = toolbar_corner.x
		else:
			pos.y = minf(toolbar_corner.y, limit.y)
	panel.position = pos


func cancel() -> void:
	if dragging:
		dragging = false
		set_process_input(false)
		panel.position = _start
		canceled.emit()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventScreenTouch and event.pressed):
		cancel()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenDrag and event.index != 0:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if dragging and _touch == (event is InputEventScreenDrag):
			dragged.emit(panel.position + event.position - _grab)
		return
	if not ((event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
			or (event is InputEventScreenTouch and event.index == 0)):
		return
	if event.pressed and not dragging:
		_touch = event is InputEventScreenTouch
		_start = panel.position
		_grab = event.position
		dragging = true
		set_process_input(true)
	elif not event.pressed and dragging and _touch == (event is InputEventScreenTouch):
		if event.canceled:
			cancel()
			return
		dragging = false
		set_process_input(false)
		if panel.position != _start:
			preferred = panel.position
			committed.emit(preferred)


func _draw() -> void:
	var color := get_theme_color(&"grip")
	for i in 2:
		for j in 3:
			var point := Vector2(grip_inset + 2 + i * 5, size.y / 2 - 5 + j * 6)
			draw_circle(point, 1.3, color, true, -1, true)
