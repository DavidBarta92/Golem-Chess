extends Node

## The tutorial: one whole game against Grandpa, from the first stamp to the
## girl's crowned golem on his throne. See Docs/Tutorial/TUTORIAL.md.
##
## The rules are the match's own, played on a host of the board's own
## (TutorialMatchAdapter.start_local_host) with nothing held back: the player
## may do anything the rules allow. What a turn is for, whether it did it, and
## how Grandpa plays are TutorialDirector's (Scripts/Tutorial); this script
## only carries it out on the board:
##
##   her turn       a snapshot of the game, the director's task line, marks
##                  for hints; whatever she does is noted (record)
##   turn over      the director judges it: accepted, Grandpa plays; put back
##                  (retry), Grandpa says why and the board goes back to the
##                  snapshot; punished, Grandpa takes the golem left in his
##                  reach first, then the board goes back
##   a refusal      the rules said no (MatchBoard.player_action_refused):
##                  Grandpa says why, the task line comes back after a while
##   Grandpa's turn the director's plan, stamp by stamp, then his move
##
## Within her turn he reacts at once: to the page turned to the stamp he asked
## for, to that stamp going on, to the crown (_on_stamp_affixed and the like).
##
## Lines carry the game's own words underlined (DialoguePanel.enable_glossary);
## while the cursor is on one, what it means glows (HintGlow, the same light as
## the turn reminder's).

const DIRECTOR_SCRIPT = preload("res://Scripts/Tutorial/TutorialDirector.gd")
const PIECE_HINT_GLOW_SCRIPT = preload("res://Scripts/MatchView/PieceHintGlow.gd")

const PLAYER_COLOR: int = 1
const OPPONENT_COLOR: int = -1
const NO_POS: Vector2 = Vector2(-1, -1)
## Grandpa teaches the tutorial. He is the first boss, so his name comes from
## that boss's definition and matches what the player meets later. The
## tutorial shows no faces, only names and words.
const GRANDPA_SPEAKER: String = "grandpa"
const GRANDPA_BOSS: BossDefinition = preload("res://Story/Bosses/boss_01.tres")

enum Phase { INTRO, PLAYER, PUTTING_BACK, GRANDPA, DONE }

## Above the board's tiles - a throne's tile and its transition covers reach
## 8 - level with the grid lines, and below the pieces (10). The board's print
## pass (z 222) prints it with the rest of the top face.
const GLOW_LAYER_Z: int = 9

## Where on a stamp (in its own 168.7 x 229 pixels) the parts a word can mean
## sit: the number, the ability icons top right, the sigillum. The marks are
## found one by one (StampPatternView.get_mark_rects).
const STAMP_NUMBER_RECT: Rect2 = Rect2(14.0, 6.0, 50.0, 58.0)
const STAMP_ABILITY_RECT: Rect2 = Rect2(104.0, 6.0, 54.0, 58.0)
const STAMP_SIGILLUM_RECT: Rect2 = Rect2(10.0, 22.0, 149.0, 146.0)

## How far a glow spreads, as a multiple of what it is on.
const WHOLE_SPREAD: Vector2 = Vector2(1.7, 1.7)
const SQUARE_SPREAD: Vector2 = Vector2(2.1, 2.3)
const STAMP_PART_SPREAD: Vector2 = Vector2(1.7, 1.7)
const METER_SPREAD: Vector2 = Vector2(1.5, 3.2)
## The sigillum lies over the stamp's picture, which has to stay visible.
const SIGILLUM_STRENGTH: float = 0.75
## A throne has its star to show through the light on its square.
const THRONE_STRENGTH: float = 0.7
## How often a word under the cursor looks again for what it means, while
## there is nothing of it on screen yet (the board still fading in).
const TERM_RECHECK_SECONDS: float = 0.3

@export var board_path: NodePath = NodePath("../MatchBoard")
@export var dialogue_panel_path: NodePath = NodePath("../CanvasLayer/DialoguePanel")
@export var intro_path: NodePath = NodePath("../TutorialIntro")
@export var outro_path: NodePath = NodePath("../TutorialOutro")
## How long the won game's result stays up before Grandpa's last word.
@export_range(0.0, 10.0, 0.1) var outro_delay_seconds: float = 2.5
@export var match_intro_path: NodePath = NodePath("../MatchIntroController")
## The player's codex: a long line is kept clear of its top edge.
@export var codex_path: NodePath = NodePath("../CanvasLayer/Codex")
## How far above the codex a long line's box has to stop - enough to clear
## it when it lifts under the mouse too.
@export var dialogue_codex_clearance: float = 24.0
## The highest a long line's box may be lifted to, so the name above the
## words stays on screen.
@export var dialogue_top_margin: float = 30.0

@export_group("Grandpa's turn")
## Before he does anything; longer when he has something to say first (as
## long as it takes to read it, at reading_chars_per_second).
@export_range(0.0, 5.0, 0.05) var opponent_think_seconds: float = 0.9
@export_range(0.0, 5.0, 0.05) var opponent_between_stamps_seconds: float = 0.5
@export_range(0.0, 5.0, 0.05) var opponent_end_turn_delay: float = 0.8
@export_range(5.0, 60.0, 1.0) var reading_chars_per_second: float = 22.0

@export_group("Putting back")
## How long Grandpa's word stays up before the board goes back.
@export_range(0.0, 5.0, 0.05) var put_back_delay_seconds: float = 1.6
## How long the reason for a refusal stays up before the task comes back.
@export_range(0.0, 20.0, 0.5) var refusal_line_seconds: float = 6.0

var board
var dialogue_panel
var match_intro: MatchIntroController
var intro: TutorialIntro
var director

var phase: Phase = Phase.INTRO
## Bumped whenever the turn moves on or is put back, so whatever was waiting
## (a timer, the board) knows when it is out of date.
var token: int = 0
## The game as her turn began, and as it stood after her last stamp or page
## turn in it: a turn goes back to the first, a crown to the second.
var turn_start: GameStateData
var last_step: GameStateData
## What she has done this turn: "affixes" [{"stamp_name", "pos"}], "crown",
## "move" {"from", "to"} (TutorialDirector.review_turn()).
var record: Dictionary = {}
## The task line of the turn, to come back to after a refusal.
var task_line: String = ""
## Lines saved for the start of her next turn: what Grandpa's turn showed.
var pending_lines: Array[String] = []
var grandpa_start: GameStateData
var grandpa_plan: Dictionary = {}
## A punished turn: the line and marks to put the turn back with once his
## capture has been played.
var punish_review: Dictionary = {}

var hint_glows: Array[Node] = []
var term_glows: Array[Node] = []
## Bumped as the cursor comes onto a word or leaves it.
var term_token: int = 0
var step_glow: HintGlow

func _ready() -> void:
	# Grandpa's room, as in his own match. Settled here because the room is
	# dressed as the scene becomes ready, before the tutorial itself begins.
	GameConfig.set_match_room(int(GRANDPA_BOSS.room_variant), GRANDPA_BOSS.show_opponent_codex)
	call_deferred("begin_tutorial")

func begin_tutorial() -> void:
	board = get_node_or_null(board_path)
	dialogue_panel = get_node_or_null(dialogue_panel_path)
	if board == null or dialogue_panel == null:
		push_error("TutorialController could not find the board or dialogue panel.")
		return
	director = DIRECTOR_SCRIPT.new()

	adapter().set_mode_active(true)
	# The scene's own music plays on under the end, and a win's tune over it
	# does not go with it.
	board.plays_result_sound = false
	connect_board_signals()
	prepare_outro()
	dress_dialogue_panel()
	dialogue_panel.enable_glossary(_on_term_hover, Glossary.TUTORIAL_TERMS)
	match_intro = get_node_or_null(match_intro_path) as MatchIntroController
	intro = get_node_or_null(intro_path) as TutorialIntro

	# The player sits on white, as in a match against the computer: they act
	# on their own turns only, and Grandpa's turns are his - the director plays
	# them, on the same host and by the same rules.
	board.get_match_board_lifecycle_controller().set_turn(true)
	adapter().set_constraints(no_actions())
	# The crown meters come in with the board, where Grandpa says what the game
	# is won with (TutorialIntro).
	board.get_crown_controller().hold_back_meters(true)
	adapter().start_local_host(director.setup(), [OPPONENT_COLOR])
	if intro == null or match_intro == null:
		if match_intro != null:
			match_intro.begin()
		_on_intro_finished()
		return
	intro.codex_stamp_names = director.first_page()
	match_intro.hide_everything()
	intro.finished.connect(_on_intro_finished, CONNECT_ONE_SHOT)
	intro.play(get_speaker_name(GRANDPA_SPEAKER), board, match_intro, dialogue_panel)

func _on_intro_finished() -> void:
	board.get_crown_controller().hold_back_meters(false)
	start_player_turn()

## Once the game is won the result goes up as in any match, but the tutorial
## does not leave on its own: Grandpa asks if the player is ready for a real
## game, and the answer moves the story on.
func prepare_outro() -> void:
	var outro: TutorialOutro = get_node_or_null(outro_path) as TutorialOutro
	if outro == null:
		return
	board.hold_after_result = true
	board.game_finished.connect(_on_game_finished.bind(outro), CONNECT_ONE_SHOT)
	outro.answered.connect(_on_outro_answered, CONNECT_ONE_SHOT)

func _on_game_finished(_winner_color: int, outro: TutorialOutro) -> void:
	finish_tutorial()
	await get_tree().create_timer(outro_delay_seconds).timeout
	outro.play(get_speaker_name(GRANDPA_SPEAKER))

## The tutorial is done; the story goes on to whatever follows it.
func _on_outro_answered() -> void:
	StoryManager.finish_current_node()

## Names and words only: no face, and with nothing above the words they are
## centred on the middle of the screen - lifted only as far as a long line
## needs to stay off the codex.
func dress_dialogue_panel() -> void:
	dialogue_panel.set_portrait_enabled(false)
	dialogue_panel.centre_on_screen_middle(get_dialogue_bottom_limit, dialogue_top_margin)

## The top of the codex where it rests, less the clearance. Asked for afresh
## every time, because the codex rests lower or higher as the window changes.
func get_dialogue_bottom_limit() -> float:
	var codex = get_node_or_null(codex_path)
	if codex == null or !("rest_position" in codex):
		return INF
	return float(codex.rest_position.y) - dialogue_codex_clearance

## Nothing more to teach: a won game. Tutorial mode stays on, because it is a
## won game that completes the tutorial in the story (GameResultController
## hands that to StoryManager).
func finish_tutorial() -> void:
	phase = Phase.DONE
	token += 1
	if board != null:
		adapter().clear_constraints()
	clear_hints()
	clear_term_glows()
	# Nothing left to say; an empty box would only show its placeholder name.
	dialogue_panel.visible = false

func connect_board_signals() -> void:
	board.stamp_affixed.connect(_on_stamp_affixed)
	board.codex_page_turned.connect(_on_codex_page_turned)
	board.piece_moved.connect(_on_piece_moved)
	board.turn_ended.connect(_on_turn_ended)
	board.player_action_refused.connect(_on_player_action_refused)
	board.get_crown_controller().crown_placed.connect(_on_crown_placed)

# --- Her turn -------------------------------------------------------------------

## Her turn from its start: a snapshot to go back to, and the task. A turn
## started again after being put back keeps the line that said why
## (`retry_line`) and its marks instead of the task's.
func start_player_turn(retry_line: String = "", retry_squares: Array = []) -> void:
	if phase == Phase.DONE or host_state() == null or host_state().game_over:
		return
	phase = Phase.PLAYER
	token += 1
	clear_hints()
	turn_start = AIStateSimulator.clone_game_state(host_state())
	last_step = turn_start
	record = {"affixes": [], "crown": NO_POS, "move": {}}
	var brief: Dictionary = director.begin_player_turn(host_state())
	task_line = str(brief.get("line", ""))
	# Everything the rules allow.
	adapter().clear_constraints()

	var lines: Array[String] = []
	if !retry_line.is_empty():
		lines.append(retry_line)
	else:
		lines.append_array(pending_lines)
		if !task_line.is_empty():
			lines.append(task_line)
	pending_lines.clear()
	if !lines.is_empty():
		say(lines)
	show_hints(retry_squares if !retry_squares.is_empty() else brief.get("squares", []))
	if str(brief.get("task", "")) == DIRECTOR_SCRIPT.TASK_AFFIX and match_intro != null:
		match_intro.reveal_hud_nodes(["EndTurnTab"])
	glow_behind(str(brief.get("glow", "")))

func _on_stamp_affixed(piece_pos: Vector2, stamp_name: String, owner_color: int, _hand_index: int) -> void:
	if owner_color != PLAYER_COLOR or phase != Phase.PLAYER:
		return
	(record["affixes"] as Array).append({"stamp_name": stamp_name, "pos": piece_pos})
	last_step = AIStateSimulator.clone_game_state(host_state())
	react(director.react_to_affix(host_state(), record))

func _on_codex_page_turned(owner_color: int, _page_index: int) -> void:
	if owner_color != PLAYER_COLOR or phase != Phase.PLAYER:
		return
	last_step = AIStateSimulator.clone_game_state(host_state())
	react(director.react_to_page_turn(host_state()))

## What Grandpa says to a step of her turn, the moment it is made, and what is
## left to do - which from here on is the turn's task line. With "verdict"
## VERDICT_RETRY the turn cannot come to anything any more and goes back.
func react(reaction: Dictionary) -> void:
	if str(reaction.get("verdict", "")) == DIRECTOR_SCRIPT.VERDICT_RETRY:
		put_back(str(reaction.get("line", "")), reaction.get("squares", []), turn_start)
		return
	var lines: Array = reaction.get("lines", [])
	if lines.is_empty():
		return
	task_line = str(lines.back())
	say(lines)
	glow_behind(str(reaction.get("glow", "")))

func _on_piece_moved(from_pos: Vector2, to_pos: Vector2, owner_color: int) -> void:
	if owner_color == PLAYER_COLOR and phase == Phase.PLAYER:
		record["move"] = {"from": from_pos, "to": to_pos}

## A crown that cannot get to Grandpa's throne goes straight back; the rest of
## the turn stays as it was.
func _on_crown_placed(piece_pos: Vector2, owner_color: int) -> void:
	if owner_color != PLAYER_COLOR or phase != Phase.PLAYER:
		return
	var review: Dictionary = director.review_crown(host_state(), piece_pos)
	if str(review.get("verdict", "")) != DIRECTOR_SCRIPT.VERDICT_ACCEPT:
		put_back(str(review.get("line", "")), review.get("squares", []), last_step)
		return
	record["crown"] = piece_pos
	clear_hints()
	react(review)

func _on_turn_ended(ending_color: int, _next_color: int) -> void:
	if ending_color == PLAYER_COLOR and phase == Phase.PLAYER:
		_on_player_turn_over()
	elif ending_color == OPPONENT_COLOR and phase == Phase.GRANDPA:
		_on_grandpa_turn_over()
	elif ending_color == OPPONENT_COLOR and phase == Phase.PUTTING_BACK and !punish_review.is_empty():
		var review: Dictionary = punish_review
		punish_review = {}
		put_back(str(review.get("line", "")), review.get("squares", []), turn_start)

func _on_player_turn_over() -> void:
	clear_hints()
	clear_glow()
	if host_state().game_over:
		return
	var review: Dictionary = director.review_turn(turn_start, host_state(), record)
	match str(review.get("verdict", "")):
		DIRECTOR_SCRIPT.VERDICT_ACCEPT:
			var lines: Array[String] = []
			lines.assign(review.get("lines", []))
			start_grandpa_turn(lines)
		DIRECTOR_SCRIPT.VERDICT_PUNISH:
			punish(review)
		_:
			put_back(str(review.get("line", "")), review.get("squares", []), turn_start)

## Grandpa's word on what went wrong, then the board as it was in `snapshot`,
## and her turn again from there - the turn's own start, or the last step
## before a crown. `squares` get marked with the line.
func put_back(line: String, squares: Array, snapshot: GameStateData) -> void:
	phase = Phase.PUTTING_BACK
	token += 1
	var my_token: int = token
	adapter().set_constraints(no_actions())
	clear_glow()
	if !line.is_empty():
		say([line])
	show_hints(squares)
	await adapter().wait_for_board()
	await get_tree().create_timer(put_back_delay_seconds).timeout
	if my_token != token:
		return
	var restart_whole_turn: bool = snapshot == turn_start
	adapter().restore_snapshot(snapshot)
	await adapter().wait_for_board()
	if my_token != token:
		return
	if restart_whole_turn:
		start_player_turn(line, squares)
		return
	# Only the crown went back: the rest of the turn goes on.
	phase = Phase.PLAYER
	record["crown"] = NO_POS
	adapter().clear_constraints()

## A golem left where he can take it: he takes it, and once his turn is over
## the board goes back (_on_turn_ended).
func punish(review: Dictionary) -> void:
	phase = Phase.PUTTING_BACK
	token += 1
	var my_token: int = token
	adapter().set_constraints(no_actions())
	punish_review = review
	say([str(review.get("line", ""))])
	var capture: Dictionary = review.get("capture", {})
	show_hints([capture.get("to", NO_POS)])
	await adapter().wait_for_board()
	await get_tree().create_timer(opponent_think_seconds).timeout
	if my_token != token:
		return
	adapter().play_scripted_move(OPPONENT_COLOR, capture.get("from", NO_POS), capture.get("to", NO_POS))

## The rules said no; Grandpa says why, and the task comes back after a while.
func _on_player_action_refused(kind: String, context: Dictionary) -> void:
	if phase != Phase.PLAYER:
		return
	var attempt: Dictionary = context.duplicate()
	attempt["kind"] = kind
	var line: String = director.explain_refusal(host_state(), attempt)
	if line.is_empty():
		return
	say([line])
	var my_token: int = token
	await get_tree().create_timer(refusal_line_seconds).timeout
	if my_token == token and phase == Phase.PLAYER and dialogue_panel.full_text == tr(line) and !task_line.is_empty():
		say([task_line])

# --- Grandpa's turn ---------------------------------------------------------------

## His turn: what her turn showed is said first, then the director's plan is
## played a stamp at a time, and his move ends it (or he hands the turn back).
func start_grandpa_turn(lines: Array[String]) -> void:
	phase = Phase.GRANDPA
	token += 1
	var my_token: int = token
	adapter().set_constraints(no_actions())
	if !lines.is_empty():
		say(lines)
	await adapter().wait_for_board()
	if my_token != token or host_state().game_over:
		return
	grandpa_start = AIStateSimulator.clone_game_state(host_state())
	grandpa_plan = director.plan_grandpa_turn(host_state())
	await get_tree().create_timer(maxf(opponent_think_seconds, reading_seconds(lines))).timeout
	var moved: bool = false
	for action: Dictionary in grandpa_plan.get("actions", []):
		if my_token != token:
			return
		match str(action.get("type", "")):
			"turn_page":
				await adapter().play_scripted_page_turn(OPPONENT_COLOR)
			"affix_stamp":
				await adapter().play_scripted_affix(OPPONENT_COLOR, str(action["stamp_name"]), action["piece_pos"])
				await get_tree().create_timer(opponent_between_stamps_seconds).timeout
			"place_crown":
				await adapter().play_scripted_crown(OPPONENT_COLOR, action["piece_pos"])
				if !str(grandpa_plan.get("line", "")).is_empty():
					say([str(grandpa_plan["line"])])
					show_hints(grandpa_plan.get("squares", []))
				await get_tree().create_timer(maxf(opponent_between_stamps_seconds, reading_seconds([str(grandpa_plan.get("line", ""))]))).timeout
			"move_piece":
				adapter().play_scripted_move(OPPONENT_COLOR, action["from"], action["to"])
				moved = true
				break
	if moved or my_token != token:
		return
	await get_tree().create_timer(opponent_end_turn_delay).timeout
	if my_token == token:
		adapter().pass_scripted_turn(OPPONENT_COLOR)

func _on_grandpa_turn_over() -> void:
	clear_hints()
	pending_lines.clear()
	if !str(grandpa_plan.get("line", "")).is_empty():
		pending_lines.append(str(grandpa_plan["line"]))
	pending_lines.append_array(director.note_grandpa_turn(grandpa_start, host_state(), grandpa_plan))
	start_player_turn()

# --- Words and glows --------------------------------------------------------------

## Grandpa says `keys`, one paragraph each.
func say(keys: Array) -> void:
	var paragraphs: PackedStringArray = []
	for key in keys:
		if !str(key).is_empty():
			paragraphs.append(tr(str(key)))
	if paragraphs.is_empty():
		return
	dialogue_panel.visible = true
	dialogue_panel.show_line(get_speaker_name(GRANDPA_SPEAKER), "\n".join(paragraphs), null, false)

## How long `keys` need on screen: to be written out, and then to be read.
func reading_seconds(keys: Array) -> float:
	var characters: int = 0
	for key in keys:
		if !str(key).is_empty():
			characters += tr(str(key)).length()
	return float(characters) / maxf(1.0, reading_chars_per_second) + float(characters) / DialoguePanel.TYPEWRITER_CHARS_PER_SECOND

## Glows on the squares of the board that a line is about: behind the golem
## standing there, or on the bare square.
func show_hints(squares: Array) -> void:
	clear_hints()
	var state: GameStateData = host_state()
	for square_value in squares:
		var square: Vector2 = BoardConfig.value_to_vector2(square_value, NO_POS)
		var is_throne: bool = state != null and StampEffectResolver.is_any_throne(state, square)
		var glow: Node = glow_piece(square) if board.piece_objects.has(square) else glow_square(square, THRONE_STRENGTH if is_throne else 1.0)
		if glow != null:
			hint_glows.append(glow)

func clear_hints() -> void:
	for glow in hint_glows:
		if is_instance_valid(glow):
			glow.dismiss()
	hint_glows.clear()

func glow_square(board_pos: Vector2, strength: float = 1.0) -> Node:
	if board == null or !MoveRules.is_valid_position(board_pos):
		return null
	var polygon: PackedVector2Array = board.get_board_geometry().get_cell_polygon_local(board_pos)
	var cell := Rect2(polygon[0], Vector2.ZERO)
	for point: Vector2 in polygon:
		cell = cell.expand(point)
	var glow: HintGlow = HintGlow.attach(glow_layer(), cell.get_center(), cell.size * SQUARE_SPREAD, strength)
	glow.ignore_lights()
	return glow

## Behind the golem, as the turn reminder lights those that can move. One that
## is lit already stays as it is.
func glow_piece(board_pos: Vector2) -> Node:
	var holder: Sprite2D = board.get_piece_holder_at(board_pos)
	if holder == null or holder.texture == null or holder.has_node(PIECE_HINT_GLOW_SCRIPT.NODE_NAME):
		return null
	return PIECE_HINT_GLOW_SCRIPT.attach(holder, board.get_piece_visuals().get_footprint_metrics(holder.texture))

## The board's layer for glows on squares: over the tiles - the thrones are
## tiles of their own, drawn over the board's markers - and under the pieces.
func glow_layer() -> Node2D:
	var layer := board.get_node_or_null("MeaningGlows") as Node2D
	if layer == null:
		layer = Node2D.new()
		layer.name = "MeaningGlows"
		layer.z_index = GLOW_LAYER_Z
		board.add_child(layer)
	return layer

## The cursor came onto an underlined word, or left it: everything the word
## means glows meanwhile.
func _on_term_hover(term: String, hovered: bool) -> void:
	clear_term_glows()
	term_token += 1
	var my_token: int = term_token
	while hovered and my_token == term_token and term_glows.is_empty() and is_inside_tree():
		for target: Dictionary in term_targets(term):
			var glow: Node = glow_target(target)
			if glow != null:
				term_glows.append(glow)
		await get_tree().create_timer(TERM_RECHECK_SECONDS).timeout

func clear_term_glows() -> void:
	for glow in term_glows:
		if is_instance_valid(glow):
			glow.dismiss()
	term_glows.clear()

func glow_target(target: Dictionary) -> Node:
	if target.has("square"):
		return glow_square(target["square"], float(target.get("strength", 1.0)))
	if target.has("piece"):
		return glow_piece(target["piece"])
	var node: CanvasItem = target["node"]
	if node == null or !is_instance_valid(node):
		return null
	var rect: Rect2 = target["rect"]
	var spread: Vector2 = target.get("spread", WHOLE_SPREAD)
	var strength: float = target.get("strength", 1.0)
	if target.get("under", false):
		# The layer itself may be hidden (a picture with its own sigillum).
		return HintGlow.attach_under(node, rect.get_center(), rect.size * spread, strength)
	if !node.is_visible_in_tree():
		return null
	var glow: HintGlow = HintGlow.attach(node, rect.get_center(), rect.size * spread, strength)
	if node is Node2D:
		glow.ignore_lights()
	return glow

## What a word of the glossary points at on screen: a square of the board
## ({"square"}), a golem on it ({"piece"}), or something drawn:
##   "node", "rect"      behind this much of the node, in its own pixels
##   "under": true       right under the node instead, "rect" in its parent's
##                       pixels: a layer of a stamp, over the paper
##   "spread", "strength"  as HintGlow.attach has them, if not the usual
## Asked when the cursor comes onto the word, so it holds what is there now.
## A word said of one player (Glossary.OWN_PREFIX, "your throne") points at that
## player's only.
func term_targets(owned_term: String) -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	var term: String = Glossary.get_base_term(owned_term)
	var owners: Array = [PLAYER_COLOR, OPPONENT_COLOR]
	if owned_term.begins_with(Glossary.OWN_PREFIX):
		owners = [PLAYER_COLOR]
	elif owned_term.begins_with(Glossary.OPPONENT_PREFIX):
		owners = [OPPONENT_COLOR]
	if intro != null and is_instance_valid(intro):
		targets = intro.get_term_targets(term)
		if !targets.is_empty():
			return targets
	var state: GameStateData = host_state()
	match term:
		"throne":
			if state != null:
				for color: int in owners:
					targets.append({"square": StampEffectResolver.get_throne_for_player(state, BoardConfig.get_player_id_for_color(color)), "strength": THRONE_STRENGTH})
		"base_line":
			for color: int in owners:
				var row: int = BoardConfig.get_home_row_for_player_id(BoardConfig.get_player_id_for_color(color))
				for col in range(BoardConfig.BOARD_SIZE):
					targets.append({"square": Vector2(row, col)})
		"crown":
			# One crown is meant at a time. Said plainly it is hers: her golem's,
			# else his, and with nobody crowned the one her meter is making.
			for color: int in owners:
				if targets.is_empty():
					_add_golems(targets, state, color, func(piece: Piece) -> bool: return piece.has_crown)
			if targets.is_empty():
				_add_crown_meter(targets, owners[0], true)
		"crown_point":
			for color: int in owners:
				_add_crown_meter(targets, color)
		"codex", "affix":
			var codex := get_node_or_null(codex_path) as Control
			if codex != null:
				targets.append({"node": codex, "rect": Rect2(Vector2.ZERO, codex.size)})
		"stamped_golem":
			for color: int in owners:
				_add_golems(targets, state, color, func(piece: Piece) -> bool: return piece.affixed_stamp != null)
		"moves", "expire":
			for stamp_visual: StampVisual in codex_stamps():
				_add_stamp_part(targets, stamp_visual.duration_label, STAMP_NUMBER_RECT)
		"marked_squares", "marks":
			_add_marks(targets, [])
		"mark_move":
			_add_marks(targets, [StampEffect.MOVEMENT_MOVE_ONLY])
		"mark_capture":
			_add_marks(targets, [StampEffect.MOVEMENT_CAPTURE_ONLY])
		"mark_both":
			_add_marks(targets, [StampEffect.MOVEMENT_MOVE_AND_CAPTURE])
		"ability":
			for stamp_visual: StampVisual in codex_stamps():
				if stamp_visual.stamp.effect_type != StampEffect.TYPE_NONE:
					_add_stamp_part(targets, stamp_visual.effect_art, STAMP_ABILITY_RECT)
		"sigillum":
			for stamp_visual: StampVisual in codex_stamps():
				_add_sigillum(targets, stamp_visual)
		"returner":
			for stamp_visual: StampVisual in codex_stamps():
				if MoveRules.is_returner_stamp(stamp_visual.stamp):
					_add_sigillum(targets, stamp_visual)
	return targets

## The golems of one player that `is_meant` holds for.
func _add_golems(targets: Array[Dictionary], state: GameStateData, color: int, is_meant: Callable) -> void:
	if state == null:
		return
	for pos in state.pieces:
		var piece: Piece = state.pieces[pos]
		if piece.color == color and is_meant.call(piece):
			targets.append({"piece": pos})

## `rect` of a stamp, lit from behind `layer`, the part of it that is meant.
func _add_stamp_part(targets: Array[Dictionary], layer: CanvasItem, rect: Rect2) -> void:
	targets.append({"node": layer, "rect": rect, "under": true, "spread": STAMP_PART_SPREAD})

func _add_sigillum(targets: Array[Dictionary], stamp_visual: StampVisual) -> void:
	targets.append({"node": stamp_visual.type_frame, "rect": STAMP_SIGILLUM_RECT, "under": true, "spread": Vector2.ONE * 1.4, "strength": SIGILLUM_STRENGTH})

## Every mark of these kinds (StampEffect.MOVEMENT_*; none named: all) on the
## stamps she can see, each with its own light. When the open page has none of
## the kind, her golems whose stamp does: a right click shows it on the board.
func _add_marks(targets: Array[Dictionary], movement_types: Array) -> void:
	for stamp_visual: StampVisual in codex_stamps():
		var pattern: StampPatternView = stamp_visual.pattern_view
		for cell: Rect2 in pattern.get_mark_rects(movement_types):
			_add_stamp_part(targets, pattern, pattern.get_transform() * cell)
	var state: GameStateData = host_state()
	if !targets.is_empty() or state == null:
		return
	for pos in state.pieces:
		var piece: Piece = state.pieces[pos]
		if piece.color != PLAYER_COLOR or piece.affixed_stamp == null:
			continue
		for option: Dictionary in piece.affixed_stamp.get_movement_options():
			if movement_types.is_empty() or movement_types.has(int(option.get("movement_type", StampEffect.MOVEMENT_NONE))):
				targets.append({"piece": pos})
				break

## A player's crown meter on the board's rim, or only the crown's own place at
## its end: under the pits and the points in them, on the wood.
func _add_crown_meter(targets: Array[Dictionary], owner_color: int, crown_only: bool = false) -> void:
	var rim: Node2D = board.get_crown_controller().rims.get(owner_color)
	if rim == null or !rim.visible:
		return
	var on_screen: Rect2 = rim.get_groove_screen_rect() if crown_only else rim.get_row_screen_rect()
	targets.append({
		"node": rim,
		"rect": rim.get_global_transform_with_canvas().affine_inverse() * on_screen,
		"spread": Vector2.ONE * METER_SPREAD.y if crown_only else METER_SPREAD,
	})

## The stamps the player can see in their codex: the intro's own page while
## the intro still holds it, the match's after.
func codex_stamps() -> Array[StampVisual]:
	var stamps: Array[StampVisual] = []
	if intro != null and is_instance_valid(intro):
		stamps = intro.get_codex_stamps()
		if !stamps.is_empty():
			return stamps
	for stamp_visual in board.get_stamp_hand_state_controller().get_stamp_visuals(PLAYER_COLOR):
		if stamp_visual != null and is_instance_valid(stamp_visual) and stamp_visual.is_visible_in_tree() and stamp_visual.stamp != null:
			stamps.append(stamp_visual)
	return stamps

func hud_node(node_name: String) -> Control:
	if match_intro == null:
		return null
	return match_intro.get_hud_node(node_name) as Control

## A soft glow behind the named part of the interface, until the turn is over.
func glow_behind(node_name: String) -> void:
	clear_glow()
	if node_name.is_empty():
		return
	var target := hud_node(node_name)
	if node_name == "TurnPageTab":
		target = board.get_match_codex_controller().turn_page_button
	if target == null:
		return
	var lit_rect := Rect2(Vector2.ZERO, target.size)
	if target is MatchTabButton:
		# A tab only shows its top above the screen's edge; the glow goes there.
		lit_rect.size.y = target.raised_height
	elif target.has_method("get_crown_rect"):
		# On a crown meter the eye belongs on the crown, at the end of its row.
		lit_rect = target.get_crown_rect()
	step_glow = HintGlow.attach(target, lit_rect.get_center(), lit_rect.size * Vector2(2.2, 3.0))

func clear_glow() -> void:
	if step_glow != null and is_instance_valid(step_glow):
		step_glow.dismiss()
	step_glow = null

# --- Odds and ends ----------------------------------------------------------------

func adapter():
	return board.get_tutorial_match_adapter()

func host_state() -> GameStateData:
	var host = GameController.current_game_host
	return host.game_state if host != null else null

func no_actions() -> Dictionary:
	return {
		"allowed_actions": [],
		"allow_auto_end_turn": false,
	}

func get_speaker_name(speaker: String) -> String:
	if speaker == GRANDPA_SPEAKER:
		return GRANDPA_BOSS.get_localized_display_name()
	return tr(speaker)
