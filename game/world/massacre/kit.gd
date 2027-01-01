@tool
extends RefCounted
## Resolve a Church Basement placement to its damaged equivalent, keeping
## the original file type so composed tables and working lights stay intact.

const BASEMENT := "res://game/world/undercroft/"
const ROOT := "res://game/world/massacre/"


static func model_path(source: String, bloodied := false) -> String:
	if not source.begins_with(BASEMENT):
		return source
	var damaged := ROOT + source.trim_prefix(BASEMENT)
	if not bloodied:
		var dry := damaged.get_basename() + "_dry." + damaged.get_extension()
		if ResourceLoader.exists(dry, "PackedScene"):
			return dry
	# Pieces without a pair only have damage and dirt.
	return damaged
