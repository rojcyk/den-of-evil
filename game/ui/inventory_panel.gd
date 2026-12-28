extends Panel
## The same layout drives drawing, hit testing and the drag preview.

const Inventory := preload("res://game/items/inventory.gd")
const COLUMNS := 4
const PADDING := 12
const HEADER := 52
const GAP := 5
const FOOTER := 54
const TITLE := Color("ffda9d")
const MUTED := Color("b0c1cf")

var storage: Inventory
var external := false
var slot_size := 64
var highlighted := -1:
	set(value):
		if highlighted != value:
			highlighted = value
			queue_redraw()

var _empty := _style(Color("101923"), Color("354251"))
var _filled := _style(Color("302824"), Color("956a3d"))
var _focus := _style(Color("403224"), Color("ffd088"), 2)
var _count := _style(Color("101316eb"), Color.TRANSPARENT, 0)
var _icons: Dictionary[String, Texture2D] = {}


func _style(background: Color, outline: Color, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = outline
	style.set_border_width_all(width)
	style.set_corner_radius_all(5)
	return style


func bind(inventory: Inventory) -> void:
	if storage:
		storage.changed.disconnect(queue_redraw)
	storage = inventory
	highlighted = -1
	if storage:
		storage.changed.connect(queue_redraw)
	queue_redraw()


func rows() -> int:
	return ceili(float(storage.capacity) / COLUMNS)


func fit(side: int) -> void:
	slot_size = side
	size = Vector2(COLUMNS * (side + GAP) - GAP + PADDING * 2,
		HEADER + rows() * (side + GAP) - GAP + PADDING + (FOOTER if external else 0))


func slot_rect(index: int) -> Rect2:
	var cell := Vector2(index % COLUMNS, floori(float(index) / COLUMNS))
	return Rect2(global_position + Vector2(PADDING, HEADER) + cell * (slot_size + GAP),
		Vector2.ONE * slot_size)


func slot_at(point: Vector2) -> int:
	if storage and visible and get_global_rect().has_point(point):
		for i in storage.capacity:
			if slot_rect(i).has_point(point):
				return i
	return -1


func icon_at(index: int) -> Texture2D:
	var path: String = storage.definition_at(index).icon
	if not _icons.has(path):
		_icons[path] = load(path)
	return _icons[path]


func _draw() -> void:
	if not storage:
		return
	var font := get_theme_default_font()
	var title := "Chest" if external else "Inventory"
	var used := storage.used()
	var counter := "%d / %d" % [used, storage.capacity]
	var inset := PADDING if external else 52
	var large := slot_size >= 54
	if size.x < 198:
		counter = ""
	var x := PADDING
	if not external:
		for i in 2:
			for j in 3:
				draw_circle(Vector2(x + 2 + i * 5, 21 + j * 6), 1.3, Color("8092a2"), true, -1, true)
		x += 16
	var title_size := 22 if large else (18 if size.x >= 220 else 16)
	draw_string(font, Vector2(x, 33), title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, TITLE)
	draw_string(font, Vector2(0, 32), counter, HORIZONTAL_ALIGNMENT_RIGHT, size.x - inset,
		16 if large else 14, MUTED)
	for i in storage.capacity:
		var rect := slot_rect(i)
		rect.position -= global_position
		var count := storage.quantity_at(i)
		var style := _filled if count else _empty
		draw_style_box(_focus if i == highlighted else style, rect)
		if count:
			var icon := icon_at(i)
			var side := floorf(slot_size * 0.79)
			var origin := rect.position + Vector2(floorf((slot_size - side) / 2.0), 1)
			draw_texture_rect(icon, Rect2(origin, Vector2.ONE * side), false)
			if count > 1:
				var pixels := 15 if large else 13
				var width := ceilf(font.get_string_size(str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x)
				var end := rect.end - Vector2(3, 3)
				draw_style_box(_count, Rect2(end - Vector2(width + 6, pixels + 3), Vector2(width + 6, pixels + 3)))
				draw_string(font, end - Vector2(width + 3, 3), str(count),
					HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color("fff3cf"))
