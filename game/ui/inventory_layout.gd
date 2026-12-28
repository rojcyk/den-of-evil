extends RefCounted
## Each window keeps its own position, even when the two overlap.
## Clamping to a smaller viewport never changes the saved preference.

const Slots := preload("res://game/ui/inventory_panel.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")
const STRIP := 64

signal moved

var bag_header: WindowHeader
var container_header: WindowHeader
var dragging: bool:
	get: return bag_header.dragging or container_header.dragging

var _bag: Slots
var _container: Slots
var _bounds: Rect2
var _toolbar_corner: Vector2
var _margin := 8


func _init(bag: Slots, container: Slots) -> void:
	_bag = bag
	_container = container
	bag_header = _bind(bag)
	container_header = _bind(container)


func _bind(panel: Slots) -> WindowHeader:
	var header: WindowHeader = panel.get_node("Header")
	header.panel = panel
	header.dragged.connect(_place.bind(header))
	header.canceled.connect(moved.emit)
	return header


func cancel() -> void:
	bag_header.cancel()
	container_header.cancel()


func fit(size: Vector2, toolbar_bottom: float) -> void:
	cancel()
	_toolbar_corner = Vector2(STRIP, toolbar_bottom)
	# The inset sizes and spaces the default layout only.
	_margin = 20 if size.x - STRIP > 800 and size.y > 480 else 8
	_bounds = Rect2(Vector2(STRIP, 0), size - Vector2(STRIP, 0)).grow(-_margin)
	var side := _slot_size(false)
	var vertical := _slot_size(true) if _container.visible else 0
	_bag.fit(maxi(side, vertical))
	var bag := _bounds.end - _bag.size
	bag.y = _bounds.get_center().y - _bag.size.y / 2
	var container := Vector2(_bounds.position.x, bag.y)
	if _container.visible:
		_container.fit(_bag.slot_size)
		if vertical > side:
			bag = Vector2(_bounds.get_center().x - _bag.size.x / 2, _bounds.end.y - _bag.size.y)
			container = Vector2(bag.x, _bounds.position.y)
	elif size.y > size.x and size.x < 600:
		bag.y = _bounds.end.y - _bag.size.y

	if bag_header.preferred != Vector2.INF:
		bag = bag_header.preferred
	if container_header.preferred != Vector2.INF:
		container = container_header.preferred
	bag_header.place(bag, _toolbar_corner)
	if _container.visible:
		container_header.place(container, _toolbar_corner)
	moved.emit()


func _slot_size(stacked: bool) -> int:
	var width := _bounds.size.x
	if _container.visible and not stacked:
		width = (width - _margin) / 2.0
	var across := (width - 2 * Slots.PADDING + Slots.GAP) / Slots.COLUMNS
	var rows := _bag.rows()
	var container_rows := _container.rows() if _container.visible else 0
	var available := _bounds.size.y - Slots.HEADER - Slots.PADDING + Slots.GAP
	if stacked:
		rows += container_rows
		available -= _margin + Slots.HEADER + Slots.PADDING + Slots.FOOTER - Slots.GAP
	var down := available / maxi(1, rows)
	if not stacked and container_rows > 0:
		# Both grids share a slot size, but only the container needs a footer.
		down = minf(down, (available - Slots.FOOTER) / container_rows)
	return clampi(floori(minf(across, down)) - Slots.GAP, 1, 64)


func _place(origin: Vector2, header: WindowHeader) -> void:
	header.place(origin, _toolbar_corner)
	moved.emit()
