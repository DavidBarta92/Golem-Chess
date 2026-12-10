@tool
extends RefCounted

## What a demo leaves out: everything only the story past its lock reaches
## (StoryDefinition.locked_from_node_id). It is worked out from the project's
## own files, so moving the lock on moves the demo with it.
## Docs/DemoBuild/DEMO_BUILD.md has the rules in words.

const StoryFeatures = preload("res://Scripts/Story/StoryFeatures.gd")

const STORY_PATH: String = "res://Story/story_definition.tres"
const TRANSLATIONS_CSV_PATH: String = "res://Localization/translations.csv"
const WORK_DIR: String = "res://.godot/demo_export"

const STAMPS_DIR: String = "res://Stamps/"
const DECKS_DIR: String = "res://Decks/"
const PACKS_DIR: String = "res://Packs/"
const PUZZLES_DIR: String = "res://Puzzles/"
const BOSSES_DIR: String = "res://Story/Bosses/"

## A file in one of these is left out unless the demo uses it. Anything
## elsewhere stays in, but for what only left-out files use.
const CONTENT_DIRS: Array[String] = [
	"res://Story/", "res://Scenes/Reward/", "res://Portraits/", "res://PieceVisualSets/",
	"res://StampPrints/", STAMPS_DIR, DECKS_DIR, PACKS_DIR, PUZZLES_DIR,
]
## These have a folder for each set of stamps, and a set is in or out as a whole.
const SET_DIRS: Array[String] = [STAMPS_DIR, "res://StampPrints/", "res://PieceVisualSets/"]
## The pack the game falls back on (PackDefinitionLibrary.DEFAULT_PACK_ID).
const ALWAYS_IN_PACK_IDS: Array[String] = ["basic_pack"]
## Match statistics of every stamp, for the developer window only.
const ALWAYS_LEFT_OUT: Array[String] = ["res://Data/Balance/stamp_values.tres"]

const TEXT_EXTENSIONS: Array[String] = ["tres", "tscn", "gd", "gdshader", "gdshaderinc", "godot"]
## Not files of the game: their notes by a resource.
const SIDECAR_EXTENSIONS: Array[String] = ["import", "uid", "md"]
## What these mention does not make it into the game.
const TOOL_DIRS: Array[String] = ["res://addons/", "res://tools/"]

## Why the analysis failed; empty when it did not.
var error: String = ""
## Paths of the files to leave out (path -> true).
var left_out: Dictionary = {}
## Files that go in with other contents (path -> PackedByteArray).
var replacements: Dictionary = {}
## The translation keys left out.
var left_out_keys: PackedStringArray = []

var _files: Dictionary = {}
# The project's text files: the files each one names, and the quoted strings in it.
var _refs: Dictionary = {}
var _words: Dictionary = {}
# The files in CONTENT_DIRS the demo has.
var _kept: Dictionary = {}
var _demo_nodes: Array[Resource] = []
var _later_nodes: Array[Resource] = []
var _left_out_hashes: Dictionary = {}

func analyse() -> bool:
	var story: Resource = load(STORY_PATH)
	if !_split_story(story):
		return false
	_read_project("res://")
	# The story itself speaks for all of its nodes; they are asked one by one.
	_refs.erase(STORY_PATH)
	_words.erase(STORY_PATH)

	_find_kept_content()
	_find_left_out()
	if !_write_story(story) or !_write_translations():
		return false
	for path in left_out:
		_left_out_hashes[str(path).md5_text()] = true
	return true

## Whether a path in a finished build is a left-out file, or what the import
## or the export made of one: those carry the file's hash in their names.
func is_left_out_in_build(packed_path: String) -> bool:
	var path: String = "res://" + packed_path.trim_suffix(".remap").trim_suffix(".import")
	if left_out.has(path):
		return true
	for part in packed_path.get_file().replace(".", "-").split("-"):
		if part.length() == 32 and _left_out_hashes.has(part):
			return true
	return false

# --- The story ------------------------------------------------------------------

func _split_story(story: Resource) -> bool:
	if story == null:
		return _fail("%s could not be loaded." % STORY_PATH)
	var lock_id: String = str(story.get("locked_from_node_id")).strip_edges()
	if lock_id.is_empty():
		return _fail("locked_from_node_id is empty in %s: with no lock the demo would be the whole game." % STORY_PATH)
	var locked: bool = false
	for chapter in story.get("chapters"):
		if chapter == null:
			continue
		for node in chapter.get("nodes"):
			if node == null:
				continue
			locked = locked or str(node.get("id")) == lock_id
			if locked:
				_later_nodes.append(node)
			else:
				_demo_nodes.append(node)
	if !locked:
		return _fail("locked_from_node_id '%s' names no story node." % lock_id)
	return true

## The story up to the lock, as if it ended there: no lock, no unlock code.
func _write_story(story: Resource) -> bool:
	var chapters: Array = story.get("chapters").duplicate()
	chapters.clear()
	for chapter in story.get("chapters"):
		if chapter == null:
			continue
		var nodes: Array = chapter.get("nodes").filter(func(node: Resource) -> bool: return _demo_nodes.has(node))
		if nodes.is_empty():
			continue
		var demo_chapter: Resource = chapter.duplicate()
		var typed_nodes: Array = chapter.get("nodes").duplicate()
		typed_nodes.assign(nodes)
		demo_chapter.set("nodes", typed_nodes)
		chapters.append(demo_chapter)

	var demo_story: Resource = story.duplicate()
	demo_story.set("chapters", chapters)
	demo_story.set("locked_from_node_id", "")
	demo_story.set("unlock_code", "")
	demo_story.set("debug_jump_to_node_id", "")
	return _replace(STORY_PATH, demo_story)

# --- The project's files --------------------------------------------------------

func _read_project(directory: String) -> void:
	var dir := DirAccess.open(directory)
	if dir == null or dir.file_exists(".gdignore"):
		return
	for file_name in dir.get_files():
		var path: String = directory.path_join(file_name)
		_files[path] = true
		if TEXT_EXTENSIONS.has(path.get_extension()) and !_is_in(path, TOOL_DIRS):
			_read_text_file(path)
	for child in dir.get_directories():
		if !child.begins_with("."):
			_read_project(directory.path_join(child))

func _read_text_file(path: String) -> void:
	var words: Dictionary = {}
	# Both what is in quotes and what is between them: an odd quote (in a
	# comment, say) then misses nothing.
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.contains("\""):
			for word in line.split("\"", false):
				words[word] = true
	_words[path] = words
	_refs[path] = _get_paths(words.keys())
	(_refs[path] as Dictionary).erase(path)

## The files a list of strings names, by path or by uid.
func _get_paths(strings: Array) -> Dictionary:
	var paths: Dictionary = {}
	for text in strings:
		var path: String = str(text).trim_prefix("*")
		if path.begins_with("uid://"):
			var id: int = ResourceUID.text_to_id(path)
			path = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
		if path.begins_with("res://"):
			paths[path] = true
	return paths

## Every string in a story node's fields, and the paths of its resources.
func _get_node_strings(node: Resource) -> Array:
	var strings: Array = []
	for property in node.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_STORAGE:
			_add_strings(node.get(property["name"]), strings)
	return strings

func _add_strings(value: Variant, strings: Array) -> void:
	if value is String or value is StringName:
		strings.append(str(value))
	elif value is Resource:
		strings.append((value as Resource).resource_path)
	elif value is Array or value is PackedStringArray:
		for element in value:
			_add_strings(element, strings)

func _is_in(text: String, prefixes: Array[String]) -> bool:
	return prefixes.any(func(prefix: String) -> bool: return text.begins_with(prefix))

func _is_content(path: String) -> bool:
	return _is_in(path, CONTENT_DIRS)

# --- What stays -----------------------------------------------------------------

func _find_kept_content() -> void:
	_kept[STORY_PATH] = true
	var pack_ids: Array[String] = ALWAYS_IN_PACK_IDS.duplicate()
	var features: Array[String] = StoryFeatures.DEFAULT_UNLOCKED_FEATURE_IDS.duplicate()
	for node in _demo_nodes:
		_keep(_get_paths(_get_node_strings(node)).keys())
		features.append(str(node.get("unlocks_feature")))
		for pack_id in node.get("unlocks_packs"):
			pack_ids.append(str(pack_id).strip_edges())
	for path in _refs:
		if !_is_content(path):
			_keep(_refs[path].keys())
	for path in _refs:
		if str(path).begins_with(PACKS_DIR) and pack_ids.has(_read_id(path, "pack_id")):
			_keep([path])
		if str(path).begins_with(PUZZLES_DIR) and features.has(StoryFeatures.PUZZLES):
			_keep([path])
	_keep_sets()
	# The random opponents' codexes, those of the demo's stamps.
	for path in _refs:
		if str(path).begins_with(DECKS_DIR):
			var needs: Array = _refs[path].keys().filter(_is_content)
			if needs.all(func(need: String) -> bool: return _kept.has(need)):
				_keep([path])

func _keep(paths: Array) -> void:
	var queue: Array = paths.duplicate()
	while !queue.is_empty():
		var path: String = queue.pop_back()
		if !_files.has(path) or !_is_content(path) or _kept.has(path):
			continue
		_kept[path] = true
		queue.append_array(_refs.get(path, {}).keys())

## Every set the demo has a stamp of, whole. Keeping one may bring in another.
func _keep_sets() -> void:
	var kept_count: int = -1
	while kept_count != _kept.size():
		kept_count = _kept.size()
		var sets: Dictionary = {}
		for path in _kept:
			if str(path).begins_with(STAMPS_DIR):
				sets[_get_set(path)] = true
		for path in _files:
			if sets.has(_get_set(path)):
				_keep([path])

## The set's folder a file is in, "" for none.
func _get_set(path: String) -> String:
	for directory in SET_DIRS:
		if path.begins_with(directory) and path.trim_prefix(directory).contains("/"):
			return path.trim_prefix(directory).get_slice("/", 0)
	return ""

## A resource's own id, or its file's name when it has none.
func _read_id(path: String, property: String) -> String:
	var resource: Resource = load(path)
	var id: String = str(resource.get(property)).strip_edges() if resource != null else ""
	return id if !id.is_empty() else path.get_file().get_basename()

# --- What goes ------------------------------------------------------------------

func _find_left_out() -> void:
	for path in _files:
		if _is_content(path) and !_kept.has(path) and !SIDECAR_EXTENSIONS.has(str(path).get_extension()):
			left_out[path] = true
	for path in ALWAYS_LEFT_OUT:
		left_out[path] = true

	# The pictures, sounds and other files that only left-out ones use, and
	# then those that only these use, and so on.
	while true:
		var used: Dictionary = {}
		var used_by_left_out: Dictionary = {}
		for path in _refs:
			(used_by_left_out if left_out.has(path) else used).merge(_refs[path])
		var orphans: Array = []
		for path in used_by_left_out:
			if _can_be_orphan(path, used):
				orphans.append(path)
				orphans.append_array(_get_companions(path).filter(_can_be_orphan.bind(used)))
		if orphans.is_empty():
			return
		for path in orphans:
			left_out[path] = true

func _can_be_orphan(path: String, used: Dictionary) -> bool:
	return _files.has(path) and !left_out.has(path) and !used.has(path) and path.get_extension() != "gd"

## Files named after another, which the game finds by that name: a picture's
## reveal mask, a piece's lit copy.
func _get_companions(path: String) -> Array:
	var prefix: String = path.get_basename() + "_"
	return _files.keys().filter(func(other: String) -> bool:
		return other.begins_with(prefix) and !SIDECAR_EXTENSIONS.has(other.get_extension()))

# --- Texts ----------------------------------------------------------------------

## The translations without the texts only left-out files and story nodes use.
func _write_translations() -> bool:
	var kept_words: Dictionary = {}
	var left_out_words: Dictionary = {}
	for path in _words:
		(left_out_words if left_out.has(path) else kept_words).merge(_words[path])
	for node in _demo_nodes:
		for text in _get_node_strings(node):
			kept_words[text] = true
	for node in _later_nodes:
		for text in _get_node_strings(node):
			left_out_words[text] = true

	var left_out_prefixes: Array[String] = []
	for path in left_out:
		# The game makes these keys up from a name: no file has them whole.
		if str(path).begins_with(STAMPS_DIR):
			left_out_words["STAMP_DESC_" + _read_id(path, "stamp_code").to_upper()] = true
		# And a boss's lines go even when its file does not use them (yet).
		elif str(path).begins_with(BOSSES_DIR):
			left_out_prefixes.append(str(path).get_file().get_basename().to_upper() + "_")
	for path in _kept:
		if str(path).begins_with(STAMPS_DIR):
			kept_words["STAMP_DESC_" + _read_id(path, "stamp_code").to_upper()] = true

	# As the csv_translation importer reads it.
	var import_settings := ConfigFile.new()
	import_settings.load(TRANSLATIONS_CSV_PATH + ".import")
	var unescapes: bool = import_settings.get_value("params", "unescape_translations", true)
	var csv := FileAccess.open(TRANSLATIONS_CSV_PATH, FileAccess.READ)
	if csv == null:
		return _fail("%s could not be read." % TRANSLATIONS_CSV_PATH)
	var header: PackedStringArray = csv.get_csv_line()
	var translations: Array[Translation] = []
	for column in range(1, header.size()):
		var translation := Translation.new()
		translation.locale = TranslationServer.standardize_locale(header[column].strip_edges())
		translations.append(translation)
	while !csv.eof_reached():
		var row: PackedStringArray = csv.get_csv_line()
		if row.size() != header.size() or row[0].is_empty():
			continue
		if !kept_words.has(row[0]) and (left_out_words.has(row[0]) or _is_in(row[0], left_out_prefixes)):
			left_out_keys.append(row[0])
			continue
		for index in range(translations.size()):
			var text: String = row[index + 1]
			translations[index].add_message(row[0], text.c_unescape() if unescapes else text)

	for translation in translations:
		var path: String = "%s.%s.translation" % [TRANSLATIONS_CSV_PATH.get_basename(), translation.locale]
		if !_files.has(path):
			return _fail("The translation %s is missing." % path)
		var optimized := OptimizedTranslation.new()
		optimized.generate(translation)
		if !_replace(path, optimized):
			return false
	return true

# --------------------------------------------------------------------------------

## `resource` takes the place of the file at `path` in the build.
func _replace(path: String, resource: Resource) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WORK_DIR))
	var work_path: String = WORK_DIR.path_join(path.get_file())
	var result: Error = ResourceSaver.save(resource, work_path)
	if result != OK:
		return _fail("%s could not be written (%s)." % [work_path, error_string(result)])
	replacements[path] = FileAccess.get_file_as_bytes(work_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(work_path))
	return true

func _fail(message: String) -> bool:
	error = message
	return false
