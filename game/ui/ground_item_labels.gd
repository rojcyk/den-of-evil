extends Control
## Pooled HUD labels follow the resident ground views. No label owns a target
## or a map, so collecting a stack or retiring a region needs no UI cleanup.

const Ground := preload("res://game/world/map_ground.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const View := preload("res://game/world/interactable_view.gd")
const GAP := 4.0

var hud_labels: Array[Control] = []
var _held: Dictionary[KeyLocation, bool] = {}
var _anchors := PackedVector2Array()
var _rows: Dictionary[int, Array] = {}
var _height: float


func _ready() -> void:
	get_window().focus_exited.connect(_cancel)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_cancel()


func _cancel() -> void:
	_held.clear()
	hide()


func _input(event: InputEvent) -> void:
	if not event.is_action(&"show_ground_items") or event.is_echo():
		return
	var side: KeyLocation = event.location if event is InputEventKey else KEY_LOCATION_UNSPECIFIED
	if event.is_pressed():
		_held[side] = true
	else:
		_held.erase(side)
	visible = not _held.is_empty()


func refresh(views: Dictionary[Vector3i, View], camera: Camera3D, player: Vector2) -> void:
	_anchors.clear()
	var bounds := Rect2(Vector2.ZERO, size)
	for cell in views:
		var view := views[cell]
		var item := view.target as GroundItem
		if not view.is_visible_in_tree() or item.center.distance_squared_to(player) >= Ground.VIEW_LIMIT ** 2:
			continue
		var point := view.global_position
		if not camera.is_position_in_frustum(point):
			continue
		var anchor := camera.unproject_position(point) - position
		if not bounds.has_point(anchor):
			continue
		_prepare_label(_anchors.size(), item)
		_anchors.append(anchor)

	for i in range(_anchors.size(), get_child_count()):
		get_child(i).hide()
	queue_redraw()
	if _anchors.is_empty():
		return

	# All names use the same single-line style. Index obstacles by the
	# rows a label could occupy, so a busy screen only checks local gaps.
	_height = get_child(0).size.y
	_rows.clear()
	for label in hud_labels:
		if label.visible:
			_reserve(Rect2(label.position - position, label.size))
	for anchor in _anchors:
		# Reserve the prop itself before fitting any of the nearby names.
		_reserve(Rect2(anchor, Vector2.ZERO).grow(10.0))

	for i in _anchors.size():
		var label := get_child(i) as Label
		label.position = _place(_anchors[i], label.size, bounds.grow(-GAP))
		_reserve(label.get_rect())


func _prepare_label(index: int, item: GroundItem) -> void:
	if index == get_child_count():
		var node := Label.new()
		node.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.theme_type_variation = &"ActionHint"
		add_child(node)
	var label := get_child(index) as Label
	var caption := item.display_title()
	if item.contents.capacity == 1 and item.contents.quantity_at(0) > 1:
		caption = tr("{item} × {count}").format({"item": caption, "count": item.contents.quantity_at(0)})
	if label.text != caption:
		label.text = caption
		label.reset_size()
	label.show()


func _reserve(rect: Rect2) -> void:
	rect = rect.grow(GAP)
	for row in range(floori((rect.position.y - _height) / _height), floori(rect.end.y / _height) + 1):
		var spans: Array = _rows.get_or_add(row, [])
		var index := spans.bsearch_custom(rect, func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
		spans.insert(index, rect)


func _place(anchor: Vector2, extent: Vector2, bounds: Rect2) -> Vector2:
	# Round once, so a moving camera cannot alternate the preferred side
	# of the item on every subpixel change.
	var ideal := anchor.round() - extent * 0.5
	var best := (ideal - Vector2(0, 20.0 + _height * 0.5)).clamp(bounds.position, bounds.end - extent)
	var distance := INF
	# Sweep free intervals on each side of the anchor. Once a row itself
	# is farther away than the best fit, no other row can improve on it.
	for row in range(ceili(bounds.size.y / (_height + GAP))):
		var gap := 20.0 + row * (_height + GAP)
		if gap + _height * 0.5 > distance:
			break
		for y: float in [roundf(anchor.y - gap - _height), roundf(anchor.y + gap)]:
			if y < bounds.position.y or y + _height > bounds.end.y:
				continue
			var candidate := Vector2(_nearest_x(ideal.x, y, extent.x, bounds), y)
			if candidate.distance_to(ideal) < distance:
				best = candidate
				distance = best.distance_to(ideal)
	return best.round()


func _nearest_x(x: float, y: float, width: float, bounds: Rect2) -> float:
	var best := INF
	var left := bounds.position.x
	var spans: Array = _rows.get(floori(y / _height), [])
	for i in spans.size() + 1:
		var right := bounds.end.x
		var next := right
		if i < spans.size():
			var other: Rect2 = spans[i]
			if other.end.y <= y or other.position.y >= y + _height:
				continue
			right = other.position.x
			next = other.end.x
		if left + width <= right:
			var candidate := clampf(x, left, right - width)
			if absf(x - candidate) < absf(x - best):
				best = candidate
			if candidate >= x:
				break
		left = maxf(left, next)
	return best


func _draw() -> void:
	for i in _anchors.size():
		var label := get_child(i) as Label
		var rect := label.get_rect()
		var anchor := _anchors[i]
		var edge := anchor.clamp(rect.position, rect.end)
		draw_line(edge, anchor.move_toward(edge, 8.0), label.get_theme_color(&"font_color"), 1.5, true)
