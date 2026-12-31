extends SceneTree

## Plays the tutorial's intro in the real scene, windowed, pressing Continue as
## it comes up, with the cursor on the words its lines underline, and then the
## first turn's line. Saves screenshots and prints what glowed for each word;
## the last line says PASS when every word of EXPECTED lit something and the
## inviting word stopped glowing once the cursor had been on it.
##
##   Godot --path . --script res://tools/tutorial_check/intro_run.gd -- --out=<dir> --locale=hu
##
## Run it with APPDATA pointed at a scratch folder: the tutorial is a story
## node of the save. The mouse over the window would hover things of its own.

const TIMEOUT_MS: int = 75000
## The intro's own waiting, sped up.
const SPEED: float = 2.5
## The words tried at each beat (TutorialIntro.Beat), and the least number of
## glows each has to light.
const EXPECTED: Dictionary = {
	1: {"sigillum": 1},
	2: {"returner": 1},
	3: {"marks": 3, "moves": 3, "mark_move": 0, "mark_capture": 0, "mark_both": 0},
	4: {"codex": 1},
	5: {"own_crown_point": 1, "crown": 1, "throne": 2},
}

var out_dir: String = ""
var locale: String = "hu"
var scene: Node
var controller
var intro
var panel
var shots: int = 0
var started_ms: int = 0
var failures: PackedStringArray = []

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out_dir = argument.trim_prefix("--out=")
		elif argument.begins_with("--locale="):
			locale = argument.trim_prefix("--locale=")
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	started_ms = Time.get_ticks_msec()
	_load_translations()
	Engine.time_scale = SPEED
	scene = (load("res://Scenes/Tutorial.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	controller = scene.get_node("TutorialController")
	intro = scene.get_node("TutorialIntro")
	panel = scene.get_node("CanvasLayer/DialoguePanel")
	for beat: int in range(6):
		await _wait_for_continue()
		# The invitation has faded in by now.
		await _seconds(0.6)
		await _shot("beat%d" % beat)
		if beat == 1 and panel._invite_alpha <= 0.0:
			failures.append("the word does not glow")
		for term: String in EXPECTED.get(beat, {}):
			panel._on_term_hover_started(term)
			await _seconds(0.55)
			var lit: int = controller.term_glows.size()
			print("[intro_run] beat %d %s: %d glows" % [beat, term, lit])
			if lit < int(EXPECTED[beat][term]):
				failures.append("%s lights %d in beat %d" % [term, lit, beat])
			await _shot("beat%d_%s" % [beat, term])
			panel._end_term_hover()
			await _seconds(0.45)
		if beat == 1 and panel.is_inviting():
			failures.append("the word still glows")
		panel._on_continue_pressed()
	while controller.phase != controller.Phase.PLAYER and !_timed_out():
		await process_frame
	await _seconds(4.0)
	await _shot("first_turn")
	if _timed_out():
		failures.append("timed out")
	print("[intro_run] RESULT %s in %.0f s %s" % ["PASS" if failures.is_empty() else "FAIL", (Time.get_ticks_msec() - started_ms) / 1000.0, str(failures)])
	quit(0 if failures.is_empty() else 1)

func _wait_for_continue() -> void:
	while !_timed_out():
		if panel.full_text.is_empty() or panel.is_typing or panel.waiting_for_line_before_typing or !panel.line_allows_continue:
			await process_frame
			continue
		return

func _timed_out() -> bool:
	return Time.get_ticks_msec() - started_ms > TIMEOUT_MS

func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout

func _shot(shot_name: String) -> void:
	if out_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	shots += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out_dir, shots, shot_name])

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
	TranslationServer.set_locale(locale)
