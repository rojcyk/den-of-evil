extends RefCounted
## Responsive layout and title-bar movement. Fitting a temporary viewport
## never overwrites the user's preferred position.

const Slots := preload("res://game/ui/inventory_panel.gd")
const STRIP := 64

signal moved
signal committed(position: Vector2)

var dragging := false
var _preferred := Vector2.INF
var _bag: Slots
var _chest: Slots
var _bounds: Rect2
var _stacked := false
var _touch := false
var _grab: Vector2
var _start: Vector2
var _margin := 8


func _init(bag: Slots, chest: Slots, header: Control) -> void:
	_bag = bag
	_chest = chest
	header.mouse_default_cursor_shape = Control.CURSOR_MOVE
	header.gui_input.connect(_header_input)


func restore(value: Variant) -> void:
	if value is Vector2 and value.is_finite() and value.x >= 0 and value.y >= 0:
		_preferred = value


func fit(size: Vector2) -> void:
	dragging = false
	_margin = 20 if size.x - STRIP > 800 and size.y > 480 else 8
	_bounds = Rect2(Vector2(STRIP, 0), size - Vector2(STRIP, 0)).grow(-_margin)
	var side := _slot_size(false)
	var vertical := _slot_size(true) if _chest.visible else 0
	_stacked = vertical > side
	_bag.fit(maxi(side, vertical))
	if _chest.visible:
		_chest.fit(_bag.slot_size)
	var origin := _preferred
	if origin == Vector2.INF:
		origin = Vector2(_bounds.end.x - _bag.size.x, _bounds.get_center().y - _bag.size.y / 2)
		if _stacked:
			origin = Vector2(_bounds.get_center().x - _bag.size.x / 2, _bounds.end.y - _bag.size.y)
		elif not _chest.visible and size.y > size.x and size.x < 600:
			origin.y = _bounds.end.y - _bag.size.y
	_place(origin)


func _slot_size(stacked: bool) -> int:
	var width := _bounds.size.x
	if _chest.visible and not stacked:
		width = (width - _margin) / 2.0
	var across := (width - 2 * Slots.PADDING + Slots.GAP) / Slots.COLUMNS
	var rows := _bag.rows()
	var available := _bounds.size.y - Slots.HEADER - Slots.PADDING + Slots.GAP
	if stacked:
		rows += _chest.rows()
		available -= _margin + Slots.HEADER + Slots.PADDING + Slots.FOOTER - Slots.GAP
	return clampi(floori(minf(across, available / rows)) - Slots.GAP, 1, 64)


func _place(origin: Vector2) -> void:
	var low := _bounds.position
	var high := _bounds.end - _bag.size
	if _chest.visible:
		# Reserve space on the edge opposite the bag. When space is tight,
		# crossing the midpoint exchanges the panels instead of covering one.
		var axis := Vector2.AXIS_Y if _stacked else Vector2.AXIS_X
		var anchor := Vector2(low.x, _bounds.get_center().y - _bag.size.y / 2)
		if _stacked:
			anchor.x = _bounds.get_center().x - _chest.size.x / 2
		if origin[axis] + _bag.size[axis] / 2 < _bounds.get_center()[axis]:
			anchor[axis] = _bounds.end[axis] - _chest.size[axis]
			high[axis] = anchor[axis] - _margin - _bag.size[axis]
		else:
			anchor[axis] = low[axis]
			low[axis] += _chest.size[axis] + _margin
		_chest.position = anchor.floor()
	_bag.position = origin.clamp(low, high).round()
	moved.emit()


func cancel() -> void:
	if dragging:
		dragging = false
		_place(_start)


func _header_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if dragging and _touch == (event is InputEventScreenDrag):
			_place(_bag.position + event.position - _grab)
		return
	if not ((event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
			or (event is InputEventScreenTouch and event.index == 0)):
		return
	if event.pressed and not dragging:
		_touch = event is InputEventScreenTouch
		_start = _bag.position
		_grab = event.position
		dragging = true
	elif not event.pressed and dragging and _touch == (event is InputEventScreenTouch):
		if event.canceled:
			cancel()
			return
		dragging = false
		if _bag.position != _start:
			_preferred = _bag.position
			committed.emit(_preferred)
