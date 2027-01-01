extends RefCounted

var match_board
var invalid_board_pos: Vector2 = Vector2(-1, -1)

func configure(config: Dictionary) -> void:
	match_board = config.get("match_board", match_board)
	invalid_board_pos = config.get("invalid_board_pos", invalid_board_pos)

func defer_for_bomb_warning(bomb_warning_animations: Array[Dictionary], visual_context: Dictionary) -> void:
	match_board.get_visual_process_tracker().begin(match_board.VISUAL_PROCESS_BOMB_WARNING)
	match_board.play_bomb_warning_animations(bomb_warning_animations)

	var tween: Tween = match_board.create_tween()
	tween.tween_interval(match_board.bomb_warning_duration)
	tween.tween_callback(Callable(self, "finish").bind(visual_context))
	tween.finished.connect(func():
		match_board.get_visual_process_tracker().finish(match_board.VISUAL_PROCESS_BOMB_WARNING)
	)

func finish(visual_context: Dictionary) -> void:
	# A golem whose stamp an effect ran out keeps its stamped look from the
	# start - through the move that set the effect off - until its count has
	# been seen going down to 0; then it turns back and its stamp burns.
	var counted_out: Dictionary = _hold_counted_out_pieces(visual_context)
	var state_piece_shatter_animations: Array[Dictionary] = visual_context.get("state_piece_shatter_animations", [] as Array[Dictionary])
	# Not before the bomb warning: a golem blown up onto its own square has to stand
	# there for the warning to play over.
	match_board.get_piece_respawn_fragment_coordinator().hand_over_struck_halves(state_piece_shatter_animations)
	match_board.get_piece_respawn_fragment_coordinator().prepare_piece_shatter_respawn_reveals(state_piece_shatter_animations)
	match_board.get_piece_display_controller().display_board()

	var state_piece_move_animation: Dictionary = visual_context.get("state_piece_move_animation", {})
	if !state_piece_move_animation.is_empty():
		# The step that ends the match gets played as such.
		if bool(visual_context.get("server_game_over", false)) and int(visual_context.get("winner_player", -1)) != -1:
			state_piece_move_animation["decisive_winner_color"] = match_board.get_color_for_player_id(int(visual_context.get("winner_player", -1)))
		await match_board.get_piece_effect_flow_controller().play_state_piece_move_animation(state_piece_move_animation, state_piece_shatter_animations)

	var animated_affix_positions: Dictionary = visual_context.get("animated_affix_positions", {})
	finish_resolved_pending_stamp_affix_processes(animated_affix_positions)

	var state_affix_animations: Array = visual_context.get("state_affix_animations", [])
	var state_piece_revert_animations: Array = visual_context.get("state_piece_revert_animations", [])
	var pending_respawn_arrival_animations: Array = visual_context.get("pending_respawn_arrival_animations", [])
	if !state_affix_animations.is_empty():
		await match_board.get_piece_effect_flow_controller().play_state_affix_animations(state_affix_animations)
	# Wards the move or a stamp brought grow once those have played.
	match_board.get_piece_display_controller().reveal_new_shields()
	# After the move and the stamp that set an effect off, every piece whose
	# duration it raised or lowered shows its count change, in a wave out from
	# the effect's square.
	var state_duration_change_animations: Array = visual_context.get("state_duration_change_animations", [])
	if !state_duration_change_animations.is_empty():
		var duration_change_animator = match_board.get_piece_duration_change_animator()
		var read_at: Dictionary = duration_change_animator.play_effect_changes(
			state_duration_change_animations,
			duration_change_animator.get_duration_effect_sources(visual_context.get("recent_effect_activations", []))
		)
		for board_pos: Vector2 in counted_out:
			_turn_back_after(board_pos, counted_out[board_pos], float(read_at.get(board_pos, 0.0)))
	if !state_piece_revert_animations.is_empty():
		match_board.call_deferred("play_piece_revert_animations", state_piece_revert_animations)
	if !state_piece_shatter_animations.is_empty():
		match_board.get_piece_respawn_fragment_coordinator().call_deferred("play_piece_shatter_animations", state_piece_shatter_animations)
	if !pending_respawn_arrival_animations.is_empty():
		match_board.get_piece_respawn_fragment_coordinator().call_deferred("play_pending_edge_respawn_arrival_animations", pending_respawn_arrival_animations)

	# Recompute the active-effects grid before the activation flash below, so
	# an effect that both appears AND fires for the first time in the same
	# sync already has a cell to flash. recent_effect_activations is passed
	# in too so a persistent entry whose trigger fires on the same sync it
	# leaves the active set (on_captured/on_expire) still flashes before it
	# burns away instead of silently vanishing.
	match_board.get_board_effect_icon_grid_controller().refresh_active_effects(visual_context.get("recent_effect_activations", []))
	match_board.get_crown_controller().show_state_points(
		visual_context.get("recent_effect_activations", []),
		bool(visual_context.get("should_play_post_state_animations", false))
	)
	# The log says what happened once it has been seen, not before.
	match_board.get_match_log_controller().show_events(int(visual_context.get("logged_event_count", 0)))

	if bool(visual_context.get("should_play_post_state_animations", false)):
		play_post_state_stamp_animations(visual_context)

	if bool(visual_context.get("should_emit_turn_ended", false)):
		match_board.turn_ended.emit(int(visual_context.get("server_ending_color", 0)), match_board.get_current_turn_color())
	match_board.has_received_server_state = true

	if bool(visual_context.get("server_game_over", false)) && int(visual_context.get("winner_player", -1)) != -1:
		reveal_hidden_last_move_arrow_for_game_over()
		match_board.get_game_result_controller().finish_game(match_board.get_color_for_player_id(int(visual_context.get("winner_player", -1))))

## The golems among this state's duration changes whose stamp ran out
## (`expires`): each square is drawn with the look it had, its revert and its
## stamp's burn are taken out of this state's lists to play once its count is
## down (_turn_back_after), and the turn waits for them as it would for a
## revert. Answers, by square, {start_texture, expiration}.
func _hold_counted_out_pieces(visual_context: Dictionary) -> Dictionary:
	var counted_out: Dictionary = {}
	for change_value in visual_context.get("state_duration_change_animations", []):
		var change: Dictionary = change_value
		if !bool(change.get("expires", false)):
			continue
		var board_pos: Vector2 = BoardConfig.value_to_vector2(change.get("position", invalid_board_pos), invalid_board_pos)
		var piece: Piece = match_board.piece_objects.get(board_pos, null) as Piece
		var start_texture: Texture2D = change.get("start_texture", null) as Texture2D
		if piece == null or start_texture == null:
			continue
		counted_out[board_pos] = {"start_texture": start_texture, "expiration": {}}
		match_board.get_piece_texture_resolver().hold_texture(board_pos, start_texture, piece.color)
		match_board.get_visual_process_tracker().begin(match_board.VISUAL_PROCESS_PIECE_REVERT)
	if counted_out.is_empty():
		return counted_out

	var reverts: Array[Dictionary] = []
	for revert: Dictionary in visual_context.get("state_piece_revert_animations", [] as Array[Dictionary]):
		if !counted_out.has(BoardConfig.value_to_vector2(revert.get("position", invalid_board_pos), invalid_board_pos)):
			reverts.append(revert)
	visual_context["state_piece_revert_animations"] = reverts
	var expirations: Array[Dictionary] = []
	for expiration: Dictionary in visual_context.get("stamp_expiration_events", [] as Array[Dictionary]):
		var board_pos: Vector2 = BoardConfig.value_to_vector2(expiration.get("piece_pos", invalid_board_pos), invalid_board_pos)
		if counted_out.has(board_pos) and (counted_out[board_pos]["expiration"] as Dictionary).is_empty():
			counted_out[board_pos]["expiration"] = expiration
		else:
			expirations.append(expiration)
	visual_context["stamp_expiration_events"] = expirations
	return counted_out

## `seconds` from now - its count read at 0 - the golem on `board_pos` takes
## its own look back and turns from the stamped one into it, while its stamp
## burns, as any stamp that runs out does.
func _turn_back_after(board_pos: Vector2, held: Dictionary, seconds: float) -> void:
	var turn_back := func() -> void:
		match_board.get_piece_texture_resolver().release_texture(board_pos)
		var holder: Sprite2D = match_board.get_piece_holder_at(board_pos)
		if holder != null and is_instance_valid(holder):
			match_board.get_piece_duration_change_animator().stop_squash(board_pos)
			holder.texture = match_board.get_piece_texture_resolver().get_piece_texture_for_position(board_pos, int(match_board.board[int(board_pos.x)][int(board_pos.y)]))
			match_board.get_piece_display_controller().refresh_piece_holder_visual(holder, board_pos)
		match_board.play_piece_revert_animation(board_pos, held["start_texture"])
		var expiration: Dictionary = held["expiration"]
		if !expiration.is_empty():
			match_board.get_stamp_animation_controller().animate_recent_stamp_expirations([expiration], true)
		match_board.get_visual_process_tracker().finish(match_board.VISUAL_PROCESS_PIECE_REVERT)
	var wait: Tween = match_board.create_tween()
	wait.tween_interval(maxf(seconds, 0.0))
	wait.tween_callback(turn_back)

func play_post_state_stamp_animations(visual_context: Dictionary) -> void:
	var recent_stamp_transfers: Array = visual_context.get("recent_stamp_transfers", [])
	var previous_white_hand_names: Array = visual_context.get("previous_white_hand_names", [])
	var current_white_hand_names: Array = visual_context.get("current_white_hand_names", [])
	var previous_black_hand_names: Array = visual_context.get("previous_black_hand_names", [])
	var current_black_hand_names: Array = visual_context.get("current_black_hand_names", [])
	if recent_stamp_transfers.is_empty():
		# A page turn swaps the whole hand out; the fly-in-from-deck animation
		# is meant for drawing a single replacement stamp and looks wrong
		# here, plus the codex's own slide-down animation already covers the
		# swap. Skip it specifically for the hand that just turned a page.
		if !bool(visual_context.get("white_page_turned_this_update", false)):
			match_board.get_stamp_animation_controller().animate_state_draw_if_needed(1, previous_white_hand_names, current_white_hand_names)
		if !bool(visual_context.get("black_page_turned_this_update", false)):
			match_board.get_stamp_animation_controller().animate_state_draw_if_needed(-1, previous_black_hand_names, current_black_hand_names)
	else:
		match_board.get_stamp_animation_controller().animate_recent_stamp_transfers(recent_stamp_transfers, previous_white_hand_names, current_white_hand_names, previous_black_hand_names, current_black_hand_names)
	match_board.get_stamp_animation_controller().animate_recent_stamp_expirations(visual_context.get("stamp_expiration_events", []))
	match_board.get_board_effect_icon_grid_controller().animate_recent_effect_activations(visual_context.get("recent_effect_activations", []))

func reveal_hidden_last_move_arrow_for_game_over() -> void:
	if match_board.current_last_move.is_empty() or bool(match_board.current_last_move.get("visible_to_enemy", true)):
		return

	var revealed_last_move: Dictionary = match_board.current_last_move.duplicate()
	revealed_last_move["visible_to_enemy"] = true
	match_board.current_last_move = revealed_last_move
	match_board.get_board_marker_controller().update_markers()

func get_affix_animation_positions(animations: Array[Dictionary]) -> Dictionary:
	var positions: Dictionary = {}
	for animation: Dictionary in animations:
		var board_pos: Vector2 = BoardConfig.value_to_vector2(animation.get("position", invalid_board_pos), invalid_board_pos)
		if MoveRules.is_valid_position(board_pos):
			positions[board_pos] = true
	return positions

func finish_resolved_pending_stamp_affix_processes(excluded_positions: Dictionary = {}) -> void:
	for position_value in match_board.pending_stamp_affix_positions.keys():
		var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if excluded_positions.has(board_pos):
			continue
		match_board.finish_stamp_affix_process(position_value)

func clear_resolved_pending_stamp_affix_positions() -> void:
	for position_value in match_board.pending_stamp_affix_positions.keys():
		var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if !match_board.piece_objects.has(board_pos):
			match_board.finish_stamp_affix_process(position_value)
