@tool
extends EditorPlugin
## Registra la importación de Salmar (color_merge_import.gd). Prendido en project.godot [editor_plugins].

var _merge: EditorScenePostImportPlugin = null

func _enter_tree() -> void:
	_merge = preload("res://addons/salmar_import/color_merge_import.gd").new()
	add_scene_post_import_plugin(_merge)

func _exit_tree() -> void:
	if _merge: remove_scene_post_import_plugin(_merge)
	_merge = null
