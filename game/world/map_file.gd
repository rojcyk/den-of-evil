class_name MapFile
extends Resource
## A small catalog entry. Resolving a map must not preload other maps' terrain.

@export var map_id: StringName
@export_file("*.tres") var path: String
