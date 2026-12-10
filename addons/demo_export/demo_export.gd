@tool
extends EditorExportPlugin

## Exports with the custom feature "demo" (the Demo presets): leaves out what
## DemoContent finds past the story lock, and checks the finished build for it.
## Any other preset exports as if this plugin were not there.

const DemoContent = preload("res://addons/demo_export/demo_content.gd")
const PackReader = preload("res://addons/demo_export/pack_reader.gd")

const DEMO_FEATURE: String = "demo"
const MESSAGE_CATEGORY: String = "Demo"

# Null while a preset other than a demo one is exported.
var _content: DemoContent = null
var _export_path: String = ""

func _get_name() -> String:
	return "DemoExport"

func _export_begin(features: PackedStringArray, _is_debug: bool, path: String, _flags: int) -> void:
	_content = null
	if !features.has(DEMO_FEATURE):
		return
	_export_path = path
	_content = DemoContent.new()
	if !_content.analyse():
		_fail(_content.error)

func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if _content == null:
		return
	# Not knowing what to leave out, leave out everything: a broken build is
	# noticed, one with the whole game in it is not.
	if !_content.error.is_empty() or _content.left_out.has(path):
		skip()
	elif _content.replacements.has(path):
		add_file(path, _content.replacements[path], false)
		skip()

func _export_end() -> void:
	if _content == null:
		return
	if _content.error.is_empty():
		_check_build()
	_content = null

## Reads the finished build's own list of files: none of them may be one that
## was to be left out.
func _check_build() -> void:
	var packed: PackedStringArray = PackReader.list_files(_export_path)
	if packed.is_empty():
		_fail("The finished build could not be read, so it was not checked: %s" % _export_path)
		return
	var found: PackedStringArray = []
	for path in packed:
		if _content.is_left_out_in_build(path):
			found.append(path)
	if found.is_empty():
		print("Demo export: %d files left out, none of them is in the build." % _content.left_out.size())
	else:
		_fail("%d files that should not be in the demo are in the build:\n%s" % [found.size(), "\n".join(found)])

func _fail(message: String) -> void:
	push_error("Demo export: " + message)
	get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR, MESSAGE_CATEGORY, message)
