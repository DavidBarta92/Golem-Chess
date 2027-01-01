extends RefCounted
class_name AIStateSimulator

static func clone_pieces(source_pieces: Dictionary) -> Dictionary:
	var cloned_pieces: Dictionary = {}
	for position_value in source_pieces:
		var position: Vector2 = StampEffectResolver.as_vector2(position_value, Vector2(-1, -1))
		var piece: Piece = source_pieces[position_value] as Piece
		if piece == null:
			continue
		cloned_pieces[position] = clone_piece(piece)
	return cloned_pieces

static func clone_piece(piece: Piece) -> Piece:
	var cloned_piece: Piece = Piece.new(piece.position, piece.color)
	cloned_piece.affixed_stamp = piece.affixed_stamp
	cloned_piece.turns_remaining = piece.turns_remaining
	cloned_piece.exhausted_this_turn = piece.exhausted_this_turn
	cloned_piece.respawn_cooldown_turns = piece.respawn_cooldown_turns
	cloned_piece.protection_turns_remaining = piece.protection_turns_remaining
	cloned_piece.protection_skip_next_tick = piece.protection_skip_next_tick
	cloned_piece.shield_up = piece.shield_up
	cloned_piece.shield_given = piece.shield_given
	cloned_piece.has_crown = piece.has_crown
	return cloned_piece

static func clone_game_state(source_state: GameStateData) -> GameStateData:
	var cloned_state: GameStateData = GameStateData.new()
	if source_state == null:
		return cloned_state

	cloned_state.pieces = clone_pieces(source_state.pieces)
	cloned_state.player_decks = duplicate_stamp_list_dictionary(source_state.player_decks)
	cloned_state.player_initial_decks = duplicate_stamp_list_dictionary(source_state.player_initial_decks)
	cloned_state.player_hands = duplicate_stamp_list_dictionary(source_state.player_hands)
	cloned_state.player_codex_pages = duplicate_codex_pages_dictionary(source_state.player_codex_pages)
	cloned_state.current_page_index = source_state.current_page_index.duplicate()
	cloned_state.has_turned_page_this_turn = source_state.has_turned_page_this_turn.duplicate()
	cloned_state.spent_stamps = duplicate_spent_stamps_dictionary(source_state.spent_stamps)
	cloned_state.current_turn_player = source_state.current_turn_player
	cloned_state.completed_turn_counts = source_state.completed_turn_counts.duplicate()
	cloned_state.player_clock_seconds = source_state.player_clock_seconds.duplicate()
	cloned_state.crown_points = source_state.crown_points.duplicate()
	cloned_state.crown_points_required = source_state.crown_points_required
	cloned_state.crowned_this_turn = source_state.crowned_this_turn.duplicate()
	cloned_state.se_tenant_set_whole = source_state.se_tenant_set_whole.duplicate()
	cloned_state.player_thrones = duplicate_vector2_dictionary(source_state.player_thrones)
	cloned_state.board_effects = duplicate_board_effects(source_state.board_effects)
	cloned_state.recent_stamp_transfers = []
	cloned_state.recent_stamp_expirations = []
	cloned_state.recent_bomb_effects = []
	cloned_state.recent_effect_activations = []
	cloned_state.recent_pending_respawn_queues = []
	cloned_state.recent_pending_respawn_arrivals = []
	cloned_state.last_move = source_state.last_move.duplicate(true)
	cloned_state.pending_respawns = duplicate_pending_respawns(source_state.pending_respawns)
	cloned_state.affixed_stamp_this_turn = source_state.affixed_stamp_this_turn.duplicate()
	cloned_state.affixed_stamp_count_this_turn = source_state.affixed_stamp_count_this_turn.duplicate()
	cloned_state.moved_piece_this_turn = source_state.moved_piece_this_turn.duplicate()
	cloned_state.played_stamp_hand_slots_this_turn = duplicate_int_list_dictionary(source_state.played_stamp_hand_slots_this_turn)
	cloned_state.game_over = source_state.game_over
	cloned_state.winner_player = source_state.winner_player
	cloned_state.win_condition = source_state.win_condition
	cloned_state.match_logger = null
	cloned_state.match_record = null
	return cloned_state

## The match as `viewer_player_id` can know it, for the AI to plan by: as
## clone_game_state, but a golem of the other side's out of the viewer's sight
## is there only as far as a player would know of it - by its crown, which
## always shows, or by the viewer's own golems' dots, which react to a golem
## standing on or in the way of their moves (BoardMarkerController.show_dots).
## Such a golem is a bare one, its stamp, count and shield unknown; one that
## shows in neither way is not there at all. Kept or not, the viewer's own
## moves stay those the host allows.
static func create_view_for_player(source_state: GameStateData, viewer_player_id: int, board_size: int = BoardConfig.BOARD_SIZE) -> GameStateData:
	var view: GameStateData = clone_game_state(source_state)
	if source_state == null:
		return view
	var hidden: Array[Vector2] = []
	for position_value in view.pieces:
		var piece: Piece = view.pieces[position_value] as Piece
		if piece != null and !StampEffectResolver.is_piece_visible_to_player(piece, viewer_player_id):
			hidden.append(StampEffectResolver.as_vector2(position_value, Vector2(-1, -1)))
	if hidden.is_empty():
		return view

	var viewer_color: int = StampEffectResolver.get_color_for_player_id(viewer_player_id)
	var noticed: Dictionary = {}
	var no_stamps: Array[Stamp] = []
	for move: Dictionary in MoveRules.get_valid_turn_moves(view.pieces, viewer_color, no_stamps, false, board_size, view.board_effects):
		noticed[get_move_to(move)] = true
	var without_hidden: Dictionary = view.pieces.duplicate()
	for board_pos: Vector2 in hidden:
		without_hidden.erase(board_pos)
	for move: Dictionary in MoveRules.get_valid_turn_moves(without_hidden, viewer_color, no_stamps, false, board_size, view.board_effects):
		noticed[get_move_to(move)] = true

	for board_pos: Vector2 in hidden:
		var piece: Piece = view.get_piece(board_pos)
		if piece.has_crown or noticed.has(board_pos):
			piece.affixed_stamp = null
			piece.turns_remaining = 0
			piece.protection_turns_remaining = 0
			piece.protection_skip_next_tick = false
			piece.shield_up = false
			piece.shield_given = false
		else:
			view.remove_piece(board_pos)
	return view

static func duplicate_stamp_list_dictionary(source: Dictionary) -> Dictionary:
	var output: Dictionary = {}
	for key in source:
		var source_list: Array = source[key]
		var duplicated_list: Array = []
		for stamp_name_value in source_list:
			duplicated_list.append(str(stamp_name_value))
		output[key] = duplicated_list
	return output

static func duplicate_codex_pages_dictionary(source: Dictionary) -> Dictionary:
	var output: Dictionary = {}
	for key in source:
		var pages: Array = source[key]
		var duplicated_pages: Array = []
		for page_value in pages:
			var duplicated_page: Array = []
			if page_value is Array:
				for stamp_name_value in page_value:
					duplicated_page.append(str(stamp_name_value))
			duplicated_pages.append(duplicated_page)
		output[key] = duplicated_pages
	return output

static func duplicate_spent_stamps_dictionary(source: Dictionary) -> Dictionary:
	var output: Dictionary = {}
	for key in source:
		var source_list: Array = source[key]
		var duplicated_list: Array = []
		for value in source_list:
			if value is Dictionary:
				duplicated_list.append((value as Dictionary).duplicate(true))
		output[key] = duplicated_list
	return output

static func duplicate_int_list_dictionary(source: Dictionary) -> Dictionary:
	var output: Dictionary = {}
	for key in source:
		var source_list: Array = source[key]
		var duplicated_list: Array = []
		for value in source_list:
			duplicated_list.append(int(value))
		output[key] = duplicated_list
	return output

static func duplicate_vector2_dictionary(source: Dictionary) -> Dictionary:
	var output: Dictionary = {}
	for key in source:
		output[key] = StampEffectResolver.as_vector2(source[key], Vector2(-1, -1))
	return output

static func duplicate_board_effects(source_effects: Array) -> Array:
	var output: Array = []
	for effect_value in source_effects:
		var effect: Dictionary = effect_value
		var duplicated_squares: Array[Vector2] = []
		var squares: Array = effect.get("squares", [])
		for square_value in squares:
			duplicated_squares.append(StampEffectResolver.as_vector2(square_value, Vector2(-1, -1)))

		var duplicated_effect: Dictionary = {
			"effect_type": str(effect.get("effect_type", "")),
			"owner_player_id": int(effect.get("owner_player_id", -1)),
			"target_player_id": int(effect.get("target_player_id", -1)),
			"squares": duplicated_squares,
			"turns_remaining": int(effect.get("turns_remaining", -1)),
		}
		if bool(effect.get("skip_next_tick", false)):
			duplicated_effect["skip_next_tick"] = true
		output.append(duplicated_effect)
	return output

static func duplicate_pending_respawns(source: Dictionary) -> Dictionary:
	var output: Dictionary = {
		0: [],
		1: [],
	}
	for key in source:
		var source_list: Array = source[key]
		var duplicated_list: Array = []
		for piece_value in source_list:
			var piece: Piece = piece_value as Piece
			if piece != null:
				duplicated_list.append(clone_piece(piece))
		output[key] = duplicated_list
	return output

static func apply_turn_plan(source_state: GameStateData, player_id: int, plan: Dictionary, board_size: int = BoardConfig.BOARD_SIZE) -> GameStateData:
	var simulated_state: GameStateData = clone_game_state(source_state)
	if simulated_state.game_over:
		return simulated_state

	simulated_state.current_turn_player = player_id
	var actions: Array = plan.get("actions", [])
	for action_value in actions:
		var action: Dictionary = action_value
		match str(action.get("type", "")):
			"affix_stamp":
				apply_affix_action(simulated_state, player_id, action, board_size)
			"turn_page":
				apply_turn_page_action(simulated_state, player_id)
			"place_crown":
				apply_place_crown_action(simulated_state, player_id, action)
			"move_piece":
				apply_move_action(simulated_state, player_id, action, board_size)
			"end_turn":
				break

		if simulated_state.game_over:
			return simulated_state

	end_simulated_turn(simulated_state, player_id, board_size)
	return simulated_state

static func apply_affix_action(game_state: GameStateData, player_id: int, action: Dictionary, board_size: int) -> void:
	var piece_pos: Vector2 = StampEffectResolver.as_vector2(action.get("piece_pos", Vector2(-1, -1)), Vector2(-1, -1))
	var piece: Piece = game_state.get_piece(piece_pos)
	var stamp_name: String = str(action.get("stamp_name", ""))
	var stamp: Stamp = StampLibrary.get_stamp(stamp_name)
	if piece == null or stamp == null or !piece.can_receive_stamp(stamp):
		return

	var player_color: int = StampEffectResolver.get_color_for_player_id(player_id)
	if piece.color != player_color or !MoveRules.can_affix_stamp_for_turn(game_state.pieces, player_color, stamp):
		return

	var consumed_stamp: Dictionary = game_state.consume_current_page_stamp_by_name(player_id, stamp_name, int(action.get("hand_index", -1)))
	if consumed_stamp.is_empty():
		return
	var removed_hand_index: int = int(consumed_stamp.get("stamp_index", int(action.get("hand_index", -1))))
	record_played_stamp_hand_slot(game_state, player_id, removed_hand_index)
	game_state.affixed_stamp_this_turn[player_id] = true
	game_state.affixed_stamp_count_this_turn[player_id] = int(game_state.affixed_stamp_count_this_turn.get(player_id, 0)) + 1
	var affixed_stamp: Stamp = stamp.duplicate()
	affixed_stamp.set_meta("codex_owner_player_id", player_id)
	affixed_stamp.set_meta("codex_page_index", int(consumed_stamp.get("page_index", game_state.get_current_page_index(player_id))))
	affixed_stamp.set_meta("codex_stamp_index", int(consumed_stamp.get("stamp_index", removed_hand_index)))
	StampEffectResolver.cover_piece_stamp(game_state, player_id, piece, piece_pos)
	put_stamp_on(piece, affixed_stamp)
	simulate_trigger_effect(game_state, StampEffect.TRIGGER_ON_AFFIX, player_id, piece, piece_pos, affixed_stamp, board_size)
	if game_state.game_over:
		return
	StampEffectResolver.resolve_symbol_count_trigger(game_state, player_id, piece, piece_pos, affixed_stamp, board_size)
	game_state.refresh_se_tenant_crown_points()

## Piece.affix_stamp without its log line, which the search would write
## thousands of times a turn: the stamp, its full count, spent for the turn,
## and a shield of its own still to give.
static func put_stamp_on(piece: Piece, stamp: Stamp) -> void:
	piece.affixed_stamp = stamp
	piece.turns_remaining = stamp.duration
	piece.exhausted_this_turn = true
	piece.shield_up = false
	piece.shield_given = false

static func apply_turn_page_action(game_state: GameStateData, player_id: int) -> void:
	if game_state == null:
		return
	game_state.turn_page(player_id)

static func apply_place_crown_action(game_state: GameStateData, player_id: int, action: Dictionary) -> void:
	if game_state == null:
		return
	var piece_pos: Vector2 = StampEffectResolver.as_vector2(action.get("piece_pos", Vector2(-1, -1)), Vector2(-1, -1))
	if game_state.place_crown(player_id, piece_pos):
		StampEffectResolver.resolve_crown_trigger(game_state, player_id, piece_pos)
		game_state.refresh_se_tenant_crown_points()

static func apply_move_action(game_state: GameStateData, player_id: int, action: Dictionary, board_size: int) -> void:
	if bool(game_state.moved_piece_this_turn.get(player_id, false)):
		return

	var from_pos: Vector2 = StampEffectResolver.as_vector2(action.get("from", Vector2(-1, -1)), Vector2(-1, -1))
	var to_pos: Vector2 = StampEffectResolver.as_vector2(action.get("to", Vector2(-1, -1)), Vector2(-1, -1))
	var moving_piece: Piece = game_state.get_piece(from_pos)
	if moving_piece == null:
		return

	# As on the host (handle_shield_strike): the shield breaks, the striker
	# stays and its stamp gives the step, and no effect goes off.
	if MoveRules.is_shield_strike_target(game_state.get_piece(to_pos), StampEffectResolver.get_color_for_player_id(player_id)):
		game_state.get_piece(to_pos).break_shield()
		game_state.moved_piece_this_turn[player_id] = true
		consume_moved_piece_duration(game_state, player_id, moving_piece, from_pos, board_size)
		return

	var captured_piece: Piece = game_state.get_piece(to_pos)
	var captured_player_id: int = BoardConfig.get_player_id_for_color(captured_piece.color) if captured_piece != null else -1
	var captured_stamp: Stamp = captured_piece.affixed_stamp if captured_piece != null else null
	if captured_piece != null:
		handle_captured_piece_stamp(game_state, captured_piece, captured_player_id, to_pos)
	game_state.remove_piece(from_pos)
	moving_piece.position = to_pos
	game_state.set_piece(to_pos, moving_piece)
	game_state.moved_piece_this_turn[player_id] = true
	# As on the host: the captured stamp's on_captured effect fires with the
	# capturing golem on its square, and a bomb there ends the move.
	if captured_stamp != null:
		simulate_trigger_effect(game_state, StampEffect.TRIGGER_ON_CAPTURED, captured_player_id, captured_piece, to_pos, captured_stamp, board_size, {
			"capturing_piece": moving_piece,
			"capturing_piece_pos": to_pos,
		})
		if game_state.game_over:
			return
	if captured_piece != null:
		respawn_captured_piece(game_state, captured_piece, captured_player_id)
	StampEffectResolver.resolve_pending_respawns_for_all_players(game_state)
	if game_state.get_piece(to_pos) != moving_piece:
		return

	var opponent_throne: Vector2 = StampEffectResolver.get_throne_for_player(game_state, 1 - player_id)
	if is_crown_carrier_of(moving_piece, player_id) && to_pos == opponent_throne:
		game_state.game_over = true
		game_state.winner_player = player_id
		game_state.win_condition = "base_reached"
		return

	if moving_piece.affixed_stamp != null:
		var moving_stamp: Stamp = moving_piece.affixed_stamp
		if captured_piece != null:
			simulate_trigger_effect(game_state, StampEffect.TRIGGER_ON_CAPTURE, player_id, moving_piece, to_pos, moving_stamp, board_size, {
				"captured_piece": captured_piece,
				"captured_piece_pos": to_pos,
			})
			if game_state.game_over:
				return
		else:
			# A capturing step does not set off the on_move effect.
			simulate_trigger_effect(game_state, StampEffect.TRIGGER_ON_MOVE, player_id, moving_piece, to_pos, moving_stamp, board_size, {
				"from_pos": from_pos,
				"to_pos": to_pos,
			})
			if game_state.game_over:
				return

	consume_moved_piece_duration(game_state, player_id, moving_piece, to_pos, board_size)

static func simulate_trigger_effect(
	game_state: GameStateData,
	trigger: String,
	player_id: int,
	piece: Piece,
	source_pos: Vector2,
	stamp: Stamp,
	board_size: int,
	extra_context: Dictionary = {}
) -> void:
	if stamp == null or !stamp.has_effect() or stamp.effect_trigger != trigger:
		return

	var context: Dictionary = {
		"player_id": player_id,
		"piece": piece,
		"piece_pos": source_pos,
		"stamp": stamp,
	}
	for key in extra_context:
		context[key] = extra_context[key]

	StampEffectResolver.resolve_trigger(trigger, game_state, context, board_size)

static func end_simulated_turn(game_state: GameStateData, player_id: int, board_size: int) -> void:
	if game_state.game_over:
		return

	game_state.current_turn_player = player_id
	game_state.played_stamp_hand_slots_this_turn[player_id] = []
	clear_piece_exhaustion_for_player(game_state, player_id)
	game_state.completed_turn_counts[player_id] = int(game_state.completed_turn_counts.get(player_id, 0)) + 1
	game_state.refresh_se_tenant_crown_points()
	game_state.switch_turn()
	StampEffectResolver.tick_board_effects(game_state)
	StampEffectResolver.tick_piece_protection_windows(game_state)
	finish_if_player_has_no_valid_turn(game_state, game_state.current_turn_player, board_size)

## Mirrors NetworkGameHost.finish_if_player_has_no_valid_turn: a player who
## starts a turn without a single legal action loses on the spot. Without it the
## search can neither aim for starving the opponent nor see its own stall coming.
static func finish_if_player_has_no_valid_turn(game_state: GameStateData, player_id: int, board_size: int) -> void:
	if game_state.game_over or player_has_valid_turn_action(game_state, player_id, board_size):
		return
	game_state.game_over = true
	game_state.winner_player = 1 - player_id
	game_state.win_condition = "no_valid_move"

## Mirrors NetworkGameHost.player_has_valid_turn_action at the start of a turn.
static func player_has_valid_turn_action(game_state: GameStateData, player_id: int, board_size: int) -> bool:
	var player_color: int = StampEffectResolver.get_color_for_player_id(player_id)
	var is_first_turn: bool = int(game_state.completed_turn_counts.get(player_id, 0)) == 0
	if !is_first_turn and MoveRules.has_valid_piece_move(game_state.pieces, player_color, board_size, game_state.board_effects):
		return true
	if MoveRules.can_affix_any_stamp(game_state.pieces, player_color, get_hand_stamps_from_state(game_state, player_id)):
		return true
	if game_state.can_turn_page(player_id):
		return true
	if is_first_turn:
		return false
	if game_state.can_place_crown(player_id):
		return true
	return MoveRules.has_frozen_movable_piece(game_state.pieces, player_color, board_size, game_state.board_effects)

## Placing the crown is the one legal thing left, so the player has to do it,
## worth it or not: no other action closes the turn (rulebook 4.3).
static func is_crown_the_only_action(game_state: GameStateData, player_id: int, board_size: int) -> bool:
	if !game_state.can_place_crown(player_id):
		return false
	var player_color: int = StampEffectResolver.get_color_for_player_id(player_id)
	if MoveRules.has_valid_piece_move(game_state.pieces, player_color, board_size, game_state.board_effects):
		return false
	if MoveRules.can_affix_any_stamp(game_state.pieces, player_color, get_hand_stamps_from_state(game_state, player_id)):
		return false
	if game_state.can_turn_page(player_id):
		return false
	return !MoveRules.has_frozen_movable_piece(game_state.pieces, player_color, board_size, game_state.board_effects)

static func clear_piece_exhaustion_for_player(game_state: GameStateData, player_id: int) -> void:
	var player_color: int = StampEffectResolver.get_color_for_player_id(player_id)
	for position_value in game_state.pieces:
		var piece: Piece = game_state.pieces[position_value] as Piece
		if piece != null and piece.color == player_color:
			if piece.is_respawn_locked():
				continue
			piece.exhausted_this_turn = false

static func record_played_stamp_hand_slot(game_state: GameStateData, player_id: int, current_hand_index: int) -> void:
	var played_slots: Array = game_state.played_stamp_hand_slots_this_turn.get(player_id, [])
	played_slots.append(get_original_hand_slot_for_play(game_state, player_id, current_hand_index))
	game_state.played_stamp_hand_slots_this_turn[player_id] = played_slots

static func get_original_hand_slot_for_play(game_state: GameStateData, player_id: int, current_hand_index: int) -> int:
	var played_slots: Array = game_state.played_stamp_hand_slots_this_turn.get(player_id, [])
	for candidate in range(current_hand_index, DeckManager.HAND_SIZE):
		if played_slots.has(candidate):
			continue

		var previous_slots_before_candidate: int = 0
		for slot_value in played_slots:
			if int(slot_value) < candidate:
				previous_slots_before_candidate += 1
		if candidate - previous_slots_before_candidate == current_hand_index:
			return candidate
	return clampi(current_hand_index, 0, DeckManager.HAND_SIZE - 1)

static func handle_expired_returner_stamp(game_state: GameStateData, player_id: int, expired_stamp: Stamp, piece_pos: Vector2) -> void:
	StampEffectResolver.return_stamp_to_owner_deck(game_state, player_id, expired_stamp.stamp_name, piece_pos, "expired_returner", expired_stamp)

static func handle_captured_piece_stamp(game_state: GameStateData, captured_piece: Piece, captured_player_id: int, piece_pos: Vector2) -> void:
	if captured_piece == null or captured_piece.affixed_stamp == null:
		return

	var captured_stamp: Stamp = captured_piece.affixed_stamp
	var captured_was_returner: bool = StampEffectResolver.is_returner_piece(captured_piece)
	if captured_was_returner:
		StampEffectResolver.return_stamp_to_owner_deck(game_state, captured_player_id, captured_stamp.stamp_name, piece_pos, "effect_capture", captured_stamp)

	captured_piece.detach_stamp()

static func respawn_captured_piece(game_state: GameStateData, captured_piece: Piece, captured_player_id: int) -> bool:
	return StampEffectResolver.respawn_captured_piece(game_state, captured_piece, captured_player_id)

static func release_pending_respawn_piece(game_state: GameStateData, player_id: int) -> bool:
	return StampEffectResolver.release_pending_respawn_piece(game_state, player_id)

static func get_random_empty_home_position(game_state: GameStateData, player_id: int) -> Vector2:
	return StampEffectResolver.get_random_empty_home_position(game_state, player_id)

static func consume_moved_piece_duration(game_state: GameStateData, player_id: int, piece: Piece, piece_pos: Vector2, board_size: int) -> void:
	if piece == null or piece.affixed_stamp == null:
		return

	var expired_stamp: Stamp = piece.use_turn()
	if expired_stamp == null:
		return

	if MoveRules.is_returner_stamp(expired_stamp):
		handle_expired_returner_stamp(game_state, player_id, expired_stamp, piece_pos)
		return

	simulate_trigger_effect(game_state, StampEffect.TRIGGER_ON_EXPIRE, player_id, piece, piece_pos, expired_stamp, board_size)

static func apply_candidate_to_pieces(source_pieces: Dictionary, move: Dictionary) -> Dictionary:
	var simulated_pieces: Dictionary = clone_pieces(source_pieces)
	var from_pos: Vector2 = get_move_from(move)
	var to_pos: Vector2 = get_move_to(move)
	var moving_piece: Piece = simulated_pieces.get(from_pos, null) as Piece
	if moving_piece == null:
		return simulated_pieces

	if bool(move.get("requires_affix", false)):
		var stamp: Stamp = move.get("stamp", null) as Stamp
		if stamp != null:
			put_stamp_on(moving_piece, stamp)

	var captured_piece: Piece = simulated_pieces.get(to_pos, null) as Piece
	if is_shield_strike(simulated_pieces, move):
		captured_piece.break_shield()
		moving_piece.use_turn()
		return simulated_pieces
	simulated_pieces.erase(from_pos)
	moving_piece.position = to_pos
	simulated_pieces[to_pos] = moving_piece
	moving_piece.use_turn()
	if captured_piece != null:
		var captured_stamp: Stamp = captured_piece.detach_stamp()
		if is_on_captured_bomb(captured_stamp):
			blow_up_pieces(simulated_pieces, captured_stamp, to_pos, captured_piece.color)
		respawn_captured_piece_in_pieces(simulated_pieces, captured_piece)
	return simulated_pieces

static func is_on_captured_bomb(stamp: Stamp) -> bool:
	return stamp != null and stamp.effect_type == StampEffect.TYPE_BOMB and stamp.effect_trigger == StampEffect.TRIGGER_ON_CAPTURED

## Whether taking the golem at the move's target sets off a bomb that takes the
## capturing golem with it: an on_captured bomb covering its own square.
static func capture_blows_up_capturer(pieces: Dictionary, move: Dictionary) -> bool:
	var captured_piece: Piece = get_captured_piece(pieces, move)
	if captured_piece == null or !is_on_captured_bomb(captured_piece.affixed_stamp):
		return false
	var to_pos: Vector2 = get_move_to(move)
	return StampEffectResolver.get_effect_squares_unfiltered(captured_piece.affixed_stamp, to_pos, captured_piece.color).has(to_pos)

## apply_candidate_to_pieces' share of StampEffectResolver.resolve_bomb: the
## golems on the bomb's squares go back to their home rows, and their own
## on_captured bombs go off in turn.
static func blow_up_pieces(pieces: Dictionary, stamp: Stamp, source_pos: Vector2, effect_color: int) -> void:
	for square: Vector2 in StampEffectResolver.get_effect_squares(stamp, source_pos, BoardConfig.BOARD_SIZE, effect_color):
		var target_piece: Piece = pieces.get(square, null) as Piece
		if target_piece == null:
			continue
		# A shield takes the blast for its golem, and breaks.
		if target_piece.has_shield():
			target_piece.break_shield()
			continue
		pieces.erase(square)
		var target_stamp: Stamp = target_piece.detach_stamp()
		if is_on_captured_bomb(target_stamp):
			blow_up_pieces(pieces, target_stamp, square, target_piece.color)
		respawn_captured_piece_in_pieces(pieces, target_piece)

static func respawn_captured_piece_in_pieces(pieces: Dictionary, captured_piece: Piece) -> bool:
	if captured_piece == null:
		return false

	captured_piece.has_crown = false
	var player_id: int = BoardConfig.get_player_id_for_color(captured_piece.color)
	if release_pending_respawn_piece_in_pieces(pieces, player_id):
		return true

	var home_row: int = BoardConfig.get_home_row_for_player_id(player_id)
	var empty_positions: Array[Vector2] = []
	for col in BoardConfig.BOARD_SIZE:
		var pos: Vector2 = Vector2(home_row, col)
		if !pieces.has(pos) and pos != BoardConfig.WHITE_THRONE and pos != BoardConfig.BLACK_THRONE:
			empty_positions.append(pos)

	if empty_positions.is_empty():
		return false

	var respawn_pos: Vector2 = empty_positions[randi() % empty_positions.size()]
	captured_piece.position = respawn_pos
	captured_piece.set_respawn_cooldown(GameConfig.RESPAWN_COOLDOWN_OWN_TURNS)
	pieces[respawn_pos] = captured_piece
	return true

static func release_pending_respawn_piece_in_pieces(pieces: Dictionary, player_id: int) -> bool:
	var player_color: int = StampEffectResolver.get_color_for_player_id(player_id)
	for position_value in pieces:
		var piece: Piece = pieces[position_value] as Piece
		if piece != null and piece.color == player_color and piece.is_respawn_locked():
			piece.set_respawn_cooldown(0)
			return true
	return false

static func get_move_from(move: Dictionary) -> Vector2:
	return StampEffectResolver.as_vector2(move.get("from", Vector2(-1, -1)), Vector2(-1, -1))

static func get_move_to(move: Dictionary) -> Vector2:
	return StampEffectResolver.as_vector2(move.get("to", Vector2(-1, -1)), Vector2(-1, -1))

static func get_stamp_for_candidate(pieces: Dictionary, move: Dictionary) -> Stamp:
	var move_stamp: Stamp = move.get("stamp", null) as Stamp
	if move_stamp != null:
		return move_stamp

	var from_pos: Vector2 = get_move_from(move)
	var piece: Piece = pieces.get(from_pos, null) as Piece
	if piece == null:
		return null
	return piece.affixed_stamp

## The golem the move takes: none where it only strikes a shield.
static func get_captured_piece(pieces: Dictionary, move: Dictionary) -> Piece:
	var to_pos: Vector2 = get_move_to(move)
	var target: Piece = pieces.get(to_pos, null) as Piece
	if target != null and target.has_shield():
		return null
	return target

## Whether the move strikes a shielded golem of the other side's: the shield
## breaks and the striker stays where it was.
static func is_shield_strike(pieces: Dictionary, move: Dictionary) -> bool:
	var mover: Piece = pieces.get(get_move_from(move), null) as Piece
	var target: Piece = pieces.get(get_move_to(move), null) as Piece
	return mover != null and target != null and target.color != mover.color and target.has_shield()

static func find_crowned_position(pieces: Dictionary, player_id: int) -> Vector2:
	for position_value in pieces:
		var piece: Piece = pieces[position_value] as Piece
		if is_crown_carrier_of(piece, player_id):
			return StampEffectResolver.as_vector2(position_value, Vector2(-1, -1))
	return Vector2(-1, -1)

## Whether the move is made by the player's own crowned golem - the only one
## that wins by stepping onto the enemy throne. A golem of theirs the opponent
## moves through a shared stamp does not count for the opponent.
static func is_own_crown_candidate(pieces: Dictionary, move: Dictionary, player_id: int) -> bool:
	return is_crown_carrier_of(pieces.get(get_move_from(move), null) as Piece, player_id)

## Whether the move wins the game: the player's crowned golem steps onto the
## opponent's throne and is not blown up there by the golem it takes.
static func is_throne_win_move(pieces: Dictionary, move: Dictionary, player_id: int, opponent_throne: Vector2) -> bool:
	return get_move_to(move) == opponent_throne and is_own_crown_candidate(pieces, move, player_id) and !capture_blows_up_capturer(pieces, move)

static func is_crown_carrier_of(piece: Piece, player_id: int) -> bool:
	return piece != null and piece.has_crown and piece.color == StampEffectResolver.get_color_for_player_id(player_id)

static func get_hand_stamps_from_state(game_state: GameStateData, player_id: int) -> Array[Stamp]:
	var hand_stamps: Array[Stamp] = []
	if game_state == null or !game_state.player_hands.has(player_id):
		return hand_stamps

	var hand_stamp_names: Array = game_state.player_hands[player_id]
	for stamp_name_value in hand_stamp_names:
		var stamp_name: String = str(stamp_name_value)
		var stamp: Stamp = StampLibrary.get_stamp(stamp_name)
		if stamp != null:
			hand_stamps.append(stamp)
	return hand_stamps

static func is_square_threatened(
	pieces: Dictionary,
	target_pos: Vector2,
	attacker_player_id: int,
	hand_stamps: Array[Stamp],
	board_effects: Array,
	board_size: int
) -> bool:
	var attacker_color: int = StampEffectResolver.get_color_for_player_id(attacker_player_id)
	# A shield does not let its golem be taken this turn: a blow only breaks it.
	var standing: Piece = pieces.get(target_pos, null) as Piece
	if standing != null and standing.color != attacker_color and standing.has_shield():
		return false
	var valid_moves: Array[Dictionary] = MoveRules.get_valid_turn_moves(
		pieces,
		attacker_color,
		hand_stamps,
		true,
		board_size,
		board_effects
	)

	for move: Dictionary in valid_moves:
		if get_move_to(move) == target_pos:
			return true
	return false
