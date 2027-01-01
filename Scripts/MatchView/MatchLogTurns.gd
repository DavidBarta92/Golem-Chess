extends RefCounted

## A match's events (MatchRecord) as the move strip shows them: half-turn by
## half-turn, each a row of marks, one for every thing worth a picture - a stamp
## put on, a golem crowned, the move, what it took. The rest hangs on those: an
## effect on the mark of the stamp it came from, a stamp that ran out on its
## golem's move. Turned pages and crown points are left out; the board shows
## where those stand.
##
## A mark: "what", "player" (whose golem it is), "stamp" and "print" (none: a
## bare golem), its squares by name - "square", or "from" and "to" - and what
## else there is to it: "crown", "effects", "ran_out", "back_at" (where a taken
## golem came back) and "unseen" (this player does not know all of it; a square
## left out is one of the things they do not know).

const AFFIXED: String = "affixed"
const CROWNED: String = "crowned"
const MOVED: String = "moved"
const TAKEN: String = "taken"
## Struck, and saved by its shield.
const SHIELDED: String = "shielded"
## A golem that had to wait for a free home square.
const RETURNED: String = "returned"
## These two only where no other mark can carry them.
const RAN_OUT: String = "ran_out"
const EFFECT: String = "effect"
## The marks about a stamp; the others are about a golem.
const STAMP_MARKS: Array[String] = [AFFIXED, RAN_OUT, EFFECT]

## By half-turn, 0 the first: {"index", "player", "marks"}.
var turns: Array[Dictionary] = []

func add(event: Dictionary) -> void:
	var turn: Dictionary = _get_turn(int(event["turn"]))
	match str(event["type"]):
		MatchRecord.TURN:
			turn["player"] = int(event["player"])
		"affix":
			_add_mark(turn, AFFIXED, event)
		"crown":
			_add_mark(turn, CROWNED, event)["crown"] = true
		"move":
			_add_move(turn, event)
		"removed":
			_add_mark(turn, TAKEN, _golem_at_square(event["golem"]))
		"effect":
			_add_effect(turn, event)
		"expire":
			_add_ran_out(turn, event)
		"respawn":
			_add_return(turn, event)

## The squares a mark is about, as far as this player knows them.
static func get_squares(mark: Dictionary) -> Array[String]:
	var squares: Array[String] = []
	for key in ["from", "to", "square", "back_at"]:
		if mark.has(key):
			squares.append(mark[key])
	return squares

## One this player did not see, and cannot tell which it was.
static func is_unknown_golem(mark: Dictionary) -> bool:
	return mark.has("unseen") and !mark.has("stamp")

func _get_turn(index: int) -> Dictionary:
	while turns.size() <= index:
		turns.append({"index": turns.size(), "player": turns.size() % 2, "marks": []})
	return turns[index]

func _add_mark(turn: Dictionary, what: String, source: Dictionary) -> Dictionary:
	var mark: Dictionary = {"what": what, "effects": []}
	for key in ["player", "stamp", "print", "square", "from", "to", "crown", "unseen"]:
		if source.has(key):
			mark[key] = source[key]
	turn["marks"].append(mark)
	return mark

func _add_move(turn: Dictionary, event: Dictionary) -> void:
	var move: Dictionary = _add_mark(turn, MOVED, event)
	if event.has("shared"):
		move["player"] = 1 - int(event["player"])
	if event.has("captured"):
		_add_mark(turn, TAKEN, _golem_at_square(event["captured"]))
	elif event.has("struck"):
		_add_mark(turn, SHIELDED, _golem_at_square(event["struck"]))

static func _golem_at_square(golem: Dictionary) -> Dictionary:
	return golem.merged({"square": golem["at"]})

func _add_effect(turn: Dictionary, event: Dictionary) -> void:
	var mark: Dictionary = _find_mark_of(turn, event)
	if mark.is_empty():
		mark = _add_mark(turn, EFFECT, event)
	mark["effects"].append(event["effect"])

func _add_ran_out(turn: Dictionary, event: Dictionary) -> void:
	var mark: Dictionary = _find_mark_of(turn, event)
	if mark.is_empty():
		mark = _add_mark(turn, RAN_OUT, event)
	mark["ran_out"] = true

func _add_return(turn: Dictionary, event: Dictionary) -> void:
	for mark: Dictionary in turn["marks"]:
		if mark["what"] == TAKEN and mark["player"] == event["player"] and !mark.has("back_at") and !event.has("waited"):
			mark["back_at"] = event["square"]
			return
	_add_mark(turn, RETURNED, event)

## The latest mark of this turn that the event's stamp left. A stamp is known by
## its name and its square; by its name alone when the square is not told.
func _find_mark_of(turn: Dictionary, event: Dictionary) -> Dictionary:
	var marks: Array = turn["marks"]
	for index in range(marks.size() - 1, -1, -1):
		var mark: Dictionary = marks[index]
		var is_there: bool = !event.has("square") or get_squares(mark).has(event["square"])
		if is_there and (mark.get("stamp", "") == event["stamp"] or mark["what"] == CROWNED):
			return mark
	return {}
