extends RefCounted

var match_board
var board_size: int = BoardConfig.BOARD_SIZE

func configure(config: Dictionary) -> void:
	match_board = config.get("match_board", match_board)
	board_size = int(config.get("board_size", board_size))

func get_moves(selected: Vector2) -> Array:
	if match_board == null:
		return []

	if match_board.piece_objects.has(selected):
		var piece: Piece = match_board.piece_objects[selected] as Piece
		if piece.can_move():
			DebugLog.info("Using stamp movement: %s" % piece.get_info())
			return get_stamp_based_moves(selected, piece, get_move_preview_player_id(selected, piece))
		else:
			DebugLog.info("No usable stamp on this piece.")
			return []

	return []

func get_move_preview_player_id(piece_position: Vector2, piece: Piece) -> int:
	var own_player_id: int = match_board.get_own_player_id()
	if match_board.can_control_current_turn() && match_board.can_player_control_piece_at(piece_position, own_player_id):
		return own_player_id
	return BoardConfig.get_player_id_for_color(piece.color)

func get_stamp_based_moves(piece_position: Vector2, piece: Piece, player_id: int) -> Array:
	var valid_moves: Array[Vector2] = MoveRules.get_piece_moves_for_player(match_board.piece_objects, piece_position, player_id, board_size, match_board.current_board_effects)
	valid_moves = filter_tutorial_move_targets(piece_position, valid_moves, piece.color)
	DebugLog.info("  Valid moves: %s" % [valid_moves])
	return valid_moves

## The squares the piece on `piece_position` would reach but for golems the
## viewer cannot see - standing there, or in the way - and cannot now. The dots
## show them as spent marks: something is there, though nothing shows.
func get_hidden_blocked_moves(piece_position: Vector2, moves: Array) -> Array[Vector2]:
	var blocked: Array[Vector2] = []
	if match_board == null or !match_board.piece_objects.has(piece_position):
		return blocked
	var piece: Piece = match_board.piece_objects[piece_position] as Piece
	if piece == null or !piece.can_move():
		return blocked
	var without_hidden: Dictionary = {}
	for board_pos in match_board.piece_objects:
		var other: Piece = match_board.piece_objects[board_pos] as Piece
		if other != null and other.hidden_from_viewer and board_pos != piece_position:
			continue
		without_hidden[board_pos] = other
	if without_hidden.size() == match_board.piece_objects.size():
		return blocked
	var player_id: int = get_move_preview_player_id(piece_position, piece)
	var open_moves: Array[Vector2] = MoveRules.get_piece_moves_for_player(without_hidden, piece_position, player_id, board_size, match_board.current_board_effects)
	for to_pos: Vector2 in filter_tutorial_move_targets(piece_position, open_moves, piece.color):
		if !moves.has(to_pos):
			blocked.append(to_pos)
	return blocked

func filter_tutorial_move_targets(from_pos: Vector2, candidate_moves: Array[Vector2], owner_color: int) -> Array[Vector2]:
	if !match_board.tutorial_constraints_enabled:
		return candidate_moves

	var filtered_moves: Array[Vector2] = []
	for to_pos: Vector2 in candidate_moves:
		if match_board.get_tutorial_match_adapter().is_action_allowed(match_board.TUTORIAL_ACTION_MOVE_PIECE, {
			"owner_color": owner_color,
			"from_pos": from_pos,
			"to_pos": to_pos,
		}):
			filtered_moves.append(to_pos)
	return filtered_moves
