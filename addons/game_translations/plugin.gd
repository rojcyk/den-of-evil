@tool
extends EditorPlugin

var _parser := preload("resource_parser.gd").new()


func _enter_tree() -> void:
	add_translation_parser_plugin(_parser)


func _exit_tree() -> void:
	remove_translation_parser_plugin(_parser)
