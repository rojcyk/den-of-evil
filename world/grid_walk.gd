extends RefCounted
## Movement on the open floor. One tile spans one world unit on each axis.

const BOUNDS := Rect2i(-32, -32, 65, 65)
const SPEED := 4.0

var tile := Vector2i.ZERO  # Last center reached, even when reversing mid-step.
var destination := Vector2i.ZERO
var position := Vector2.ZERO
var direction := Vector2i.ZERO

var _from := Vector2i.ZERO
var _to := Vector2i.ZERO
var _traveled := 0.0


func is_moving() -> bool:
	return _from != _to or tile != destination


func move_to(target: Vector2i) -> void:
	if not BOUNDS.has_point(target):
		return
	destination = target
	if _from == _to:
		return

	# Finish or retrace the current segment, keeping our heading on a tie.
	var remaining := _from.distance_to(_to) - _traveled
	if _traveled + _route_length(_from) < remaining + _route_length(_to):
		var old_from := _from
		_from = _to
		_to = old_from
		_traveled = remaining


func _route_length(start: Vector2i) -> float:
	var steps := (destination - start).abs()
	return maxi(steps.x, steps.y) + (sqrt(2.0) - 1.0) * mini(steps.x, steps.y)


func advance(delta: float) -> void:
	var distance := SPEED * delta
	while distance > 0.0 and is_moving():
		if _from == _to:
			_to = tile + (destination - tile).sign()
		direction = _to - _from
		var length := direction.length()
		_traveled += distance
		if _traveled < length and not is_equal_approx(_traveled, length):
			position = Vector2(_from).lerp(Vector2(_to), _traveled / length)
			return

		# Carry unused distance through turns without slowing down.
		distance = _traveled - length
		tile = _to
		position = Vector2(tile)
		_from = tile
		_traveled = 0.0
