extends RefCounted

## What one of the two players may know of a match's record while the match is
## on: all of their own doings and all that their board shows, but not where a
## golem hidden from them stands or goes, and nothing of the other codex.
## MatchRecord keeps one for each player; what it lets through is what that
## player's board is told (MatchRecordCopy).
##
## What a golem out of sight did is judged by the state the action ended in,
## as the board is (GameStateSerializer): a stamp that hides its golem as it
## moves was still in sight when the move was recorded.

## Without the square there is nothing left of these.
const ONLY_A_SQUARE: Array[String] = ["steps", "hide", "show", "shield", "shield_broken"]
## These keep the stamp's name: the board tells which stamps are out of sight,
## only not where.
const STAMP_AND_SQUARE: Array[String] = ["affix", "effect", "expire", "return"]

var player_id: int = -1

## The golems of the last state the player was sent, by square: whether the
## player saw them. And those of the state before it.
var _seen: Dictionary = {}
var _seen_before: Dictionary = {}

func _init(viewer_player_id: int) -> void:
	player_id = viewer_player_id

## Called once for every action, whose end `game_state` is.
func cut_events(new_events: Array[Dictionary], game_state: GameStateData) -> Array[Dictionary]:
	_seen_before = _seen
	_seen = {}
	for piece_pos: Vector2 in game_state.pieces:
		_seen[MatchRecord.square_name(piece_pos)] = StampEffectResolver.is_piece_visible_to_player(game_state.pieces[piece_pos], player_id)
	var told: Array[Dictionary] = []
	var shown_squares: Dictionary = {}
	for event: Dictionary in new_events:
		var cut: Dictionary = _cut_event(event, shown_squares)
		if cut.is_empty():
			continue
		told.append(cut)
		if cut["type"] == "move" and !cut.has("unseen"):
			shown_squares[cut["from"]] = true
			shown_squares[cut["to"]] = true
	return told

## The position after those events. A golem out of sight is only "unseen" in it,
## with its place when it wears the crown, which always shows; the other codex
## is as many blank stamps.
func cut_position(position: Dictionary) -> Dictionary:
	var told: Dictionary = position.duplicate()
	told["golems"] = position["golems"].map(_cut_golem)
	var other: int = 1 - player_id
	told["codexes"] = position["codexes"].duplicate()
	told["codexes"][other] = position["codexes"][other].map(_blank_page)
	if position.has("codex_prints"):
		told["codex_prints"] = position["codex_prints"].duplicate()
		told["codex_prints"][other] = []
	return told

func _cut_event(event: Dictionary, shown_squares: Dictionary) -> Dictionary:
	if int(event.get("player", -1)) == player_id:
		return event
	var type: String = event["type"]
	if type == "move":
		return _cut_move(event)
	if type == "crown":
		return _cut_crown(event)
	if !ONLY_A_SQUARE.has(type) and !STAMP_AND_SQUARE.has(type):
		return event
	var square: String = str(event.get("square", ""))
	if _seen.get(square, false) or _seen_before.get(square, false) or shown_squares.has(square):
		return event
	if ONLY_A_SQUARE.has(type):
		return {}
	var cut: Dictionary = event.duplicate()
	cut.erase("square")
	cut["unseen"] = true
	return cut

func _cut_move(move: Dictionary) -> Dictionary:
	# A blow happens in plain view, whoever deals it.
	if move.has("captured") or move.has("struck"):
		return move
	var saw_it_leave: bool = _seen_before.get(move["from"], false)
	# One that went no further than this move, a bomb say, was seen there if it
	# was in sight as it moved.
	var saw_it_arrive: bool = _seen.get(move["to"], !move.has("hidden"))
	if saw_it_leave and saw_it_arrive:
		return move
	var cut: Dictionary = move.duplicate()
	cut["unseen"] = true
	cut.erase("hidden")
	if !saw_it_leave and !saw_it_arrive:
		cut.erase("stamp")
		cut.erase("print")
	if !move.has("crown"):
		if !saw_it_leave:
			cut.erase("from")
		if !saw_it_arrive:
			cut.erase("to")
	return cut

## The crown shows wherever it is, but not on what.
func _cut_crown(crown: Dictionary) -> Dictionary:
	if _seen_before.get(crown["square"], false) or _seen.get(crown["square"], false):
		return crown
	var cut: Dictionary = crown.duplicate()
	cut["unseen"] = true
	cut.erase("stamp")
	cut.erase("print")
	return cut

func _cut_golem(golem: Dictionary) -> Dictionary:
	if _seen.get(golem["at"], false):
		return golem
	var cut: Dictionary = {"player": golem["player"], "unseen": true}
	if golem.has("crown"):
		cut["at"] = golem["at"]
		cut["crown"] = true
	return cut

static func _blank_page(page: Array) -> Array:
	var blanks: Array[String] = []
	blanks.resize(page.size())
	return blanks
