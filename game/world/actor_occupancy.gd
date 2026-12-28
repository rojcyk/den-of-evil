extends RefCounted
## Count bodies per tile, independently of terrain and the navigation graph.

var _counts: Dictionary[Vector2i, int] = {}


func occupied(cell: Vector2i) -> bool:
	return _counts.has(cell)


func place(cell: Vector2i) -> Footprint:
	return Footprint.new(_counts, cell)


class Footprint:
	var block_actors := true
	# One ground command can try several routes. A filtered search that
	# exhausts the map signals the walker to switch to a single flood.
	var exhausted := false
	var _counts: Dictionary[Vector2i, int]
	var _cells: Array[Vector2i] = []

	func _init(counts: Dictionary[Vector2i, int], cell: Vector2i) -> void:
		_counts = counts
		_claim(cell)

	func occupies(cell: Vector2i) -> bool:
		return cell in _cells

	# A lone walker needs no extra navigation filter. Explicit overlap and
	# the debug override can leave several actors in exactly the same cells.
	func active() -> bool:
		if not block_actors:
			return false
		if _counts.size() > _cells.size():
			return true
		for cell in _cells:
			if _counts[cell] > 1:
				return true
		return false

	func blocked(cell: Vector2i) -> bool:
		return block_actors and _counts.has(cell) and (_counts[cell] > 1 or cell not in _cells)

	func blocks_step(start: Vector2i, end: Vector2i) -> bool:
		return blocked(end) or (start.x != end.x and start.y != end.y and
			(blocked(Vector2i(start.x, end.y)) or blocked(Vector2i(end.x, start.y))))

	func _claim(cell: Vector2i) -> void:
		_counts[cell] = _counts.get(cell, 0) + 1
		_cells.append(cell)

	func _release(cell: Vector2i) -> void:
		if _counts[cell] == 1:
			_counts.erase(cell)
		else:
			_counts[cell] -= 1

	func begin_step(start: Vector2i, end: Vector2i) -> void:
		_claim(end)
		if start.x != end.x and start.y != end.y:
			_claim(Vector2i(start.x, end.y))
			_claim(Vector2i(end.x, start.y))

	func arrive(cell: Vector2i) -> void:
		# A redirect may have reversed the step. Both ends stayed reserved.
		for other in _cells:
			if other != cell:
				_release(other)
		_cells.resize(1)
		_cells[0] = cell

	func detach() -> void:
		for cell in _cells:
			_release(cell)
		_cells.clear()
		_counts = {}
