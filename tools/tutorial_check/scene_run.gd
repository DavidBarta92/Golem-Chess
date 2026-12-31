extends SceneTree

## Plays the real tutorial scene through, windowed (a stamp's burn never ends
## headless), with a simulated player choosing as the headless check's
## "sensible" style does - after a few planned mistakes: a turn that misses
## the capture (put back), a refused click on a bare golem, a golem left in
## Grandpa's reach (punished), and the cursor on underlined words. Also checks
## that he reacts at once to the page turned to the War Drummer, to the War
## Drummer going on and to the crown, and that no win tune plays at the end. Saves screenshots, prints what happened, and quits once the game is won, before
## the outro (whose answer would move the story on).
##
##   Godot --path . --script res://tools/tutorial_check/scene_run.gd -- --out=<dir> --seed=7
##
## Run it with APPDATA pointed at a scratch folder: the tutorial is a story
## node of the save.

## Loaded at run time: the runner reads autoloads (StampLibrary, ...), which a
## --script's own compile cannot see yet.
const RUNNER_PATH: String = "res://tools/tutorial_check/runner.gd"
const PLAYER_ID: int = 0
const TIMEOUT_MS: int = 240000
## The waits and animations, sped up.
const SPEED: float = 2.5

var out_dir: String = ""
var run_seed: int = 7
var style: String = "sensible"
var scene: Node
var board
var controller
var runner
var simulator: Script
var shots: int = 0
var started_ms: int = 0
var log_lines: PackedStringArray = []
var checks: Dictionary = {"retry": false, "restore_ok": false, "punish": false, "refusal": false, "hover_glows": 0, "wrong_glows": [], "won": false, "late_reactions": [], "win_tunes": []}

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out_dir = argument.trim_prefix("--out=")
		elif argument.begins_with("--seed="):
			run_seed = int(argument.trim_prefix("--seed="))
		elif argument.begins_with("--style="):
			style = argument.trim_prefix("--style=")
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	started_ms = Time.get_ticks_msec()
	_load_translations()
	var runner_script: Script = load(RUNNER_PATH)
	if runner_script == null or !runner_script.can_instantiate():
		print("[scene_run] cannot load the runner")
		quit(1)
		return
	runner = runner_script.new()
	simulator = load("res://Scripts/AIStateSimulator.gd")
	seed(run_seed)
	Engine.time_scale = SPEED
	scene = (load("res://Scenes/Tutorial.tscn") as PackedScene).instantiate()
	var intro: Node = scene.get_node_or_null("TutorialIntro")
	if intro != null:
		scene.remove_child(intro)
		intro.free()
	root.add_child(scene)
	current_scene = scene
	board = scene.get_node("MatchBoard")
	process_frame.connect(_listen_for_win_tune)
	controller = scene.get_node("TutorialController")
	await _wait_for_her_turn()
	scene.get_node("MatchIntroController")._let_pieces_through()
	await _seconds(2.0)
	await _shot("turn1_start")
	await _play()
	_report()

## The tutorial's end is silent: neither the win's lead-in nor its tune.
func _listen_for_win_tune() -> void:
	for player: AudioStreamPlayer in root.get_node("SFXManager")._players:
		if !player.playing or player.stream == null:
			continue
		var tune: String = player.stream.resource_path.get_file()
		if tune.contains("match_won") and !(checks["win_tunes"] as Array).has(tune):
			(checks["win_tunes"] as Array).append(tune)

func _play() -> void:
	var tried_wrong_capture: bool = false
	var tried_refusal: bool = false
	var tried_punish: bool = false
	var tried_hover: bool = false
	var tried_marks: bool = false
	var tried_defend: bool = false
	while Time.get_ticks_msec() - started_ms < TIMEOUT_MS:
		var state = _state()
		if state.game_over:
			checks["won"] = state.winner_player == PLAYER_ID
			_note("game over, winner %d (%s)" % [state.winner_player, state.win_condition])
			await _seconds(1.5)
			await _shot("game_over")
			return
		await _wait_for_her_turn()
		state = _state()
		if state.game_over:
			continue
		var director = controller.director
		var task: String = director.current_task
		var turn_number: int = int(state.completed_turn_counts.get(PLAYER_ID, 0)) + 1
		_note("turn %d task %s, line %s" % [turn_number, task, controller.task_line])
		var start = simulator.clone_game_state(state)

		if !tried_hover and turn_number >= 2:
			tried_hover = true
			await _hover_term("throne", "hover_throne", 2)
			await _hover_term("own_throne", "hover_own_throne", 1)
			await _hover_term("opponent_throne", "hover_opponent_throne", 1)
			await _hover_term("own_crown_point", "hover_own_crown_point", 1)
			await _hover_term("opponent_base_line", "hover_opponent_base_line", 7)
			await _hover_term("own_stamped_golem", "hover_own_stamped", _stamped_count(state))
		if !tried_defend and task == "defend":
			tried_defend = true
			await _hover_term("opponent_crown", "hover_opponent_crown", 1)
			await _hover_term("own_throne", "defend_own_throne", 1)
		if !tried_marks and controller.task_line == "TUT_TASK_CAPTURE":
			tried_marks = true
			await _seconds(4.0)
			await _shot("capture_line")
			for term: String in ["mark_move", "mark_capture", "mark_both"]:
				await _hover_term(term, "hover_" + term)
		if !tried_refusal and turn_number >= 2:
			var bare: Vector2 = _bare_golem(state)
			if bare != Vector2(-1, -1):
				tried_refusal = true
				board.get_match_input_controller().select_piece_for_action(bare)
				await _seconds(1.2)
				checks["refusal"] = str(controller.dialogue_panel.full_text) == tr("TUT_REFUSE_BARE")
				_note("refusal line: %s" % controller.dialogue_panel.full_text)
				await _shot("refusal")
				board.get_match_input_controller().clear_piece_selection()

		var plan: Dictionary = {}
		if task == "capture" and !tried_wrong_capture:
			plan = _plan_with_verdict(start, director, "retry")
			tried_wrong_capture = !plan.is_empty()
		elif bool(director.lessons["danger"]) and !tried_punish:
			plan = _plan_with_verdict(start, director, "punish")
			tried_punish = !plan.is_empty()
		if plan.is_empty():
			plan = runner.choose_plan(style, start, director)
		if plan.is_empty():
			_note("STUCK: no plan for task %s" % task)
			return
		_note("  plays %s" % runner._plan_text(plan))
		await _play_plan(plan)
		await _seconds(0.3)
		var phase: int = controller.phase
		if phase == controller.Phase.PUTTING_BACK:
			var punished: bool = !controller.punish_review.is_empty()
			checks["punish" if punished else "retry"] = true
			_note("  %s: %s" % ["punished" if punished else "put back", controller.dialogue_panel.full_text])
			await _seconds(0.6)
			await _shot("punish" if punished else "put_back")
			await _wait_for_her_turn()
			var same: bool = runner._board_text(_state()) == runner._board_text(start)
			checks["restore_ok"] = same
			_note("  board after putting back is the turn's start: %s" % same)
			if !same:
				_note(runner._board_text(_state()))
				_note(runner._board_text(start))
	_note("TIMEOUT")

## A legal turn the director answers with `verdict`, or {}.
func _plan_with_verdict(start, director, verdict: String) -> Dictionary:
	var plans: Array[Dictionary] = runner.candidate_player_plans(start)
	for plan: Dictionary in plans:
		var end = simulator.apply_turn_plan(start, PLAYER_ID, plan)
		if str(director.judge_turn(start, end, runner._record_of(plan))["verdict"]) == verdict:
			return plan
	return {}

func _play_plan(plan: Dictionary) -> void:
	var moved: bool = false
	for action: Dictionary in plan.get("actions", []):
		match str(action["type"]):
			"turn_page":
				board.get_match_codex_controller().on_turn_page_pressed()
			"affix_stamp":
				var visual = _find_visual(str(action["stamp_name"]))
				if visual == null:
					_note("  no stamp visual for %s" % action["stamp_name"])
					continue
				board.get_local_stamp_action_controller().affix_stamp_visual_to_piece(visual, action["piece_pos"])
			"place_crown":
				root.get_node("GameController").send_action({"type": "place_crown", "player_id": PLAYER_ID, "piece_pos": action["piece_pos"]})
				board.get_crown_controller().crown_placed.emit(action["piece_pos"], 1)
			"move_piece":
				board.get_match_input_controller().send_move_action(action["from"], action["to"])
				moved = true
		await _idle()
		if controller.phase != controller.Phase.PLAYER or _state().current_turn_player != PLAYER_ID:
			return
		await _check_reaction(action)
	if !moved and _state().current_turn_player == PLAYER_ID:
		board.get_turn_flow_controller().request_end_turn(false)
		await _idle()

## Grandpa's word on a step that has just been made, which has to be up now,
## while her turn is still on.
func _check_reaction(action: Dictionary) -> void:
	var expected: String = ""
	match str(action["type"]):
		"turn_page":
			if controller.director.current_task == "ability":
				expected = "TUT_TASK_ABILITY"
		"affix_stamp":
			if str(action["stamp_name"]) == "War Drummer" and !bool(controller.director.lessons["ability"]):
				expected = "TUT_EVENT_ABILITY" if controller.director.current_task == "ability" else "TUT_EVENT_ABILITY_UNASKED"
			if action["piece_pos"] == controller.record.get("crown", Vector2(-1, -1)):
				expected = "TUT_CROWN_READY"
		"place_crown":
			var crowned = _state().get_piece(action["piece_pos"])
			expected = "TUT_CROWN_READY" if crowned.affixed_stamp != null else "TUT_CROWN_NEEDS_STAMP"
	if expected.is_empty():
		return
	var said: String = str(controller.dialogue_panel.full_text)
	_note("  at once: %s" % said.replace("\n", " / "))
	if !said.contains(tr(expected)):
		(checks["late_reactions"] as Array).append(expected)
	await _seconds(3.0)
	await _shot("reaction_" + expected.to_lower())

func _stamped_count(state) -> int:
	return state.pieces.values().filter(func(piece) -> bool: return piece.color == 1 and piece.affixed_stamp != null).size()

## `expected` is how many things have to light up, where that is known.
func _hover_term(term: String, shot_name: String, expected: int = -1) -> void:
	var panel = controller.dialogue_panel
	panel._on_term_hover_started(term)
	await _seconds(0.5)
	checks["hover_glows"] = int(checks["hover_glows"]) + controller.term_glows.size()
	_note("hover %s: %d glows" % [term, controller.term_glows.size()])
	if expected >= 0 and controller.term_glows.size() != expected:
		(checks["wrong_glows"] as Array).append("%s: %d, not %d" % [term, controller.term_glows.size(), expected])
	await _shot(shot_name)
	panel._end_term_hover()
	await _seconds(0.3)

func _find_visual(stamp_name: String) -> Variant:
	for visual in board.white_stamp_visuals:
		if visual != null and is_instance_valid(visual) and visual.stamp != null and visual.stamp.stamp_name == stamp_name:
			return visual
	return null

func _bare_golem(state) -> Vector2:
	for pos in state.pieces:
		var piece = state.pieces[pos]
		if piece.color == 1 and piece.affixed_stamp == null and !piece.is_respawn_locked():
			return pos
	return Vector2(-1, -1)

func _wait_for_her_turn() -> void:
	while Time.get_ticks_msec() - started_ms < TIMEOUT_MS:
		var state = _state()
		if state != null and state.game_over:
			return
		if controller.phase == controller.Phase.PLAYER and state != null and state.current_turn_player == PLAYER_ID:
			await _idle()
			if controller.phase == controller.Phase.PLAYER:
				return
		await process_frame

func _idle() -> void:
	var quiet: int = 0
	while quiet < 4 and Time.get_ticks_msec() - started_ms < TIMEOUT_MS:
		await process_frame
		quiet = quiet + 1 if !board.get_turn_flow_controller().has_pending_visual_processes() else 0
	await _seconds(0.25)

func _state() -> Variant:
	var host = root.get_node("GameController").current_game_host
	return host.game_state if host != null else null

func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout

func _shot(shot_name: String) -> void:
	if out_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	shots += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out_dir, shots, shot_name])

func _note(text: String) -> void:
	print("[scene_run] ", text)
	log_lines.append(text)

func _report() -> void:
	_note("checks: %s" % str(checks))
	var passed: bool = bool(checks["won"]) and bool(checks["restore_ok"]) and bool(checks["refusal"]) and int(checks["hover_glows"]) > 0 and (checks["late_reactions"] as Array).is_empty() and (checks["wrong_glows"] as Array).is_empty() and (checks["win_tunes"] as Array).is_empty()
	_note("RESULT %s in %.0f s" % ["PASS" if passed else "FAIL", (Time.get_ticks_msec() - started_ms) / 1000.0])
	quit(0 if passed else 1)

## The csv as it is now, in place of the compiled translations, which only the
## editor's import brings up to date.
func _load_translations() -> void:
	var csv := FileAccess.open("res://Localization/translations.csv", FileAccess.READ)
	var header: PackedStringArray = csv.get_csv_line()
	var translations: Array[Translation] = []
	for column in range(1, header.size()):
		var translation := Translation.new()
		translation.locale = header[column]
		translations.append(translation)
	while !csv.eof_reached():
		var row: PackedStringArray = csv.get_csv_line()
		for column in range(1, mini(row.size(), header.size())):
			translations[column - 1].add_message(row[0], row[column])
	TranslationServer.clear()
	for translation in translations:
		TranslationServer.add_translation(translation)
	TranslationServer.set_locale("hu")
