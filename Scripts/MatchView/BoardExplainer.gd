extends RefCounted

## What is drawn on the board says what it is when the cursor rests on it: the
## codex's pages and the crown meters on the rim, and an empty throne. What
## each has to say comes from the controller it belongs to (get_explanation).

const WAIT_SECONDS: float = 0.5
## The cursor is at rest while it stays within this of where it stopped.
const REST_DISTANCE: float = 4.0

var match_board

var _box: ExplainBox
## What the cursor is on: a Control, or the throne's square; null for nothing.
var _subject: Variant = null
var _rest_pos: Vector2 = Vector2.ZERO
var _waited: float = 0.0

func configure(config: Dictionary) -> void:
	match_board = config.get("match_board", match_board)

func process(delta: float) -> void:
	if match_board.canvas_layer == null:
		return
	var cursor: Vector2 = match_board.canvas_layer.get_viewport().get_mouse_position()
	var subject: Variant = _find_subject()
	if typeof(subject) != typeof(_subject) or subject != _subject:
		_subject = subject
		_rest_pos = cursor
		_waited = 0.0
		if _box != null:
			_box.close()
	if subject == null:
		return

	if _box == null or !_box.visible:
		if cursor.distance_to(_rest_pos) > REST_DISTANCE:
			_rest_pos = cursor
			_waited = 0.0
		_waited += delta
		if _waited < WAIT_SECONDS:
			return
	if _box == null:
		_box = ExplainBox.new()
		match_board.canvas_layer.add_child(_box)
	# Again every frame: the points and the pages change under the cursor.
	var explanation: Dictionary = _explain(subject)
	var clear_of: Rect2 = subject.get_global_rect() if subject is Control else Rect2()
	_box.open(explanation["text"], explanation["title"], clear_of)

func is_open() -> bool:
	return _box != null and _box.visible

func _find_subject() -> Variant:
	# A button held down is a stamp, the crown or a click on its way.
	if match_board.game_over or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return null
	var viewport: Viewport = match_board.canvas_layer.get_viewport()
	if !viewport.get_embedded_subwindows().is_empty():
		return null
	var hovered: Control = viewport.gui_get_hovered_control()
	if hovered != null:
		var crowns = match_board.get_crown_controller()
		var codex = match_board.get_match_codex_controller()
		# The last page can run out under a cursor that stays where it is.
		if hovered == codex.page_marks and codex.count_non_empty_pages(codex.get_display_color()) == 0:
			return null
		if hovered in [codex.page_marks, crowns.own_meter, crowns.opponent_meter]:
			return hovered if _is_in_sight(hovered) else null
		return null
	return _find_throne()

## The intros keep the board and the interface clear rather than hidden until
## each is due, and the cursor finds them there all the same.
func _is_in_sight(item: CanvasItem) -> bool:
	var alpha: float = 1.0
	var node := item as Node
	while node is CanvasItem:
		alpha *= (node as CanvasItem).modulate.a
		node = node.get_parent()
	return item.is_visible_in_tree() and alpha > 0.9

## An empty one only: a golem on it is what the cursor is about. Nor while a
## golem is picked to move, or its pattern or info is being looked at.
func _find_throne() -> Variant:
	var input = match_board.get_match_input_controller()
	if match_board.state or input.is_showing_pattern() or match_board.get_stamp_hover_preview_controller().is_reached_for():
		return null
	var board_pos: Vector2 = match_board.get_mouse_board_position()
	if !match_board.current_player_thrones.values().has(board_pos) or !match_board.is_empty(board_pos):
		return null
	return board_pos if _is_in_sight(match_board.board_tiles_node) else null

func _explain(subject: Variant) -> Dictionary:
	if subject is Vector2:
		var own_throne: Vector2 = match_board.current_player_thrones[match_board.get_own_player_id()]
		var key: String = "EXPLAIN_OWN_THRONE" if subject == own_throne else "EXPLAIN_OPPONENT_THRONE"
		return {"title": tr(key + "_TITLE"), "text": tr(key)}
	var codex = match_board.get_match_codex_controller()
	if subject == codex.page_marks:
		return codex.get_explanation()
	return match_board.get_crown_controller().get_explanation(subject)
