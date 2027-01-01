extends RefCounted
## Each window keeps its own position, even when the two overlap.
## Clamping to a smaller viewport never changes the saved preference.

const Slots := preload("res://game/ui/inventory_panel.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")

signal moved

var left_edge := 0.0
var bag_header: WindowHeader
var inventory_header: WindowHeader
var container_header: WindowHeader
var dragging: bool:
	get: return bag_header.dragging or container_header.dragging or inventory_header.dragging

var _bag: Slots
var _inventory: Panel
var _container: Slots
var _bounds: Rect2
var _margin := 8


func _init(bag: Slots, container: Slots, inventory: Panel) -> void:
	_bag = bag
	_inventory = inventory
	_container = container
	bag_header = _bind(bag)
	inventory_header = _bind(inventory)
	inventory_header.get_node("Title").text = "Inventory"
	container_header = _bind(container)


func _bind(panel: Control) -> WindowHeader:
	var header: WindowHeader = panel.get_node("Header")
	header.panel = panel
	header.dragged.connect(_place.bind(header))
	header.canceled.connect(moved.emit)
	return header


func cancel() -> void:
	bag_header.cancel()
	inventory_header.cancel()
	container_header.cancel()


func fit(size: Vector2) -> void:
	cancel()
	# The inset sizes and spaces the default layout only.
	_margin = 20 if size.x - left_edge > 800 and size.y > 480 else 8
	_bounds = Rect2(Vector2(left_edge, 0), Vector2(size.x - left_edge, size.y)).grow(-_margin)
	if _inventory.visible:
		_fit_inventory()
		moved.emit()
		return
	var side := _slot_size(false)
	var vertical := _slot_size(true) if _container.visible else 0
	_bag.fit(maxi(side, vertical), 0.0 if _container.visible else minf(_bounds.size.x, 240.0))
	var bag := _bounds.end - _bag.size
	bag.y = _bounds.get_center().y - _bag.size.y / 2
	var container := Vector2(_bounds.position.x, bag.y)
	if _container.visible:
		_container.fit(_bag.slot_size)
		if vertical > side:
			bag = Vector2(_bounds.get_center().x - _bag.size.x / 2, _bounds.end.y - _bag.size.y)
			container = Vector2(_bounds.get_center().x - _container.size.x / 2, _bounds.position.y)
	elif size.y > size.x and size.x < 600:
		bag.y = _bounds.end.y - _bag.size.y

	if bag_header.preferred != Vector2.INF:
		bag = bag_header.preferred
	if container_header.preferred != Vector2.INF:
		container = container_header.preferred
	bag_header.place(bag, left_edge)
	if _container.visible:
		container_header.place(container, left_edge)
	moved.emit()


func _fit_inventory() -> void:
	var stacked := _bounds.size.x < 480 + _margin
	var roomy := _bounds.size.y >= (730 if stacked else 380) and _bounds.size.x >= (296 if stacked else 600)
	_inventory.size = Vector2(296, 300) if roomy else Vector2(240, 242)
	var room := _bounds.size
	if stacked:
		room.y -= _inventory.size.y + _margin
	else:
		room.x -= _inventory.size.x + _margin
	var across := (room.x - 2 * Slots.PADDING + Slots.GAP) / Slots.COLUMNS
	var down := (room.y - Slots.HEADER - Slots.PADDING + Slots.GAP) / _bag.rows()
	var side := clampi(floori(minf(across, down)) - Slots.GAP, 36, 64)
	_bag.fit(side, _inventory.size.x)
	var bag := Vector2(_bounds.end.x - _bag.size.x, _bounds.get_center().y - _bag.size.y / 2)
	var gear := Vector2(bag.x - _margin - _inventory.size.x, _bounds.get_center().y - _inventory.size.y / 2)
	if stacked:
		bag = Vector2(_bounds.get_center().x - _bag.size.x / 2, _bounds.end.y - _bag.size.y)
		gear = Vector2(_bounds.get_center().x - _inventory.size.x / 2, bag.y - _margin - _inventory.size.y)
	elif roomy:
		gear.x = _bounds.position.x
	bag_header.place(bag if bag_header.preferred == Vector2.INF else bag_header.preferred, left_edge)
	inventory_header.place(gear if inventory_header.preferred == Vector2.INF else inventory_header.preferred, left_edge)
	if _bag.visible and _bag.get_rect().intersects(_inventory.get_rect()):
		if bag_header.preferred == Vector2.INF and inventory_header.preferred != Vector2.INF:
			_separate(inventory_header, bag_header, stacked)
		elif inventory_header.preferred == Vector2.INF and bag_header.preferred != Vector2.INF:
			_separate(bag_header, inventory_header, stacked)


func _separate(moved: WindowHeader, automatic: WindowHeader, stacked: bool) -> void:
	# Put the unpositioned window on the far edge. On a tight viewport
	# clamp its neighbour just enough to fit, keeping both preferences intact.
	var axis := Vector2.AXIS_Y if stacked else Vector2.AXIS_X
	var saved := moved.panel.position
	var other := automatic.panel.position
	if moved.panel.get_rect().get_center()[axis] < _bounds.get_center()[axis]:
		other[axis] = _bounds.end[axis] - automatic.panel.size[axis]
		saved[axis] = minf(saved[axis], other[axis] - _margin - moved.panel.size[axis])
	else:
		other[axis] = _bounds.position[axis]
		saved[axis] = maxf(saved[axis], other[axis] + automatic.panel.size[axis] + _margin)
	automatic.place(other, left_edge)
	moved.place(saved, left_edge)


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
		available -= _margin + Slots.HEADER + Slots.PADDING + Slots.FOOTER - Slots.GAP + _container.letter_size.y
	var down := available / maxi(1, rows)
	if not stacked and container_rows > 0:
		# Both grids share a slot size, but only the container needs a footer.
		down = minf(down, (available - Slots.FOOTER - _container.letter_size.y) / container_rows)
	return clampi(floori(minf(across, down)) - Slots.GAP, 1, 64)


func _place(origin: Vector2, header: WindowHeader) -> void:
	header.place(origin, left_edge)
	moved.emit()
