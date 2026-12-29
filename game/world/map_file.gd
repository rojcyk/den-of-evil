class_name MapFile
extends Resource
## A small catalog entry. Resolving a map must not preload other maps' terrain.

@export var map_id: StringName
## Surface destinations opt into Maps by name. Dungeons use their links instead.
@export var title: String
@export_file("*.tres") var path: String
