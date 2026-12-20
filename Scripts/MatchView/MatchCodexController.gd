extends RefCounted

var match_board
var white_page_index: int = 0
var black_page_index: int = 0
var white_page_counts: Array[int] = [0, 0, 0, 0, 0]
var black_page_counts: Array[int] = [0, 0, 0, 0, 0]
var white_pages: Array = []
var black_pages: Array = []

## The codex's paper ends this far from the middle of the screen: the Codex
## node's right offset in the scenes, less the clear margin of its picture.
const CODEX_RIGHT_EDGE_FROM_CENTRE: float = -229.0

var codex_panel: Control
## The pages on the board's rim (CodexPageMarks).
var page_marks: Control
var turn_page_button: Button
var _is_turn_page_hovered: bool = false

func configure(config: Dictionary) -> void:
	match_board = config.get("match_board", match_board)

func create_ui() -> void:
	if match_board.canvas_layer == null or codex_panel != null:
		return

	codex_panel = match_board.canvas_layer.get_node_or_null("CodexPanel")
	if codex_panel == null:
		return

	page_marks = codex_panel.get_node_or_null("PageMarks") as Control
	turn_page_button = codex_panel.find_child("TurnPageButton", true, false) as Button
	if page_marks == null or turn_page_button == null:
		return

	turn_page_button.text = tr("Turn Page")
	turn_page_button.pressed.connect(on_turn_page_pressed)
	turn_page_button.mouse_entered.connect(_set_turn_page_hovered.bind(true))
	turn_page_button.mouse_exited.connect(_set_turn_page_hovered.bind(false))
	page_marks.get_viewport().size_changed.connect(place_page_marks)
	update_ui()

## Stands the pages on the board's near rim, right over the Turn Page tab. The
## room's art is scaled to cover the viewport, so where that rim lands depends on
## the window's shape; BoardCanvas knows the conversion. The codex keeps its place
## by the middle of the screen instead, so in a narrow window the row moves over
## to stay clear of it.
func place_page_marks() -> void:
	if page_marks == null or !is_instance_valid(page_marks):
		return
	var viewport_size: Vector2 = page_marks.get_viewport_rect().size
	var tab := turn_page_button as MatchTabButton
	var centre: Vector2 = BoardCanvas.to_viewport(Vector2(tab.canvas_centre_x, BoardCanvas.RIM_CENTRE.y), viewport_size)
	page_marks.position = centre - page_marks.size * 0.5
	page_marks.position.x = maxf(page_marks.position.x, viewport_size.x * 0.5 + CODEX_RIGHT_EDGE_FROM_CENTRE)

func update_ui() -> void:
	if codex_panel == null:
		return

	var owner_color: int = get_display_color()
	if page_marks != null:
		page_marks.show_pages(get_page_counts(owner_color), get_page_index(owner_color))
	place_page_marks()
	if turn_page_button != null:
		turn_page_button.disabled = !can_turn_page_locally(owner_color)
	_light_next_page()

func _set_turn_page_hovered(is_hovered: bool) -> void:
	_is_turn_page_hovered = is_hovered
	_light_next_page()

## On the Turn Page tab, the page it would turn to lights up.
func _light_next_page() -> void:
	if page_marks == null:
		return
	var owner_color: int = get_display_color()
	var can_turn: bool = _is_turn_page_hovered and can_turn_page_locally(owner_color)
	page_marks.light_page(find_next_non_empty_page(owner_color, get_page_index(owner_color)) if can_turn else -1)

## What the pages on the rim say about themselves (BoardExplainer).
func get_explanation() -> Dictionary:
	var owner_color: int = get_display_color()
	var count: int = int(get_page_counts(owner_color)[get_page_index(owner_color)])
	var open_page: String = tr("EXPLAIN_PAGES_OPEN" if count > 0 else "EXPLAIN_PAGES_OPEN_EMPTY")
	return {
		"title": tr("EXPLAIN_PAGES_TITLE"),
		"text": open_page.format({"count": count}) + "\n" + tr("EXPLAIN_PAGES"),
	}

## Where a stamp flies from and back to when there is no deck visual to aim
## at: the pages on the rim, since that is where the codex reads from on screen.
func get_panel() -> Control:
	return page_marks

func get_display_color() -> int:
	if match_board.can_control_current_turn():
		return match_board.get_controllable_color()
	return match_board.get_local_view_color()

func get_page_index(owner_color: int) -> int:
	return white_page_index if owner_color == 1 else black_page_index

func get_page_counts(owner_color: int) -> Array[int]:
	return white_page_counts if owner_color == 1 else black_page_counts

func get_pages(owner_color: int) -> Array:
	return white_pages if owner_color == 1 else black_pages

func set_page_index(owner_color: int, page_index: int) -> void:
	if owner_color == 1:
		white_page_index = clampi(page_index, 0, DeckManager.CODEX_PAGE_COUNT - 1)
	else:
		black_page_index = clampi(page_index, 0, DeckManager.CODEX_PAGE_COUNT - 1)
	sync_deck_from_local_codex(owner_color)

func set_pages(owner_color: int, pages: Array) -> void:
	if owner_color == 1:
		white_pages = pages
		white_page_counts = get_counts_from_pages(pages)
	else:
		black_pages = pages
		black_page_counts = get_counts_from_pages(pages)
	sync_deck_from_local_codex(owner_color)

func get_counts_from_pages(pages: Array) -> Array[int]:
	var counts: Array[int] = []
	for page_index in range(DeckManager.CODEX_PAGE_COUNT):
		if page_index < pages.size() and pages[page_index] is Array:
			counts.append((pages[page_index] as Array).size())
		else:
			counts.append(0)
	return counts

func apply_state_from_server(player_codex_state: Dictionary) -> void:
	for player_id in [0, 1]:
		var state_value = player_codex_state.get(player_id, player_codex_state.get(str(player_id), {}))
		if !(state_value is Dictionary):
			continue
		var state: Dictionary = state_value
		var owner_color: int = match_board.get_color_for_player_id(player_id)
		var previous_page_index: int = get_page_index(owner_color)
		var new_page_index: int = int(state.get("current_page_index", 0))
		set_page_index(owner_color, new_page_index)
		if new_page_index != previous_page_index and owner_color != match_board.get_own_color() and !match_board.should_skip_visual_animations():
			SFXManager.play("codex_fold")
			match_board.play_opponent_codex_page_turn_animation()
		var pages_value = state.get("pages", [])
		if pages_value is Array:
			set_pages(owner_color, parse_pages_from_state(pages_value))
		var counts_value = state.get("page_counts", [])
		var parsed_counts: Array[int] = [0, 0, 0, 0, 0]
		if counts_value is Array:
			for index in range(mini(parsed_counts.size(), (counts_value as Array).size())):
				parsed_counts[index] = int((counts_value as Array)[index])
		if owner_color == 1:
			white_page_counts = parsed_counts
			match_board.has_turned_page_this_turn[1] = bool(state.get("has_turned_page_this_turn", false))
		else:
			black_page_counts = parsed_counts
			match_board.has_turned_page_this_turn[-1] = bool(state.get("has_turned_page_this_turn", false))
	update_ui()

func parse_pages_from_state(pages_value: Array) -> Array:
	var pages: Array = []
	for page_index in range(DeckManager.CODEX_PAGE_COUNT):
		var page: Array[String] = []
		if page_index < pages_value.size() and pages_value[page_index] is Array:
			for stamp_value in pages_value[page_index]:
				var stamp_name: String = ""
				if stamp_value is Dictionary:
					stamp_name = str((stamp_value as Dictionary).get("stamp_name", ""))
				else:
					stamp_name = str(stamp_value)
				if !stamp_name.is_empty():
					page.append(stamp_name)
		pages.append(page)
	return pages

func can_turn_page_locally(owner_color: int) -> bool:
	if !match_board.can_control_current_turn():
		return false
	if owner_color != match_board.get_controllable_color():
		return false
	if !match_board.get_tutorial_match_adapter().is_action_allowed(match_board.TUTORIAL_ACTION_TURN_PAGE, {
		"owner_color": owner_color,
	}):
		return false
	if bool(match_board.has_turned_page_this_turn.get(owner_color, false)):
		return false
	# As GameState.can_turn_page: crowning does not close the page.
	if bool(match_board.affixed_stamp_this_turn.get(owner_color, false)):
		return false
	return count_non_empty_pages(owner_color) > 1

func count_non_empty_pages(owner_color: int) -> int:
	var count: int = 0
	for page_count in get_page_counts(owner_color):
		if int(page_count) > 0:
			count += 1
	return count

func on_turn_page_pressed() -> void:
	var owner_color: int = match_board.get_controllable_color()
	if !match_board.get_tutorial_match_adapter().is_action_allowed(match_board.TUTORIAL_ACTION_TURN_PAGE, {
		"owner_color": owner_color,
	}, true):
		update_ui()
		return
	if !can_turn_page_locally(owner_color):
		update_ui()
		return
	match_board.play_codex_page_turn_animation()
	var next_page_index: int = find_next_non_empty_page(owner_color, get_page_index(owner_color))
	if send_turn_page_action(owner_color):
		# The page the host turns to, as stamp_affixed says a stamp went on: a
		# scene that teaches the page turn listens to this.
		match_board.codex_page_turned.emit(owner_color, next_page_index)

func send_turn_page_action(owner_color: int) -> bool:
	return bool(GameController.send_action({
		"type": "turn_page",
		"player_id": BoardConfig.get_player_id_for_color(owner_color),
	}))

func find_next_non_empty_page(owner_color: int, start_index: int) -> int:
	var counts: Array[int] = get_page_counts(owner_color)
	for offset in range(1, DeckManager.CODEX_PAGE_COUNT + 1):
		var candidate_index: int = (start_index + offset) % DeckManager.CODEX_PAGE_COUNT
		if candidate_index < counts.size() and int(counts[candidate_index]) > 0:
			return candidate_index
	return -1

func advance_empty_page_at_turn_start(owner_color: int) -> void:
	var page_index: int = get_page_index(owner_color)
	var counts: Array[int] = get_page_counts(owner_color)
	if page_index < counts.size() and int(counts[page_index]) > 0:
		return
	var next_page_index: int = find_next_non_empty_page(owner_color, page_index)
	if next_page_index == -1:
		return
	set_page_index(owner_color, next_page_index)
	sync_hand_from_local_codex(owner_color)

func sync_hand_from_local_codex(owner_color: int) -> void:
	var pages: Array = get_pages(owner_color)
	var page_index: int = get_page_index(owner_color)
	var page_names: Array = []
	if page_index >= 0 and page_index < pages.size() and pages[page_index] is Array:
		page_names = pages[page_index]
	var stamps: Array[Stamp] = match_board.get_stamp_hand_state_controller().create_stamp_hand_from_names(page_names)
	if owner_color == 1:
		match_board.white_stamp_hand = stamps
		match_board.white_stamp_visuals = match_board.get_stamp_hand_state_controller().populate_stamp_hand(match_board.white_pieces, match_board.white_stamp_hand, 1)
	else:
		match_board.black_stamp_hand = stamps
		match_board.black_stamp_visuals = match_board.get_stamp_hand_state_controller().populate_stamp_hand(match_board.black_pieces, match_board.black_stamp_hand, -1)
	sync_deck_from_local_codex(owner_color)

func sync_deck_from_local_codex(owner_color: int) -> void:
	var pages: Array = get_pages(owner_color)
	var closed_page_names: Array[String] = DeckManager.flatten_codex_pages(pages, get_page_index(owner_color))
	if owner_color == 1:
		match_board.white_stamp_deck = closed_page_names
	else:
		match_board.black_stamp_deck = closed_page_names
