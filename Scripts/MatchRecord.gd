extends RefCounted
class_name MatchRecord

## What happened in a match, in order: the one list that everything telling a
## match's story works from, and the file the match can be looked back from.
## The machine that runs the match keeps it (GameStateData.match_record), and
## the rules add to it where a thing happens. The AI's simulations, the tutorial
## and the puzzles have none. The CSV logs (MatchCsvLogger) are for the balance
## and go their own way.
##
## An event is plain JSON data: "type" and what that type needs. What a player
## did comes first, what came of it follows. Squares go by name: "c3" is the
## third column and the third row as white sees the board. A field that would be
## empty or false is left out.
##
## A match is one file, a JSON object a line: who plays, and the position they
## start from; then the events, and after every action the whole position again.
## So the file can be opened at any point without playing the rules over, and
## the events and the positions check each other (tools/match_record.py).
##
## The players' boards are told what they may know of it (`news`), and keep a
## copy each (MatchRecordCopy): that is what the move strip shows.
##
## The types, their fields and what a new effect has to add:
## Docs/MatchRecord/MATCH_RECORD.md.

const MatchRecordFile = preload("res://Scripts/MatchRecordFile.gd")
const MatchRecordView = preload("res://Scripts/MatchRecordView.gd")

## Goes up when a reader written for the files so far would misread new ones.
const FORMAT: int = 1
const COLUMN_NAMES: String = "abcdefg"

const TURN: String = "turn"
const END: String = "end"
const LEFT: String = "left"

## Every event so far, oldest first.
var events: Array[Dictionary] = []
## Half-turns finished so far, the CSV logs' turn_index.
var turn_index: int = 0
## What each player's board is told with the next state, by player id. Like the
## recent_* lists of the state, it is there for one broadcast (close_action,
## GameStateSerializer, NetworkGameHost.broadcast_full_state):
##   "events"     what is new, cut to what the player may know
##   and in a networked match, for the file each board keeps:
##   "header"     the first line, with the first of these
##   "position"   where it led, cut the same way
##   "complete"   once the match is over, every line after the header, packed
var news: Dictionary = {}

var _views: Array[MatchRecordView] = [MatchRecordView.new(0), MatchRecordView.new(1)]
var _header: Dictionary = {}
## The lines after the header.
var _lines: PackedStringArray = PackedStringArray()
var _written: int = 0
## Null in a match one of the players hosts: this record has both codexes in it,
## which nobody should be able to look up while playing, so there each board
## writes what it has been told, and gets the rest when the match is over.
var _file: MatchRecordFile = null
var _boards_keep_files: bool = false
var _started_msec: int = 0
var _is_over: bool = false
## How many events the last position covers; -1 before the first position.
var _position_after: int = -1

## Starts the record of a match that has just been dealt. `match_id` is the CSV
## logs' id of the same match, empty when it has none.
func begin(game_state: GameStateData, match_id: String, player_names: Array[String]) -> void:
	_started_msec = Time.get_ticks_msec()
	_boards_keep_files = !GameConfig.is_singleplayer
	var started: String = Time.get_datetime_string_from_system(false, true)
	if match_id.is_empty():
		match_id = "%s_%d" % [started.replace(":", "-").replace(" ", "_"), randi() % 100000]
	var players: Array[Dictionary] = []
	for player_id in [0, 1]:
		players.append(_describe_player(player_id, player_names[player_id]))
	_header = {
		"type": "match",
		"format": FORMAT,
		"match_id": match_id,
		"game_version": GameConfig.get_game_version(),
		"started": started,
		"started_unix": int(Time.get_unix_time_from_system()),
		"mode": _get_mode(),
		"players": players,
		"crown_points_required": game_state.crown_points_required,
	}
	if GameConfig.is_singleplayer:
		var own_player: int = players.find_custom(func(player: Dictionary) -> bool: return player["controller"] == GameConfig.CONTROLLER_HUMAN)
		if own_player != -1:
			_header["own_player"] = own_player
	if GameConfig.is_singleplayer or GameConfig.is_dedicated_server:
		_file = MatchRecordFile.new(match_id)
		_file.add_lines([MatchRecordFile.to_line(_header)])

## One more thing that happened. Whoever calls this in code the AI's
## simulations run too asks first whether there is a record, and only then puts
## `data` together.
func add(type: String, data: Dictionary = {}) -> void:
	if _is_over:
		return
	if type == TURN:
		turn_index += 1
	elif type == END or type == LEFT:
		_is_over = true
	var event: Dictionary = {
		"n": events.size() + 1,
		"turn": turn_index,
		"ms": Time.get_ticks_msec() - _started_msec,
		"type": type,
	}
	event.merge(_without_blanks(data))
	events.append(event)
	_lines.append(MatchRecordFile.to_line(event))

## The action is over and everything that came of it is in: the position it
## left goes after it, and what is new goes to the file and to the boards. The
## host calls this before every broadcast; one with nothing new behind it adds
## nothing.
func close_action(game_state: GameStateData) -> void:
	if _position_after == events.size():
		return
	var new_events: Array[Dictionary] = events.slice(maxi(_position_after, 0))
	_position_after = events.size()
	var position: Dictionary = {
		"type": "position",
		"after": events.size(),
		"turn": turn_index,
	}
	position.merge(describe_position(game_state))
	_lines.append(MatchRecordFile.to_line(position))
	if _file != null:
		_file.add_lines(_lines.slice(_written))
		_written = _lines.size()
		if _is_over:
			_file.close()
	_make_news(new_events, position, game_state)

## "a1" is the left end of white's home row. Off the board: "".
static func square_name(pos: Vector2) -> String:
	if !MoveRules.is_valid_position(pos, BoardConfig.BOARD_SIZE):
		return ""
	return COLUMN_NAMES[int(pos.y)] + str(int(pos.x) + 1)

## The square of a name square_name() gave.
static func square_position(square: String) -> Vector2:
	return Vector2(square.substr(1).to_int() - 1, COLUMN_NAMES.find(square[0]))

static func square_names(positions: Array) -> Array[String]:
	var names: Array[String] = []
	for position_value in positions:
		names.append(square_name(StampEffectResolver.as_vector2(position_value, Vector2(-1, -1))))
	return names

## A golem as it stands: whose it is, its stamp and steps, and whatever else is
## on it.
static func describe_golem(pos: Vector2, piece: Piece) -> Dictionary:
	if piece == null:
		return {}
	var golem: Dictionary = {
		"at": square_name(pos),
		"player": BoardConfig.get_player_id_for_color(piece.color),
	}
	if piece.affixed_stamp != null:
		golem["stamp"] = piece.affixed_stamp.stamp_name
		golem["print"] = str(piece.affixed_stamp.get_meta("print_id", ""))
		golem["steps"] = piece.turns_remaining
	golem["crown"] = piece.has_crown
	golem["locked"] = piece.is_respawn_locked()
	golem["used"] = piece.exhausted_this_turn
	golem["shield"] = "up" if piece.shield_up else ("spent" if piece.shield_given else "")
	if piece.protection_turns_remaining != -1:
		golem["hidden"] = piece.protection_turns_remaining
		golem["hidden_fresh"] = piece.protection_skip_next_tick
	return _without_blanks(golem)

## All there is to know about where the match stands: what a FEN is in chess.
## Lists of two are white's and black's, in that order.
static func describe_position(game_state: GameStateData) -> Dictionary:
	var golems: Array[Dictionary] = []
	for position_value in game_state.pieces:
		golems.append(describe_golem(position_value, game_state.pieces[position_value]))
	var zones: Array[Dictionary] = []
	for effect: Dictionary in game_state.board_effects:
		zones.append(describe_zone(effect))
	var position: Dictionary = {
		"player": game_state.current_turn_player,
		"golems": golems,
		"waiting": [],
		"thrones": [],
		"zones": zones,
		"points": [],
		"codexes": [],
		"open_pages": [],
		"turns_played": [],
		"this_turn": [],
		"clocks": [],
	}
	var prints: Array = []
	for player_id in [0, 1]:
		var waiting: Array[String] = []
		for piece: Piece in game_state.pending_respawns.get(player_id, []):
			waiting.append("locked" if piece.is_respawn_locked() else "free")
		position["waiting"].append(waiting)
		position["thrones"].append(square_name(StampEffectResolver.get_throne_for_player(game_state, player_id)))
		position["points"].append(int(game_state.crown_points.get(player_id, 0)))
		position["codexes"].append(game_state.get_codex_pages(player_id).duplicate(true))
		prints.append(game_state.get_codex_print_pages(player_id))
		position["open_pages"].append(game_state.get_current_page_index(player_id))
		position["turns_played"].append(int(game_state.completed_turn_counts.get(player_id, 0)))
		position["this_turn"].append(_without_blanks({
			"stamps": int(game_state.affixed_stamp_count_this_turn.get(player_id, 0)),
			"moved": bool(game_state.moved_piece_this_turn.get(player_id, false)),
			"turned_page": bool(game_state.has_turned_page_this_turn.get(player_id, false)),
			"crowned": bool(game_state.crowned_this_turn.get(player_id, false)),
		}))
		position["clocks"].append(snappedf(float(game_state.player_clock_seconds.get(player_id, 0.0)), 0.1))
	if _has_any_print(prints):
		position["codex_prints"] = prints
	return position

static func describe_zone(effect: Dictionary) -> Dictionary:
	var zone: Dictionary = {
		"effect": str(effect.get("effect_type", "")),
		"player": int(effect.get("owner_player_id", -1)),
		"squares": square_names(effect.get("squares", [])),
		"turns": int(effect.get("turns_remaining", -1)),
		"fresh": bool(effect.get("skip_next_tick", false)),
		"from": square_name(StampEffectResolver.as_vector2(effect.get("source_pos", null), Vector2(-1, -1))),
	}
	# Without it the zone holds both players' golems.
	if int(effect.get("target_player_id", -1)) != -1:
		zone["target"] = int(effect.get("target_player_id", -1))
	return _without_blanks(zone)

## A stamp that has run out: `by` a move of its golem, or by an effect.
static func describe_expired(stamp: Stamp, by: String) -> Dictionary:
	return {
		"stamp": stamp.stamp_name,
		"print": str(stamp.get_meta("print_id", "")),
		"by": by,
	}

static func _describe_player(player_id: int, player_name: String) -> Dictionary:
	var player: Dictionary = {
		"name": player_name,
		"controller": GameConfig.get_player_controller(player_id),
	}
	if player["controller"] == GameConfig.CONTROLLER_AI:
		player["level"] = GameConfig.get_player_ai_difficulty_level(player_id)
		var boss: BossDefinition = StoryManager.get_active_boss()
		player["boss"] = boss.boss_id if boss != null else ""
	return _without_blanks(player)

static func _get_mode() -> String:
	if GameConfig.is_ai_vs_ai_batch:
		return "ai_vs_ai"
	if StoryManager.is_story_match_active():
		return "story"
	if GameConfig.is_singleplayer:
		return "random_opponent"
	if GameConfig.is_dedicated_server:
		return "server"
	return "steam" if GameConfig.is_using_steam_multiplayer() else "direct"

static func _has_any_print(prints: Array) -> bool:
	for pages: Array in prints:
		for page: Array in pages:
			for print_id in page:
				if !str(print_id).is_empty():
					return true
	return false

static func _without_blanks(source: Dictionary) -> Dictionary:
	var output: Dictionary = {}
	for key in source:
		var value = source[key]
		var is_blank: bool = (value is String or value is Dictionary) and value.is_empty()
		if !is_blank and !(value is bool and !value):
			output[key] = value
	return output

func _make_news(new_events: Array[Dictionary], position: Dictionary, game_state: GameStateData) -> void:
	var complete: PackedByteArray = "\n".join(_lines).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP) if _is_over and _boards_keep_files else PackedByteArray()
	for view: MatchRecordView in _views:
		var told: Dictionary = {"events": view.cut_events(new_events, game_state)}
		if _boards_keep_files:
			told["position"] = view.cut_position(position)
			if _position_after == 0:
				told["header"] = _header.merged({"own_player": view.player_id, "partial": true})
			if _is_over:
				told["complete"] = complete
		news[view.player_id] = told
