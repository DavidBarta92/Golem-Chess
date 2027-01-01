extends RefCounted

## A match record on disk (MatchRecord, MatchRecordCopy): a JSON object a line,
## in a folder of its own next to the CSV logs. It stays open from the first
## line to the last (MatchCsvLogger.open_files says why).

const DIR_NAME: String = "match_records"
const MAX_NAME_LENGTH: int = 80

var _path: String = ""
var _file: FileAccess = null
var _is_done: bool = false

## `match_name` may have come from the other player's machine, so it is only
## ever a name, never a way out of the folder.
func _init(match_name: String) -> void:
	_path = "%s/%s.jsonl" % [get_dir(), match_name.validate_filename().left(MAX_NAME_LENGTH)]

static func get_dir() -> String:
	var log_dir: String = GameConfig.get_dedicated_server_log_dir() if GameConfig.is_dedicated_server else GameConfig.get_ai_vs_ai_csv_log_dir()
	return "%s/%s" % [log_dir.trim_suffix("/"), DIR_NAME]

static func to_line(data: Dictionary) -> String:
	return JSON.stringify(data, "", false)

func add_lines(lines: PackedStringArray) -> void:
	if _is_done or (_file == null and !_open()):
		return
	for line in lines:
		_file.store_line(line)
	# Whatever happens to the game, the match is there up to its last action.
	_file.flush()

## The same file again from its beginning.
func start_over() -> void:
	_file = null

func close() -> void:
	_file = null
	_is_done = true

func _open() -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(get_dir()))
	_file = FileAccess.open(_path, FileAccess.WRITE)
	if _file == null:
		# Once is enough: the match goes on without its file.
		_is_done = true
		push_warning("Could not write the match record %s: %s" % [_path, error_string(FileAccess.get_open_error())])
	return _file != null
