extends Resource
## Shared item data. Inventories store a stable ID and quantity per stack.

@export var id: StringName
@export var name: String
@export_multiline var description: String
@export var icon: Texture2D
@export_range(1, 9999, 1, "or_greater") var stack_limit := 1
