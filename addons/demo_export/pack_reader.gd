@tool
extends RefCounted

## The list of files inside an exported game: a .pck, or a program with the
## pack at its end (binary_format/embed_pck).

const MAGIC: int = 0x43504447 # "GDPC"
const FLAG_ENCRYPTED_LIST: int = 1
const LIST_OFFSET_VERSION: int = 3
const RESERVED_BYTES: int = 16 * 4
const MD5_BYTES: int = 16
## Where a pack taken out of a zip is put to be read.
const ZIPPED_PACK_PATH: String = "res://.godot/demo_export/zipped_build.pck"

## Paths without the res://; empty when the file cannot be read.
static func list_files(path: String) -> PackedStringArray:
	if path.get_extension().to_lower() == "zip":
		return _list_zip(path)
	var files: PackedStringArray = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return files

	var start: int = _find_pack(file)
	if start < 0:
		return files
	file.seek(start + 4)
	var version: int = file.get_32()
	file.get_32() # The engine's major, minor and patch version.
	file.get_32()
	file.get_32()
	var flags: int = file.get_32()
	if flags & FLAG_ENCRYPTED_LIST:
		return files
	file.get_64() # Where the files' data begins.
	if version >= LIST_OFFSET_VERSION:
		file.seek(start + file.get_64())
	else:
		file.seek(file.get_position() + RESERVED_BYTES)

	var count: int = file.get_32()
	for index in range(count):
		var path_length: int = file.get_32()
		# Padded with zeros; the text ends at the first.
		files.append(file.get_buffer(path_length).get_string_from_utf8().trim_prefix("res://"))
		file.seek(file.get_position() + 8 + 8 + MD5_BYTES + 4) # Offset, size, checksum, flags.
		if file.eof_reached():
			return PackedStringArray()
	return files

## Where the pack begins, or -1. One at a program's end is followed by its own
## size and the magic.
static func _find_pack(file: FileAccess) -> int:
	if file.get_32() == MAGIC:
		return 0
	var length: int = file.get_length()
	if length < 12:
		return -1
	file.seek(length - 4)
	if file.get_32() != MAGIC:
		return -1
	file.seek(length - 12)
	var start: int = length - 12 - file.get_64()
	if start < 0:
		return -1
	file.seek(start)
	return start if file.get_32() == MAGIC else -1

## A zipped pack lists its files as they are. A macOS export is a zipped .app
## with the pack inside it: then the pack's files are listed, not the bundle's.
static func _list_zip(path: String) -> PackedStringArray:
	var reader := ZIPReader.new()
	if reader.open(path) != OK:
		return PackedStringArray()
	var files: PackedStringArray = reader.get_files()
	for entry in files:
		if entry.get_extension().to_lower() == "pck":
			var pack: PackedByteArray = reader.read_file(entry)
			reader.close()
			return _list_pack_bytes(pack)
	reader.close()
	return files

## Lists a pack held in memory, through a file in the project's own cache
## folder (never user://, which is the game's save folder in the editor).
static func _list_pack_bytes(pack: PackedByteArray) -> PackedStringArray:
	var work_dir: String = ProjectSettings.globalize_path(ZIPPED_PACK_PATH.get_base_dir())
	DirAccess.make_dir_recursive_absolute(work_dir)
	var file := FileAccess.open(ZIPPED_PACK_PATH, FileAccess.WRITE)
	if file == null:
		return PackedStringArray()
	file.store_buffer(pack)
	file.close()
	var files: PackedStringArray = list_files(ZIPPED_PACK_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ZIPPED_PACK_PATH))
	return files
