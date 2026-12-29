extends AudioStreamPlayer
## A looping bed starts partway through. For intermittent sounds, set the
## range in seconds and add a one-shot Timer to this player.

@export var interval := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
@onready var outdoor_gain := volume_linear
var room_gain := 0.0:
	set(value):
		room_gain = value
		_mix()
var variation_gain := 1.0:
	set(value):
		variation_gain = value
		_mix()


func _ready() -> void:
	# Preserve the mix set on the player before the area fades in.
	_mix()
	if not stream:
		return
	if interval == Vector2.ZERO:
		play(_rng.randf_range(0.0, stream.get_length()))
	else:
		$Timer.timeout.connect(_on_timeout)
		_schedule()


func _mix() -> void:
	volume_linear = outdoor_gain * room_gain * variation_gain


func _schedule() -> void:
	$Timer.start(_rng.randf_range(interval.x, interval.y))


func _on_timeout() -> void:
	if not playing:
		play()
	_schedule()


func _notification(what: int) -> void:
	# Keep the wind and each timer's remaining wait. A passing sound that
	# started before the pause or focus loss has already had its turn.
	if interval != Vector2.ZERO and (what == NOTIFICATION_PAUSED or what == NOTIFICATION_DISABLED):
		stop()
