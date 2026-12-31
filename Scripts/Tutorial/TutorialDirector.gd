extends RefCounted
class_name TutorialDirector

## The tutorial's match against Grandpa, as logic only: one game from the
## opening position that the girl wins, in which every turn of hers has a task
## and Grandpa plays so that the next task can come.
##
## The girl may try anything. What the rules refuse, Grandpa explains
## (explain_refusal); a turn that does not do its task, or that leads nowhere,
## is put back as it was at the turn's start (review_turn says "retry", the
## caller restores its snapshot); a golem moved where Grandpa can capture it,
## once the danger has been taught, is captured and then put back ("punish").
##
## Nothing here touches a scene. It reads GameStateData with the game's own
## rules (MoveRules, AIStateSimulator) and answers in translation keys and
## board positions, so the same logic runs on the board and in the headless
## check (tools/tutorial_check/). See Docs/Tutorial/TUTORIAL.md.

const PLAYER_ID: int = 0
const GRANDPA_ID: int = 1
const PLAYER_COLOR: int = 1
const GRANDPA_COLOR: int = -1
const BOARD_SIZE: int = BoardConfig.BOARD_SIZE
const NO_POS: Vector2 = Vector2(-1, -1)

## The girl's codex. The first page is the one the intro forms; nothing on it
## or the next has an ability, so the first turn - which can see two pages -
## cannot reach one. The War Drummer is the ability lesson's stamp: two of it,
## on the third and fourth pages, so it is on the page or the next one
## whenever the lesson comes.
const PLAYER_PAGES: Array = [
	["Knight", "Silver General", "Lance"],
	["Monk", "Archer", "Knight"],
	["War Drummer", "Gold General", "Lance"],
	["War Drummer", "Silver General", "Monk"],
	["Knight", "Gold General", "Archer"],
]
## Grandpa's. His first turn puts the Monk (one move: it runs out in front of
## the girl) and the Knight on; after that he takes what his open page holds.
const GRANDPA_PAGES: Array = [
	["Monk", "Knight", "Lance"],
	["Lance", "Knight", "Archer"],
	["Monk", "Gold General", "Lance"],
	["Knight", "Lance", "Monk"],
	["Silver General", "Gold General", "Archer"],
]
const ABILITY_STAMP: String = "War Drummer"
const FIRST_TURN_STAMPS: Array = ["Monk", "Knight"]

const TASK_AFFIX: String = "affix"
const TASK_FIRST_MOVE: String = "first_move"
const TASK_CAPTURE: String = "capture"
const TASK_CLOSE_IN: String = "close_in"
const TASK_ABILITY: String = "ability"
const TASK_APPROACH: String = "approach"
const TASK_DEFEND: String = "defend"
const TASK_CROWN: String = "crown"
const TASK_WIN: String = "win"
const TASK_BRING: String = "bring"
const TASK_WAIT: String = "wait"

const VERDICT_ACCEPT: String = "accept"
const VERDICT_RETRY: String = "retry"
const VERDICT_PUNISH: String = "punish"

## What has happened so far; a lesson is done once, whenever it happens.
var lessons: Dictionary = {
	"moved": false,
	"expiry_seen": false,
	"captured": false,
	"respawn_seen": false,
	"ability": false,
	"returner_seen": false,
	"danger": false,
	"approached": false,
	"grandpa_crowned": false,
	"defended": false,
	"crown_lost_seen": false,
}
## Lines already said, so an event is told once.
var said: Dictionary = {}
## How often the current task has been put back; hints grow with it.
var retries: int = 0
## _progress_options() answers, by state and question: the headless check
## asks the same of one turn's start for every turn it tries.
var _options_cache: Dictionary = {}
var current_task: String = ""
var _retry_task: String = ""
## The golem Grandpa crowned, while it stands.
var grandpa_crown_pos: Vector2 = NO_POS

# --- The match ------------------------------------------------------------------

## The position, codexes and turn the tutorial's host starts from
## (NetworkGameHost.apply_setup keys).
func setup() -> Dictionary:
	return {
		"board": BoardConfig.create_starting_board(),
		"white_pages": PLAYER_PAGES.duplicate(true),
		"black_pages": GRANDPA_PAGES.duplicate(true),
		"turn_color": PLAYER_COLOR,
	}

func first_page() -> Array[String]:
	var page: Array[String] = []
	page.assign(PLAYER_PAGES[0])
	return page

# --- The girl's turn ------------------------------------------------------------

## What the turn that is starting asks for, and what to say and show:
##   "task"        one of the TASK_ consts
##   "line"        translation key of Grandpa's line
##   "squares"     board positions worth a glow (hints after a retry)
##   "glow"        an interface part to glow behind ("EndTurnTab",
##                 "OwnCrownMeter", "TurnPageTab")
func begin_player_turn(state: GameStateData) -> Dictionary:
	var task: String = choose_task(state)
	if task != _retry_task:
		retries = 0
	current_task = task
	var brief: Dictionary = {"task": task, "line": "", "squares": [], "glow": ""}
	match task:
		TASK_AFFIX:
			brief["line"] = "TUT_TASK_AFFIX"
		TASK_FIRST_MOVE:
			brief["line"] = "TUT_TASK_FIRST_MOVE"
		TASK_CAPTURE:
			brief["line"] = "TUT_TASK_CAPTURE"
			if retries >= 1:
				brief["squares"] = _capture_targets(state, PLAYER_ID)
		TASK_CLOSE_IN:
			brief["line"] = "TUT_TASK_CLOSE_IN"
		TASK_ABILITY:
			if _ability_stamp_on_open_page(state):
				brief["line"] = "TUT_TASK_ABILITY"
			else:
				brief["line"] = "TUT_TASK_ABILITY_TURN_PAGE"
				brief["glow"] = "TurnPageTab"
		TASK_APPROACH:
			lessons["danger"] = true
			if !said.has("TUT_TASK_APPROACH"):
				brief["line"] = "TUT_TASK_APPROACH"
				said["TUT_TASK_APPROACH"] = true
			elif !_unready_golems_by_throne(state).is_empty():
				brief["line"] = "TUT_TASK_APPROACH_REACH"
			else:
				brief["line"] = "TUT_TASK_APPROACH_AGAIN"
			if retries >= 1:
				brief["squares"] = approach_options(state)
		TASK_DEFEND:
			brief["line"] = "TUT_TASK_DEFEND"
			if retries >= 1:
				brief["squares"] = [grandpa_crown_pos]
		TASK_CROWN:
			brief["line"] = "TUT_TASK_CROWN"
			brief["glow"] = "OwnCrownMeter"
			if retries >= 1:
				brief["squares"] = crown_candidates(state)
		TASK_WIN:
			brief["line"] = "TUT_TASK_WIN"
			brief["squares"] = [throne_of(state, GRANDPA_ID)]
		TASK_BRING:
			brief["line"] = "TUT_TASK_BRING"
			if retries >= 1:
				brief["squares"] = bring_options(state)
		_:
			brief["line"] = "TUT_TASK_WAIT_METER" if !state.can_place_crown(PLAYER_ID) and _player_crown_pos(state) == NO_POS else "TUT_TASK_WAIT"
	return brief

func choose_task(state: GameStateData) -> String:
	if completed_turns(state, PLAYER_ID) == 0:
		return TASK_AFFIX
	if !lessons["moved"]:
		return TASK_FIRST_MOVE
	if _grandpa_crown_threatens(state):
		return TASK_DEFEND
	if _player_crown_pos(state) != NO_POS and can_win_this_turn(state):
		return TASK_WIN
	if !lessons["captured"]:
		return TASK_CAPTURE if !_capture_targets(state, PLAYER_ID).is_empty() else TASK_CLOSE_IN
	if !lessons["ability"] and _ability_lesson_possible(state):
		return TASK_ABILITY
	if _player_crown_pos(state) != NO_POS:
		return TASK_BRING
	if state.can_place_crown(PLAYER_ID) and !crown_candidates(state).is_empty():
		return TASK_CROWN
	if ready_golems(state).is_empty():
		return TASK_APPROACH
	return TASK_WAIT

## How the girl's turn went, once it is over (her move has ended it, or the
## first turn's End turn). `start` is the turn as it began; `end` the state the
## host is in now, with Grandpa to play. `record`:
##   "affixes"   [{"stamp_name", "pos"}]
##   "crown"     where she put the crown, or NO_POS
##   "move"      {"from", "to"}, or empty
## Answers:
##   "verdict"   VERDICT_ACCEPT, VERDICT_RETRY or VERDICT_PUNISH
##   "line"      what Grandpa says about it
##   "lines"     on an accepted turn: what happened worth a word, in order
##   "capture"   on VERDICT_PUNISH: Grandpa's capturing move {"from", "to"}
##   "squares"   positions worth a mark with the line
func review_turn(start: GameStateData, end: GameStateData, record: Dictionary) -> Dictionary:
	var result: Dictionary = judge_turn(start, end, record)
	if str(result["verdict"]) != VERDICT_ACCEPT:
		_retry_task = current_task
		retries += 1
		return result
	retries = 0
	_retry_task = ""
	result["lines"] = _turn_events(start, end, record, PLAYER_ID)
	_note_turn(start, end, record, PLAYER_ID)
	return result

## review_turn()'s verdict alone, remembering nothing: the headless check asks
## it of turns that are only being weighed.
func judge_turn(start: GameStateData, end: GameStateData, record: Dictionary) -> Dictionary:
	var move: Dictionary = record.get("move", {})
	var result: Dictionary = {"verdict": VERDICT_ACCEPT, "line": "", "lines": [], "squares": []}

	if end.game_over:
		if end.winner_player == PLAYER_ID:
			return result
		return _verdict(VERDICT_RETRY, "TUT_RETRY_LOST", result)

	# Danger first: a golem moved where Grandpa can capture it is captured.
	if lessons["danger"] and !move.is_empty():
		var capture: Dictionary = find_capture_of(end, move.get("to", NO_POS), GRANDPA_ID)
		if !capture.is_empty():
			result["capture"] = capture
			return _verdict(VERDICT_PUNISH, "TUT_PUNISH", result)

	var captured: bool = !move.is_empty() and _was_enemy_at(start, move.get("to", NO_POS), PLAYER_ID)
	match current_task:
		TASK_CAPTURE:
			if !captured:
				result["squares"] = _capture_targets(start, PLAYER_ID)
				return _verdict(VERDICT_RETRY, "TUT_RETRY_CAPTURE", result)
		TASK_ABILITY:
			if !_affixed(record, ABILITY_STAMP):
				return _verdict(VERDICT_RETRY, "TUT_RETRY_ABILITY", result)
		TASK_APPROACH:
			if !_approach_progress(start, end, record):
				var options: Array = approach_options(start)
				if !options.is_empty():
					result["squares"] = options
					return _verdict(VERDICT_RETRY, "TUT_RETRY_APPROACH", result)
		TASK_DEFEND:
			var threat_pos: Vector2 = _crown_pos_of(start, GRANDPA_ID)
			if _is_capturable(start, threat_pos, PLAYER_ID) and _crown_pos_of(end, GRANDPA_ID) != NO_POS:
				result["squares"] = [threat_pos]
				return _verdict(VERDICT_RETRY, "TUT_RETRY_DEFEND", result)
		TASK_CROWN:
			var crown_pos: Vector2 = _player_crown_pos(end)
			if crown_pos == NO_POS:
				return _verdict(VERDICT_RETRY, "TUT_RETRY_CROWN_FIRST", result)
			if !reaches_throne(end, crown_pos):
				return _verdict(VERDICT_RETRY, "TUT_RETRY_CROWN_STAMP", result)
		TASK_WIN:
			return _verdict(VERDICT_RETRY, "TUT_RETRY_WIN", result)
		TASK_BRING:
			if !_bring_progress(start, end, record):
				var options: Array = bring_options(start)
				if !options.is_empty():
					result["squares"] = options
					return _verdict(VERDICT_RETRY, "TUT_RETRY_BRING", result)
		TASK_WAIT:
			if !ready_golems(start).is_empty() and ready_golems(end).is_empty():
				var options: Array = _progress_options(start, func(_from: GameStateData, after: GameStateData, _record: Dictionary) -> bool: return !ready_golems(after).is_empty())
				if !options.is_empty():
					result["squares"] = ready_golems(start)
					return _verdict(VERDICT_RETRY, "TUT_RETRY_KEEP_READY", result)

	# A crown that cannot get to the throne wastes six turns of points.
	if record.get("crown", NO_POS) != NO_POS and !reaches_throne(end, _player_crown_pos(end)):
		return _verdict(VERDICT_RETRY, "TUT_RETRY_CROWN_STAMP", result)
	return result

func _verdict(verdict: String, line: String, result: Dictionary) -> Dictionary:
	result["verdict"] = verdict
	result["line"] = line
	return result

# What she does within a turn gets a word at once, not only when the turn is
# over: react_to_affix(), react_to_page_turn() and review_crown() answer
#   "lines"     what to say, the last of them being what is left to do
#   "glow"      as in begin_player_turn()
#   "verdict"   VERDICT_RETRY when nothing can come of the turn any more, with
#               "line" and "squares" as in review_turn(): it goes back now
# and an empty answer when there is nothing to say.

## Right after she put a stamp on: the last of `record`'s affixes.
func react_to_affix(state: GameStateData, record: Dictionary) -> Dictionary:
	var affixes: Array = record.get("affixes", [])
	if affixes.is_empty() or state.game_over or state.current_turn_player != PLAYER_ID:
		return {}
	if current_task == TASK_AFFIX:
		# The first turn ends on the tab, which has said nothing so far.
		return {"lines": ["TUT_TASK_END_TURN"], "glow": "EndTurnTab"} if affixes.size() == 1 else {}
	var affix: Dictionary = affixes.back()
	var crown_pos: Vector2 = record.get("crown", NO_POS)
	if crown_pos != NO_POS and affix.get("pos", NO_POS) == crown_pos:
		if !reaches_throne(state, crown_pos):
			return _retry_now("TUT_RETRY_CROWN_STAMP")
		return {"lines": _with_step(state, record, "TUT_CROWN_READY")}
	if str(affix.get("stamp_name", "")) == ABILITY_STAMP and !lessons["ability"]:
		# Found before the task asked for it, the task's word on the icons top
		# right was never said: this line says it.
		return {"lines": _with_step(state, record, "TUT_EVENT_ABILITY" if current_task == TASK_ABILITY else "TUT_EVENT_ABILITY_UNASKED")}
	return {}

## Right after she turned the page.
func react_to_page_turn(state: GameStateData) -> Dictionary:
	if current_task != TASK_ABILITY or state.game_over or state.current_turn_player != PLAYER_ID:
		return {}
	if _ability_stamp_on_open_page(state) and !_bare_golems(state, PLAYER_COLOR).is_empty():
		return {"lines": ["TUT_TASK_ABILITY"]}
	# Turned past it.
	return _retry_now("TUT_RETRY_ABILITY")

## Right after the girl crowns a golem: whether it can get to Grandpa's throne
## (with its stamp, or a stamp from the open page if it is bare). An answer
## with "verdict" VERDICT_RETRY means the crown goes back.
func review_crown(state: GameStateData, crown_pos: Vector2) -> Dictionary:
	if !crown_candidate_ok(state, crown_pos, true):
		return {"verdict": VERDICT_RETRY, "line": "TUT_RETRY_CROWN_FAR", "squares": crown_candidates(state)}
	var piece: Piece = state.get_piece(crown_pos)
	if piece != null and piece.affixed_stamp == null:
		return {"verdict": VERDICT_ACCEPT, "lines": ["TUT_CROWN_NEEDS_STAMP"]}
	return {"verdict": VERDICT_ACCEPT, "lines": _with_step(state, {"crown": crown_pos}, "TUT_CROWN_READY")}

func _retry_now(line: String) -> Dictionary:
	_retry_task = current_task
	retries += 1
	return {"verdict": VERDICT_RETRY, "line": line, "squares": []}

## `line`, and what is left to do in the turn after it: its task if that is
## still ahead, otherwise the move that ends it - another golem's, as one that
## has just got its stamp or crown rests.
func _with_step(state: GameStateData, record: Dictionary, line: String) -> Array[String]:
	var lines: Array[String] = [line]
	var is_crowning: bool = record.get("crown", NO_POS) != NO_POS
	if current_task == TASK_CAPTURE and !_capture_targets(state, PLAYER_ID).is_empty():
		lines.append("TUT_STEP_CAPTURE")
	elif current_task == TASK_WIN:
		lines.append("TUT_TASK_WIN")
	elif current_task == TASK_DEFEND:
		lines.append("TUT_TASK_DEFEND")
	elif current_task == TASK_CROWN and !is_crowning:
		lines.append("TUT_TASK_CROWN")
	elif _can_move_now(state):
		lines.append("TUT_STEP_MOVE")
	return lines

func _can_move_now(state: GameStateData) -> bool:
	for pos: Vector2 in _pieces_of(state, PLAYER_COLOR):
		if state.get_piece(pos).can_move() and !moves_of(state, pos, PLAYER_ID).is_empty():
			return true
	return false

## Why the rules refused what the girl tried. `attempt`:
##   {"kind": "select", "pos"}           a golem that would not be picked up
##   {"kind": "move", "from", "to"}      a square the picked golem cannot go to
##   {"kind": "affix", "pos", "stamp_name"}
## Answers a translation key, or "" when there is nothing worth saying. The
## End turn tab, the page turn and the crown need no word: they cannot be
## pressed or picked up while the rules say no.
func explain_refusal(state: GameStateData, attempt: Dictionary) -> String:
	match str(attempt.get("kind", "")):
		"select":
			var piece: Piece = state.get_piece(attempt.get("pos", NO_POS))
			if piece == null or piece.color != PLAYER_COLOR:
				return ""
			if piece.is_respawn_locked():
				return "TUT_REFUSE_LOCKED"
			if piece.affixed_stamp == null:
				return "TUT_REFUSE_BARE"
			if piece.exhausted_this_turn:
				return "TUT_REFUSE_RESTING"
			return ""
		"move":
			return _explain_move_refusal(state, attempt.get("from", NO_POS), attempt.get("to", NO_POS))
		"affix":
			var target: Piece = state.get_piece(attempt.get("pos", NO_POS))
			if target == null:
				return ""
			if target.color != PLAYER_COLOR:
				return "TUT_REFUSE_AFFIX_ENEMY"
			if target.is_respawn_locked():
				return "TUT_REFUSE_LOCKED"
			if target.affixed_stamp != null:
				return "TUT_REFUSE_STAMPED"
			return ""
	return ""

func _explain_move_refusal(state: GameStateData, from_pos: Vector2, to_pos: Vector2) -> String:
	var piece: Piece = state.get_piece(from_pos)
	if piece == null or piece.affixed_stamp == null:
		return ""
	var target: Piece = state.get_piece(to_pos)
	if target != null and target.color == PLAYER_COLOR:
		return ""
	var movement_type: int = pattern_type_at(piece.affixed_stamp, from_pos, to_pos, PLAYER_COLOR)
	if movement_type == StampEffect.MOVEMENT_CAPTURE_ONLY and target == null:
		return "TUT_REFUSE_STAR_EMPTY"
	if movement_type == StampEffect.MOVEMENT_MOVE_ONLY and target != null:
		return "TUT_REFUSE_CIRCLE_ENEMY"
	# A click on an empty square out of reach is as often a way of letting go of
	# the golem as a try; only a try at capturing is worth a word.
	if movement_type == StampEffect.MOVEMENT_NONE and target != null:
		return "TUT_REFUSE_OUT_OF_REACH"
	return ""

## The kind of mark the stamp has for `to_pos` seen from a golem of `color` on
## `from_pos`: one of StampEffect.MOVEMENT_*.
static func pattern_type_at(stamp: Stamp, from_pos: Vector2, to_pos: Vector2, color: int) -> int:
	if stamp == null:
		return StampEffect.MOVEMENT_NONE
	for option: Dictionary in stamp.get_movement_options():
		var offset: Vector2 = option.get("offset", Vector2.ZERO)
		if from_pos + offset * color == to_pos:
			return int(option.get("movement_type", StampEffect.MOVEMENT_NONE))
	return StampEffect.MOVEMENT_NONE

# --- What happened, worth a word ---------------------------------------------------

## Lines for things seen for the first time in a turn of `mover_id`'s, in the
## order they happened.
func _turn_events(start: GameStateData, end: GameStateData, record: Dictionary, mover_id: int) -> Array[String]:
	var lines: Array[String] = []
	var move: Dictionary = record.get("move", {})
	if !move.is_empty():
		var from_pos: Vector2 = move.get("from", NO_POS)
		var to_pos: Vector2 = move.get("to", NO_POS)
		var before: Piece = start.get_piece(from_pos)
		var after: Piece = end.get_piece(to_pos)
		var captured: bool = _was_enemy_at(start, to_pos, mover_id)
		if mover_id == PLAYER_ID and captured:
			var capture_type: int = pattern_type_at(before.affixed_stamp if before != null else null, from_pos, to_pos, PLAYER_COLOR)
			if capture_type == StampEffect.MOVEMENT_CAPTURE_ONLY:
				_say_once(lines, "TUT_EVENT_CAPTURE_STAR")
			else:
				_say_once(lines, "TUT_EVENT_CAPTURE_BOTH")
			var victim: Piece = start.get_piece(to_pos)
			if victim != null and victim.has_crown:
				_say_once(lines, "TUT_EVENT_CROWN_LOST")
			else:
				_say_once(lines, "TUT_EVENT_RESPAWN")
		elif mover_id == PLAYER_ID and !lessons["moved"]:
			if after != null and after.affixed_stamp != null:
				_say_once(lines, "TUT_EVENT_NUMBER")
		if before != null and before.affixed_stamp != null and after != null and after.affixed_stamp == null and !captured_by_bomb(end, to_pos):
			if mover_id == PLAYER_ID and MoveRules.is_returner_stamp(before.affixed_stamp):
				_say_once(lines, "TUT_EVENT_RETURNER")
			else:
				_say_once(lines, "TUT_EVENT_EXPIRED")
	return lines

func captured_by_bomb(_state: GameStateData, _pos: Vector2) -> bool:
	return false

func _say_once(lines: Array[String], key: String) -> void:
	if said.has(key):
		return
	said[key] = true
	lines.append(key)

func _note_turn(start: GameStateData, end: GameStateData, record: Dictionary, mover_id: int) -> void:
	var move: Dictionary = record.get("move", {})
	if mover_id == PLAYER_ID:
		if !move.is_empty():
			lessons["moved"] = true
			if _was_enemy_at(start, move.get("to", NO_POS), PLAYER_ID):
				lessons["captured"] = true
		if _affixed(record, ABILITY_STAMP):
			lessons["ability"] = true
		if !ready_golems(end).is_empty():
			lessons["approached"] = true
	if grandpa_crown_pos != NO_POS:
		var crowned: Vector2 = _crown_pos_of(end, GRANDPA_ID)
		if crowned == NO_POS:
			lessons["defended"] = true
		grandpa_crown_pos = crowned

# --- Grandpa's turn ------------------------------------------------------------------

## Grandpa's turn, planned on the state as it stands when it starts. Answers
##   "actions"  in order: {"type": "turn_page"}, {"type": "affix_stamp",
##              "stamp_name", "piece_pos"}, {"type": "place_crown",
##              "piece_pos"}, {"type": "move_piece", "from", "to"}; with no
##              move in it the turn is handed back after the rest
##   "line"     what he says as he plays it, or ""
##   "squares"  what the line is about
func plan_grandpa_turn(state: GameStateData) -> Dictionary:
	if completed_turns(state, GRANDPA_ID) == 0:
		return _plan_first_turn(state)
	var best: Dictionary = {}
	var best_score: float = -INF
	for plan: Dictionary in _grandpa_candidates(state):
		var after: GameStateData = AIStateSimulator.apply_turn_plan(state, GRANDPA_ID, plan)
		if after.game_over:
			continue
		var score: float = _score_grandpa_plan(state, after, plan)
		if score > best_score:
			best_score = score
			best = plan
	if best.is_empty():
		best = {"actions": []}
	var answer: Dictionary = {"actions": best.get("actions", []), "line": "", "squares": []}
	var crown_pos: Vector2 = _plan_crown_pos(best)
	if crown_pos != NO_POS:
		answer["line"] = "TUT_EVENT_GRANDPA_CROWN"
		answer["squares"] = [crown_pos]
	return answer

## Once his turn has been played: remember what it did and what is worth a
## word about it.
func note_grandpa_turn(start: GameStateData, end: GameStateData, plan: Dictionary) -> Array[String]:
	var record: Dictionary = {"move": {}}
	for action: Dictionary in plan.get("actions", []):
		if str(action.get("type", "")) == "move_piece":
			record["move"] = {"from": action.get("from", NO_POS), "to": action.get("to", NO_POS)}
	var crown_pos: Vector2 = _plan_crown_pos(plan)
	if crown_pos != NO_POS:
		lessons["grandpa_crowned"] = true
		grandpa_crown_pos = _crown_pos_of(end, GRANDPA_ID)
	var lines: Array[String] = []
	var move: Dictionary = record["move"]
	if !move.is_empty():
		var before: Piece = start.get_piece(move.get("from", NO_POS))
		var after: Piece = end.get_piece(move.get("to", NO_POS))
		if before != null and before.affixed_stamp != null and after != null and after.affixed_stamp == null:
			_say_once(lines, "TUT_EVENT_EXPIRED")
	return lines

## The Monk goes on the golem whose column is nearest the girl's stamped
## golems, so that it can come within her reach on his next turn; the Knight
## on the one farthest from it, to go round the side later.
func _plan_first_turn(state: GameStateData) -> Dictionary:
	var target_col: float = 3.0
	var stamped: Array[Vector2] = []
	for pos: Vector2 in _pieces_of(state, PLAYER_COLOR):
		if state.get_piece(pos).affixed_stamp != null:
			stamped.append(pos)
	if !stamped.is_empty():
		var total: float = 0.0
		for pos in stamped:
			total += pos.y
		target_col = total / stamped.size()
	var own: Array[Vector2] = _pieces_of(state, GRANDPA_COLOR)
	own.sort_custom(func(a: Vector2, b: Vector2) -> bool: return absf(a.y - target_col) < absf(b.y - target_col))
	var monk_pos: Vector2 = own[0]
	var knight_pos: Vector2 = own[own.size() - 1]
	var actions: Array = []
	var page: Array = state.get_current_page(GRANDPA_ID)
	if page.has(FIRST_TURN_STAMPS[0]):
		actions.append({"type": "affix_stamp", "stamp_name": FIRST_TURN_STAMPS[0], "piece_pos": monk_pos})
	if page.has(FIRST_TURN_STAMPS[1]):
		actions.append({"type": "affix_stamp", "stamp_name": FIRST_TURN_STAMPS[1], "piece_pos": knight_pos})
	return {"actions": actions, "line": "", "squares": []}

## Every turn worth weighing: an affix or none (a stamp only when he is short
## of golems that can move, or for a crown), a crown when the meter is full,
## then each move - or none, when there is no move.
func _grandpa_candidates(state: GameStateData) -> Array[Dictionary]:
	var prefixes: Array = [[]]
	var movable: int = _movable_count(state, GRANDPA_COLOR)
	var bare: Array[Vector2] = _bare_golems(state, GRANDPA_COLOR)
	var page: Array = state.get_current_page(GRANDPA_ID)
	if movable < 2 and !bare.is_empty():
		for stamp_name in page:
			for pos in bare:
				prefixes.append([{"type": "affix_stamp", "stamp_name": stamp_name, "piece_pos": pos}])
	if _grandpa_may_crown(state):
		for pos: Vector2 in _pieces_of(state, GRANDPA_COLOR):
			if !state.can_crown_piece(GRANDPA_ID, pos):
				continue
			var crown: Dictionary = {"type": "place_crown", "piece_pos": pos}
			prefixes.append([crown])
			if state.get_piece(pos).affixed_stamp == null:
				for stamp_name in page:
					prefixes.append([crown, {"type": "affix_stamp", "stamp_name": stamp_name, "piece_pos": pos}])
	var plans: Array[Dictionary] = []
	for prefix: Array in prefixes:
		var staged: GameStateData = AIStateSimulator.clone_game_state(state)
		for action: Dictionary in prefix:
			_apply_prefix_action(staged, action)
		var moves: Array[Dictionary] = _quiet_moves(staged, GRANDPA_ID)
		if moves.is_empty():
			plans.append({"actions": prefix})
			continue
		for move: Dictionary in moves:
			var actions: Array = prefix.duplicate()
			actions.append({"type": "move_piece", "from": move["from"], "to": move["to"]})
			plans.append({"actions": actions})
	return plans

func _apply_prefix_action(state: GameStateData, action: Dictionary) -> void:
	match str(action.get("type", "")):
		"affix_stamp":
			AIStateSimulator.apply_affix_action(state, GRANDPA_ID, action, BOARD_SIZE)
		"place_crown":
			AIStateSimulator.apply_place_crown_action(state, GRANDPA_ID, action)

## His moves that capture nothing and do not stand on either throne. His
## crowned golem stays where it is: it is there to be captured.
func _quiet_moves(state: GameStateData, player_id: int) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	var color: int = BoardConfig.get_color_for_player_id(player_id)
	for pos: Vector2 in _pieces_of(state, color):
		if state.get_piece(pos).has_crown:
			continue
		for target: Vector2 in moves_of(state, pos, player_id):
			if state.get_piece(target) != null:
				continue
			if StampEffectResolver.is_any_throne(state, target):
				continue
			moves.append({"from": pos, "to": target})
	return moves

## He crowns once, after the girl has captured, when his meter is full - and
## only a golem she can capture next turn (_score_crown).
func _grandpa_may_crown(state: GameStateData) -> bool:
	return lessons["captured"] and !lessons["grandpa_crowned"] and state.can_place_crown(GRANDPA_ID)

func _score_grandpa_plan(before: GameStateData, after: GameStateData, plan: Dictionary) -> float:
	var score: float = 0.0
	var crown_pos: Vector2 = _plan_crown_pos(plan)
	if crown_pos != NO_POS:
		var crowned_now: Vector2 = _crown_pos_of(after, GRANDPA_ID)
		var crown_score: float = _score_crown(after, crowned_now)
		if crown_score <= 0.0:
			return -INF
		score += crown_score
	elif !lessons["captured"]:
		score += _score_target(before, after, plan)
	else:
		score += _score_build(after)
	score += _score_courtesy(after)
	# A little noise between equals, so his games are not all alike.
	score += randf() * 0.5
	return score

## Before her first capture: put a golem where she can take it next turn,
## ideally on a star of hers, ideally on a circle of another; his stamp running
## out on the way shows the girl what expiry looks like.
func _score_target(before: GameStateData, after: GameStateData, plan: Dictionary) -> float:
	var score: float = 0.0
	var targets: Array = _capture_options(after, PLAYER_ID)
	if !targets.is_empty():
		score += 1000.0
		var best_bonus: float = 0.0
		for option: Dictionary in targets:
			var bonus: float = 0.0
			match int(option["type"]):
				StampEffect.MOVEMENT_CAPTURE_ONLY:
					bonus += 40.0
				StampEffect.MOVEMENT_MOVE_AND_CAPTURE:
					bonus += 20.0
			if _is_circle_of_another(after, option["to"], option["from"]):
				bonus += 30.0
			if !_square_attacked_without(after, option["to"], GRANDPA_COLOR, option["to"]):
				bonus += 50.0
			best_bonus = maxf(best_bonus, bonus)
		score += best_bonus
	else:
		var moved_to: Vector2 = _plan_move_to(plan)
		if moved_to != NO_POS:
			score -= 10.0 * _distance_to_nearest(after, moved_to, PLAYER_COLOR, true)
	if !lessons["expiry_seen"]:
		var move_from: Vector2 = _plan_move_from(plan)
		var mover: Piece = before.get_piece(move_from) if move_from != NO_POS else null
		if mover != null and mover.turns_remaining == 1:
			score += 300.0 if !targets.is_empty() else 100.0
	return score

## After it: keep his golems out of her reach, walk them towards her throne,
## and leave her a safe square by his.
func _score_build(after: GameStateData) -> float:
	var score: float = 0.0
	var crown_soon: bool = int(after.crown_points.get(GRANDPA_ID, 0)) + 1 >= after.crown_points_required and !lessons["grandpa_crowned"]
	var exposed: Array = _capture_options(after, PLAYER_ID)
	if !crown_soon:
		score -= 60.0 * exposed.size()
	var her_throne: Vector2 = throne_of(after, PLAYER_ID)
	var best_bearer: float = 0.0
	for pos: Vector2 in _pieces_of(after, GRANDPA_COLOR):
		var piece: Piece = after.get_piece(pos)
		if piece.is_respawn_locked():
			continue
		var rows_left: float = absf(pos.x - her_throne.x)
		var near: float = 6.0 - rows_left
		if crown_soon:
			# Next turn he crowns: a golem near her throne that she can take.
			if _safely_capturable(after, pos):
				near += 4.0 + (2.0 if _threat_moves(after, pos) <= 1 else 0.0)
		best_bearer = maxf(best_bearer, near)
	score += 20.0 * best_bearer
	return score

## A crown only on a golem she can capture next turn, onto a square he cannot
## take back; the closer it threatens her throne, the better.
func _score_crown(after: GameStateData, crown_pos: Vector2) -> float:
	if crown_pos == NO_POS or !_safely_capturable(after, crown_pos):
		return -1.0
	var moves_away: int = _threat_moves(after, crown_pos)
	if moves_away <= 1:
		return 5000.0
	if moves_away == 2:
		return 3000.0
	return 1000.0

## What a kind grandfather keeps to: a safe square by his throne left for her,
## her golems left alone - above all the one set for his throne and the
## crowned one - his own throne free, and his crowned golem within her reach.
func _score_courtesy(after: GameStateData) -> float:
	var score: float = 0.0
	var safe_landings: int = safe_landing_squares(after).size()
	if safe_landings == 0:
		score -= 400.0
	elif safe_landings == 1:
		score -= 60.0
	var attacked: Array[Vector2] = MoveRules.get_attacked_squares_for_player(after.pieces, GRANDPA_COLOR, BOARD_SIZE, after.board_effects)
	var her_crown: Vector2 = _player_crown_pos(after)
	for pos: Vector2 in _pieces_of(after, PLAYER_COLOR):
		if !attacked.has(pos):
			continue
		if pos == her_crown or reaches_throne(after, pos) or landing_squares(after).has(pos):
			score -= 800.0
		else:
			score -= 40.0
	var own_throne: Vector2 = throne_of(after, GRANDPA_ID)
	var on_throne: Piece = after.get_piece(own_throne)
	if on_throne != null and on_throne.color == GRANDPA_COLOR:
		score -= 300.0
	var his_crown: Vector2 = _crown_pos_of(after, GRANDPA_ID)
	if his_crown != NO_POS and !_safely_capturable(after, his_crown):
		score -= 3000.0
	return score

## Whether she can capture the golem on `pos` next turn and stand there out of
## his reach afterwards.
func _safely_capturable(state: GameStateData, pos: Vector2) -> bool:
	return _is_capturable(state, pos, PLAYER_ID) and !_square_attacked_without(state, pos, GRANDPA_COLOR, pos)

## How many of his moves the golem on `pos` needs to step onto her throne:
## 1 when its stamp reaches it now, 2 when one step gets it there, 3 beyond.
func _threat_moves(state: GameStateData, pos: Vector2) -> int:
	var piece: Piece = state.get_piece(pos)
	if piece == null or piece.affixed_stamp == null:
		return 3
	var her_throne: Vector2 = throne_of(state, PLAYER_ID)
	var reach: Array[Vector2] = MoveRules.get_stamp_moves_for_piece(state.pieces, pos, GRANDPA_COLOR, piece.affixed_stamp, BOARD_SIZE, state.board_effects)
	if reach.has(her_throne):
		return 1
	if piece.turns_remaining >= 2 or piece.turns_remaining == -1:
		for step: Vector2 in reach:
			if state.get_piece(step) != null:
				continue
			var further: Array[Vector2] = MoveRules.get_stamp_moves_for_piece(state.pieces, step, GRANDPA_COLOR, piece.affixed_stamp, BOARD_SIZE, state.board_effects)
			if further.has(her_throne):
				return 2
	return 3

# --- Questions about a position ---------------------------------------------------------

func completed_turns(state: GameStateData, player_id: int) -> int:
	return int(state.completed_turn_counts.get(player_id, 0))

func throne_of(state: GameStateData, player_id: int) -> Vector2:
	return StampEffectResolver.get_throne_for_player(state, player_id)

func moves_of(state: GameStateData, pos: Vector2, player_id: int) -> Array[Vector2]:
	return MoveRules.get_piece_moves_for_player(state.pieces, pos, player_id, BOARD_SIZE, state.board_effects)

## Every capture `player_id` could make now: {"from", "to", "type"}.
func _capture_options(state: GameStateData, player_id: int) -> Array:
	var options: Array = []
	var color: int = BoardConfig.get_color_for_player_id(player_id)
	for pos: Vector2 in _pieces_of(state, color):
		var piece: Piece = state.get_piece(pos)
		for target: Vector2 in moves_of(state, pos, player_id):
			var victim: Piece = state.get_piece(target)
			if victim != null and victim.color != color:
				options.append({"from": pos, "to": target, "type": pattern_type_at(piece.affixed_stamp, pos, target, color)})
	return options

func _capture_targets(state: GameStateData, player_id: int) -> Array:
	var targets: Array = []
	for option: Dictionary in _capture_options(state, player_id):
		if !targets.has(option["to"]):
			targets.append(option["to"])
	return targets

func _is_capturable(state: GameStateData, pos: Vector2, by_player_id: int) -> bool:
	for option: Dictionary in _capture_options(state, by_player_id):
		if option["to"] == pos:
			return true
	return false

## Grandpa's move capturing whatever stands on `pos`, or {}.
func find_capture_of(state: GameStateData, pos: Vector2, by_player_id: int) -> Dictionary:
	for option: Dictionary in _capture_options(state, by_player_id):
		if option["to"] == pos:
			return {"from": option["from"], "to": option["to"]}
	return {}

## Whether `square` is attacked by `color`, leaving the golem on `ignore_pos`
## out (the one about to be captured there).
func _square_attacked_without(state: GameStateData, square: Vector2, color: int, ignore_pos: Vector2) -> bool:
	var pieces: Dictionary = state.pieces.duplicate()
	pieces.erase(ignore_pos)
	return MoveRules.get_attacked_squares_for_player(pieces, color, BOARD_SIZE, state.board_effects).has(square)

func _is_circle_of_another(state: GameStateData, square: Vector2, except_pos: Vector2) -> bool:
	for pos: Vector2 in _pieces_of(state, PLAYER_COLOR):
		if pos == except_pos:
			continue
		var piece: Piece = state.get_piece(pos)
		if piece.affixed_stamp != null and pattern_type_at(piece.affixed_stamp, pos, square, PLAYER_COLOR) == StampEffect.MOVEMENT_MOVE_ONLY:
			return true
	return false

func _pieces_of(state: GameStateData, color: int) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for pos_value in state.pieces:
		var piece: Piece = state.pieces[pos_value] as Piece
		if piece != null and piece.color == color:
			found.append(StampEffectResolver.as_vector2(pos_value, NO_POS))
	found.sort()
	return found

func _bare_golems(state: GameStateData, color: int) -> Array[Vector2]:
	var bare: Array[Vector2] = []
	for pos: Vector2 in _pieces_of(state, color):
		var piece: Piece = state.get_piece(pos)
		if piece.affixed_stamp == null and !piece.is_respawn_locked():
			bare.append(pos)
	return bare

func _movable_count(state: GameStateData, color: int) -> int:
	var count: int = 0
	for pos: Vector2 in _pieces_of(state, color):
		if state.get_piece(pos).can_move():
			count += 1
	return count

func _distance_to_nearest(state: GameStateData, from_pos: Vector2, color: int, movable_only: bool) -> float:
	var best: float = INF
	for pos: Vector2 in _pieces_of(state, color):
		var piece: Piece = state.get_piece(pos)
		if movable_only and (piece.affixed_stamp == null or piece.is_respawn_locked()):
			continue
		best = minf(best, maxf(absf(pos.x - from_pos.x), absf(pos.y - from_pos.y)))
	return best if best != INF else 10.0

func _was_enemy_at(state: GameStateData, pos: Vector2, mover_id: int) -> bool:
	var piece: Piece = state.get_piece(pos)
	return piece != null and piece.color != BoardConfig.get_color_for_player_id(mover_id)

func _affixed(record: Dictionary, stamp_name: String) -> bool:
	for entry: Dictionary in record.get("affixes", []):
		if str(entry.get("stamp_name", "")) == stamp_name:
			return true
	return false

func _crown_pos_of(state: GameStateData, player_id: int) -> Vector2:
	return state.get_crowned_piece_position(player_id)

func _player_crown_pos(state: GameStateData) -> Vector2:
	return _crown_pos_of(state, PLAYER_ID)

func _plan_crown_pos(plan: Dictionary) -> Vector2:
	for action: Dictionary in plan.get("actions", []):
		if str(action.get("type", "")) == "place_crown":
			return action.get("piece_pos", NO_POS)
	return NO_POS

func _plan_move_from(plan: Dictionary) -> Vector2:
	for action: Dictionary in plan.get("actions", []):
		if str(action.get("type", "")) == "move_piece":
			return action.get("from", NO_POS)
	return NO_POS

func _plan_move_to(plan: Dictionary) -> Vector2:
	for action: Dictionary in plan.get("actions", []):
		if str(action.get("type", "")) == "move_piece":
			return action.get("to", NO_POS)
	return NO_POS

## The squares around Grandpa's throne.
func landing_squares(state: GameStateData) -> Array[Vector2]:
	var throne: Vector2 = throne_of(state, GRANDPA_ID)
	var squares: Array[Vector2] = []
	for dr in [-1, 0, 1]:
		for dc in [-1, 0, 1]:
			if dr == 0 and dc == 0:
				continue
			var square := Vector2(throne.x + dr, throne.y + dc)
			if MoveRules.is_valid_position(square, BOARD_SIZE):
				squares.append(square)
	return squares

## Squares by Grandpa's throne where a golem of hers would be safe: empty, or
## holding a golem of his she could take, and out of his reach.
func safe_landing_squares(state: GameStateData) -> Array:
	var attacked: Array[Vector2] = MoveRules.get_attacked_squares_for_player(state.pieces, GRANDPA_COLOR, BOARD_SIZE, state.board_effects)
	var safe: Array = []
	for square: Vector2 in landing_squares(state):
		var piece: Piece = state.get_piece(square)
		if piece != null and piece.color == PLAYER_COLOR:
			continue
		if attacked.has(square) and !_square_attacked_without(state, square, GRANDPA_COLOR, square):
			safe.append(square)
		elif !attacked.has(square):
			safe.append(square)
	return safe

## Her golems set for Grandpa's throne: out of his reach, and either wearing a
## stamp that steps onto the throne from where they stand, or bare beside it,
## ready for a stamp that does.
func ready_golems(state: GameStateData) -> Array[Vector2]:
	var attacked: Array[Vector2] = MoveRules.get_attacked_squares_for_player(state.pieces, GRANDPA_COLOR, BOARD_SIZE, state.board_effects)
	var landings: Array[Vector2] = landing_squares(state)
	var found: Array[Vector2] = []
	for pos: Vector2 in _pieces_of(state, PLAYER_COLOR):
		var piece: Piece = state.get_piece(pos)
		if attacked.has(pos) or piece.is_respawn_locked():
			continue
		if reaches_throne(state, pos) or (piece.affixed_stamp == null and landings.has(pos)):
			found.append(pos)
	return found

## Her golems beside his throne, out of his reach, whose stamp cannot step
## onto it.
func _unready_golems_by_throne(state: GameStateData) -> Array[Vector2]:
	var ready: Array[Vector2] = ready_golems(state)
	var attacked: Array[Vector2] = MoveRules.get_attacked_squares_for_player(state.pieces, GRANDPA_COLOR, BOARD_SIZE, state.board_effects)
	var found: Array[Vector2] = []
	for square: Vector2 in landing_squares(state):
		var piece: Piece = state.get_piece(square)
		if piece != null and piece.color == PLAYER_COLOR and !attacked.has(square) and !ready.has(square):
			found.append(square)
	return found

## Whether her golem on `pos` could step onto Grandpa's throne on its next
## move with the stamp it wears (exhaustion aside).
func reaches_throne(state: GameStateData, pos: Vector2) -> bool:
	var piece: Piece = state.get_piece(pos)
	if piece == null or piece.affixed_stamp == null or piece.is_respawn_locked():
		return false
	if piece.turns_remaining == 0:
		return false
	var reach: Array[Vector2] = MoveRules.get_stamp_moves_for_piece(state.pieces, pos, PLAYER_COLOR, piece.affixed_stamp, BOARD_SIZE, state.board_effects)
	return reach.has(throne_of(state, GRANDPA_ID))

## Whether a crown on `pos` would get to Grandpa's throne next turn: by the
## stamp the golem wears, or - when it is bare and `this_turn` - by one on the
## open page that can still go on it this turn.
func crown_candidate_ok(state: GameStateData, pos: Vector2, this_turn: bool) -> bool:
	var piece: Piece = state.get_piece(pos)
	if piece == null or piece.color != PLAYER_COLOR or piece.is_respawn_locked():
		return false
	if piece.affixed_stamp != null:
		return reaches_throne(state, pos)
	if !this_turn:
		return false
	var pages: Array = [state.get_current_page(PLAYER_ID)]
	# Before anything is put on this turn the page can still be turned.
	if state.can_turn_page(PLAYER_ID) and !bool(state.crowned_this_turn.get(PLAYER_ID, false)):
		var next_page: int = state.find_next_non_empty_page(PLAYER_ID, state.get_current_page_index(PLAYER_ID))
		if next_page >= 0:
			pages.append(state.get_codex_pages(PLAYER_ID)[next_page])
	var throne: Vector2 = throne_of(state, GRANDPA_ID)
	for page: Array in pages:
		for stamp_name in page:
			var stamp: Stamp = StampLibrary.get_stamp(str(stamp_name))
			if stamp != null and MoveRules.get_stamp_moves_for_piece(state.pieces, pos, PLAYER_COLOR, stamp, BOARD_SIZE, state.board_effects).has(throne):
				return true
	return false

## Her golems a crown would do well on now.
func crown_candidates(state: GameStateData) -> Array:
	var found: Array = []
	for pos: Vector2 in ready_golems(state):
		var piece: Piece = state.get_piece(pos)
		if piece.has_crown:
			continue
		if crown_candidate_ok(state, pos, true):
			found.append(pos)
	return found

func can_win_this_turn(state: GameStateData) -> bool:
	var crown_pos: Vector2 = _player_crown_pos(state)
	if crown_pos == NO_POS:
		return false
	var piece: Piece = state.get_piece(crown_pos)
	return piece != null and piece.can_move() and reaches_throne(state, crown_pos)

func _grandpa_crown_threatens(state: GameStateData) -> bool:
	var pos: Vector2 = _crown_pos_of(state, GRANDPA_ID)
	if pos == NO_POS:
		return false
	grandpa_crown_pos = pos
	return true

## A turn on the way to Grandpa's throne: a golem of hers set for it, or one
## fewer turns away from being set than any was at the turn's start, or a
## stamp put on to get one going.
func _approach_progress(start: GameStateData, end: GameStateData, record: Dictionary) -> bool:
	if !ready_golems(end).is_empty():
		return true
	var best_before: int = _approach_turns(start)
	for affix: Dictionary in record.get("affixes", []):
		if turns_to_ready(end, affix["pos"]) <= best_before:
			return true
	return _approach_turns(end) < best_before

## Where she could go, or put a stamp, this turn to get nearer to Grandpa's
## throne without being taken: the squares to mark when she is stuck. Empty
## when no turn gets her nearer - then any turn will do.
func approach_options(state: GameStateData) -> Array:
	return _progress_options(state, _approach_progress)

## The same for bringing her crowned golem to the throne.
func bring_options(state: GameStateData) -> Array:
	return _progress_options(state, _bring_progress)

## A turn that brings her crown nearer: the crowned golem now steps onto the
## throne from a safe square, or needs fewer turns to get set for it than
## before.
func _bring_progress(start: GameStateData, end: GameStateData, _record: Dictionary) -> bool:
	var before: Vector2 = _player_crown_pos(start)
	var after: Vector2 = _player_crown_pos(end)
	if after == NO_POS:
		return false
	if reaches_throne(end, after) and ready_golems(end).has(after):
		return true
	if before == NO_POS:
		return false
	return turns_to_ready(end, after) < turns_to_ready(start, before)

## The squares of one-move-or-one-stamp turns (no crown, no page turn) after
## which `progress(start, end, record)` holds and the moved golem cannot be
## taken: a move's target, a stamp's golem.
func _progress_options(state: GameStateData, progress: Callable) -> Array:
	var key: String = "%d|%s|%d" % [state.get_instance_id(), progress.get_method(), _fingerprint(state)]
	if _options_cache.has(key):
		return (_options_cache[key] as Array).duplicate()
	if _options_cache.size() > 64:
		_options_cache.clear()
	var found: Array = []
	var plans: Array[Dictionary] = []
	for pos: Vector2 in _pieces_of(state, PLAYER_COLOR):
		var piece: Piece = state.get_piece(pos)
		if piece.can_move():
			for target: Vector2 in moves_of(state, pos, PLAYER_ID):
				plans.append({"square": target, "record": {"affixes": [], "crown": NO_POS, "move": {"from": pos, "to": target}},
					"actions": [{"type": "move_piece", "from": pos, "to": target}]})
		elif piece.affixed_stamp == null and !piece.is_respawn_locked() and !bool(state.moved_piece_this_turn.get(PLAYER_ID, false)):
			var page: Array = state.get_current_page(PLAYER_ID)
			for index in range(page.size()):
				plans.append({"square": pos, "record": {"affixes": [{"stamp_name": str(page[index]), "pos": pos}], "crown": NO_POS, "move": {}},
					"actions": [{"type": "affix_stamp", "stamp_name": str(page[index]), "hand_index": index, "piece_pos": pos}]})
	for plan: Dictionary in plans:
		if found.has(plan["square"]):
			continue
		var end: GameStateData = AIStateSimulator.apply_turn_plan(state, PLAYER_ID, plan)
		if end.game_over:
			continue
		var move: Dictionary = plan["record"]["move"]
		if !move.is_empty() and _is_capturable(end, move["to"], GRANDPA_ID):
			continue
		if progress.call(state, end, plan["record"]):
			found.append(plan["square"])
	_options_cache[key] = found.duplicate()
	return found

## Enough of a state to tell it from itself a moment later, for the cache.
func _fingerprint(state: GameStateData) -> int:
	var parts: Array = [state.current_turn_player, state.get_current_page_index(PLAYER_ID), state.moved_piece_this_turn.get(PLAYER_ID, false)]
	for pos in state.pieces:
		var piece: Piece = state.pieces[pos]
		parts.append([pos, piece.color, piece.affixed_stamp.stamp_name if piece.affixed_stamp != null else "", piece.turns_remaining, piece.has_crown, piece.is_respawn_locked(), piece.exhausted_this_turn])
	return hash(parts)

## The fewest of her turns any golem of hers needs to be set for the throne.
func _approach_turns(state: GameStateData) -> int:
	var best: int = 99
	for pos: Vector2 in _pieces_of(state, PLAYER_COLOR):
		best = mini(best, turns_to_ready(state, pos))
	return best

## About how many of her turns the golem on `pos` needs to be set for the
## throne (ready_golems): along its own stamp's moves while they last - its
## last move lands it bare, which beside the throne is set too - and past
## that, or for a bare golem, a turn for a stamp and a turn for every two
## squares. A rough count, good for telling a turn that got nearer from one
## that did not.
func turns_to_ready(state: GameStateData, pos: Vector2) -> int:
	var piece: Piece = state.get_piece(pos)
	if piece == null or piece.color != PLAYER_COLOR or piece.is_respawn_locked():
		return 99
	if ready_golems(state).has(pos):
		return 0
	if piece.affixed_stamp == null:
		return 1 + _turns_on_foot(state, pos)
	var turns_left: int = piece.turns_remaining if piece.turns_remaining > 0 else 4
	var throne: Vector2 = throne_of(state, GRANDPA_ID)
	var landings: Array[Vector2] = landing_squares(state)
	var attacked: Array[Vector2] = MoveRules.get_attacked_squares_for_player(state.pieces, GRANDPA_COLOR, BOARD_SIZE, state.board_effects)
	var without: Dictionary = state.pieces.duplicate()
	without.erase(pos)
	var best: int = turns_left + 1 + _turns_on_foot(state, pos)
	var frontier: Array[Vector2] = [pos]
	var seen: Dictionary = {pos: true}
	for depth in range(1, turns_left + 1):
		var next: Array[Vector2] = []
		for square: Vector2 in frontier:
			for target: Vector2 in MoveRules.get_stamp_moves_for_piece(without, square, PLAYER_COLOR, piece.affixed_stamp, BOARD_SIZE, state.board_effects):
				if seen.has(target) or StampEffectResolver.is_any_throne(state, target):
					continue
				seen[target] = true
				next.append(target)
				var safe: bool = !attacked.has(target)
				if depth < turns_left and safe and MoveRules.get_stamp_moves_for_piece(without, target, PLAYER_COLOR, piece.affixed_stamp, BOARD_SIZE, state.board_effects).has(throne):
					best = mini(best, depth)
				elif depth == turns_left and safe and landings.has(target):
					best = mini(best, depth)
				elif depth == turns_left:
					best = mini(best, depth + 1 + _turns_on_foot(state, target))
		frontier = next
	return best

## Turns of moving a golem on `pos` needs to get beside the throne, at about
## two squares a turn.
func _turns_on_foot(state: GameStateData, pos: Vector2) -> int:
	var throne: Vector2 = throne_of(state, GRANDPA_ID)
	var distance: float = maxf(absf(pos.x - throne.x), absf(pos.y - throne.y)) - 1.0
	return int(ceil(maxf(distance, 0.0) / 2.0))

func _ability_stamp_on_open_page(state: GameStateData) -> bool:
	return state.get_current_page(PLAYER_ID).has(ABILITY_STAMP)

## The War Drummer is on the open page or the next, and there is a bare golem
## for it.
func _ability_lesson_possible(state: GameStateData) -> bool:
	if _bare_golems(state, PLAYER_COLOR).is_empty():
		return false
	if _ability_stamp_on_open_page(state):
		return true
	if !state.can_turn_page(PLAYER_ID):
		return false
	var next_page: int = state.find_next_non_empty_page(PLAYER_ID, state.get_current_page_index(PLAYER_ID))
	if next_page < 0:
		return false
	return (state.get_codex_pages(PLAYER_ID)[next_page] as Array).has(ABILITY_STAMP)
