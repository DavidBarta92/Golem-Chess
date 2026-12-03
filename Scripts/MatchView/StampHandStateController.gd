extends RefCounted

var match_board
var stamp_visual_scene: PackedScene
var stamp_ui_size: Vector2 = Vector2(168.7, 229)
var stamp_hand_scale: float = 0.648

func configure(config: Dictionary) -> void:
	match_board = config.get("match_board", match_board)
	stamp_visual_scene = config.get("stamp_visual_scene", stamp_visual_scene)
	stamp_ui_size = config.get("stamp_ui_size", stamp_ui_size)
	stamp_hand_scale = float(config.get("stamp_hand_scale", stamp_hand_scale))

func setup_player_stamp_hands() -> void:
	match_board.white_stamp_deck = DeckManager.create_starting_deck()
	match_board.black_stamp_deck = DeckManager.create_starting_deck()
	var codex_controller = match_board.get_match_codex_controller()
	codex_controller.set_pages(1, DeckManager.create_codex_pages(match_board.white_stamp_deck))
	codex_controller.set_pages(-1, DeckManager.create_codex_pages(match_board.black_stamp_deck))
	codex_controller.set_page_index(1, 0)
	codex_controller.set_page_index(-1, 0)
	match_board.white_stamp_hand = create_stamp_hand_from_names(codex_controller.get_pages(1)[0])
	match_board.black_stamp_hand = create_stamp_hand_from_names(codex_controller.get_pages(-1)[0])

	match_board.white_stamp_visuals = populate_stamp_hand(match_board.white_pieces, match_board.white_stamp_hand, 1)
	match_board.black_stamp_visuals = populate_stamp_hand(match_board.black_pieces, match_board.black_stamp_hand, -1)
	update_stamp_presentation()

## `print_ids` runs alongside the names: the print each stamp is in.
func create_stamp_hand_from_names(stamp_names: Array, print_ids: Array = []) -> Array[Stamp]:
	var hand: Array[Stamp] = []
	for index in range(stamp_names.size()):
		var stamp: Stamp = StampLibrary.duplicate_stamp(str(stamp_names[index]))
		if stamp:
			if index < print_ids.size() and !str(print_ids[index]).is_empty():
				stamp.set_meta("print_id", str(print_ids[index]))
			hand.append(stamp)
	return hand

func populate_stamp_hand(hand_node: Control, stamps: Array[Stamp], owner_color: int) -> Array[StampVisual]:
	return match_board.get_stamp_hud_controller().populate_stamp_hand(hand_node, stamps, owner_color, Callable(match_board.get_stamp_interaction_controller(), "connect_stamp_visual_signals"))

func get_stamp_home_position(index: int) -> Vector2:
	return match_board.get_stamp_hud_controller().get_stamp_home_position(index)

func get_stamp_hand(owner_color: int) -> Array[Stamp]:
	return match_board.white_stamp_hand if owner_color == 1 else match_board.black_stamp_hand

func get_stamp_visuals(owner_color: int) -> Array[StampVisual]:
	return match_board.white_stamp_visuals if owner_color == 1 else match_board.black_stamp_visuals

func get_stamp_hand_node(owner_color: int) -> Control:
	return match_board.white_pieces if owner_color == 1 else match_board.black_pieces

func get_stamp_draw_start_position(owner_color: int) -> Vector2:
	var codex_panel: Control = match_board.get_match_codex_controller().get_panel()
	if codex_panel != null and is_instance_valid(codex_panel):
		return codex_panel.get_global_rect().get_center()

	var hand_node: Control = get_stamp_hand_node(owner_color)
	return hand_node.global_position + match_board.get_stamp_hud_controller().get_deck_home_position()

func get_stamp_return_to_deck_target_position(owner_color: int, target_scale: float) -> Vector2:
	var target_size: Vector2 = stamp_ui_size * target_scale
	var codex_panel: Control = match_board.get_match_codex_controller().get_panel()
	if codex_panel != null and is_instance_valid(codex_panel):
		return codex_panel.get_global_rect().get_center() - target_size * 0.5

	return get_stamp_draw_start_position(owner_color)

## Where a stamp coming off a piece is headed: the codex of whoever owns it -
## this player's at the foot of the screen, the opponent's across the table.
## Each at its resting place rather than wherever a page turn or the turn's
## sink has it right now, so the stamp makes for where the book belongs. An
## opponent with no codex on the table sends it off the far edge instead.
func get_stamp_codex_return_target_position(owner_color: int, target_scale: float) -> Vector2:
	var target_size: Vector2 = stamp_ui_size * target_scale
	if owner_color == match_board.get_local_view_color():
		var codex = match_board.codex_visual
		if codex != null and is_instance_valid(codex) and codex.is_visible_in_tree():
			return Vector2(codex.rest_center_x, codex.rest_visible_center_y) - target_size * 0.5
		return get_stamp_return_to_deck_target_position(owner_color, target_scale)

	var opponent_codex := match_board.opponent_codex_visual as Node2D
	if opponent_codex != null and is_instance_valid(opponent_codex) and opponent_codex.is_visible_in_tree():
		var slot := opponent_codex.get_parent() as CanvasItem
		var rest: Vector2 = slot.get_global_transform_with_canvas() * opponent_codex.rest_position if slot != null else opponent_codex.rest_position
		return rest - target_size * 0.5
	return Vector2(match_board.get_visible_viewport_size().x * 0.5, -target_size.y)

func update_stamp_presentation() -> void:
	var local_color: int = match_board.get_local_view_color()
	match_board.get_stamp_hud_controller().configure_hand_container(match_board.white_pieces, local_color != 1)
	match_board.get_stamp_hud_controller().configure_hand_container(match_board.black_pieces, local_color != -1)
	var local_hand_node: Control = match_board.white_pieces if local_color == 1 else match_board.black_pieces
	match_board.get_stamp_hud_controller().align_hand_container_to_codex(local_hand_node, match_board.codex_visual)
	match_board.set_codex_hand_follower(local_hand_node)
	var can_control_current_turn: bool = match_board.can_control_current_turn()
	match_board.set_codex_turn_active(can_control_current_turn)
	match_board.set_opponent_codex_turn_active(!can_control_current_turn)
	match_board.update_stamp_face_visibility(local_color)
	update_stamp_drag_permissions()
	match_board.get_turn_hud_controller().update_player_name_labels()
	match_board.get_turn_hud_controller().update_player_portrait_views()
	match_board.get_turn_hud_controller().update_end_turn_button()
	match_board.get_match_codex_controller().update_ui()

func update_stamp_drag_permissions() -> void:
	var active_color: int = match_board.get_controllable_color()
	var can_drag: bool = match_board.can_control_current_turn()
	for stamp_visual in match_board.white_stamp_visuals:
		stamp_visual.draggable = can_drag_stamp_visual_now(stamp_visual, active_color, can_drag)
	for stamp_visual in match_board.black_stamp_visuals:
		stamp_visual.draggable = can_drag_stamp_visual_now(stamp_visual, active_color, can_drag)

func can_drag_stamp_visual_now(stamp_visual: StampVisual, active_color: int, can_drag: bool) -> bool:
	if !can_drag or stamp_visual == null or stamp_visual.owner_color != active_color:
		return false
	if stamp_visual.stamp == null:
		return false
	if !match_board.tutorial_constraints_enabled:
		return true

	var context: Dictionary = {
		"owner_color": stamp_visual.owner_color,
		"stamp_name": stamp_visual.stamp.stamp_name,
		"hand_index": get_stamp_visual_index(stamp_visual),
	}
	return match_board.get_tutorial_match_adapter().is_action_allowed(match_board.TUTORIAL_ACTION_AFFIX_STAMP, context)

func get_stamp_visual_index(stamp_visual: StampVisual) -> int:
	if stamp_visual.owner_color == 1:
		return match_board.white_stamp_visuals.find(stamp_visual)
	return match_board.black_stamp_visuals.find(stamp_visual)

## Which codex slot the stamp at `current_hand_index` came from, kept for the
## rest of the turn: the hand closes up as stamps go, the slots do not.
func record_played_stamp_hand_slot(owner_color: int, current_hand_index: int) -> void:
	if current_hand_index < 0:
		return
	var played_slots: Array = match_board.played_stamp_hand_slots_this_turn.get(owner_color, [])
	played_slots.append(get_original_hand_slot_for_play(owner_color, current_hand_index))
	match_board.played_stamp_hand_slots_this_turn[owner_color] = played_slots

func get_original_hand_slot_for_play(owner_color: int, current_hand_index: int) -> int:
	var played_slots: Array = match_board.played_stamp_hand_slots_this_turn.get(owner_color, [])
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
