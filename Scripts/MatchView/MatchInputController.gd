extends RefCounted

const INVALID_PENDING_MOVE: Vector2 = Vector2(-1, -1)

var match_board
var move_ends_turn_dialog: MoveEndsTurnDialog
var _pending_move_from: Vector2 = INVALID_PENDING_MOVE
var _pending_move_to: Vector2 = INVALID_PENDING_MOVE
var invalid_board_pos: Vector2 = Vector2(-1, -1)
var main_menu_scene: String = "res://Scenes/MainMenu.tscn"

func configure(config: Dictionary) -> void:
	match_board = config.get("match_board", match_board)
	invalid_board_pos = config.get("invalid_board_pos", invalid_board_pos)
	main_menu_scene = str(config.get("main_menu_scene", main_menu_scene))

## Debug builds: Ctrl+Shift+W wins the match being played on the spot, the
## host ending it as it does when a clock runs out. For showing what comes
## after a fight (the result, the rewards, the story's next beat) without
## playing it out. Single player only, and never the tutorial or a puzzle,
## which play to their own script.
func _is_debug_win_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	return OS.is_debug_build() and key != null and key.pressed and !key.echo and key.keycode == KEY_W and key.ctrl_pressed and key.shift_pressed

func _debug_win_match() -> void:
	var host = GameController.current_game_host
	if host == null or !GameConfig.is_singleplayer or host.is_local_scripted_match():
		return
	if host.game_state == null or host.game_state.game_over:
		return
	DebugLog.info("Debug win: player %d wins on Ctrl+Shift+W." % match_board.get_own_player_id())
	host.finish_game(match_board.get_own_player_id(), "debug_win")
	host.broadcast_full_state()

func process(delta: float) -> void:
	update_hovered_piece()
	match_board.get_turn_hud_controller().update_turn_timer(delta)
	match_board.get_turn_hud_controller().arrange_turn_timer_ui()

func select_piece_for_action(piece_pos: Vector2) -> bool:
	var player_id: int = match_board.get_own_player_id()
	if !match_board.can_player_control_piece_at(piece_pos, player_id):
		return false
	if !match_board.get_tutorial_match_adapter().is_action_allowed(match_board.TUTORIAL_ACTION_SELECT_PIECE, {
		"owner_color": match_board.get_controllable_color(),
		"player_id": player_id,
		"piece_pos": piece_pos,
	}, true):
		return false

	match_board.selected_piece = piece_pos
	match_board.state = true
	match_board.piece_selected.emit(piece_pos, player_id)
	show_options()
	return match_board.state

func try_move_selected_piece(target_pos: Vector2) -> bool:
	if !match_board.state or !match_board.moves.has(target_pos):
		return false
	if !match_board.get_tutorial_match_adapter().is_action_allowed(match_board.TUTORIAL_ACTION_MOVE_PIECE, {
		"owner_color": match_board.get_controllable_color(),
		"player_id": match_board.get_own_player_id(),
		"from_pos": match_board.selected_piece,
		"to_pos": target_pos,
	}, true):
		return false

	# A move ends the turn. If a stamp could still have gone on a golem, say so
	# before spending it; the move waits on the answer.
	if match_board.get_turn_flow_controller().should_warn_before_move():
		ask_before_move(match_board.selected_piece, target_pos)
		return true

	send_move_action(match_board.selected_piece, target_pos)
	return true

## Holds the move while the player decides. Cancelling simply drops it, which
## leaves the turn open and the stamp still in hand - the piece has not gone
## anywhere, so there is nothing to put back.
func ask_before_move(from_pos: Vector2, to_pos: Vector2) -> void:
	_pending_move_from = from_pos
	_pending_move_to = to_pos
	if move_ends_turn_dialog == null or !is_instance_valid(move_ends_turn_dialog):
		if match_board.canvas_layer == null or !is_instance_valid(match_board.canvas_layer):
			send_move_action(from_pos, to_pos)
			return
		move_ends_turn_dialog = MoveEndsTurnDialog.new()
		match_board.canvas_layer.add_child(move_ends_turn_dialog)
		move_ends_turn_dialog.move_confirmed.connect(_on_move_confirmed)
		move_ends_turn_dialog.canceled.connect(_on_move_cancelled)
	move_ends_turn_dialog.popup_centered()

func _on_move_confirmed() -> void:
	if _pending_move_from == INVALID_PENDING_MOVE:
		return
	var from_pos: Vector2 = _pending_move_from
	var to_pos: Vector2 = _pending_move_to
	_clear_pending_move()
	send_move_action(from_pos, to_pos)

func _on_move_cancelled() -> void:
	_clear_pending_move()

func _clear_pending_move() -> void:
	_pending_move_from = INVALID_PENDING_MOVE
	_pending_move_to = INVALID_PENDING_MOVE

func clear_piece_selection() -> void:
	delete_dots()
	match_board.state = false
	match_board.get_piece_display_controller().update_selected_piece_glow()
	match_board.hovered_piece = Vector2(-1, -1)
	hide_hover_piece_details()
	match_board.clear_hover_highlighted_piece()

func handle_input(event: InputEvent) -> void:
	if _is_debug_win_key(event):
		match_board.get_viewport().set_input_as_handled()
		_debug_win_match()
		return

	if event.is_action_pressed("ui_cancel"):
		match_board.show_quit_confirmation()
		match_board.get_viewport().set_input_as_handled()
		return

	if match_board.can_control_current_turn():
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if is_mouse_out():
					return
				if match_board.get_turn_action_state_controller().has_moved_piece_this_turn(match_board.get_controllable_color()):
					return
				var clicked_pos: Vector2 = match_board.get_mouse_board_position()
				var clicked_cell_value = "invalid"
				if MoveRules.is_valid_position(clicked_pos):
					clicked_cell_value = match_board.board[int(clicked_pos.x)][int(clicked_pos.y)]

				DebugLog.info("Click: board[%s][%s]=%s" % [
					int(clicked_pos.x),
					int(clicked_pos.y),
					clicked_cell_value,
				])

				if !MoveRules.is_valid_position(clicked_pos):
					return

				if !match_board.state and match_board.can_player_control_piece_at(clicked_pos, match_board.get_own_player_id()):
					select_piece_for_action(clicked_pos)
				elif match_board.state:
					if match_board.moves.has(clicked_pos):
						try_move_selected_piece(clicked_pos)
						clear_piece_selection()
					elif clicked_pos != match_board.selected_piece and match_board.can_player_control_piece_at(clicked_pos, match_board.get_own_player_id()):
						clear_piece_selection()
						select_piece_for_action(clicked_pos)
					else:
						clear_piece_selection()

func send_move_action(from_pos: Vector2, to_pos: Vector2) -> void:
	if !match_board.get_tutorial_match_adapter().is_action_allowed(match_board.TUTORIAL_ACTION_MOVE_PIECE, {
		"owner_color": match_board.get_controllable_color(),
		"player_id": match_board.get_own_player_id(),
		"from_pos": from_pos,
		"to_pos": to_pos,
	}, true):
		return

	GameController.send_action({
		"type": "move_piece",
		"player_id": match_board.get_own_player_id(),
		"from": from_pos,
		"to": to_pos,
	})

func is_mouse_out() -> bool:
	return match_board.get_mouse_board_position() == invalid_board_pos

func update_hovered_piece() -> void:
	if match_board.state:
		return

	if match_board.game_over or is_mouse_out():
		if match_board.hovered_piece != Vector2(-1, -1):
			match_board.hovered_piece = Vector2(-1, -1)
			delete_dots()
			hide_hover_piece_details()
			match_board.clear_hover_highlighted_piece()
		return

	var board_pos: Vector2 = match_board.get_mouse_board_position()
	if board_pos == match_board.hovered_piece:
		update_hover_duration_label_position()
		return

	match_board.hovered_piece = board_pos
	delete_dots()
	hide_hover_piece_details()
	match_board.clear_hover_highlighted_piece()

	if MoveRules.is_valid_position(board_pos) and !match_board.is_empty(board_pos):
		match_board.moves = match_board.get_local_gameplay_controller().get_moves(board_pos)
		show_dots(board_pos)
		show_hover_piece_details(board_pos)
		if can_move_hovered_piece(board_pos):
			match_board.set_hover_highlighted_piece(board_pos)

func can_move_hovered_piece(board_pos: Vector2) -> bool:
	if !match_board.can_control_current_turn():
		return false
	if match_board.get_turn_action_state_controller().has_moved_piece_this_turn(match_board.get_controllable_color()):
		return false
	if !match_board.can_player_control_piece_at(board_pos, match_board.get_own_player_id()):
		return false
	return match_board.moves.size() > 0

func show_hover_piece_details(board_pos: Vector2) -> void:
	if !match_board.piece_objects.has(board_pos):
		return

	var piece: Piece = match_board.piece_objects[board_pos] as Piece
	if piece.affixed_stamp == null:
		return

	var preview_stamp: Stamp = piece.affixed_stamp.duplicate() as Stamp
	if preview_stamp:
		preview_stamp.duration = piece.turns_remaining
		var preview_texture: Texture2D = match_board.get_piece_texture_resolver().get_stamp_piece_preview_texture(preview_stamp, piece.color)
		var duration_text: String = "INF" if piece.turns_remaining < 0 else str(piece.turns_remaining)
		match_board.get_stamp_hover_preview_controller().show_piece_details(preview_stamp, preview_texture, duration_text)
	# Position the label from board_pos directly rather than
	# update_hover_duration_label_position()/match_board.hovered_piece: that
	# state only tracks the real cursor's own last position over the board
	# itself, which is stale/wrong when this is called for a different piece
	# (e.g. hovering its effect icon in the corner grid instead of the piece
	# on the board).
	var piece_screen_position: Vector2 = match_board.get_board_position_screen_position(board_pos)
	match_board.get_stamp_hover_preview_controller().update_duration_label_position(piece_screen_position)

func hide_hover_piece_details() -> void:
	match_board.get_stamp_hover_preview_controller().hide()

func update_hover_duration_label_position() -> void:
	if !match_board.hover_duration_label or !match_board.hover_duration_label.visible:
		return
	if !MoveRules.is_valid_position(match_board.hovered_piece):
		return

	var piece_screen_position: Vector2 = match_board.get_board_position_screen_position(match_board.hovered_piece)
	match_board.get_stamp_hover_preview_controller().update_duration_label_position(piece_screen_position)

func show_options() -> void:
	match_board.moves = match_board.get_local_gameplay_controller().get_moves(match_board.selected_piece)
	if match_board.moves == []:
		match_board.state = false
		match_board.get_piece_display_controller().update_selected_piece_glow()
		match_board.clear_hover_highlighted_piece()
		return
	delete_dots()
	show_dots(match_board.selected_piece)
	match_board.get_piece_display_controller().update_selected_piece_glow()
	match_board.set_hover_highlighted_piece(match_board.selected_piece)
	show_hover_piece_details(match_board.selected_piece)

func show_dots(source_pos: Vector2 = Vector2(-1, -1)) -> void:
	match_board.get_board_marker_controller().show_dots(match_board.moves, source_pos)

func delete_dots() -> void:
	match_board.get_board_marker_controller().delete_dots()
