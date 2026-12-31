extends RefCounted

## Plays the tutorial's match headless for tools/tutorial_check/check.gd.
##
## Each game runs on a NetworkGameHost with no network, as the tutorial's own
## does. The girl is a simulated player; Grandpa is TutorialDirector's plan.
## Her turns are put back the way the board would put them back (a snapshot
## of the turn's start), and Grandpa's capture on a "punish" is played before
## it. A player of every style stops trying her own way after a few put-back
## turns and does what the task asks, so a game that never ends points at the
## tutorial, not at the player.
##
## Styles:
##   follower  any turn the director accepts, picked at random
##   sensible  of the turns the director accepts, the one that does most for
##             the goal it was told at the start: threats before the first
##             capture, then fewer turns to a golem set for the throne
##   random    any legal turn
##   greedy    a capture whenever there is one, otherwise any legal turn
##   timid     the smallest steps it can find

const DIRECTOR_SCRIPT = preload("res://Scripts/Tutorial/TutorialDirector.gd")
const PLAYER_ID: int = 0
const GRANDPA_ID: int = 1
const PLAYER_COLOR: int = 1
const STYLES: Array[String] = ["follower", "sensible", "random", "greedy", "timid"]
## A game longer than this many of her turns is reported as stuck.
const MAX_TURNS: int = 20
## After this many put-back turns in a row she follows the task.
const OWN_WAY_TRIES: int = 3
## This many put-back turns in a row is reported as stuck.
const MAX_RETRIES: int = 15

var verbose: bool = false

func run_all(options: Dictionary) -> bool:
	verbose = bool(options.get("verbose", false))
	var runs: int = int(options.get("runs", 80))
	var base_seed: int = int(options.get("seed", 1))
	var only_style: String = str(options.get("style", ""))
	var results: Array[Dictionary] = []
	var started_ms: int = Time.get_ticks_msec()
	for index in range(runs):
		var style: String = only_style if !only_style.is_empty() else STYLES[index % STYLES.size()]
		var result: Dictionary = play_one(style, base_seed + index)
		results.append(result)
		if verbose or !bool(result["won"]):
			print(_describe(result))
	_print_summary(results, Time.get_ticks_msec() - started_ms)
	for result: Dictionary in results:
		if !bool(result["won"]):
			return false
	return !results.is_empty()

func play_one(style: String, run_seed: int) -> Dictionary:
	seed(run_seed)
	var director = DIRECTOR_SCRIPT.new()
	var host := NetworkGameHost.new()
	host.codex_bridge = null
	host.scripted_player_ids.append(GRANDPA_ID)
	host.initialize_from_setup(director.setup())
	var result: Dictionary = {
		"style": style, "seed": run_seed, "won": false, "turns": 0, "retries": 0,
		"punishes": 0, "stuck": "", "tasks": [], "lines": [], "retry_lines": [],
	}
	var retries_in_row: int = 0
	var guard: int = 0
	while guard < 400:
		guard += 1
		var state: GameStateData = host.game_state
		_clear_recent(state)
		if state.game_over:
			result["won"] = state.winner_player == PLAYER_ID
			if !bool(result["won"]):
				result["stuck"] = "lost (%s)" % state.win_condition
			break
		if director.completed_turns(state, PLAYER_ID) >= MAX_TURNS:
			result["stuck"] = "still going after %d turns" % MAX_TURNS
			break
		if state.current_turn_player == PLAYER_ID:
			var start: GameStateData = AIStateSimulator.clone_game_state(state)
			var brief: Dictionary = director.begin_player_turn(state)
			var plan_style: String = style if retries_in_row < OWN_WAY_TRIES else "follower"
			var plan: Dictionary = choose_plan(plan_style, start, director)
			if plan.is_empty():
				result["stuck"] = "no accepted turn for task '%s' on turn %d\n%s" % [brief["task"], director.completed_turns(state, PLAYER_ID) + 1, _board_text(start)]
				break
			var record: Dictionary = play_player_plan(host, director, plan)
			if host.game_state.current_turn_player == PLAYER_ID and !host.game_state.game_over:
				result["stuck"] = "her turn did not end: %s\n%s" % [str(plan.get("actions", [])), _board_text(start)]
				break
			var review: Dictionary = director.review_turn(start, host.game_state, record)
			(result["lines"] as Array).append_array(record["said"])
			# On the board a turn put back at a step never gets this far: it has to
			# be one that could not have counted.
			if record["put_back_early"] and str(review["verdict"]) == DIRECTOR_SCRIPT.VERDICT_ACCEPT:
				result["stuck"] = "a turn that counts was put back at a step: %s\n%s" % [_plan_text(plan), _board_text(start)]
				break
			if verbose:
				print("  [%d] %s %s -> %s %s" % [director.completed_turns(start, PLAYER_ID) + 1, brief["task"], _plan_text(plan), review["verdict"], review["line"]])
			match str(review["verdict"]):
				DIRECTOR_SCRIPT.VERDICT_ACCEPT:
					retries_in_row = 0
					(result["tasks"] as Array).append(brief["task"])
					var turn_number: int = (result["tasks"] as Array).size()
					if bool(director.lessons["captured"]) and !result.has("capture_turn"):
						result["capture_turn"] = turn_number
					if bool(director.lessons["ability"]) and !result.has("ability_turn"):
						result["ability_turn"] = turn_number
					(result["lines"] as Array).append_array(review.get("lines", []))
				DIRECTOR_SCRIPT.VERDICT_PUNISH:
					var capture: Dictionary = review["capture"]
					host.on_player_action({"type": "move_piece", "player_id": GRANDPA_ID, "from": capture["from"], "to": capture["to"]})
					host.game_state = AIStateSimulator.clone_game_state(start)
					retries_in_row += 1
					result["punishes"] = int(result["punishes"]) + 1
				_:
					host.game_state = AIStateSimulator.clone_game_state(start)
					retries_in_row += 1
					result["retries"] = int(result["retries"]) + 1
					(result["retry_lines"] as Array).append(review["line"])
			if retries_in_row > MAX_RETRIES:
				result["stuck"] = "put back %d times in a row on task '%s'\n%s" % [retries_in_row, brief["task"], _board_text(start)]
				break
		else:
			var grandpa_start: GameStateData = AIStateSimulator.clone_game_state(state)
			var grandpa_plan: Dictionary = director.plan_grandpa_turn(state)
			play_grandpa_plan(host, grandpa_plan)
			var lines: Array[String] = director.note_grandpa_turn(grandpa_start, host.game_state, grandpa_plan)
			if verbose:
				print("      Grandpa %s %s" % [_plan_text(grandpa_plan), str(lines)])
			if str(grandpa_plan.get("line", "")) != "":
				(result["lines"] as Array).append(grandpa_plan["line"])
			(result["lines"] as Array).append_array(lines)
			if host.game_state.current_turn_player == GRANDPA_ID and !host.game_state.game_over:
				result["stuck"] = "Grandpa's turn did not end: %s\n%s" % [str(grandpa_plan.get("actions", [])), _board_text(grandpa_start)]
				break
	result["turns"] = director.completed_turns(host.game_state, PLAYER_ID) + (1 if bool(result["won"]) else 0)
	result["grandpa_crowned"] = bool(director.lessons["grandpa_crowned"])
	result["defended"] = bool(director.lessons["defended"])
	result["ability"] = bool(director.lessons["ability"])
	return result

# --- The girl's turn -------------------------------------------------------------

func choose_plan(style: String, start: GameStateData, director) -> Dictionary:
	var plans: Array[Dictionary] = candidate_player_plans(start)
	plans.shuffle()
	match style:
		"random":
			return plans[0] if !plans.is_empty() else {}
		"greedy":
			for plan: Dictionary in plans:
				if _plan_captures(start, plan):
					return plan
			return plans[0] if !plans.is_empty() else {}
		"timid":
			for plan: Dictionary in plans:
				plan["_step"] = _plan_step(plan)
			plans.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["_step"]) < float(b["_step"]))
			return plans[0] if !plans.is_empty() else {}
	var best: Dictionary = {}
	var best_score: float = -INF
	for plan: Dictionary in plans:
		var end: GameStateData = AIStateSimulator.apply_turn_plan(start, PLAYER_ID, plan)
		var verdict: Dictionary = director.judge_turn(start, end, _record_of(plan))
		if str(verdict["verdict"]) != DIRECTOR_SCRIPT.VERDICT_ACCEPT:
			continue
		if style != "sensible":
			return plan
		var score: float = _sensible_score(director, start, end) + randf() * 0.5
		if score > best_score:
			best_score = score
			best = plan
	return best

func _sensible_score(director, start: GameStateData, end: GameStateData) -> float:
	if end.game_over:
		return 100000.0 if end.winner_player == PLAYER_ID else -100000.0
	var score: float = 0.0
	if _count(end, -PLAYER_COLOR) < _count(start, -PLAYER_COLOR):
		score += 100.0
	if !bool(director.lessons["captured"]):
		score += 20.0 * director._capture_targets(end, PLAYER_ID).size()
	score -= 30.0 * director._approach_turns(end)
	return score

func _count(state: GameStateData, color: int) -> int:
	var count: int = 0
	for pos in state.pieces:
		if (state.pieces[pos] as Piece).color == color:
			count += 1
	return count

## Her legal turns: a page turned or not, one stamp put on or none, the crown
## (with a stamp on a bare golem) when the meter is full, then each move. The
## first turn puts on one, two or three stamps and ends.
func candidate_player_plans(state: GameStateData) -> Array[Dictionary]:
	var plans: Array[Dictionary] = []
	var first_turn: bool = int(state.completed_turn_counts.get(PLAYER_ID, 0)) == 0
	var page_options: Array[bool] = [false]
	if state.can_turn_page(PLAYER_ID):
		page_options.append(true)
	for turn_page: bool in page_options:
		var staged: GameStateData = AIStateSimulator.clone_game_state(state)
		var prefix: Array = []
		if turn_page:
			staged.turn_page(PLAYER_ID)
			prefix.append({"type": "turn_page"})
		var page: Array = _unique(staged.get_current_page(PLAYER_ID))
		var bare: Array[Vector2] = _bare(staged)
		if first_turn:
			for combo: Array in _first_turn_affixes(page, bare):
				var actions: Array = prefix.duplicate()
				actions.append_array(combo)
				plans.append({"actions": actions})
			continue
		var affix_options: Array = [[]]
		for stamp_name in page:
			for pos: Vector2 in bare:
				affix_options.append([{"type": "affix_stamp", "stamp_name": stamp_name, "piece_pos": pos}])
		var crown_options: Array = [[]]
		if staged.can_place_crown(PLAYER_ID):
			for pos: Vector2 in _own(staged):
				if !staged.can_crown_piece(PLAYER_ID, pos):
					continue
				var crown: Dictionary = {"type": "place_crown", "piece_pos": pos}
				crown_options.append([crown])
				if staged.get_piece(pos).affixed_stamp == null:
					for stamp_name in page:
						crown_options.append([crown, {"type": "affix_stamp", "stamp_name": stamp_name, "piece_pos": pos}])
		for affix: Array in affix_options:
			for crown_actions: Array in crown_options:
				var actions: Array = prefix.duplicate()
				actions.append_array(crown_actions)
				actions.append_array(affix)
				var after: GameStateData = AIStateSimulator.clone_game_state(staged)
				if !_apply_prefix(after, actions):
					continue
				var moves: Array[Dictionary] = _all_moves(after)
				if moves.is_empty():
					plans.append({"actions": actions})
					continue
				for move: Dictionary in moves:
					var full: Array = actions.duplicate()
					full.append({"type": "move_piece", "from": move["from"], "to": move["to"]})
					plans.append({"actions": full})
	return plans

func _first_turn_affixes(page: Array, bare: Array[Vector2]) -> Array:
	var combos: Array = []
	for a in range(page.size()):
		for pa: Vector2 in bare:
			combos.append([_affix(page[a], pa)])
			for b in range(a + 1, page.size()):
				for pb: Vector2 in bare:
					if pb == pa:
						continue
					combos.append([_affix(page[a], pa), _affix(page[b], pb)])
					for c in range(b + 1, page.size()):
						for pc: Vector2 in bare:
							if pc == pa or pc == pb:
								continue
							combos.append([_affix(page[a], pa), _affix(page[b], pb), _affix(page[c], pc)])
	return combos

func _affix(stamp_name: String, pos: Vector2) -> Dictionary:
	return {"type": "affix_stamp", "stamp_name": stamp_name, "piece_pos": pos}

## Plays the prefix on a clone; false if any of it was refused.
func _apply_prefix(state: GameStateData, actions: Array) -> bool:
	for action: Dictionary in actions:
		match str(action["type"]):
			"turn_page":
				pass
			"affix_stamp":
				var before: int = int(state.affixed_stamp_count_this_turn.get(PLAYER_ID, 0))
				AIStateSimulator.apply_affix_action(state, PLAYER_ID, action, BoardConfig.BOARD_SIZE)
				if int(state.affixed_stamp_count_this_turn.get(PLAYER_ID, 0)) == before:
					return false
			"place_crown":
				if !state.place_crown(PLAYER_ID, action["piece_pos"]):
					return false
	return true

func _all_moves(state: GameStateData) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	for pos: Vector2 in _own(state):
		for target: Vector2 in MoveRules.get_piece_moves_for_player(state.pieces, pos, PLAYER_ID, BoardConfig.BOARD_SIZE, state.board_effects):
			moves.append({"from": pos, "to": target})
	return moves

## Plays a turn on the host the way the board would send it, the crown checked
## the moment it is placed. Answers the record review_turn takes, with "said"
## (Grandpa's words within the turn) and "put_back_early" (a step after which
## he would have set the board back at once; it is played on here).
func play_player_plan(host: NetworkGameHost, director, plan: Dictionary) -> Dictionary:
	var record: Dictionary = {"affixes": [], "crown": DIRECTOR_SCRIPT.NO_POS, "move": {}, "said": [], "put_back_early": false}
	var moved: bool = false
	for action: Dictionary in plan.get("actions", []):
		var state: GameStateData = host.game_state
		match str(action["type"]):
			"turn_page":
				host.on_player_action({"type": "turn_page", "player_id": PLAYER_ID})
				_note_reaction(record, director.react_to_page_turn(host.game_state))
			"affix_stamp":
				var hand: Array = state.player_hands.get(PLAYER_ID, [])
				var count_before: int = int(state.affixed_stamp_count_this_turn.get(PLAYER_ID, 0))
				host.on_player_action({"type": "affix_stamp", "player_id": PLAYER_ID, "stamp_name": action["stamp_name"], "hand_index": hand.find(action["stamp_name"]), "piece_pos": action["piece_pos"]})
				if int(host.game_state.affixed_stamp_count_this_turn.get(PLAYER_ID, 0)) > count_before or host.game_state.current_turn_player != PLAYER_ID:
					(record["affixes"] as Array).append({"stamp_name": action["stamp_name"], "pos": action["piece_pos"]})
					_note_reaction(record, director.react_to_affix(host.game_state, record))
			"place_crown":
				var before_crown: GameStateData = AIStateSimulator.clone_game_state(state)
				if host.on_player_action({"type": "place_crown", "player_id": PLAYER_ID, "piece_pos": action["piece_pos"]}):
					var crown_review: Dictionary = director.review_crown(host.game_state, action["piece_pos"])
					if str(crown_review["verdict"]) == DIRECTOR_SCRIPT.VERDICT_ACCEPT:
						record["crown"] = action["piece_pos"]
						_note_reaction(record, crown_review)
					else:
						host.game_state = before_crown
			"move_piece":
				host.on_player_action({"type": "move_piece", "player_id": PLAYER_ID, "from": action["from"], "to": action["to"]})
				record["move"] = {"from": action["from"], "to": action["to"]}
				moved = true
		if host.game_state.current_turn_player != PLAYER_ID or host.game_state.game_over:
			break
	if !moved and host.game_state.current_turn_player == PLAYER_ID and !host.game_state.game_over:
		host.on_player_action({"type": "end_turn", "player_id": PLAYER_ID})
	return record

func _note_reaction(record: Dictionary, reaction: Dictionary) -> void:
	(record["said"] as Array).append_array(reaction.get("lines", []))
	if str(reaction.get("verdict", "")) == DIRECTOR_SCRIPT.VERDICT_RETRY:
		record["put_back_early"] = true

func _record_of(plan: Dictionary) -> Dictionary:
	var record: Dictionary = {"affixes": [], "crown": DIRECTOR_SCRIPT.NO_POS, "move": {}}
	for action: Dictionary in plan.get("actions", []):
		match str(action["type"]):
			"affix_stamp":
				(record["affixes"] as Array).append({"stamp_name": action["stamp_name"], "pos": action["piece_pos"]})
			"place_crown":
				record["crown"] = action["piece_pos"]
			"move_piece":
				record["move"] = {"from": action["from"], "to": action["to"]}
	return record

# --- Grandpa's turn --------------------------------------------------------------

func play_grandpa_plan(host: NetworkGameHost, plan: Dictionary) -> void:
	var moved: bool = false
	for action: Dictionary in plan.get("actions", []):
		var state: GameStateData = host.game_state
		match str(action["type"]):
			"turn_page":
				host.on_player_action({"type": "turn_page", "player_id": GRANDPA_ID})
			"affix_stamp":
				var hand: Array = state.player_hands.get(GRANDPA_ID, [])
				host.on_player_action({"type": "affix_stamp", "player_id": GRANDPA_ID, "stamp_name": action["stamp_name"], "hand_index": hand.find(action["stamp_name"]), "piece_pos": action["piece_pos"]})
			"place_crown":
				host.on_player_action({"type": "place_crown", "player_id": GRANDPA_ID, "piece_pos": action["piece_pos"]})
			"move_piece":
				host.on_player_action({"type": "move_piece", "player_id": GRANDPA_ID, "from": action["from"], "to": action["to"]})
				moved = true
		if host.game_state.current_turn_player != GRANDPA_ID:
			return
	if !moved:
		host.pass_turn(GRANDPA_ID)

# --- Odds and ends ---------------------------------------------------------------

func _own(state: GameStateData) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for pos_value in state.pieces:
		var piece: Piece = state.pieces[pos_value] as Piece
		if piece != null and piece.color == PLAYER_COLOR:
			found.append(pos_value)
	found.sort()
	return found

func _bare(state: GameStateData) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for pos: Vector2 in _own(state):
		var piece: Piece = state.get_piece(pos)
		if piece.affixed_stamp == null and !piece.is_respawn_locked():
			found.append(pos)
	return found

func _unique(values: Array) -> Array:
	var seen: Array = []
	for value in values:
		if !seen.has(value):
			seen.append(value)
	return seen

func _plan_captures(state: GameStateData, plan: Dictionary) -> bool:
	for action: Dictionary in plan.get("actions", []):
		if str(action["type"]) == "move_piece":
			var victim: Piece = state.get_piece(action["to"])
			return victim != null and victim.color != PLAYER_COLOR
	return false

func _plan_step(plan: Dictionary) -> float:
	for action: Dictionary in plan.get("actions", []):
		if str(action["type"]) == "move_piece":
			var from_pos: Vector2 = action["from"]
			var to_pos: Vector2 = action["to"]
			return (to_pos.x - from_pos.x) + absf(to_pos.y - from_pos.y) * 0.1 + randf() * 0.01
	return 100.0

func _clear_recent(state: GameStateData) -> void:
	state.recent_stamp_transfers.clear()
	state.recent_stamp_expirations.clear()
	state.recent_bomb_effects.clear()
	state.recent_effect_activations.clear()
	state.recent_pending_respawn_queues.clear()
	state.recent_pending_respawn_arrivals.clear()

func _plan_text(plan: Dictionary) -> String:
	var parts: Array[String] = []
	for action: Dictionary in plan.get("actions", []):
		match str(action["type"]):
			"turn_page":
				parts.append("page")
			"affix_stamp":
				parts.append("%s@%s" % [action["stamp_name"], _square(action["piece_pos"])])
			"place_crown":
				parts.append("crown@%s" % _square(action["piece_pos"]))
			"move_piece":
				parts.append("%s>%s" % [_square(action["from"]), _square(action["to"])])
	return " ".join(parts) if !parts.is_empty() else "(nothing)"

func _square(pos: Vector2) -> String:
	return "%d%d" % [int(pos.x), int(pos.y)]

## Row 6 (Grandpa's) on top. W/B a golem; lower case bare; * crowned; ~ locked.
func _board_text(state: GameStateData) -> String:
	var lines: Array[String] = []
	for row in range(BoardConfig.BOARD_SIZE - 1, -1, -1):
		var cells: Array[String] = []
		for col in range(BoardConfig.BOARD_SIZE):
			var piece: Piece = state.get_piece(Vector2(row, col))
			if piece == null:
				cells.append(" .  ")
				continue
			var letter: String = "W" if piece.color == PLAYER_COLOR else "B"
			var cell: String = letter if piece.affixed_stamp != null else letter.to_lower()
			if piece.affixed_stamp != null:
				cell += piece.affixed_stamp.stamp_name.substr(0, 2) + str(piece.turns_remaining)
			else:
				cell += "   "
			if piece.has_crown:
				cell = "*" + cell.substr(1)
			if piece.is_respawn_locked():
				cell = "~" + cell.substr(1)
			cells.append(cell.substr(0, 4))
		lines.append("%d %s" % [row, " ".join(cells)])
	lines.append("  crown points: her %d, his %d; page %d" % [int(state.crown_points.get(PLAYER_ID, 0)), int(state.crown_points.get(GRANDPA_ID, 0)), state.get_current_page_index(PLAYER_ID)])
	return "\n".join(lines)

func _describe(result: Dictionary) -> String:
	var text: String = "%s seed %d: %s in %d turns, %d put back, %d punished; tasks %s" % [
		result["style"], result["seed"], "WON" if result["won"] else "NOT WON", result["turns"],
		result["retries"], result["punishes"], ",".join(result["tasks"]),
	]
	if !str(result["stuck"]).is_empty():
		text += "\n  STUCK: " + str(result["stuck"])
	return text

func _spread(values: Array[int]) -> String:
	var counts: Dictionary = {}
	for value: int in values:
		counts[value] = int(counts.get(value, 0)) + 1
	var keys: Array = counts.keys()
	keys.sort()
	var parts: Array[String] = []
	for key in keys:
		parts.append("%d:%d" % [key, counts[key]])
	return " ".join(parts)

func _print_summary(results: Array[Dictionary], elapsed_ms: int) -> void:
	print("--- Tutorial check: %d games in %.1f s" % [results.size(), elapsed_ms / 1000.0])
	for style: String in STYLES:
		var games: Array[Dictionary] = results.filter(func(r: Dictionary) -> bool: return r["style"] == style)
		if games.is_empty():
			continue
		var won: int = 0
		var turns: Array[int] = []
		var retries: int = 0
		var punishes: int = 0
		var crowned: int = 0
		var defended: int = 0
		var capture_turns: Array[int] = []
		var ability_turns: Array[int] = []
		for game: Dictionary in games:
			if bool(game["won"]):
				won += 1
				turns.append(int(game["turns"]))
			retries += int(game["retries"])
			punishes += int(game["punishes"])
			crowned += 1 if bool(game["grandpa_crowned"]) else 0
			defended += 1 if bool(game["defended"]) else 0
			capture_turns.append(int(game.get("capture_turn", 0)))
			ability_turns.append(int(game.get("ability_turn", 0)))
		turns.sort()
		capture_turns.sort()
		ability_turns.sort()
		var turn_text: String = "-" if turns.is_empty() else "%d..%d (median %d)" % [turns[0], turns[turns.size() - 1], turns[turns.size() / 2]]
		print("%-8s won %d/%d, turns %s, put back %.1f/game, punished %.1f/game, Grandpa crowned %d, defended %d" % [
			style, won, games.size(), turn_text, float(retries) / games.size(), float(punishes) / games.size(), crowned, defended,
		])
		print("         first capture on turn %s; ability on turn %s (0 = never)" % [_spread(capture_turns), _spread(ability_turns)])
