extends RefCounted

var match_board
func configure(config: Dictionary) -> void:
	match_board = config.get("match_board", match_board)

## Applies one state as GameStateSerializer.serialize_for_player() builds it.
## The host's own board and a remote client's board both come through here, so
## a field the host adds to the state reaches both views or neither.
func apply_state_data(state_data: Dictionary) -> void:
	# A state can still come for a match that has just been left: the computer
	# finishing its turn on the host while the scene changes. The board has
	# nothing to show it on by then - without the screen it cannot even place
	# its interface - so it is dropped, here and after update_from_server_state()
	# has waited for the animations.
	if match_board == null or !match_board.is_inside_tree():
		return
	match_board.get_match_log_controller().take_news(state_data.get("match_news", {}))
	var pieces_data: Dictionary = {}
	for piece_value in state_data.get("pieces", []):
		var piece_data: Dictionary = piece_value
		var pos := Vector2(piece_data.position[0], piece_data.position[1])
		pieces_data[pos] = {
			"position": pos,
			"color": piece_data.color,
			"stamp_name": piece_data.stamp_name,
			"print_id": str(piece_data.get("print_id", "")),
			"turns_remaining": piece_data.turns_remaining,
			"exhausted_this_turn": bool(piece_data.get("exhausted_this_turn", false)),
			"respawn_cooldown_turns": int(piece_data.get("respawn_cooldown_turns", 0)),
			"hidden_from_viewer": bool(piece_data.get("hidden_from_viewer", false)),
			"protection_turns_remaining": int(piece_data.get("protection_turns_remaining", -1)),
			"shield_up": bool(piece_data.get("shield_up", false)),
			"has_crown": bool(piece_data.get("has_crown", false)),
		}
	match_board.get_crown_controller().apply_state_from_server(
		state_data.get("crown_points", {}),
		int(state_data.get("crown_points_required", GameConfig.crown_points_required)),
		state_data.get("turn_action_state", {}).get("crowned_this_turn", {})
	)

	update_from_server_state(
		pieces_data,
		state_data.get("player_hands", {}),
		int(state_data.get("current_turn", 0)),
		bool(state_data.get("game_over", false)),
		int(state_data.get("winner_player", -1)),
		state_data.get("player_decks_size", {}),
		state_data.get("player_codex_state", {}),
		state_data.get("hidden_stamps", []),
		state_data.get("player_thrones", {}),
		state_data.get("board_effects", []),
		state_data.get("recent_stamp_transfers", []),
		state_data.get("recent_stamp_expirations", []),
		state_data.get("recent_bomb_effects", []),
		state_data.get("recent_pending_respawn_queues", []),
		state_data.get("recent_pending_respawn_arrivals", []),
		state_data.get("last_move", {}),
		int(state_data.get("viewer_player_id", -1)),
		state_data.get("turn_action_state", {}),
		state_data.get("player_clock_seconds", {}),
		state_data.get("recent_effect_activations", []),
		state_data.get("player_hand_prints", {}),
		match_board.get_match_log_controller().get_event_count()
	)

## The players' names and portraits, as NetworkGameHost.broadcast_player_profiles
## sends them once when a match starts: {player_id: {"name", "portrait"}}
## (PlayerProfile.to_public_dict).
func apply_player_profiles(profiles: Dictionary) -> void:
	var names: Dictionary = {}
	var portraits: Dictionary = {}
	for player_id in [0, 1]:
		var profile_value = profiles.get(player_id, profiles.get(str(player_id), null))
		if !(profile_value is Dictionary):
			continue
		names[player_id] = str((profile_value as Dictionary).get("name", ""))
		portraits[player_id] = (profile_value as Dictionary).get("portrait", {})
	var state_sync = match_board.get_match_state_sync_controller()
	match_board.current_player_names = state_sync.parse_player_names(names, match_board.current_player_names)
	match_board.current_player_portraits = state_sync.parse_player_portraits(portraits, match_board.current_player_portraits)
	match_board.get_turn_hud_controller().update_player_name_labels()
	match_board.get_turn_hud_controller().update_player_portrait_views()

func update_from_server_state(
	pieces_data: Dictionary,
	player_hands: Dictionary,
	current_turn: int,
	server_game_over: bool = false,
	winner_player: int = -1,
	_player_deck_sizes: Dictionary = {},
	player_codex_state: Dictionary = {},
	hidden_stamps: Array = [],
	player_thrones: Dictionary = {},
	board_effects: Array = [],
	recent_stamp_transfers: Array = [],
	recent_stamp_expirations: Array = [],
	recent_bomb_effects: Array = [],
	recent_pending_respawn_queues: Array = [],
	recent_pending_respawn_arrivals: Array = [],
	last_move: Dictionary = {},
	viewer_player_id: int = -1,
	turn_action_state: Dictionary = {},
	player_clock_seconds: Dictionary = {},
	recent_effect_activations: Array = [],
	player_hand_prints: Dictionary = {},
	logged_event_count: int = 0
) -> void:
	await wait_for_active_state_visual_animations()
	if match_board == null or !match_board.is_inside_tree():
		return

	var previous_piece_visual_state: Dictionary = match_board.get_piece_texture_resolver().get_piece_visual_state_snapshot()
	var previous_hidden_stamp_counts: Dictionary = match_board.hidden_stamp_counts.duplicate()
	var current_hidden_stamp_counts: Dictionary = match_board.get_match_state_sync_controller().get_hidden_stamp_counts_from_state(hidden_stamps)
	var previous_white_hand_names: Array[String] = match_board.get_match_state_sync_controller().get_stamp_names_from_hand(match_board.white_stamp_hand)
	var previous_black_hand_names: Array[String] = match_board.get_match_state_sync_controller().get_stamp_names_from_hand(match_board.black_stamp_hand)
	var previous_white_turned_page: bool = bool(match_board.has_turned_page_this_turn.get(1, false))
	var previous_black_turned_page: bool = bool(match_board.has_turned_page_this_turn.get(-1, false))

	var parsed_piece_state: Dictionary = match_board.get_match_state_sync_controller().build_piece_state_from_server(pieces_data)
	match_board.board = parsed_piece_state.get("board", BoardConfig.create_empty_board())
	match_board.piece_objects = parsed_piece_state.get("piece_objects", {})

	var turn_transition: Dictionary = match_board.get_match_state_sync_controller().get_turn_transition_from_server(match_board.white, current_turn, match_board.has_received_server_state)
	match_board.white = bool(turn_transition.get("is_white_turn", match_board.white))
	apply_viewer_player_id(viewer_player_id)
	var should_emit_turn_ended: bool = bool(turn_transition.get("should_emit_turn_ended", false))
	var server_ending_color: int = int(turn_transition.get("server_ending_color", 0))
	if bool(turn_transition.get("changed_turn", false)):
		match_board.get_turn_action_state_controller().reset_current_turn_stamp_affix()

	var current_white_hand_names: Array = match_board.get_match_state_sync_controller().get_hand_names_from_state(player_hands, 0)
	var current_black_hand_names: Array = match_board.get_match_state_sync_controller().get_hand_names_from_state(player_hands, 1)
	if !player_codex_state.is_empty():
		match_board.get_match_codex_controller().apply_state_from_server(player_codex_state)
	match_board.current_player_thrones = match_board.get_match_state_sync_controller().parse_player_thrones(player_thrones)
	match_board.current_board_effects = match_board.get_match_state_sync_controller().parse_board_effects(board_effects)
	var previous_last_move: Dictionary = match_board.current_last_move
	match_board.current_last_move = match_board.get_match_state_sync_controller().parse_last_move(last_move)
	_report_new_capture(previous_last_move, match_board.current_last_move, previous_piece_visual_state)
	if !apply_turn_action_state_from_server(turn_action_state):
		apply_missing_turn_action_state_fallback()
	var white_page_turned_this_update: bool = !previous_white_turned_page and bool(match_board.has_turned_page_this_turn.get(1, false))
	var black_page_turned_this_update: bool = !previous_black_turned_page and bool(match_board.has_turned_page_this_turn.get(-1, false))
	match_board.get_turn_hud_controller().sync_player_clocks(player_clock_seconds)
	match_board.get_turn_hud_controller().update_end_turn_button()
	var state_sync = match_board.get_match_state_sync_controller()
	match_board.white_stamp_hand = match_board.get_stamp_hand_state_controller().create_stamp_hand_from_names(current_white_hand_names, state_sync.get_hand_names_from_state(player_hand_prints, 0))
	match_board.black_stamp_hand = match_board.get_stamp_hand_state_controller().create_stamp_hand_from_names(current_black_hand_names, state_sync.get_hand_names_from_state(player_hand_prints, 1))

	# The hand that just turned a page swaps its cards only once our own
	# codex has actually left the screen (its slide animation was already
	# started, client-side, at the moment the button was pressed) -- a
	# networked round trip can resolve well before that animation finishes,
	# and populating right then would show the old->new change while still
	# visible. Only relevant for our own color: the opponent's hand is never
	# shown, so there's nothing to time for theirs.
	var own_color: int = match_board.get_own_color()
	if white_page_turned_this_update and own_color == 1:
		match_board.run_when_codex_off_screen(Callable(match_board, "refresh_stamp_hand_visuals").bind(1))
	else:
		match_board.white_stamp_visuals = match_board.get_stamp_hand_state_controller().populate_stamp_hand(match_board.white_pieces, match_board.white_stamp_hand, 1)
	if black_page_turned_this_update and own_color == -1:
		match_board.run_when_codex_off_screen(Callable(match_board, "refresh_stamp_hand_visuals").bind(-1))
	else:
		match_board.black_stamp_visuals = match_board.get_stamp_hand_state_controller().populate_stamp_hand(match_board.black_pieces, match_board.black_stamp_hand, -1)

	match_board.get_match_input_controller().delete_dots()
	match_board.get_match_input_controller().put_hover_info_away()
	match_board.get_stamp_hand_state_controller().update_stamp_presentation()
	var stamp_expiration_events: Array[Dictionary] = match_board.get_state_stamp_expiration_events(previous_piece_visual_state, recent_stamp_expirations, recent_bomb_effects)
	var state_affix_animations: Array[Dictionary] = match_board.get_match_state_sync_controller().collect_state_affix_animations(
		previous_piece_visual_state,
		match_board.piece_objects,
		hidden_stamps,
		previous_hidden_stamp_counts,
		match_board.get_own_player_id(),
		match_board.has_received_server_state,
		match_board.should_skip_visual_animations()
	)
	var state_piece_revert_animations: Array[Dictionary] = match_board.get_match_state_sync_controller().collect_piece_revert_animations(
		previous_piece_visual_state,
		stamp_expiration_events,
		match_board.piece_objects,
		match_board.has_received_server_state,
		match_board.should_skip_visual_animations()
	)
	var state_piece_shatter_animations: Array[Dictionary] = match_board.get_match_state_sync_controller().collect_piece_shatter_animations(
		previous_piece_visual_state,
		match_board.piece_objects,
		recent_bomb_effects,
		recent_pending_respawn_queues,
		match_board.current_last_move,
		match_board.has_received_server_state,
		match_board.should_skip_visual_animations()
	)
	var state_piece_move_animation: Dictionary = match_board.get_match_state_sync_controller().collect_state_piece_move_animation(
		previous_piece_visual_state,
		match_board.piece_objects,
		match_board.current_last_move,
		match_board.has_received_server_state,
		match_board.should_skip_visual_animations(),
		match_board.piece_move_animation_enabled and match_board.is_inside_tree()
	)
	# A strike and an unseen golem's crown leave nothing on the board to tell
	# them from the last state, which may already have shown them: only a move
	# that differs from the one before is new.
	var leaves_no_trace: bool = bool(state_piece_move_animation.get("shield_strike", false)) or bool(state_piece_move_animation.get("crown_only", false))
	if leaves_no_trace and previous_last_move == match_board.current_last_move:
		state_piece_move_animation = {}
	# The golem whose step the move itself used, shown with the move: a striker
	# that hit a shield is still on its own square.
	var moved_piece_pos: Vector2 = BoardConfig.value_to_vector2(state_piece_move_animation.get("to", match_board.INVALID_BOARD_POS), match_board.INVALID_BOARD_POS)
	if bool(state_piece_move_animation.get("shield_strike", false)):
		moved_piece_pos = BoardConfig.value_to_vector2(state_piece_move_animation.get("from", match_board.INVALID_BOARD_POS), match_board.INVALID_BOARD_POS)
		# The shield it broke stays up for the blow to land on.
		match_board.get_piece_display_controller().hold_shield_for_strike(BoardConfig.value_to_vector2(state_piece_move_animation.get("to", match_board.INVALID_BOARD_POS), match_board.INVALID_BOARD_POS))
	var state_duration_change_animations: Array[Dictionary] = match_board.get_match_state_sync_controller().collect_state_duration_change_animations(
		previous_piece_visual_state,
		match_board.piece_objects,
		moved_piece_pos,
		match_board.has_received_server_state,
		match_board.should_skip_visual_animations(),
		stamp_expiration_events
	)
	var bomb_warning_animations: Array[Dictionary] = match_board.collect_bomb_warning_animations(recent_bomb_effects, previous_piece_visual_state)
	var pending_respawn_arrival_animations: Array[Dictionary] = match_board.get_match_state_sync_controller().parse_pending_respawn_arrival_animations(recent_pending_respawn_arrivals)
	match_board.hidden_stamp_counts = current_hidden_stamp_counts
	var animated_affix_positions: Dictionary = match_board.get_server_state_visual_update_controller().get_affix_animation_positions(state_affix_animations)
	for position_value in animated_affix_positions.keys():
		var animated_affix_pos: Vector2 = BoardConfig.value_to_vector2(position_value, match_board.INVALID_BOARD_POS)
		if MoveRules.is_valid_position(animated_affix_pos):
			match_board.begin_stamp_affix_process(animated_affix_pos)
	match_board.get_piece_respawn_fragment_coordinator().prepare_pending_edge_respawn_arrival_reveals(pending_respawn_arrival_animations)

	var visual_context: Dictionary = {
		"animated_affix_positions": animated_affix_positions,
		"state_piece_move_animation": state_piece_move_animation,
		"state_affix_animations": state_affix_animations,
		"state_duration_change_animations": state_duration_change_animations,
		"state_piece_revert_animations": state_piece_revert_animations,
		"state_piece_shatter_animations": state_piece_shatter_animations,
		"pending_respawn_arrival_animations": pending_respawn_arrival_animations,
		"should_play_post_state_animations": match_board.has_received_server_state and !match_board.should_skip_visual_animations(),
		"recent_stamp_transfers": recent_stamp_transfers,
		"recent_effect_activations": recent_effect_activations,
		"previous_white_hand_names": previous_white_hand_names,
		"current_white_hand_names": current_white_hand_names,
		"previous_black_hand_names": previous_black_hand_names,
		"current_black_hand_names": current_black_hand_names,
		"white_page_turned_this_update": white_page_turned_this_update,
		"black_page_turned_this_update": black_page_turned_this_update,
		"stamp_expiration_events": stamp_expiration_events,
		"should_emit_turn_ended": should_emit_turn_ended,
		"server_ending_color": server_ending_color,
		"server_game_over": server_game_over,
		"winner_player": winner_player,
		"logged_event_count": logged_event_count,
	}
	if !bomb_warning_animations.is_empty():
		match_board.get_server_state_visual_update_controller().defer_for_bomb_warning(bomb_warning_animations, visual_context)
		return

	match_board.get_server_state_visual_update_controller().finish(visual_context)

## The host sends its last move with every state, so a move is new when it
## differs from the one before; the first state may carry an old one (a
## reconnect) and is left out. The capturing stamp is the one the mover wore
## on its square before the update - it may run out on the very move - or else
## the one it wears now, or what the host names for a hidden mover.
func _report_new_capture(previous_last_move: Dictionary, current_last_move: Dictionary, previous_pieces: Dictionary) -> void:
	if !match_board.has_received_server_state or current_last_move.is_empty() or current_last_move == previous_last_move:
		return
	var captured_color: int = int(current_last_move.get("captured_piece_color", 0))
	if captured_color == 0:
		return
	var capturing_stamp_name: String = str((previous_pieces.get(current_last_move.get("from", Vector2(-1, -1)), {}) as Dictionary).get("stamp_name", ""))
	if capturing_stamp_name.is_empty():
		var mover: Piece = match_board.piece_objects.get(current_last_move.get("to", Vector2(-1, -1)), null) as Piece
		if mover != null and mover.affixed_stamp != null:
			capturing_stamp_name = mover.affixed_stamp.stamp_name
		else:
			capturing_stamp_name = str(current_last_move.get("piece_stamp_name", ""))
	match_board.piece_captured.emit(
		int(current_last_move.get("piece_color", 0)),
		captured_color,
		capturing_stamp_name,
		str(current_last_move.get("captured_stamp_name", ""))
	)

func wait_for_active_state_visual_animations() -> void:
	while match_board != null and match_board.is_inside_tree() and has_active_state_visual_animations():
		await match_board.get_tree().process_frame

func has_active_state_visual_animations() -> bool:
	return match_board.get_visual_process_tracker().has_any_active([
		match_board.VISUAL_PROCESS_PIECE_MOVE,
		match_board.VISUAL_PROCESS_STATE_STAMP_AFFIX,
	])

func apply_viewer_player_id(viewer_player_id: int) -> void:
	if viewer_player_id != 0 and viewer_player_id != 1:
		return
	var viewer_side: bool = viewer_player_id == 0
	match_board.side = viewer_side
	var camera: Camera2D = match_board.get_node_or_null("../Camera2D") as Camera2D
	if camera != null:
		camera.global_rotation_degrees = 0 if viewer_side else 180

func apply_turn_action_state_from_server(turn_action_state: Dictionary) -> bool:
	if turn_action_state.is_empty():
		return false

	for player_id in [0, 1]:
		var owner_color: int = match_board.get_color_for_player_id(player_id)
		match_board.affixed_stamp_this_turn[owner_color] = get_turn_action_flag(turn_action_state, "affixed_stamp_this_turn", player_id)
		match_board.moved_piece_this_turn[owner_color] = get_turn_action_flag(turn_action_state, "moved_piece_this_turn", player_id)
		match_board.has_turned_page_this_turn[owner_color] = get_turn_action_flag(turn_action_state, "has_turned_page_this_turn", player_id)
		match_board.affixed_stamp_count_this_turn[player_id] = get_turn_action_int(turn_action_state, "affixed_stamp_count_this_turn", player_id)
		match_board.completed_turn_counts[player_id] = get_turn_action_int(turn_action_state, "completed_turn_counts", player_id)
	return true

func apply_missing_turn_action_state_fallback() -> void:
	var current_color: int = match_board.get_current_turn_color()
	match_board.moved_piece_this_turn[current_color] = false
	match_board.has_turned_page_this_turn[current_color] = false

func get_turn_action_flag(turn_action_state: Dictionary, flag_name: String, player_id: int) -> bool:
	var flags_value = turn_action_state.get(flag_name, {})
	if !(flags_value is Dictionary):
		return false

	var flags: Dictionary = flags_value
	if flags.has(player_id):
		return bool(flags[player_id])

	var player_key: String = str(player_id)
	if flags.has(player_key):
		return bool(flags[player_key])
	return false

func get_turn_action_int(turn_action_state: Dictionary, value_name: String, player_id: int) -> int:
	var values = turn_action_state.get(value_name, {})
	if !(values is Dictionary):
		return 0
	return int(values.get(player_id, values.get(str(player_id), 0)))
