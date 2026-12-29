extends Resource
## Shared item data. Inventories store a stable ID and quantity per stack.

@export var id: StringName
@export var name: String
@export_multiline var description: String
@export var icon: Texture2D
## Keep the path, not a loaded scene, while the item is in storage.
@export_file("*.glb") var ground_model: String
@export_range(1, 9999, 1, "or_greater") var stack_limit := 1
## Keys always occupy one slot each, including on restore.
@export var is_key := false
