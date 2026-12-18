extends Node

## Tools for showing the game at an event stand. Debug builds only, like the
## main menu's developer window. SaveIO makes it (SaveIO.fresh_start).
##
## Ctrl+Shift+N asks for a fresh start on any screen: the game from the very
## beginning, on an empty save, for a new player. The intro's comics and the
## tutorial come before the main menu, so the developer window cannot be
## reached there. The developer window's New player section asks for it too.
##
## The save files move into user://new_player_backups/<time>/, so a run can be
## put back by hand. Settings (language, sound, the player's name) stay. The
## game then starts again by itself. Run from the editor, it only closes and
## Play starts it again: the editor's embedded game view would not show a
## process it did not start.
##
## The question also asks where the new run starts (the very beginning, the
## tutorial, Boss 1 or the menu after Boss 2) and whether the story lock is
## lifted for it. The answer is remembered for the next fresh start
## (OPTIONS_PATH), and handed to the new run in PENDING_PATH: SaveIO reads that
## before any store has loaded, and the main menu applies it (apply_pending)
## before it decides what to show.
##
## Ctrl+Shift+M, on any screen, moves the story to a node picked from a list
## (after Boss 2 at first, then the last one picked) and opens the main menu:
## a run started from the beginning can skip to the menu that way. A match on
## screen is left as its own Leave would leave it.
##
## unlock_every_stamp gives every print in the album two free copies, enough
## for any codex; the developer window's New player section has the button.

const BACKUP_DIR: String = "user://new_player_backups"
## Every save file a player's run writes. settings.cfg and settings.json are
## settings, not the run.
const SAVE_FILES: Array[String] = [
	"story_progress.json",
	"player_progress.json",
	"player_collection.json",
	"decks.json",
	"quests.json",
	"bourse.json",
	"puzzles.json",
]
## The last answers to the questions, kept across fresh starts.
const OPTIONS_PATH: String = "user://fresh_start_options.json"
## What the new run is to do, from the fresh start that made it.
const PENDING_PATH: String = "user://fresh_start_pending.json"
const KEY_START_NODE: String = "start_node_id"
const KEY_LIFT_LOCK: String = "lift_lock"
const KEY_JUMP_NODE: String = "jump_node_id"
## The first node after Boss 2's chapter: everything up to the thank-you screen
## done, the menu open and Boss 3's intro next.
const AFTER_BOSS_2_NODE_ID: String = "comic_ch01_intro"
## Where a new run can start: a label and a story node id ("" for the very
## beginning). An id the story does not have is left out of the list.
const START_POINTS: Array = [
	["The very beginning (the language picker)", ""],
	["The tutorial (no language picker, no intro comics)", "tutorial_basics"],
	["Boss 1", "boss_01_match"],
	["After Boss 2 (the main menu, Boss 3 next)", AFTER_BOSS_2_NODE_ID],
]
## Boss 1's reward: Grandpa's codex. Its scene names it and selects it; a jump
## past the scene hands it over in its place (move_story_to).
const GRANDPA_REWARD_ID: String = "reward_01_grandpa_deck"
const GRANDPA_REWARD_SCRIPT_PATH: String = "res://Scripts/Story/RewardGrandpaDeck.gd"
const GRANDPA_BOSS_NODE_ID: String = "boss_01_match"

var _dialog: ConfirmationDialog
## The question's words. A dialog's own text would sit under the controls
## added to it, so the words are one of them.
var _message: Label
var _start_option: OptionButton
var _lift_lock_check: CheckBox
var _jump_dialog: ConfirmationDialog
var _jump_message: Label
var _jump_option: OptionButton
## Handed over by the fresh start that made this run, for apply_pending.
var _pending: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_take_pending()

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or !key.pressed or key.echo or !key.ctrl_pressed or !key.shift_pressed:
		return
	match key.keycode:
		KEY_N:
			get_viewport().set_input_as_handled()
			ask()
		KEY_M:
			get_viewport().set_input_as_handled()
			ask_jump()

# --- Fresh start -----------------------------------------------------------------

## The question first, so a stray key wipes nothing.
func ask() -> void:
	if _dialog == null:
		_build_dialog()
	if _dialog.visible:
		return
	var options: Dictionary = _read_json(OPTIONS_PATH)
	_fill_start_points(str(options.get(KEY_START_NODE, "")))
	var lock_id: String = StoryManager.story_definition.locked_from_node_id.strip_edges()
	_lift_lock_check.visible = !lock_id.is_empty()
	_lift_lock_check.text = "Lift the story lock (it stops the story at '%s')" % lock_id
	_lift_lock_check.button_pressed = bool(options.get(KEY_LIFT_LOCK, false))
	_message.text = "Start the game anew for a new player?\n\nThe save (story, collection, codexes, coins, quests, Bourse, puzzles)\nmoves into a backup folder. Settings stay.\n%s" % (
		"The game closes: press Play in the editor to start it again." if is_run_from_editor()
		else "The game starts again by itself.")
	_dialog.popup_centered()

func _build_dialog() -> void:
	_dialog = ConfirmationDialog.new()
	_dialog.title = "New player"
	_dialog.ok_button_text = "Fresh start"
	_dialog.confirmed.connect(_on_confirmed)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_message = Label.new()
	box.add_child(_message)
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Start at:"
	row.add_child(label)
	_start_option = OptionButton.new()
	_start_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_start_option)
	box.add_child(row)
	_lift_lock_check = CheckBox.new()
	box.add_child(_lift_lock_check)
	_dialog.add_child(box)
	add_child(_dialog)

func _fill_start_points(selected_id: String) -> void:
	_start_option.clear()
	for point in START_POINTS:
		var node_id: String = point[1]
		if !node_id.is_empty() and StoryManager.get_node_by_id(node_id) == null:
			continue
		_start_option.add_item(point[0])
		var index: int = _start_option.item_count - 1
		_start_option.set_item_metadata(index, node_id)
		if node_id == selected_id:
			_start_option.select(index)

func _on_confirmed() -> void:
	var choice: Dictionary = {
		KEY_START_NODE: str(_start_option.get_item_metadata(_start_option.selected)) if _start_option.selected >= 0 else "",
		KEY_LIFT_LOCK: _lift_lock_check.visible and _lift_lock_check.button_pressed,
	}
	_remember(choice)
	start_now(choice)

func is_run_from_editor() -> bool:
	return EngineDebugger.is_active()

## The folder the backups go into, as a path the file manager can open.
func get_backup_folder() -> String:
	return ProjectSettings.globalize_path(BACKUP_DIR)

## Moves the save aside and starts the game again; `options` (KEY_START_NODE,
## KEY_LIFT_LOCK) say where the new run starts. Nothing is removed unless every
## save file was copied into the backup first.
func start_now(options: Dictionary = {}) -> void:
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var folder: String = BACKUP_DIR.path_join(stamp)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("FreshStart: could not make %s; the save was left as it is." % folder)
		return
	var backed_up: Array[String] = []
	for file_name in SAVE_FILES:
		var path: String = "user://" + file_name
		if !FileAccess.file_exists(path):
			continue
		if DirAccess.copy_absolute(path, folder.path_join(file_name)) != OK:
			push_error("FreshStart: could not back up %s; the save was left as it is." % path)
			return
		backed_up.append(path)
	for path in backed_up:
		DirAccess.remove_absolute(path)
	print("FreshStart: the save moved into %s." % ProjectSettings.globalize_path(folder))
	if !str(options.get(KEY_START_NODE, "")).is_empty() or bool(options.get(KEY_LIFT_LOCK, false)):
		_write_json(PENDING_PATH, options)
	if !is_run_from_editor():
		var arguments: PackedStringArray = OS.get_cmdline_args()
		var user_arguments: PackedStringArray = OS.get_cmdline_user_args()
		if !user_arguments.is_empty():
			arguments.append("--")
			arguments.append_array(user_arguments)
		OS.set_restart_on_exit(true, arguments)
	get_tree().quit()

## Called by the main menu before it decides what to show: the start point and
## the lifted lock the fresh start that made this run asked for.
func apply_pending() -> void:
	if _pending.is_empty():
		return
	var options: Dictionary = _pending
	_pending = {}
	var start_id: String = str(options.get(KEY_START_NODE, ""))
	if !start_id.is_empty() and !move_story_to(start_id):
		push_warning("FreshStart: no story node '%s' to start at." % start_id)
	if bool(options.get(KEY_LIFT_LOCK, false)):
		StoryProgressStore.set_story_lock_lifted(true)

## Read once, before any store has loaded, and taken only while the run's
## story save is still missing: a file put back by hand after a fresh start is
## somebody's run, not a new one.
func _take_pending() -> void:
	if !FileAccess.file_exists(PENDING_PATH):
		return
	var options: Dictionary = _read_json(PENDING_PATH)
	DirAccess.remove_absolute(PENDING_PATH)
	if FileAccess.file_exists("user://" + SAVE_FILES[0]):
		push_warning("FreshStart: a story save is already there, so the fresh start's start point is not applied.")
		return
	_pending = options

# --- Jump to the menu ------------------------------------------------------------

## Asks where the story is to stand, then moves it there and opens the menu.
func ask_jump() -> void:
	if _jump_dialog == null:
		_build_jump_dialog()
	if _jump_dialog.visible:
		return
	var options: Dictionary = _read_json(OPTIONS_PATH)
	var selected_id: String = str(options.get(KEY_JUMP_NODE, AFTER_BOSS_2_NODE_ID))
	fill_story_points(_jump_option, selected_id)
	var current_id: String = StoryManager.get_progress_node_id()
	var after_boss_2: StoryNode = StoryManager.get_node_by_id(AFTER_BOSS_2_NODE_ID)
	var lines: Array[String] = [
		"Move the story to the point picked and open the main menu?",
		"",
		"The save stands at %s now. The nodes before the point count as done, their" % ("'%s'" % current_id if !current_id.is_empty() else "the end of the story"),
		"menu buttons and packs unlocked. Coins, stamps and codexes stay as they are;",
		"the rewards jumped over are not paid, but Grandpa's codex is handed over.",
		"A point before the menu opens (the intro, the tutorial, Boss 1 and 2) starts at once.",
	]
	if after_boss_2 != null:
		lines.append("After Boss 2 is '%s  (%s)': the menu opens with Boss 3's intro next." % [after_boss_2.display_name, AFTER_BOSS_2_NODE_ID])
	if !StoryManager.story_definition.locked_from_node_id.strip_edges().is_empty() and !StoryProgressStore.is_story_lock_lifted():
		lines.append("A point marked [locked] waits at the story lock until it is lifted.")
	_jump_message.text = "\n".join(lines)
	_jump_dialog.popup_centered()

func _build_jump_dialog() -> void:
	_jump_dialog = ConfirmationDialog.new()
	_jump_dialog.title = "Jump to the main menu"
	_jump_dialog.ok_button_text = "Jump"
	_jump_dialog.confirmed.connect(_on_jump_confirmed)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_jump_message = Label.new()
	box.add_child(_jump_message)
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Next to play:"
	row.add_child(label)
	_jump_option = OptionButton.new()
	_jump_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_jump_option)
	box.add_child(row)
	_jump_dialog.add_child(box)
	add_child(_jump_dialog)

func _on_jump_confirmed() -> void:
	if _jump_option.selected < 0:
		return
	var node_id: String = str(_jump_option.get_item_metadata(_jump_option.selected))
	_remember({KEY_JUMP_NODE: node_id})
	jump_to(node_id)

## Moves the story to `node_id` ("" for its end) and opens the main menu. A
## match on screen is left first, as its Leave leaves it (MatchBoard
## _on_quit_confirmed): no batch of AI matches goes on, the connection closes.
func jump_to(node_id: String) -> void:
	GameConfig.stop_ai_vs_ai_batch()
	var scene: Node = get_tree().current_scene
	if scene != null and scene.has_method("close_game_connection"):
		scene.close_game_connection()
	if !move_story_to(node_id):
		push_warning("FreshStart: no story node '%s' to jump to." % node_id)
		return
	# A change asked for while another is under way would be dropped.
	while SceneTransition.is_transition_in_progress():
		await SceneTransition.transition_finished
	SceneTransition.change_scene(StoryManager.HUB_SCENE_PATH)

# --- Story position --------------------------------------------------------------

## The story moved to `node_id` (StoryManager.set_progress_to_node), and, when
## that jumps past Boss 1's reward, Grandpa's codex handed over as the reward's
## scene would hand it over: named, selected, with its copies. False for an id
## the story does not have.
func move_story_to(node_id: String) -> bool:
	if !StoryManager.set_progress_to_node(node_id):
		return false
	if StoryProgressStore.is_node_completed(GRANDPA_REWARD_ID) and StoryProgressStore.mark_reward_granted(GRANDPA_REWARD_ID):
		var boss_node := StoryManager.get_node_by_id(GRANDPA_BOSS_NODE_ID) as BossGameStoryNode
		var stamp_names: Array[String] = boss_node.boss.get_deck_stamp_names() if boss_node != null and boss_node.boss != null else DeckManager.create_starting_deck()
		# Loaded here, not preloaded: SaveIO preloads this script, and the reward
		# scenes' scripts are not for an autoload to pull in at launch.
		load(GRANDPA_REWARD_SCRIPT_PATH).call("hand_over_codex", stamp_names)
	return true

## Every story node under its chapter, then the end of the story ("" as its
## id), into `option`; `selected_id` is selected. Nodes from the story lock on
## are marked while the lock holds. The developer window's Story progress
## section fills its list with it as well.
static func fill_story_points(option: OptionButton, selected_id: String) -> void:
	option.clear()
	var lock_id: String = StoryManager.story_definition.locked_from_node_id.strip_edges()
	var lock_holds: bool = !lock_id.is_empty() and !StoryProgressStore.is_story_lock_lifted()
	var past_lock: bool = false
	for chapter in StoryManager.story_definition.chapters:
		if chapter == null:
			continue
		option.add_separator(chapter.title if !chapter.title.is_empty() else chapter.id)
		for node in chapter.nodes:
			if node == null or node.id.strip_edges().is_empty():
				continue
			past_lock = past_lock or node.id == lock_id
			var label: String = "%s  (%s)" % [node.display_name if !node.display_name.is_empty() else node.id, node.id]
			if past_lock and lock_holds:
				label += "  [locked]"
			_add_story_point(option, label, node.id, selected_id)
	option.add_separator()
	_add_story_point(option, "Story finished (every node done)", "", selected_id)

static func _add_story_point(option: OptionButton, label: String, node_id: String, selected_id: String) -> void:
	option.add_item(label)
	var index: int = option.item_count - 1
	option.set_item_metadata(index, node_id)
	if node_id == selected_id:
		option.select(index)

# --- Every stamp -----------------------------------------------------------------

## Every print the album shows (each stamp's standard print, foils and full
## arts; disabled stamps left out) gets as many free copies as a codex may hold
## of one stamp. None is marked new. Returns how many copies that took.
func unlock_every_stamp() -> int:
	var print_ids: Array[String] = []
	for stamp_print_value in StampPrintLibrary.get_all_prints():
		var stamp_print := stamp_print_value as StampPrint
		var stamp: Stamp = StampPrintLibrary.get_stamp_for_print(stamp_print) if stamp_print != null else null
		if stamp != null and stamp.enabled:
			print_ids.append(stamp_print.print_id)
	return PlayerCollectionStore.top_up_free_copies(print_ids, PlayerDeckStore.MAX_COPIES_PER_STAMP)

# --- Files -----------------------------------------------------------------------

## Keeps `answers` in the options file, with the other answers kept there.
func _remember(answers: Dictionary) -> void:
	var options: Dictionary = _read_json(OPTIONS_PATH)
	options.merge(answers, true)
	_write_json(OPTIONS_PATH, options)

func _read_json(path: String) -> Dictionary:
	if !FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func _write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("FreshStart: could not write %s." % path)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
