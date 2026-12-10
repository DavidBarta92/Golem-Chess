@tool
extends EditorPlugin

const DemoExport = preload("res://addons/demo_export/demo_export.gd")

var export_plugin: EditorExportPlugin

func _enter_tree() -> void:
	export_plugin = DemoExport.new()
	add_export_plugin(export_plugin)

func _exit_tree() -> void:
	remove_export_plugin(export_plugin)
	export_plugin = null
