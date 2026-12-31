extends RefCounted

var invalid_board_pos: Vector2 = Vector2(-1, -1)
var white_throne: Vector2 = BoardConfig.WHITE_THRONE
var black_throne: Vector2 = BoardConfig.BLACK_THRONE
var fragment_group_none: String = ""
var fragment_group_bottom: String = "bottom"
var fragment_group_top: String = "top"
var fragment_group_pending: String = "pending"
var default_piece_texture_provider: Callable
var stamp_piece_texture_provider: Callable

func configure(config: Dictionary) -> void:
	invalid_board_pos = config.get("invalid_board_pos", invalid_board_pos)
	white_throne = config.get("white_throne", white_throne)
	black_throne = config.get("black_throne", black_throne)
	fragment_group_none = str(config.get("fragment_group_none", fragment_group_none))
	fragment_group_bottom = str(config.get("fragment_group_bottom", fragment_group_bottom))
	fragment_group_top = str(config.get("fragment_group_top", fragment_group_top))
	fragment_group_pending = str(config.get("fragment_group_pending", fragment_group_pending))
	default_piece_texture_provider = config.get("default_piece_texture_provider", default_piece_texture_provider)
	stamp_piece_texture_provider = config.get("stamp_piece_texture_provider", stamp_piece_texture_provider)

func get_hand_names_from_state(player_hands: Dictionary, player_id: int) -> Array:
	if player_hands.has(player_id):
		return player_hands[player_id]
	var string_key: String = str(player_id)
	if player_hands.has(string_key):
		return player_hands[string_key]
	return []

func get_stamp_names_from_hand(stamps: Array[Stamp]) -> Array[String]:
	var names: Array[String] = []
	for stamp: Stamp in stamps:
		if stamp:
			names.append(stamp.stamp_name)
	return names

func parse_player_names(player_names: Dictionary, current_player_names: Dictionary) -> Dictionary:
	var parsed_names: Dictionary = current_player_names.duplicate()
	for player_id in [0, 1]:
		if player_names.has(player_id):
			parsed_names[player_id] = GameConfig.sanitize_player_name(str(player_names[player_id]))
			continue

		var string_key: String = str(player_id)
		if player_names.has(string_key):
			parsed_names[player_id] = GameConfig.sanitize_player_name(str(player_names[string_key]))

	return parsed_names

func parse_player_portraits(player_portraits: Dictionary, current_player_portraits: Dictionary) -> Dictionary:
	var parsed_portraits: Dictionary = current_player_portraits.duplicate()
	if parsed_portraits.is_empty():
		parsed_portraits = {
			0: PortraitLibrary.get_default_portrait_for_player_id(0),
			1: PortraitLibrary.get_default_portrait_for_player_id(1),
		}

	for player_id in [0, 1]:
		if player_portraits.has(player_id):
			parsed_portraits[player_id] = PortraitLibrary.config_from_data_or_default(player_portraits[player_id], player_id)
			continue

		var string_key: String = str(player_id)
		if player_portraits.has(string_key):
			parsed_portraits[player_id] = PortraitLibrary.config_from_data_or_default(player_portraits[string_key], player_id)

	return parsed_portraits

func parse_player_thrones(player_thrones: Dictionary) -> Dictionary:
	var parsed_thrones: Dictionary = {
		0: white_throne,
		1: black_throne,
	}
	if player_thrones.is_empty():
		return parsed_thrones

	for player_id in [0, 1]:
		if player_thrones.has(player_id):
			parsed_thrones[player_id] = BoardConfig.value_to_vector2(player_thrones[player_id], parsed_thrones[player_id])
			continue

		var string_key: String = str(player_id)
		if player_thrones.has(string_key):
			parsed_thrones[player_id] = BoardConfig.value_to_vector2(player_thrones[string_key], parsed_thrones[player_id])

	return parsed_thrones

func parse_board_effects(board_effects: Array) -> Array:
	var parsed_effects: Array = []
	for effect_value in board_effects:
		var effect: Dictionary = effect_value
		var parsed_squares: Array[Vector2] = []
		var square_values: Array = effect.get("squares", [])
		for square_value in square_values:
			var square_pos: Vector2 = BoardConfig.value_to_vector2(square_value, invalid_board_pos)
			if MoveRules.is_valid_position(square_pos):
				parsed_squares.append(square_pos)

		parsed_effects.append({
			"effect_type": str(effect.get("effect_type", "")),
			"squares": parsed_squares,
			"source_pos": BoardConfig.value_to_vector2(effect.get("source_pos", invalid_board_pos), invalid_board_pos),
		})

	return parsed_effects

func parse_last_move(last_move: Dictionary) -> Dictionary:
	if last_move.is_empty():
		return {}

	var from_pos: Vector2 = BoardConfig.value_to_vector2(last_move.get("from", invalid_board_pos), invalid_board_pos)
	var to_pos: Vector2 = BoardConfig.value_to_vector2(last_move.get("to", invalid_board_pos), invalid_board_pos)
	if !MoveRules.is_valid_position(from_pos) or !MoveRules.is_valid_position(to_pos) or from_pos == to_pos:
		return {}

	return {
		"from": from_pos,
		"to": to_pos,
		"player_id": int(last_move.get("player_id", -1)),
		"piece_color": int(last_move.get("piece_color", 0)),
		"visible_to_enemy": bool(last_move.get("visible_to_enemy", true)),
		"show_arrow": bool(last_move.get("show_arrow", true)),
		"captured_piece_color": int(last_move.get("captured_piece_color", 0)),
		"captured_stamp_name": str(last_move.get("captured_stamp_name", "")),
		"hidden_after_capture": bool(last_move.get("hidden_after_capture", false)),
		"piece_stamp_name": str(last_move.get("piece_stamp_name", "")),
		"shield_strike": bool(last_move.get("shield_strike", false)),
		"crown_only": bool(last_move.get("crown_only", false)),
		"move_id": int(last_move.get("move_id", -1)),
	}

func build_piece_state_from_server(pieces_data: Dictionary) -> Dictionary:
	var parsed_board: Array = BoardConfig.create_empty_board()
	var parsed_piece_objects: Dictionary = {}
	for pos in pieces_data:
		var data: Dictionary = pieces_data[pos]
		var piece_color: int = int(data.color)
		var piece_position: Vector2 = BoardConfig.value_to_vector2(data.position, invalid_board_pos)
		var piece: Piece = Piece.new(piece_position, piece_color)
		piece.hidden_from_viewer = bool(data.get("hidden_from_viewer", false))
		var stamp_name: String = str(data.stamp_name)
		if !stamp_name.is_empty():
			var stamp: Stamp = StampLibrary.duplicate_stamp(stamp_name)
			if stamp:
				if !str(data.get("print_id", "")).is_empty():
					stamp.set_meta("print_id", str(data.get("print_id", "")))
				piece.affix_stamp(stamp)
				piece.turns_remaining = int(data.turns_remaining)
				piece.protection_turns_remaining = int(data.get("protection_turns_remaining", -1))
				piece.shield_up = bool(data.get("shield_up", false))
				piece.shield_given = piece.shield_up
		# For every golem, not just stamped ones: a bare golem crowned this turn
		# waits it out too, and that is what lets the turn end on it.
		piece.exhausted_this_turn = bool(data.get("exhausted_this_turn", false))
		piece.respawn_cooldown_turns = int(data.get("respawn_cooldown_turns", 0))
		piece.has_crown = bool(data.get("has_crown", false))

		parsed_piece_objects[piece_position] = piece
		if MoveRules.is_valid_position(piece_position):
			parsed_board[piece_position.x][piece_position.y] = piece_color

	return {
		"board": parsed_board,
		"piece_objects": parsed_piece_objects,
	}

func get_turn_transition_from_server(was_white_turn: bool, current_turn: int, has_received_state: bool) -> Dictionary:
	var is_white_turn: bool = current_turn == 0
	var changed_turn: bool = was_white_turn != is_white_turn
	return {
		"is_white_turn": is_white_turn,
		"changed_turn": changed_turn,
		"should_emit_turn_ended": changed_turn and has_received_state,
		"server_ending_color": 1 if was_white_turn else -1,
	}

func parse_pending_respawn_arrival_animations(recent_pending_respawn_arrivals: Array) -> Array[Dictionary]:
	var animations: Array[Dictionary] = []
	for arrival_value in recent_pending_respawn_arrivals:
		if !(arrival_value is Dictionary):
			continue

		var arrival: Dictionary = arrival_value
		var respawn_pos: Vector2 = BoardConfig.value_to_vector2(arrival.get("respawn_pos", invalid_board_pos), invalid_board_pos)
		if !MoveRules.is_valid_position(respawn_pos):
			continue
		var piece_color: int = int(arrival.get("piece_color", 0))
		if piece_color == 0:
			continue

		animations.append({
			"player_id": int(arrival.get("player_id", BoardConfig.get_player_id_for_color(piece_color))),
			"piece_color": piece_color,
			"respawn_pos": respawn_pos,
			"fragment_group": fragment_group_bottom if int(arrival.get("respawn_cooldown_turns", 0)) > 0 else fragment_group_top,
		})
	return animations

func get_state_stamp_expiration_events(previous_snapshot: Dictionary, recent_stamp_expirations: Array, recent_bomb_effects: Array, piece_objects: Dictionary) -> Array[Dictionary]:
	var expiration_events: Array[Dictionary] = []
	var known_expirations: Dictionary = {}
	var forced_capture_positions: Dictionary = get_recent_effect_capture_positions(recent_bomb_effects)
	for expiration_value in recent_stamp_expirations:
		if !(expiration_value is Dictionary):
			continue

		var expiration: Dictionary = (expiration_value as Dictionary).duplicate(true)
		var board_pos: Vector2 = BoardConfig.value_to_vector2(expiration.get("piece_pos", invalid_board_pos), invalid_board_pos)
		var stamp_name: String = str(expiration.get("stamp_name", ""))
		if !MoveRules.is_valid_position(board_pos) or stamp_name.is_empty():
			continue

		expiration["piece_pos"] = board_pos
		expiration_events.append(expiration)
		known_expirations[get_stamp_expiration_signature(board_pos, stamp_name, int(expiration.get("player_id", -1)))] = true

	for position_value in previous_snapshot:
		var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if !MoveRules.is_valid_position(board_pos) or !piece_objects.has(board_pos):
			continue
		# A golem blown up and back on its own square lost its stamp with the rest of it.
		if forced_capture_positions.has(board_pos):
			continue

		var previous_state: Dictionary = previous_snapshot[position_value]
		var expired_stamp_name: String = str(previous_state.get("stamp_name", ""))
		if expired_stamp_name.is_empty():
			continue

		var piece: Piece = piece_objects[board_pos] as Piece
		if piece == null or piece.affixed_stamp != null:
			continue
		if int(previous_state.get("color", 0)) != piece.color:
			continue

		var player_id: int = BoardConfig.get_player_id_for_color(piece.color)
		var signature: String = get_stamp_expiration_signature(board_pos, expired_stamp_name, player_id)
		if known_expirations.has(signature):
			continue

		expiration_events.append({
			"player_id": player_id,
			"stamp_name": expired_stamp_name,
			"print_id": str(previous_state.get("print_id", "")),
			"piece_pos": board_pos,
		})
		known_expirations[signature] = true

	return expiration_events

func get_stamp_expiration_signature(piece_pos: Vector2, stamp_name: String, player_id: int) -> String:
	return "%d,%d:%d:%s" % [int(piece_pos.x), int(piece_pos.y), player_id, stamp_name]

func collect_piece_revert_animations(previous_snapshot: Dictionary, stamp_expiration_events: Array, piece_objects: Dictionary, has_received_state: bool, skip_visual_animations: bool) -> Array[Dictionary]:
	var animations: Array[Dictionary] = []
	if !has_received_state or skip_visual_animations:
		return animations

	var used_previous_positions: Dictionary = {}
	for expiration_value in stamp_expiration_events:
		if !(expiration_value is Dictionary):
			continue

		var expiration: Dictionary = expiration_value
		var board_pos: Vector2 = BoardConfig.value_to_vector2(expiration.get("piece_pos", invalid_board_pos), invalid_board_pos)
		if !MoveRules.is_valid_position(board_pos) or !piece_objects.has(board_pos):
			continue

		var expired_stamp_name: String = str(expiration.get("stamp_name", ""))
		if expired_stamp_name.is_empty():
			continue

		var piece: Piece = piece_objects[board_pos] as Piece
		if piece == null or piece.affixed_stamp != null:
			continue

		var expiration_player_id: int = int(expiration.get("player_id", -1))
		if expiration_player_id >= 0 and BoardConfig.get_player_id_for_color(piece.color) != expiration_player_id:
			continue

		var previous_state: Dictionary = find_previous_expiring_piece_state(
			previous_snapshot,
			used_previous_positions,
			piece.color,
			expired_stamp_name,
			board_pos
		)
		if previous_state.is_empty():
			continue

		animations.append({
			"position": board_pos,
			"start_texture": get_previous_state_texture(previous_state, piece.color),
		})

	return animations

## Pieces that stayed on their square with the same stamp and came out of this
## state with a different duration. Nothing but an effect changes a standing
## piece's count - one that raises or lowers durations, on one piece or on
## several at once - so each of these gets the same count-change animation a
## move gives the piece that made it. `moved_to` is that piece, left out here
## because its own move animation already shows its change.
##
## A standing piece whose stamp ran out in `stamp_expiration_events` had its
## count lowered to 0 by an effect: it is here too, `expires` set, its
## `start_texture` the stamped look it had, so its count is seen going down
## before it turns back.
func collect_state_duration_change_animations(previous_snapshot: Dictionary, piece_objects: Dictionary, moved_to: Vector2, has_received_state: bool, skip_visual_animations: bool, stamp_expiration_events: Array = []) -> Array[Dictionary]:
	var animations: Array[Dictionary] = []
	if !has_received_state or skip_visual_animations:
		return animations

	var expired_positions: Dictionary = {}
	for expiration_value in stamp_expiration_events:
		if expiration_value is Dictionary:
			expired_positions[BoardConfig.value_to_vector2((expiration_value as Dictionary).get("piece_pos", invalid_board_pos), invalid_board_pos)] = str((expiration_value as Dictionary).get("stamp_name", ""))

	for position_value in previous_snapshot:
		var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if !MoveRules.is_valid_position(board_pos) or board_pos == moved_to:
			continue
		var piece: Piece = piece_objects.get(board_pos, null) as Piece
		if piece == null or piece.hidden_from_viewer:
			continue

		var previous_state: Dictionary = previous_snapshot[position_value]
		if int(previous_state.get("color", 0)) != piece.color:
			continue
		if piece.affixed_stamp == null:
			var expired_stamp_name: String = str(previous_state.get("stamp_name", ""))
			var expired_from: int = int(previous_state.get("turns_remaining", 0))
			if expired_stamp_name.is_empty() or expired_positions.get(board_pos, "") != expired_stamp_name or expired_from <= 0:
				continue
			animations.append({
				"position": board_pos,
				"old_duration": expired_from,
				"new_duration": 0,
				"expires": true,
				"start_texture": get_previous_state_texture(previous_state, piece.color),
			})
			continue
		if str(previous_state.get("stamp_name", "")) != piece.affixed_stamp.stamp_name:
			continue
		var old_duration: int = int(previous_state.get("turns_remaining", piece.turns_remaining))
		if old_duration == piece.turns_remaining:
			continue

		animations.append({
			"position": board_pos,
			"old_duration": old_duration,
			"new_duration": piece.turns_remaining,
		})
	return animations

func find_previous_expiring_piece_state(previous_snapshot: Dictionary, used_previous_positions: Dictionary, piece_color: int, expired_stamp_name: String, preferred_pos: Vector2) -> Dictionary:
	if previous_snapshot.has(preferred_pos) and !used_previous_positions.has(preferred_pos):
		var preferred_state: Dictionary = previous_snapshot[preferred_pos]
		if int(preferred_state.get("color", 0)) == piece_color and str(preferred_state.get("stamp_name", "")) == expired_stamp_name:
			used_previous_positions[preferred_pos] = true
			return preferred_state

	for position_value in previous_snapshot:
		var previous_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if used_previous_positions.has(previous_pos):
			continue

		var previous_state: Dictionary = previous_snapshot[position_value]
		if int(previous_state.get("color", 0)) != piece_color:
			continue
		if str(previous_state.get("stamp_name", "")) != expired_stamp_name:
			continue

		used_previous_positions[previous_pos] = true
		return previous_state

	return {}

func get_previous_state_texture(previous_state: Dictionary, piece_color: int) -> Texture2D:
	var texture_value: Texture2D = previous_state.get("texture", null) as Texture2D
	if texture_value != null:
		return texture_value
	if default_piece_texture_provider.is_valid():
		return default_piece_texture_provider.call(piece_color) as Texture2D
	return null

func collect_state_piece_move_animation(previous_snapshot: Dictionary, piece_objects: Dictionary, current_last_move: Dictionary, has_received_state: bool, skip_visual_animations: bool, can_play_animation: bool) -> Dictionary:
	if !has_received_state or current_last_move.is_empty() or skip_visual_animations or !can_play_animation:
		return {}

	var from_pos: Vector2 = BoardConfig.value_to_vector2(current_last_move.get("from", invalid_board_pos), invalid_board_pos)
	var to_pos: Vector2 = BoardConfig.value_to_vector2(current_last_move.get("to", invalid_board_pos), invalid_board_pos)
	var visible_to_enemy: bool = bool(current_last_move.get("visible_to_enemy", true))
	# The opponent's piece took one of ours and is out of sight now - either
	# it was all along, so it was never in the snapshot to move from, or it
	# went the moment it struck. The capture is shown all the same, once: the
	# square it took is in the snapshot only on the sync that took it.
	var hidden_after_capture: bool = bool(current_last_move.get("hidden_after_capture", false))
	if !MoveRules.is_valid_position(from_pos) or !MoveRules.is_valid_position(to_pos) or from_pos == to_pos:
		return {}
	if bool(current_last_move.get("shield_strike", false)):
		return collect_shield_strike_animation(previous_snapshot, piece_objects, current_last_move, from_pos, to_pos)
	# A crowned golem out of sight: only its crown is seen going.
	if bool(current_last_move.get("crown_only", false)):
		return {"from": from_pos, "to": to_pos, "crown_only": true}
	if !piece_objects.has(to_pos):
		return {}
	if hidden_after_capture:
		if !previous_snapshot.has(to_pos) or int(previous_snapshot[to_pos].get("color", 0)) != int(current_last_move.get("captured_piece_color", 0)):
			return {}
	elif !previous_snapshot.has(from_pos):
		return {}

	var previous_state: Dictionary = previous_snapshot.get(from_pos, {})
	var previous_color: int = int(previous_state.get("color", current_last_move.get("piece_color", 0)))
	var current_piece: Piece = piece_objects[to_pos] as Piece
	if current_piece == null or previous_color == 0 or current_piece.color != previous_color:
		return {}

	var start_texture: Texture2D = get_previous_state_texture(previous_state, current_piece.color)
	if previous_state.is_empty():
		start_texture = get_piece_texture_for_stamp_name(str(current_last_move.get("piece_stamp_name", "")), current_piece.color)
	var move_animation := {
		"from": from_pos,
		"to": to_pos,
		"start_texture": start_texture,
		"hide_after_move": hidden_after_capture and current_piece.hidden_from_viewer,
		"visible_to_enemy": visible_to_enemy,
		"piece_color": current_piece.color,
	}
	# Only a count seen before the move can be shown changing: a piece that
	# was out of sight until it struck has none to start from.
	if previous_state.has("turns_remaining"):
		move_animation["old_duration"] = int(previous_state["turns_remaining"])
		move_animation["new_duration"] = current_piece.turns_remaining
	if previous_snapshot.has(to_pos):
		var captured_state: Dictionary = previous_snapshot[to_pos]
		var captured_color: int = int(captured_state.get("color", 0))
		if captured_color != 0 and captured_color != previous_color:
			move_animation["captured_texture"] = get_previous_state_texture(captured_state, captured_color)
			move_animation["captured_had_crown"] = bool(captured_state.get("has_crown", false))
			move_animation["captured_was_half"] = int(captured_state.get("respawn_cooldown_turns", 0)) > 0
	else:
		var hidden_captured_texture: Texture2D = get_hidden_captured_piece_texture(current_last_move)
		if hidden_captured_texture != null:
			move_animation["captured_texture"] = hidden_captured_texture
			move_animation["captured_reveal_from_invisibility"] = true
	return move_animation

## A strike on a shield: the striker, still on `from_pos`, flies at the
## shielded golem on `to_pos` and back. One the viewer cannot see is drawn for
## the blow from the stamp the host names, and goes out of sight again after.
func collect_shield_strike_animation(previous_snapshot: Dictionary, piece_objects: Dictionary, current_last_move: Dictionary, from_pos: Vector2, to_pos: Vector2) -> Dictionary:
	var striker: Piece = piece_objects.get(from_pos, null) as Piece
	if striker == null:
		return {}
	var hidden_striker: bool = bool(current_last_move.get("hidden_after_capture", false))
	var previous_state: Dictionary = previous_snapshot.get(from_pos, {})
	if previous_state.is_empty() and !hidden_striker:
		return {}
	if !previous_state.is_empty() and int(previous_state.get("color", 0)) != striker.color:
		return {}
	var start_texture: Texture2D = get_previous_state_texture(previous_state, striker.color)
	if previous_state.is_empty():
		start_texture = get_piece_texture_for_stamp_name(str(current_last_move.get("piece_stamp_name", "")), striker.color)
	var strike_animation := {
		"from": from_pos,
		"to": to_pos,
		"shield_strike": true,
		"start_texture": start_texture,
		"hide_after_move": hidden_striker and striker.hidden_from_viewer,
		"visible_to_enemy": bool(current_last_move.get("visible_to_enemy", true)),
		"piece_color": striker.color,
		"target_color": int((previous_snapshot.get(to_pos, {}) as Dictionary).get("color", 0)),
	}
	if previous_state.has("turns_remaining") and striker.affixed_stamp != null:
		strike_animation["old_duration"] = int(previous_state["turns_remaining"])
		strike_animation["new_duration"] = striker.turns_remaining
	return strike_animation

func get_hidden_captured_piece_texture(current_last_move: Dictionary) -> Texture2D:
	var captured_color: int = int(current_last_move.get("captured_piece_color", 0))
	if captured_color == 0:
		return null
	return get_piece_texture_for_stamp_name(str(current_last_move.get("captured_stamp_name", "")), captured_color)

## A piece the viewer was never shown, drawn from what the move says about it:
## the figure its stamp gives it when the stamp is named, the plain piece when
## it is not.
func get_piece_texture_for_stamp_name(stamp_name: String, piece_color: int) -> Texture2D:
	if !stamp_name.is_empty() and stamp_piece_texture_provider.is_valid():
		var stamp: Stamp = StampLibrary.get_stamp(stamp_name)
		if stamp != null:
			var stamp_texture: Texture2D = stamp_piece_texture_provider.call(stamp, piece_color) as Texture2D
			if stamp_texture != null:
				return stamp_texture

	if default_piece_texture_provider.is_valid():
		return default_piece_texture_provider.call(piece_color) as Texture2D
	return null

func get_hidden_stamp_counts_from_state(hidden_stamps: Array) -> Dictionary:
	var counts: Dictionary = {}
	for hidden_stamp_value in hidden_stamps:
		if !(hidden_stamp_value is Dictionary):
			continue

		var hidden_stamp_data: Dictionary = hidden_stamp_value
		var owner_player_id: int = int(hidden_stamp_data.get("owner_player_id", -1))
		var stamp_name: String = str(hidden_stamp_data.get("stamp_name", ""))
		if owner_player_id < 0 or stamp_name.is_empty():
			continue

		var signature: String = get_hidden_stamp_signature(owner_player_id, stamp_name)
		counts[signature] = int(counts.get(signature, 0)) + 1

	return counts

func get_new_hidden_stamp_counts(hidden_stamps: Array, previous_hidden_stamp_counts: Dictionary) -> Dictionary:
	var current_counts: Dictionary = get_hidden_stamp_counts_from_state(hidden_stamps)
	var new_counts: Dictionary = {}
	for signature in current_counts:
		var current_count: int = int(current_counts.get(signature, 0))
		var previous_count: int = int(previous_hidden_stamp_counts.get(signature, 0))
		var added_count: int = current_count - previous_count
		if added_count > 0:
			new_counts[signature] = added_count
	return new_counts

func get_hidden_stamp_signature(owner_player_id: int, stamp_name: String) -> String:
	return "%d:%s" % [owner_player_id, stamp_name]

func collect_state_affix_animations(previous_snapshot: Dictionary, piece_objects: Dictionary, hidden_stamps: Array, previous_hidden_stamp_counts: Dictionary, own_player_id: int, has_received_state: bool, skip_visual_animations: bool) -> Array[Dictionary]:
	var animations: Array[Dictionary] = []
	if !has_received_state or skip_visual_animations:
		return animations

	var animated_positions: Dictionary = {}
	for position_value in piece_objects:
		var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if !previous_snapshot.has(board_pos):
			continue

		var piece: Piece = piece_objects[position_value] as Piece
		if piece == null or piece.affixed_stamp == null:
			continue

		var previous_state: Dictionary = previous_snapshot[board_pos]
		if int(previous_state.get("color", 0)) != piece.color:
			continue
		if str(previous_state.get("stamp_name", "")) == piece.affixed_stamp.stamp_name:
			continue

		animations.append({
			"position": board_pos,
			"stamp": piece.affixed_stamp,
			"start_texture": get_previous_state_texture(previous_state, piece.color),
		})
		animated_positions[board_pos] = true

	append_hidden_invisibility_affix_animations(
		animations,
		animated_positions,
		previous_snapshot,
		piece_objects,
		hidden_stamps,
		previous_hidden_stamp_counts,
		own_player_id
	)

	return animations

func append_hidden_invisibility_affix_animations(animations: Array[Dictionary], animated_positions: Dictionary, previous_snapshot: Dictionary, piece_objects: Dictionary, hidden_stamps: Array, previous_hidden_stamp_counts: Dictionary, own_player_id: int) -> void:
	var used_positions: Dictionary = animated_positions.duplicate()
	var new_hidden_stamp_counts: Dictionary = get_new_hidden_stamp_counts(hidden_stamps, previous_hidden_stamp_counts)
	for hidden_stamp_value in hidden_stamps:
		if !(hidden_stamp_value is Dictionary):
			continue

		var hidden_stamp_data: Dictionary = hidden_stamp_value
		var owner_player_id: int = int(hidden_stamp_data.get("owner_player_id", -1))
		if owner_player_id < 0 or owner_player_id == own_player_id:
			continue

		var stamp_name: String = str(hidden_stamp_data.get("stamp_name", ""))
		var hidden_signature: String = get_hidden_stamp_signature(owner_player_id, stamp_name)
		var new_count: int = int(new_hidden_stamp_counts.get(hidden_signature, 0))
		if new_count <= 0:
			continue

		var stamp: Stamp = StampLibrary.duplicate_stamp(stamp_name)
		if stamp == null or stamp.effect_type != StampEffect.TYPE_INVISIBLE_TO_ENEMY:
			continue

		var piece_color: int = BoardConfig.get_color_for_player_id(owner_player_id)
		var hidden_pos: Vector2 = find_recently_hidden_piece_position(previous_snapshot, piece_objects, used_positions, piece_color)
		if hidden_pos == invalid_board_pos:
			continue

		var previous_state: Dictionary = previous_snapshot[hidden_pos]
		animations.append({
			"position": hidden_pos,
			"stamp": stamp,
			"start_texture": get_previous_state_texture(previous_state, piece_color),
			"piece_color": piece_color,
			"hide_after_affix": true,
		})
		used_positions[hidden_pos] = true
		new_hidden_stamp_counts[hidden_signature] = new_count - 1

func find_recently_hidden_piece_position(previous_snapshot: Dictionary, piece_objects: Dictionary, used_positions: Dictionary, piece_color: int) -> Vector2:
	for position_value in previous_snapshot:
		var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if !MoveRules.is_valid_position(board_pos) or used_positions.has(board_pos):
			continue
		if piece_objects.has(board_pos):
			var current_piece: Piece = piece_objects[board_pos] as Piece
			if current_piece == null or !current_piece.hidden_from_viewer:
				continue
			if current_piece.color != piece_color:
				continue

		var previous_state: Dictionary = previous_snapshot[position_value]
		if int(previous_state.get("color", 0)) != piece_color:
			continue
		var previous_stamp_name: String = str(previous_state.get("stamp_name", ""))
		if !previous_stamp_name.is_empty():
			continue
		return board_pos

	return invalid_board_pos

func collect_bomb_warning_animations(recent_bomb_effects: Array, previous_snapshot: Dictionary, has_received_state: bool, skip_visual_animations: bool) -> Array[Dictionary]:
	var animations: Array[Dictionary] = []
	if !has_received_state or skip_visual_animations:
		return animations

	var used_positions: Dictionary = {}
	for effect_value in recent_bomb_effects:
		if !(effect_value is Dictionary):
			continue

		var effect: Dictionary = effect_value
		# A shielded golem the blast reached is warned as well: its shield
		# takes the blast and pops once the warning is over.
		var affected_positions: Array = effect.get("affected_positions", []) + effect.get("shielded_positions", [])
		for position_value in affected_positions:
			var target_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
			if !MoveRules.is_valid_position(target_pos) or used_positions.has(target_pos):
				continue
			if !previous_snapshot.has(target_pos):
				continue

			used_positions[target_pos] = true
			animations.append({
				"target_pos": target_pos,
			})

	return animations

func collect_piece_shatter_animations(previous_snapshot: Dictionary, piece_objects: Dictionary, recent_bomb_effects: Array, recent_pending_respawn_queues: Array, current_last_move: Dictionary, has_received_state: bool, skip_visual_animations: bool) -> Array[Dictionary]:
	var animations: Array[Dictionary] = []
	if !has_received_state or skip_visual_animations:
		return animations

	var pending_respawn_source_positions: Dictionary = get_pending_respawn_queue_source_positions(recent_pending_respawn_queues)
	var forced_capture_positions: Dictionary = get_recent_effect_capture_positions(recent_bomb_effects)
	var respawn_targets_by_color: Dictionary = collect_new_respawn_targets_by_color(previous_snapshot, piece_objects, forced_capture_positions)
	var release_targets_by_color: Dictionary = collect_released_respawn_targets_by_color(previous_snapshot, piece_objects)
	var used_respawn_targets: Dictionary = {}
	var used_release_targets: Dictionary = {}
	for position_value in previous_snapshot:
		var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if !MoveRules.is_valid_position(board_pos):
			continue

		var previous_state: Dictionary = previous_snapshot[position_value]
		var previous_color: int = int(previous_state.get("color", 0))
		if previous_color == 0:
			continue

		var current_piece: Piece = piece_objects.get(board_pos, null) as Piece
		if current_piece != null and current_piece.color == previous_color:
			# The square looks unchanged, but the bomb took this golem: on a full home
			# row its own square is the only one free to come back to. Already locked,
			# it was rubble before and stays rubble.
			if forced_capture_positions.has(board_pos) and int(previous_state.get("respawn_cooldown_turns", 0)) <= 0:
				animations.append({
					"source_pos": board_pos,
					"respawn_pos": board_pos,
					"piece_color": previous_color,
					"fragment_group": fragment_group_bottom if current_piece.is_respawn_locked() else fragment_group_top,
				})
			continue

		var respawn_pos: Vector2 = get_unused_respawn_target_for_color(respawn_targets_by_color, used_respawn_targets, previous_color)
		var fragment_group: String = fragment_group_bottom
		if respawn_pos == invalid_board_pos:
			respawn_pos = get_unused_respawn_target_for_color(release_targets_by_color, used_release_targets, previous_color)
			fragment_group = fragment_group_top

		var was_replaced_by_enemy: bool = current_piece != null and current_piece.color != previous_color
		var was_forced_capture: bool = forced_capture_positions.has(board_pos)
		var was_queued_pending_respawn: bool = pending_respawn_source_positions.has(board_pos)
		if respawn_pos == invalid_board_pos and !was_replaced_by_enemy and !was_forced_capture and !was_queued_pending_respawn:
			continue
		if respawn_pos == invalid_board_pos:
			fragment_group = fragment_group_pending if was_queued_pending_respawn else fragment_group_none

		animations.append({
			"source_pos": board_pos,
			"respawn_pos": respawn_pos,
			"piece_color": previous_color,
			"fragment_group": fragment_group,
		})

	append_hidden_capture_shatter_animation(
		animations,
		current_last_move,
		previous_snapshot,
		piece_objects,
		respawn_targets_by_color,
		release_targets_by_color,
		used_respawn_targets,
		used_release_targets,
		pending_respawn_source_positions
	)
	return animations

func append_hidden_capture_shatter_animation(
	animations: Array[Dictionary],
	current_last_move: Dictionary,
	previous_snapshot: Dictionary,
	piece_objects: Dictionary,
	respawn_targets_by_color: Dictionary,
	release_targets_by_color: Dictionary,
	used_respawn_targets: Dictionary,
	used_release_targets: Dictionary,
	pending_respawn_source_positions: Dictionary
) -> void:
	if current_last_move.is_empty():
		return
	var source_pos: Vector2 = BoardConfig.value_to_vector2(current_last_move.get("to", invalid_board_pos), invalid_board_pos)
	if !MoveRules.is_valid_position(source_pos) or previous_snapshot.has(source_pos):
		return

	var captured_color: int = int(current_last_move.get("captured_piece_color", 0))
	if captured_color == 0:
		return
	var current_piece: Piece = piece_objects.get(source_pos, null) as Piece
	if current_piece == null or current_piece.color == captured_color:
		return
	# This is for one of ours taking a piece it could not see. A piece we
	# cannot see standing on the square means the capture was the other way
	# round, and it was shattered on the sync it happened.
	if current_piece.hidden_from_viewer:
		return

	var respawn_pos: Vector2 = get_unused_respawn_target_for_color(respawn_targets_by_color, used_respawn_targets, captured_color)
	var fragment_group: String = fragment_group_bottom
	if respawn_pos == invalid_board_pos:
		respawn_pos = get_unused_respawn_target_for_color(release_targets_by_color, used_release_targets, captured_color)
		fragment_group = fragment_group_top
	if respawn_pos == invalid_board_pos:
		fragment_group = fragment_group_pending if pending_respawn_source_positions.has(source_pos) else fragment_group_none

	animations.append({
		"source_pos": source_pos,
		"respawn_pos": respawn_pos,
		"piece_color": captured_color,
		"fragment_group": fragment_group,
	})

## Squares a golem broken elsewhere came back on. One blown up onto its own square
## is left out: it breaks there itself, and no other golem's pieces are headed for it.
func collect_new_respawn_targets_by_color(previous_snapshot: Dictionary, piece_objects: Dictionary, forced_capture_positions: Dictionary) -> Dictionary:
	var targets_by_color: Dictionary = {}
	for position_value in piece_objects:
		var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if !MoveRules.is_valid_position(board_pos):
			continue

		var piece: Piece = piece_objects[position_value] as Piece
		if piece == null or !piece.is_respawn_locked():
			continue

		var previous_state: Dictionary = previous_snapshot.get(board_pos, {})
		var previous_color: int = int(previous_state.get("color", 0))
		var previous_cooldown: int = int(previous_state.get("respawn_cooldown_turns", 0))
		if previous_color == piece.color and (previous_cooldown > 0 or forced_capture_positions.has(board_pos)):
			continue

		var targets: Array = targets_by_color.get(piece.color, [])
		targets.append(board_pos)
		targets_by_color[piece.color] = targets

	return targets_by_color

func collect_released_respawn_targets_by_color(previous_snapshot: Dictionary, piece_objects: Dictionary) -> Dictionary:
	var targets_by_color: Dictionary = {}
	for position_value in previous_snapshot:
		var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
		if !MoveRules.is_valid_position(board_pos):
			continue

		var previous_state: Dictionary = previous_snapshot[position_value]
		var previous_color: int = int(previous_state.get("color", 0))
		var previous_cooldown: int = int(previous_state.get("respawn_cooldown_turns", 0))
		if previous_color == 0 or previous_cooldown <= 0:
			continue

		var current_piece: Piece = piece_objects.get(board_pos, null) as Piece
		if current_piece == null or current_piece.color != previous_color or current_piece.is_respawn_locked():
			continue

		var targets: Array = targets_by_color.get(previous_color, [])
		targets.append(board_pos)
		targets_by_color[previous_color] = targets

	return targets_by_color

func get_pending_respawn_queue_source_positions(recent_pending_respawn_queues: Array) -> Dictionary:
	var positions: Dictionary = {}
	for queue_value in recent_pending_respawn_queues:
		if !(queue_value is Dictionary):
			continue

		var queue_event: Dictionary = queue_value
		var source_pos: Vector2 = BoardConfig.value_to_vector2(queue_event.get("source_pos", invalid_board_pos), invalid_board_pos)
		if MoveRules.is_valid_position(source_pos):
			positions[source_pos] = true
	return positions

func get_recent_effect_capture_positions(recent_bomb_effects: Array) -> Dictionary:
	var positions: Dictionary = {}
	for effect_value in recent_bomb_effects:
		if !(effect_value is Dictionary):
			continue

		var effect: Dictionary = effect_value
		var affected_positions: Array = effect.get("affected_positions", [])
		for position_value in affected_positions:
			var board_pos: Vector2 = BoardConfig.value_to_vector2(position_value, invalid_board_pos)
			if MoveRules.is_valid_position(board_pos):
				positions[board_pos] = true
	return positions

func get_unused_respawn_target_for_color(targets_by_color: Dictionary, used_targets: Dictionary, piece_color: int) -> Vector2:
	var targets: Array = targets_by_color.get(piece_color, [])
	for target_value in targets:
		var target_pos: Vector2 = BoardConfig.value_to_vector2(target_value, invalid_board_pos)
		if !MoveRules.is_valid_position(target_pos) or used_targets.has(target_pos):
			continue
		used_targets[target_pos] = true
		return target_pos
	return invalid_board_pos
