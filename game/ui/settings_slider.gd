extends HSlider
## HSlider changes on press. Wait for a touch release before saving because
## the containing ScrollContainer can still claim the gesture as a swipe.

signal adjusted(amount: float)
signal preview_changed(amount: float)

@onready var _list: ScrollContainer = %SettingsScroll

var _touch := false
var _scrolling := false
var _before: float
var _press: Vector2


func _ready() -> void:
	value_changed.connect(_on_value_changed)
	drag_ended.connect(_on_drag_ended)


func _gui_input(event: InputEvent) -> void:
	if _touch and event.is_canceled():
		_cancel_touch()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_touch = event.device == InputEvent.DEVICE_ID_EMULATION
		_press = event.global_position
		_before = value
		_scrolling = false
	elif _touch and not _scrolling and event is InputEventMouseMotion:
		# Once the drag is horizontal, small vertical drift must not start a swipe.
		var travel: Vector2 = (event.global_position - _press).abs()
		if travel.x > maxf(_list.scroll_deadzone, travel.y):
			mouse_filter = MOUSE_FILTER_STOP


func _notification(what: int) -> void:
	if not _touch:
		return
	if what == NOTIFICATION_SCROLL_BEGIN:
		_scrolling = true
		_restore_value()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or (
			what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		_cancel_touch()


func _cancel_touch() -> void:
	_touch = false
	mouse_filter = MOUSE_FILTER_PASS
	_restore_value()


func _restore_value() -> void:
	set_value_no_signal(_before)
	preview_changed.emit(value)


func _on_value_changed(amount: float) -> void:
	if _touch and _scrolling:
		_restore_value()
		return
	preview_changed.emit(amount)
	if not _touch:
		adjusted.emit(amount)


func _on_drag_ended(changed: bool) -> void:
	mouse_filter = MOUSE_FILTER_PASS
	if _touch and (_scrolling or not is_visible_in_tree()):
		_cancel_touch()
	elif _touch and changed:
		adjusted.emit(value)
	_touch = false
