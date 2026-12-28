extends Node
## Keep this after the HUD so it gets input first, even while Settings is open.


func _input(event: InputEvent) -> void:
	# iOS reports a long hold as another press on the existing contact.
	# The original recipient already owns the hold and must keep the release.
	if event is InputEventScreenTouch and event.pressed and event.long_press:
		get_viewport().set_input_as_handled()
