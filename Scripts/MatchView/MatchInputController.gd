extends RefCounted

const INVALID_PENDING_MOVE: Vector2 = Vector2(-1, -1)

var match_board
var move_ends_turn_dialog: MoveEndsTurnDialog
## The square whose piece shows its whole pattern on the board (a right-click
## on it, show_piece_pattern); invalid with none.
var _pattern_pos: Vector2 = Vector2(-1, -1)
var _pending_move_from: Vector2 = INVALID_PENDING_MOVE
var _pending_move_to: Vector2 = INVALID_PENDING_MOVE
## Brings up the info of what the cursor is over, off the board, once the
## cursor turns out not to be only passing over it (enter_hover_source).
var _waiting_hover: Callable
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
	match_board.get_stamp_hover_preview_controller().track_cursor(delta)
	_show_waiting_hover()
	update_hovered_piece()
	match_board.get_board_explainer().process(delta)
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
	if !match_board.state:
		match_board.player_action_refused.emit("select", {"pos": piece_pos})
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

	# The square whose pattern this click puts away.
	var shown_pos: Vector2 = invalid_board_pos
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		# On the info beside the board, or the move strip's, which are there to
		# be read.
		if match_board.get_stamp_hover_preview_controller().has_cursor() or match_board.get_match_log_controller().has_cursor():
			return
		# Any click puts the pattern away; a right-click on another piece
		# brings up that one's, and a left one goes on to do its own work.
		shown_pos = _pattern_pos
		clear_piece_pattern()
		if click.button_index == MOUSE_BUTTON_RIGHT:
			var pattern_pos: Vector2 = match_board.get_mouse_board_position()
			if pattern_pos != shown_pos:
				show_piece_pattern(pattern_pos)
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

				# On a lit square of the pattern: that piece makes the move, as
				# if it had been selected first. `moves` are still the pattern's.
				if shown_pos != invalid_board_pos and match_board.moves.has(clicked_pos):
					select_piece_for_action(shown_pos)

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
						var from_pos: Vector2 = match_board.selected_piece
						clear_piece_selection()
						if clicked_pos != from_pos:
							match_board.player_action_refused.emit("move", {"from": from_pos, "to": clicked_pos})

## The whole pattern of the piece on `board_pos`, either side's and in either
## side's turn: the marks of its stamp on the squares around it, the moves it
## has now lit, and every other piece dimmed. It stays, hovering or not, until
## the next click, or until the board or the info beside it changes.
func show_piece_pattern(board_pos: Vector2) -> void:
	if match_board.game_over or !MoveRules.is_valid_position(board_pos):
		return
	var piece: Piece = match_board.piece_objects.get(board_pos, null) as Piece
	if piece == null or piece.hidden_from_viewer or piece.affixed_stamp == null:
		return
	if match_board.state:
		clear_piece_selection()
	var info = match_board.get_stamp_hover_preview_controller()
	if match_board.hovered_piece != board_pos or !info.is_showing() or info.is_held():
		match_board.hovered_piece = board_pos
		show_hover_piece_details(board_pos)

	var gameplay = match_board.get_local_gameplay_controller()
	match_board.moves = gameplay.get_moves(board_pos)
	match_board.get_board_marker_controller().show_pattern(
		piece.affixed_stamp,
		board_pos,
		BoardConfig.get_color_for_player_id(gameplay.get_move_preview_player_id(board_pos, piece)),
		match_board.moves
	)
	match_board.set_hover_highlighted_piece(board_pos)
	_pattern_pos = board_pos

func is_showing_pattern() -> bool:
	return _pattern_pos != invalid_board_pos

func clear_piece_pattern() -> void:
	if _pattern_pos == invalid_board_pos:
		return
	delete_dots()
	match_board.hovered_piece = invalid_board_pos
	match_board.get_stamp_hover_preview_controller().hide()
	match_board.clear_hover_highlighted_piece()

## What the mouse buttons do where the cursor is (MouseHints), by the same
## rules as handle_input(). A piece hidden from this player gives nothing away:
## its square reads as an empty one.
func get_mouse_hint(hovered: Control, control_hint: PackedStringArray) -> PackedStringArray:
	if hovered is StampVisual:
		return MouseHints.hint("MOUSE_HINT_ONTO_GOLEM") if hovered.draggable and !hovered.face_down else control_hint
	if hovered != null or match_board.game_over or match_board.get_stamp_hover_preview_controller().has_cursor():
		return control_hint
	var board_pos: Vector2 = match_board.get_mouse_board_position()
	if !MoveRules.is_valid_position(board_pos) or match_board.board_tiles_node == null or !match_board.get_board_explainer().is_in_sight(match_board.board_tiles_node):
		return control_hint

	var piece: Piece = match_board.piece_objects.get(board_pos, null) as Piece
	if piece != null and piece.hidden_from_viewer:
		piece = null
	var right: String = ""
	if piece != null and piece.affixed_stamp != null:
		right = "MOUSE_HINT_HIDE_MOVES" if board_pos == _pattern_pos else "MOUSE_HINT_SHOW_MOVES"
	return MouseHints.hint(_get_left_click_hint(board_pos, piece), right)

func _get_left_click_hint(board_pos: Vector2, piece: Piece) -> String:
	if !match_board.can_control_current_turn() or match_board.get_turn_action_state_controller().has_moved_piece_this_turn(match_board.get_controllable_color()):
		return ""
	var player_id: int = match_board.get_own_player_id()
	# With a golem picked, or its pattern shown, a lit square is a move of it.
	var mover: Vector2 = match_board.selected_piece if match_board.state else _pattern_pos
	if mover != invalid_board_pos and match_board.moves.has(board_pos) and match_board.can_player_control_piece_at(mover, player_id):
		return "MOUSE_HINT_CAPTURE" if piece != null and piece.color != match_board.get_controllable_color() else "MOUSE_HINT_MOVE"
	if match_board.state and board_pos == match_board.selected_piece:
		return "MOUSE_HINT_DESELECT"
	if piece != null and match_board.can_player_control_piece_at(board_pos, player_id) and _can_select(board_pos, player_id):
		return "MOUSE_HINT_SELECT"
	return "MOUSE_HINT_DESELECT" if match_board.state else ""

func _can_select(board_pos: Vector2, player_id: int) -> bool:
	if match_board.get_local_gameplay_controller().get_moves(board_pos).is_empty():
		return false
	return match_board.get_tutorial_match_adapter().is_action_allowed(match_board.TUTORIAL_ACTION_SELECT_PIECE, {
		"owner_color": match_board.get_controllable_color(),
		"player_id": player_id,
		"piece_pos": board_pos,
	})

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
	return match_board.get_match_log_controller().has_cursor() or match_board.get_mouse_board_position() == invalid_board_pos

func update_hovered_piece() -> void:
	if match_board.state or _pattern_pos != invalid_board_pos:
		return

	if match_board.game_over or is_mouse_out():
		_leave_hovered_piece()
		return

	var board_pos: Vector2 = match_board.get_mouse_board_position()
	if board_pos == match_board.hovered_piece:
		update_hover_duration_label_position()
		return

	_leave_hovered_piece()
	var is_over_piece: bool = MoveRules.is_valid_position(board_pos) and !match_board.is_empty(board_pos)
	# A piece the cursor passes over on its way to the info does not take it;
	# asked again every frame, until the cursor stops there or goes on.
	if is_over_piece and match_board.get_stamp_hover_preview_controller().is_reached_for():
		return

	match_board.hovered_piece = board_pos
	if is_over_piece:
		match_board.moves = match_board.get_local_gameplay_controller().get_moves(board_pos)
		show_dots(board_pos)
		show_hover_piece_details(board_pos)
		if can_move_hovered_piece(board_pos):
			match_board.set_hover_highlighted_piece(board_pos)

func _leave_hovered_piece() -> void:
	if match_board.hovered_piece == invalid_board_pos:
		return
	match_board.hovered_piece = invalid_board_pos
	delete_dots()
	release_hover_info()

## The cursor has left what the info beside the board is about. The info stays
## up a little, so that the cursor can go over to it
## (StampHoverPreviewController.release); the rest goes at once.
func release_hover_info() -> void:
	clear_piece_pattern()
	match_board.get_stamp_hover_preview_controller().release()
	match_board.clear_hover_highlighted_piece()

## The cursor is over something off the board with info of its own. `show`
## brings that up, at once or, with the cursor on its way to the info already
## showing, when it stops here after all.
func enter_hover_source(show: Callable) -> void:
	_waiting_hover = show
	_show_waiting_hover()

func leave_hover_source() -> void:
	# Only passed over: what is showing is not this one's.
	if _waiting_hover.is_valid():
		_waiting_hover = Callable()
		return
	release_hover_info()

func _show_waiting_hover() -> void:
	if !_waiting_hover.is_valid() or match_board.get_stamp_hover_preview_controller().is_reached_for():
		return
	var show: Callable = _waiting_hover
	_waiting_hover = Callable()
	show.call()

func hover_codex_stamp(stamp: Stamp) -> void:
	if stamp != null:
		enter_hover_source(_show_codex_stamp_info.bind(stamp))

func _show_codex_stamp_info(stamp: Stamp) -> void:
	match_board.hide_hover_piece_details()
	match_board.get_stamp_hover_preview_controller().show_stamp_only(stamp)

## The board has changed under the info. Being read, it stays until the cursor
## leaves it.
func put_hover_info_away() -> void:
	if match_board.get_stamp_hover_preview_controller().has_cursor():
		release_hover_info()
	else:
		match_board.hide_hover_piece_details()

func can_move_hovered_piece(board_pos: Vector2) -> bool:
	if !match_board.can_control_current_turn():
		return false
	if match_board.get_turn_action_state_controller().has_moved_piece_this_turn(match_board.get_controllable_color()):
		return false
	if !match_board.can_player_control_piece_at(board_pos, match_board.get_own_player_id()):
		return false
	return match_board.moves.size() > 0

func show_hover_piece_details(board_pos: Vector2) -> void:
	# The info of another piece (its effect icon hovered): not that pattern's.
	if board_pos != _pattern_pos:
		clear_piece_pattern()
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
	_waiting_hover = Callable()
	clear_piece_pattern()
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
	var blocked: Array[Vector2] = match_board.get_local_gameplay_controller().get_hidden_blocked_moves(source_pos, match_board.moves) if MoveRules.is_valid_position(source_pos) else []
	match_board.get_board_marker_controller().show_dots(match_board.moves, source_pos, blocked)

func delete_dots() -> void:
	# The pattern's marks are among them.
	_pattern_pos = invalid_board_pos
	match_board.get_board_marker_controller().delete_dots()
