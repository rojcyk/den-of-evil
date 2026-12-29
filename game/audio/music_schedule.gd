extends RefCounted
## Music has its own random sequence, independent of gameplay and save data.

const Score := preload("res://game/audio/music_score.gd")

var rng := RandomNumberGenerator.new()
var score: Score
var _order: Array[String] = []
var _index := -1
var _run_left := 0


func _init(paths: PackedStringArray, source: Score = null) -> void:
	score = source if source else Score.new()
	_order.assign(paths)


func has_tracks() -> bool:
	return not _order.is_empty()


func contains(path: String) -> bool:
	return _order.has(path)


func has_turn(path: String) -> bool:
	var start := _index if _index >= 0 and _index < _order.size() else 0
	return _order.find(path, start) >= 0


func entrance_seconds() -> float:
	_run_left = 0
	return _duration(score.entrance_seconds)


func rest_seconds() -> float:
	_run_left = 0
	return _duration(score.rest_seconds)


## Preloading a cue must not consume its turn if an event interrupts the load.
func peek_track() -> String:
	if _order.is_empty():
		return ""
	if _index < 0 or _index == _order.size():
		_shuffle()
		_index = 0
	return _order[_index]


## An event can bring a later cue forward without losing the displaced one.
func next_track(preferred := "") -> String:
	var path := peek_track()
	if path.is_empty():
		return ""
	if not preferred.is_empty():
		var slot := _order.find(preferred, _index)
		if slot < 0:
			return ""
		_order[slot] = path
		_order[_index] = preferred
		path = preferred
	_index += 1
	return path


## Negative for a crossfade, positive for a rest after the final note.
func transition_seconds() -> float:
	if _run_left == 0:
		_run_left = rng.randi_range(1, maxi(1, mini(score.max_run, _order.size())))
	_run_left -= 1
	if _run_left > 0:
		return -_duration(score.overlap_seconds)
	return rest_seconds()


func _duration(bounds: Vector2) -> float:
	return maxf(0.0, rng.randf_range(bounds.x, bounds.y))


func _shuffle() -> void:
	var pool := _order.duplicate()
	var next: Array[String] = []
	while not pool.is_empty():
		next.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	# Don't let a new pass repeat either the last cue or the whole sequence.
	if _index >= 0 and next.size() > 1 and next.front() == _order.back():
		next.insert(rng.randi_range(1, next.size() - 1), next.pop_front())
	if _index >= 0 and next.size() > 2 and next == _order:
		next.push_front(next.pop_at(1))
	_order = next
