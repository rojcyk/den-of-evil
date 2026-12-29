class_name MusicScore
extends Resource
## Author the range of each pause and overlap in seconds. Paths keep the
## score lightweight when a map definition is read for travel or validation.

@export_file("*.ogg") var tracks: PackedStringArray
@export var entrance_seconds := Vector2(2.0, 5.0)
@export var overlap_seconds := Vector2(3.0, 8.0)
@export var rest_seconds := Vector2(20.0, 80.0)
@export_range(1, 16, 1, "or_greater") var max_run := 3
