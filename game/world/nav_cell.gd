extends RefCounted
## A cell in one simulation. XY are the same tile coordinates as Vector2i.
## Z indexes a surface, not a height. Only stable surface IDs leave the map.


static func at(tile: Vector2i, layer := 0) -> Vector3i:
	return Vector3i(tile.x, tile.y, layer)


static func tile(cell: Vector3i) -> Vector2i:
	return Vector2i(cell.x, cell.y)


static func tiles(cells: Array[Vector3i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in cells:
		result.append(tile(cell))
	return result
