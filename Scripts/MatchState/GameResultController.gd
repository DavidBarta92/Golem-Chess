extends RefCounted

const RESULT_MESSAGE_DELAY_SECONDS: float = 0.25
## The lead-in to a win's tune: it sets off with the winning step and has
## faded out this long before the result's tune comes in (start_won_intro).
const WON_INTRO_SOUND: String = "match_won_intro"
const WON_INTRO_CLEARANCE_SECONDS: float = 0.05
## Should the result come before the step has landed, the lead-in goes this fast.
const WON_INTRO_CUT_SECONDS: float = 0.1
## How long the street takes to go muffled once the match is over, or to open
## again when a fight starts over (muffle_street, open_street).
const STREET_FILTER_SECONDS: float = 2.0
const MATCH_REWARD_PRESENTER = preload("res://Scripts/MatchView/MatchRewardPresenter.gd")

const MATCH_END_FEEDBACK_SCENE: String = "res://Scenes/MatchEndFeedback.tscn"

var match_board
## What record_rated_result settled, for the result screen.
var last_match_rated: bool = false
var last_rating_change: int = 0
var main_menu_scene: String = "res://Scenes/MainMenu.tscn"
var _won_intro: AudioStreamPlayer

func configure(config: Dictionary) -> void:
	match_board = config.get("match_board", match_board)
	main_menu_scene = str(config.get("main_menu_scene", main_menu_scene))

func finish_game(winner_color: int) -> void:
	if match_board == null or !is_instance_valid(match_board):
		return
	if match_board.game_over:
		return

	match_board.game_over = true
	muffle_street()
	match_board.state = false
	match_board.hovered_piece = Vector2(-1, -1)
	match_board.get_match_input_controller().delete_dots()
	match_board.hide_hover_piece_details()
	match_board.get_stamp_hand_state_controller().update_stamp_drag_permissions()
	match_board.get_turn_hud_controller().update_end_turn_button()
	var coins_awarded: int = award_win_points_if_applicable(winner_color)
	var draw_awarded: int = award_win_draw_points_if_applicable(winner_color)
	var rating_change_text: String = record_rated_result(winner_color)
	record_codex_result(winner_color)
	record_quest_result(winner_color)
	# The rating's change is shown in the reward line under the result
	# (MatchRewardPresenter) unless that is skipped; then as a line of text.
	var rewards_presented: bool = will_present_rewards()

	var result_message_delay: float = 0.0 if match_board.should_skip_visual_animations() else RESULT_MESSAGE_DELAY_SECONDS
	await match_board.get_tree().create_timer(result_message_delay).timeout
	if match_board == null or !is_instance_valid(match_board):
		return
	_fade_won_intro(WON_INTRO_CUT_SECONDS)
	show_result_message(winner_color, "" if rewards_presented else rating_change_text)
	if rewards_presented:
		present_match_reward(coins_awarded, draw_awarded, last_rating_change if last_match_rated else 0, last_match_rated)
	notify_boss_dialogue_of_result(did_local_player_win(winner_color))
	match_board.game_finished.emit(winner_color)
	if match_board.hold_after_result:
		return
	if should_offer_retry(winner_color):
		# The question waits under the result for as long as it takes.
		match_board.get_turn_hud_controller().show_retry_prompt(
			rewards_presented and last_match_rated,
			Callable(self, "_on_retry_answered").bind(true),
			Callable(self, "_on_retry_answered").bind(false)
		)
		return

	var result_wait_seconds: float = 0.05 if match_board.should_skip_visual_animations() else 8.0
	await match_board.get_tree().create_timer(result_wait_seconds).timeout
	if match_board == null or !is_instance_valid(match_board):
		return

	var next_scene: String = get_next_scene_after_game(winner_color)
	var match_parent: Node = match_board.get_parent()
	if match_parent != null and is_instance_valid(match_parent) and match_parent.has_method("close_game_connection"):
		match_parent.close_game_connection()

	if next_scene.is_empty():
		return

	var scene_tree: SceneTree = match_board.get_tree()
	if scene_tree != null:
		SceneTransition.change_scene(next_scene)

## A lost story boss fight whose node asks "play again right away?"
## (PROMPT_RETRY): the question goes under the result, on this board.
func should_offer_retry(winner_color: int) -> bool:
	if match_board.tutorial_mode_active or GameConfig.is_ai_vs_ai_batch:
		return false
	if !StoryManager.is_story_match_active() or did_local_player_win(winner_color):
		return false
	return StoryManager.should_prompt_retry_after_loss()

func _on_retry_answered(again: bool) -> void:
	if match_board != null and is_instance_valid(match_board):
		var match_parent: Node = match_board.get_parent()
		if match_parent != null and is_instance_valid(match_parent) and match_parent.has_method("close_game_connection"):
			match_parent.close_game_connection()
	if again:
		open_street()
		StoryManager.retry_lost_match()
	else:
		StoryManager.leave_lost_match()

## Gives a story boss the last word. On a loss it speaks over the finished
## board during the wait before the defeat comic; on a win it hands its line to
## the reward scene instead. Does nothing in a non-story match.
func notify_boss_dialogue_of_result(player_won: bool) -> void:
	if !StoryManager.is_story_match_active():
		return
	var scene_tree: SceneTree = match_board.get_tree()
	if scene_tree == null:
		return
	for director in scene_tree.get_nodes_in_group(BossDialogueDirector.GROUP_NAME):
		if director.has_method("on_match_finished"):
			director.on_match_finished(player_won)

func get_next_scene_after_game(winner_color: int) -> String:
	if match_board.tutorial_mode_active:
		StoryManager.finish_current_node()
		return ""

	# A story boss fight reports back instead of going to the feedback screen:
	# winning completes the story node, losing plays the defeat comic and
	# leaves the node pending so Play restarts the same fight.
	if StoryManager.is_story_match_active():
		StoryManager.report_story_match_result(did_local_player_win(winner_color))
		return ""

	if GameConfig.is_ai_vs_ai_batch:
		var winner_player_id: int = BoardConfig.get_player_id_for_color(winner_color)
		GameConfig.record_ai_vs_ai_result(winner_player_id)
		DebugLog.info("AI vs AI match %d/%d finished. White wins: %d, Black wins: %d" % [
			GameConfig.ai_vs_ai_matches_played,
			GameConfig.ai_vs_ai_match_count,
			int(GameConfig.ai_vs_ai_results.get(0, 0)),
			int(GameConfig.ai_vs_ai_results.get(1, 0)),
		])

		if GameConfig.should_continue_ai_vs_ai_batch():
			return "res://Scenes/main.tscn"

		GameConfig.stop_ai_vs_ai_batch()
		return main_menu_scene

	return MATCH_END_FEEDBACK_SCENE

## Pays a win's coins when they are due; returns how many (0 for none).
func award_win_points_if_applicable(winner_color: int) -> int:
	if !should_award_win_points(winner_color):
		return 0

	PlayerProgressStore.add_points(PlayerProgressStore.WIN_POINTS_PER_WIN)
	return PlayerProgressStore.WIN_POINTS_PER_WIN

## A win's draw points, once the story has revealed their counter; returns
## how many (0 for none).
func award_win_draw_points_if_applicable(winner_color: int) -> int:
	if !should_award_win_points(winner_color) or !StoryProgressStore.is_feature_unlocked(StoryFeatures.DRAW_COUNTER):
		return 0
	PlayerProgressStore.add_draw_points(PlayerProgressStore.DRAW_POINTS_PER_WIN)
	return PlayerProgressStore.DRAW_POINTS_PER_WIN

## Whether the result screen pays out with MatchRewardPresenter: not in a
## hurried AI batch, nor on the tutorial's or a puzzle's board.
func will_present_rewards() -> bool:
	return !match_board.should_skip_visual_animations() and !match_board.tutorial_mode_active and !GameConfig.is_ai_vs_ai_batch

## What the match paid and changed, shown on the result screen: the coins and
## draw points fly or are written into a scrap of the top bar, the rating
## rolls over, the quests that moved on show it (MatchRewardPresenter, which
## leaves when there is nothing to show).
func present_match_reward(coins_awarded: int, draw_awarded: int, rating_change: int, rated: bool) -> void:
	var hud = match_board.get_turn_hud_controller()
	if hud == null or hud.result_overlay == null or !is_instance_valid(hud.result_overlay):
		return
	var presenter: Control = MATCH_REWARD_PRESENTER.new()
	presenter.name = "MatchRewardPresenter"
	hud.result_overlay.add_child(presenter)
	presenter.begin(hud.result_label, coins_awarded, draw_awarded, rating_change, rated)

## Settles the rated match this was, if any - so far only a story boss fight
## begins one (StoryManager). Returns the line telling the player what it did
## to their rating, or "" for an unrated match.
func record_rated_result(winner_color: int) -> String:
	last_match_rated = false
	last_rating_change = 0
	if !PlayerProgressStore.has_pending_rated_match():
		return ""
	var change: int = PlayerProgressStore.finish_rated_match(did_local_player_win(winner_color))
	last_match_rated = true
	last_rating_change = change
	GlobalTopBar.refresh_rating()
	return tr("RATING_CHANGE").format({"change": "%+d" % change})

## Counts the match for the codex the player brought - not for a deck the story
## lent them, and not for matches without a player of this machine's own.
func record_codex_result(winner_color: int) -> void:
	if match_board.tutorial_mode_active or GameConfig.is_ai_vs_ai_batch or GameConfig.is_dedicated_server:
		return
	if GameConfig.has_player_deck_override():
		return
	if GameConfig.is_singleplayer and GameConfig.get_player_controller(0) != GameConfig.CONTROLLER_HUMAN \
			and GameConfig.get_player_controller(1) != GameConfig.CONTROLLER_HUMAN:
		return
	PlayerDeckStore.record_deck_result(GameConfig.get_selected_deck_id(), did_local_player_win(winner_color))

## Moves on the quests that count matches (Docs/Quests/QUESTS.md): any match
## with a player of this machine's own, the story's included - not the
## tutorial, a puzzle board (both run in tutorial mode) or an AI batch.
func record_quest_result(winner_color: int) -> void:
	if match_board.tutorial_mode_active or GameConfig.is_ai_vs_ai_batch or GameConfig.is_dedicated_server:
		return
	var has_human: bool = GameConfig.get_player_controller(0) == GameConfig.CONTROLLER_HUMAN \
			or GameConfig.get_player_controller(1) == GameConfig.CONTROLLER_HUMAN
	if GameConfig.is_singleplayer and !has_human:
		return
	# The codex played: the one the story lent, or the player's own.
	var codex_stamps: Array[String] = GameConfig.get_player_deck_override_stamp_names()
	if !GameConfig.has_player_deck_override():
		codex_stamps = PlayerDeckStore.get_deck_stamp_names(GameConfig.get_selected_deck_id())
	QuestStore.record_event(QuestCondition.EVENT_MATCH_FINISHED, {
		"won": did_local_player_win(winner_color),
		"singleplayer": GameConfig.is_singleplayer,
		# A generated opponent outside the story: the Play window's Random opponent.
		"random_opponent": GameConfig.is_singleplayer and GameConfig.has_ai_opponent_override() and !StoryManager.is_story_match_active(),
		"codex_stamps": codex_stamps,
	})

func should_award_win_points(winner_color: int) -> bool:
	if match_board.tutorial_mode_active:
		return false
	if GameConfig.is_ai_vs_ai_batch:
		return false
	# Points are earned against the game, not against another player.
	if !GameConfig.is_singleplayer:
		return false

	return did_local_player_win(winner_color)

## The match's last step sets off, won by `winner_color`. When the player at
## this machine is the one winning, the lead-in to the win's tune starts; it
## fades once the step has landed (land_won_intro).
## The match is over: the street noise goes muffled again, as it is in the
## room with the window shut, until Play opens the window on the next match.
## On a result, when the player leaves from the Esc menu, and when an online
## match ends without one (Multiplayer).
func muffle_street() -> void:
	AmbienceManager.set_muffled(true, STREET_FILTER_SECONDS)

## A fight starts over without the Play window (the retry under a lost
## result, the Esc menu's Retry): the street opens as Play would open it.
func open_street() -> void:
	AmbienceManager.set_muffled(false, STREET_FILTER_SECONDS)

func start_won_intro(winner_color: int) -> void:
	if !match_board.plays_result_sound or GameConfig.is_ai_vs_ai_batch or match_board.side == null:
		return
	if !did_local_player_win(winner_color):
		return
	_won_intro = SFXManager.play(WON_INTRO_SOUND)

## The winning step has landed. The lead-in fades out evenly over the
## `settle_seconds` the piece still rocks and the pause before the result
## (finish_game), so that it is gone when the result's tune comes in.
func land_won_intro(settle_seconds: float) -> void:
	_fade_won_intro(maxf(settle_seconds + RESULT_MESSAGE_DELAY_SECONDS - WON_INTRO_CLEARANCE_SECONDS, WON_INTRO_CUT_SECONDS))

func _fade_won_intro(seconds: float) -> void:
	if _won_intro != null:
		SFXManager.fade_out(_won_intro, seconds)
	_won_intro = null

## True when the player sitting at this machine won. In a singleplayer match
## there is no "own colour" to compare against, so the winning side is decided
## by which controller owns it.
func did_local_player_win(winner_color: int) -> bool:
	if match_board.side == null:
		if GameConfig.is_singleplayer:
			var winner_player_id: int = BoardConfig.get_player_id_for_color(winner_color)
			return GameConfig.get_player_controller(winner_player_id) == GameConfig.CONTROLLER_HUMAN
		return true

	return winner_color == match_board.get_own_color()

func show_result_message(winner_color: int, rating_change_text: String = "") -> void:
	match_board.get_turn_hud_controller().show_result_message(winner_color, rating_change_text)
