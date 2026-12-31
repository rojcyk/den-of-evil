@abstract
extends Resource
## Shared content. Runtime changes belong to the individual copy.

enum Category { PLAYER, NPC, WORLD_OBJECT, SCENERY, ITEM }

## Stable within this type of content, independent of display text and file path.
@export var id: StringName
@export var name: String
@export_multiline var description: String


@abstract func category() -> Category
