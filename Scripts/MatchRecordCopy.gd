extends RefCounted

## The match as the player at this board has been told it, action by action
## (MatchRecordView): what the move strip shows. In a networked match it is also
## the match's file on this machine, the host's or the one who joined, written
## as the match goes; once it is over the host sends the rest, and the file
## becomes the whole match.

const MatchRecordFile = preload("res://Scripts/MatchRecordFile.gd")

## More than any match comes to; what is larger is not unpacked.
const MAX_RECORD_BYTES: int = 8 * 1024 * 1024

## As in MatchRecord.events, less what this player may not know. Numbered here.
var events: Array[Dictionary] = []

var _header: Dictionary = {}
var _position: Dictionary = {}
var _file: MatchRecordFile = null
var _told_msec: int = 0

## What came with a state, see MatchRecord.news.
func take(news: Dictionary) -> void:
	if news.is_empty() or is_over():
		return
	_told_msec = Time.get_ticks_msec()
	if news.has("header") and _file == null:
		_header = news["header"]
		_file = MatchRecordFile.new("%s_%s" % [_header.get("match_id", ""), "white" if int(_header.get("own_player", 0)) == 0 else "black"])
		_file.add_lines([MatchRecordFile.to_line(_header)])
	var from_index: int = events.size()
	for told: Dictionary in news.get("events", []):
		_add(told)
	if news.has("position"):
		_position = news["position"]
		_write_from(from_index)
	if news.has("complete"):
		_write_complete(news["complete"])

func is_over() -> bool:
	return !events.is_empty() and events.back()["type"] in [MatchRecord.END, MatchRecord.LEFT]

## The match is over for this board and nobody is there to tell it: the host is
## gone, or the player leaves. What has been written is all there will be.
func end_here(type: String, data: Dictionary = {}) -> void:
	if is_over():
		return
	var last: Dictionary = events.back() if !events.is_empty() else {}
	var event: Dictionary = {
		"turn": last.get("turn", 0),
		"ms": int(last.get("ms", 0)) + Time.get_ticks_msec() - _told_msec,
		"type": type,
	}
	event.merge(data)
	_add(event)
	_write_from(events.size() - 1)
	if _file != null:
		_file.close()

func _add(told: Dictionary) -> void:
	var event: Dictionary = {"n": events.size() + 1}
	event.merge(told)
	events.append(event)

## The events from `index` on and the position they led to.
func _write_from(index: int) -> void:
	if _file == null or _position.is_empty():
		return
	var lines := PackedStringArray()
	for event: Dictionary in events.slice(index):
		lines.append(MatchRecordFile.to_line(event))
	_position["after"] = events.size()
	lines.append(MatchRecordFile.to_line(_position))
	_file.add_lines(lines)

func _write_complete(packed: PackedByteArray) -> void:
	if _file == null:
		return
	var record: String = packed.decompress_dynamic(MAX_RECORD_BYTES, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	if !record.is_empty():
		_header.erase("partial")
		_file.start_over()
		_file.add_lines([MatchRecordFile.to_line(_header), record])
	_file.close()
