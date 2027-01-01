extends RefCounted

## The match's moves for the player at this board. What the host tells of the
## match's record comes in with the state (MatchRecord.news) and is kept in a
## copy (MatchRecordCopy); once the board has played it out too, it goes on the
## strip behind the top of the picture (MatchLogStrip). With the cursor on one of
## its marks the board shows the squares, and the stamp or the golem comes up
## below the mark with its description (MatchLogInfo).
##
## A match with no record - the tutorial, a puzzle - has no strip, and no names
## for the squares on the rim.

const MatchRecordCopy = preload("res://Scripts/MatchRecordCopy.gd")
const MatchLogStrip = preload("res://Scripts/MatchView/MatchLogStrip.gd")
const MatchLogTurns = preload("res://Scripts/MatchView/MatchLogTurns.gd")
const BoardSquareNames = preload("res://Scripts/MatchView/BoardSquareNames.gd")
const StampSigillum = preload("res://Scripts/StampSigillum.gd")

## How much shows of a golem the player did not see.
const UNKNOWN_GOLEM_ALPHA: float = 0.4

var match_board
var strip: MatchLogStrip
var square_names: BoardSquareNames

var _record := MatchRecordCopy.new()
var _shown_count: int = 0

func configure(config: Dictionary) -> void:
	match_board = config.get("match_board", match_board)

func create_ui() -> void:
	if match_board.canvas_layer == null or strip != null or GameConfig.is_dedicated_server:
		return
	strip = MatchLogStrip.new()
	strip.name = "MatchLogStrip"
	strip.visible = false
	strip.moves.pen.golem_texture_provider = _get_golem_texture
	strip.moves.mark_hovered.connect(_on_mark_hovered)
	strip.moves.mark_left.connect(_on_mark_left)
	match_board.canvas_layer.add_child(strip)
	StampSigillum.prepare_shapes()
	square_names = BoardSquareNames.new()
	square_names.name = "SquareNames"
	square_names.visible = false
	square_names.setup(match_board)
	match_board.add_child(square_names)

func take_news(news: Dictionary) -> void:
	if news.is_empty():
		return
	_record.take(news)
	if strip != null:
		strip.visible = true
		square_names.visible = true

func get_event_count() -> int:
	return _record.events.size()

## The board shows everything up to this many events.
func show_events(count: int) -> void:
	if strip == null or count <= _shown_count:
		return
	strip.moves.own_player_id = match_board.get_own_player_id()
	strip.moves.add_events(_record.events.slice(_shown_count, count))
	_shown_count = count

func end_here(type: String, data: Dictionary = {}) -> void:
	_record.end_here(type, data)

## From the front, as the info beside the board shows it; asleep with no stamp.
func _get_golem_texture(stamp: Stamp, player_id: int) -> Texture2D:
	var resolver = match_board.get_piece_texture_resolver()
	if stamp == null:
		return resolver.default_piece_texture
	return resolver.get_stamp_piece_preview_texture(stamp, BoardConfig.get_color_for_player_id(player_id))

## The cursor is on what the strip shows of a mark, not on the board under it.
func has_cursor() -> bool:
	return strip != null and strip.info.has_cursor()

func _on_mark_hovered(mark: Dictionary) -> void:
	var squares: Array[Vector2] = []
	for square_name: String in MatchLogTurns.get_squares(mark):
		squares.append(MatchRecord.square_position(square_name))
	match_board.get_board_marker_controller().show_told_move(squares, mark["what"] == MatchLogTurns.MOVED)
	var stamp: Stamp = StampLibrary.duplicate_stamp(str(mark.get("stamp", "")))
	if stamp != null:
		stamp.set_meta("print_id", str(mark.get("print", "")))
	if !MatchLogTurns.STAMP_MARKS.has(mark["what"]):
		_show_golem(mark, stamp)
	elif stamp != null:
		strip.info.show_stamp(stamp)

func _on_mark_left() -> void:
	match_board.get_board_marker_controller().hide_told_move()
	strip.info.leave()

func _show_golem(mark: Dictionary, stamp: Stamp) -> void:
	var picture: Texture2D = _get_golem_texture(stamp, int(mark["player"]))
	var title: String = tr("LOG_SLEEPING_GOLEM_TITLE")
	var description: String = tr("LOG_SLEEPING_GOLEM")
	var strength: float = 1.0
	if stamp != null:
		title = stamp.stamp_name
		description = stamp.get_display_description().strip_edges()
	elif MatchLogTurns.is_unknown_golem(mark):
		title = tr("LOG_UNSEEN_GOLEM_TITLE")
		description = tr("LOG_UNSEEN_GOLEM")
		strength = UNKNOWN_GOLEM_ALPHA
	strip.info.show_golem(picture, title, description, mark.has("crown"), strength)
