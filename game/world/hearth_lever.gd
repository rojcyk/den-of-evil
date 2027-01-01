class_name HearthLever
extends Resource
## The hearth and its one-way release share this link, even in different regions.

@export var id: StringName
@export var hearth_id: StringName
## The target is a bolted edge door or a concealed stairway.
@export var gate_id: StringName
## Only a door has a name and a refusal before release.
@export var gate_name: String
@export_multiline var bolted: String
@export_multiline var found: String
@export_multiline var pulled: String
@export_multiline var spent: String
