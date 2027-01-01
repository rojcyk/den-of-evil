class_name MapFile
extends Resource
## A small catalog entry. Resolving a map must not preload other maps' terrain.

@export var map_id: StringName
## Surface destinations opt into Maps by name. Dungeons use their links instead.
@export var title: String
## Surface entrances that can also be chosen while already on this map.
@export var destinations: Dictionary[StringName, String] = {}
## A named comparison entrance puts this destination under Previews.
@export var rows_entrance: StringName
## Leave empty for a preview that opens directly on its rows.
@export var preview_action := "Scene"
@export_file("*.tres") var path: String
