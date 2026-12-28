extends RefCounted
## Both windows remember their preferred origins independently. Temporary
## adjustments to fit another panel or a smaller screen are never saved.

const Slots := preload("res://game/ui/inventory_panel.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")
const STRIP := 64

signal moved

var bag_header: WindowHeader
var chest_header: WindowHeader
var prefer_chest := false
var dragging: bool:
	get: return bag_header.dragging or chest_header.dragging

var _bag: Slots
var _chest: Slots
var _bounds: Rect2
var _other_start: Vector2
var _margin := 8


func _init(bag: Slots, chest: Slots) -> void:
	_bag = bag
	_chest = chest
	bag_header = _bind(bag, chest)
	chest_header = _bind(chest, bag)


func _bind(panel: Slots, other: Slots) -> WindowHeader:
	var header: WindowHeader = panel.get_node("Header")
	header.panel = panel
	header.started.connect(_begin.bind(other))
	header.dragged.connect(_place.bind(panel, other))
	header.canceled.connect(_restore_neighbor.bind(other))
	return header


func _begin(other: Slots) -> void:
	_other_start = other.position


func _restore_neighbor(other: Slots) -> void:
	other.position = _other_start
	moved.emit()


func cancel() -> void:
	bag_header.cancel()
	chest_header.cancel()


func fit(size: Vector2) -> void:
	cancel()
	_margin = 20 if size.x - STRIP > 800 and size.y > 480 else 8
	_bounds = Rect2(Vector2(STRIP, 0), size - Vector2(STRIP, 0)).grow(-_margin)
	var side := _slot_size(false)
	var vertical := _slot_size(true) if _chest.visible else 0
	_bag.fit(maxi(side, vertical))
	var bag := _bounds.end - _bag.size
	bag.y = _bounds.get_center().y - _bag.size.y / 2
	var chest := Vector2(_bounds.position.x, bag.y)
	if _chest.visible:
		_chest.fit(_bag.slot_size)
		if vertical > side:
			bag = Vector2(_bounds.get_center().x - _bag.size.x / 2, _bounds.end.y - _bag.size.y)
			chest = Vector2(bag.x, _bounds.position.y)
	elif size.y > size.x and size.x < 600:
		bag.y = _bounds.end.y - _bag.size.y

	if bag_header.preferred != Vector2.INF:
		bag = bag_header.preferred
	if chest_header.preferred != Vector2.INF:
		chest = chest_header.preferred
	if _chest.visible and prefer_chest:
		_other_start = _clamp(bag, _bag)
		_place(chest, _chest, _bag)
	else:
		_other_start = _clamp(chest, _chest)
		_place(bag, _bag, _chest)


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


func _clamp(origin: Vector2, panel: Slots) -> Vector2:
	return origin.clamp(_bounds.position, _bounds.end - panel.size).round()


func _place(origin: Vector2, active: Slots, other: Slots) -> void:
	active.position = _clamp(origin, active)
	if _chest.visible:
		other.position = _other_start
		if active.get_rect().intersects(other.get_rect()):
			_separate(active, other)
	moved.emit()


# Compare the four ways to separate two rectangles. Keep the grabbed window
# under the pointer first, then move its neighbor the shortest distance.
func _separate(active: Slots, other: Slots) -> void:
	var desired := active.position
	var best_shift := INF
	var best_push := INF
	for axis in [Vector2.AXIS_X, Vector2.AXIS_Y]:
		if active.size[axis] + other.size[axis] + _margin > _bounds.size[axis]:
			continue
		for before: bool in [true, false]:
			var a := desired
			var b := _other_start
			if before:
				a[axis] = minf(a[axis], _bounds.end[axis] - other.size[axis] - _margin - active.size[axis])
				b[axis] = a[axis] + active.size[axis] + _margin
			else:
				a[axis] = maxf(a[axis], _bounds.position[axis] + other.size[axis] + _margin)
				b[axis] = a[axis] - _margin - other.size[axis]
			var shift := a.distance_squared_to(desired)
			var push := b.distance_squared_to(_other_start)
			if shift < best_shift or (shift == best_shift and push < best_push):
				best_shift = shift
				best_push = push
				active.position = a
				other.position = b
