extends Control

## The moves on the strip (MatchLogStrip), a half-turn after the other from the
## left, the last two with the names and the effects as well. Once they fill the
## strip it keeps to the last one; the wheel or a drag goes back to the earlier
## ones, and the strip stays there while the cursor is on it. It is one control
## that draws what is in sight, however long the match gets.

signal mark_hovered(mark: Dictionary)
signal mark_left

const MatchLogTurns = preload("res://Scripts/MatchView/MatchLogTurns.gd")
const MatchLogPen = preload("res://Scripts/MatchView/MatchLogPen.gd")

## Where the first turn begins, right of the strip's closing mark.
const VIEW_LEFT: float = 32.0
const VIEW_RIGHT_MARGIN: float = 12.0
## Scrolled on, the turns fade out towards the left over this much.
const FADE_WIDTH: float = 44.0
const FULL_TURNS: int = 2
## A turn that would be wider than this written in full is not.
const MAX_FULL_WIDTH: float = 460.0
const WHEEL_STEP: float = 110.0
const SCROLL_SECONDS: float = 0.22
const FOLLOW_SECONDS: float = 0.4
## The paper reaches this far down where a mark may show, while it tears.
const SHOWN_FROM: float = 34.0
const SHOWN_WHOLE: float = 42.0

const OWN_TINT: Color = Color(0.231, 0.388, 0.639, 0.13)
const LAST_TINT: Color = Color(1.0, 0.85, 0.35, 0.34)
const HOVER_TINT: Color = Color(1.0, 0.85, 0.35, 0.6)
const DIVIDER: Color = Color(UiPalette.INK, 0.22)
const TINT_STEP: float = 3.0

## The strip this lies on, whose torn edge the tints follow.
var strip
var own_player_id: int = 0
var pen := MatchLogPen.new()

var _turns := MatchLogTurns.new()
## The turns in sight or not, in order: {"turn", "full", "from", "to", "ends"},
## the places counted from the first turn's start.
var _layout: Array[Dictionary] = []
var _scroll: float = 0.0:
	set(value):
		_scroll = value
		queue_redraw()
var _scroll_target: float = 0.0
var _scroll_tween: Tween
var _drag_from: float = NAN
## Where the cursor last did something on the strip; INF while it is not on it.
## One still resting where it opened the strip does not count, and one that has
## gone down to the info still does.
var _cursor: Vector2 = Vector2.INF
var _has_mouse: bool = false
## The turn under the cursor, as its place in _layout, and its mark.
var _hovered_turn: int = -1
var _hovered_mark: int = -1
var _hovered_middle: float = 0.0

func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pen.set_theme_from(self)
	pen.strength_at = _get_strength_at
	resized.connect(_on_resized)
	mouse_entered.connect(func() -> void: _has_mouse = true)
	mouse_exited.connect(func() -> void: _has_mouse = false)
	# Later, when the info knows whether the cursor is on it now.
	mouse_exited.connect(let_go_of_cursor, CONNECT_DEFERRED)
	MouseHints.set_hint_source(self, func() -> PackedStringArray:
		return MouseHints.hint("MOUSE_HINT_LOG_SCROLL" if _get_scroll_end() > 0.0 else ""))

func add_events(events: Array[Dictionary]) -> void:
	if events.is_empty():
		return
	for event: Dictionary in events:
		_turns.add(event)
	_lay_out()
	if !_cursor.is_finite():
		_scroll_to(_get_scroll_end(), FOLLOW_SECONDS)
	_hover_under_cursor()
	queue_redraw()

func go_to_last() -> void:
	_scroll_to(_get_scroll_end(), 0.0)

# --- Where things are ---------------------------------------------------------

## Earlier turns stay as they are laid out: only the last one still changes, and
## only the ones that were written in full may be cut short.
func _lay_out() -> void:
	_layout.resize(maxi(0, _layout.size() - FULL_TURNS - 1))
	var next_index: int = int(_layout.back()["turn"]["index"]) + 1 if !_layout.is_empty() else 0
	var last_index: int = _turns.turns.size() - 1
	var to_lay: Array[Dictionary] = _turns.turns.slice(next_index).filter(func(turn: Dictionary) -> bool:
		return !turn["marks"].is_empty() or int(turn["index"]) < last_index)
	for place in range(to_lay.size()):
		var turn: Dictionary = to_lay[place]
		var from_x: float = _layout.back()["to"] if !_layout.is_empty() else 0.0
		var full: bool = place >= to_lay.size() - FULL_TURNS
		var measured: Array = pen.write_turn(null, turn, full, from_x)
		if full and measured[0] - from_x > MAX_FULL_WIDTH:
			full = false
			measured = pen.write_turn(null, turn, full, from_x)
		_layout.append({"turn": turn, "full": full, "from": from_x, "to": measured[0], "ends": measured[1]})

func _get_scroll_end() -> float:
	var room: float = size.x - VIEW_LEFT - VIEW_RIGHT_MARGIN
	return maxf(0.0, _layout.back()["to"] - room) if !_layout.is_empty() else 0.0

func _scroll_to(target: float, seconds: float) -> void:
	_scroll_target = clampf(target, 0.0, _get_scroll_end())
	if _scroll_tween != null and _scroll_tween.is_valid():
		_scroll_tween.kill()
	if seconds <= 0.0 or is_equal_approx(_scroll_target, _scroll):
		_scroll = _scroll_target
		return
	_scroll_tween = create_tween()
	_scroll_tween.tween_property(self, "_scroll", _scroll_target, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_scroll_tween.parallel().tween_method(func(_share: float) -> void: _hover_under_cursor(), 0.0, 1.0, seconds)

func _on_resized() -> void:
	go_to_last()

# --- The cursor ---------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	var pan := event as InputEventPanGesture
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			_drag_from = button.position.x if button.pressed else NAN
		elif button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
			_scroll_to(_scroll_target - WHEEL_STEP * maxf(button.factor, 0.1), SCROLL_SECONDS)
		elif button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
			_scroll_to(_scroll_target + WHEEL_STEP * maxf(button.factor, 0.1), SCROLL_SECONDS)
		_move_cursor(button.position)
		accept_event()
	elif pan != null:
		_scroll_to(_scroll_target + (pan.delta.x + pan.delta.y) * WHEEL_STEP * 0.25, 0.0)
		_move_cursor(pan.position)
		accept_event()
	elif motion != null:
		if !is_nan(_drag_from):
			_scroll_to(_scroll - (motion.position.x - _drag_from), 0.0)
			_drag_from = motion.position.x
		_move_cursor(motion.position)

func _move_cursor(place: Vector2) -> void:
	# A drag goes on outside the strip too.
	_cursor = place if Rect2(Vector2.ZERO, size).has_point(place) else Vector2.INF
	_hover_under_cursor()

## The cursor has left the strip or the info: the mark stays lit while it is on
## either.
func let_go_of_cursor() -> void:
	if !_has_mouse and !strip.info.has_cursor():
		_move_cursor(Vector2.INF)

## The middle of the mark under the cursor, or of the last one that was.
func get_hovered_middle() -> float:
	if _hovered_mark >= 0:
		var span: Vector2 = _get_mark_span(_layout[_hovered_turn], _hovered_mark)
		_hovered_middle = (span.x + span.y) * 0.5
	return _hovered_middle

## Also after the turns moved under a cursor that did not. One on the info stays
## with the mark it came from.
func _hover_under_cursor() -> void:
	if _cursor.is_finite() and strip.info.has_cursor():
		return
	if _cursor.is_finite() and _cursor.x >= VIEW_LEFT:
		var content_x: float = _cursor.x - VIEW_LEFT + _scroll
		for index in range(_layout.size()):
			var entry: Dictionary = _layout[index]
			if content_x >= entry["from"] and content_x < entry["to"]:
				var ends: PackedFloat32Array = entry["ends"]
				var mark_index: int = 0
				while mark_index < ends.size() - 1 and content_x > ends[mark_index] + MatchLogPen.MARK_GAP * 0.5:
					mark_index += 1
				_set_hovered(index, mark_index if !ends.is_empty() else -1)
				return
	_set_hovered(-1, -1)

func _set_hovered(turn_place: int, mark_index: int) -> void:
	if turn_place == _hovered_turn and mark_index == _hovered_mark:
		return
	if _hovered_mark >= 0:
		mark_left.emit()
	_hovered_turn = turn_place
	_hovered_mark = mark_index
	queue_redraw()
	if mark_index >= 0:
		mark_hovered.emit(_layout[turn_place]["turn"]["marks"][mark_index])

# --- Drawing ------------------------------------------------------------------

func _draw() -> void:
	if !strip.shows_moves():
		return
	var offset: float = VIEW_LEFT - _scroll
	for index in range(_layout.size()):
		var entry: Dictionary = _layout[index]
		var from_x: float = entry["from"] + offset
		var to_x: float = entry["to"] + offset
		if to_x <= VIEW_LEFT or from_x >= size.x:
			continue
		if int(entry["turn"]["player"]) == own_player_id:
			_draw_tint(from_x, to_x, OWN_TINT)
		if index == _layout.size() - 1:
			_draw_tint(from_x, to_x, LAST_TINT)
		if index == _hovered_turn and _hovered_mark >= 0:
			var span: Vector2 = _get_mark_span(entry, _hovered_mark)
			_draw_tint(span.x, span.y, HOVER_TINT)
		pen.write_turn(self, entry["turn"], entry["full"], from_x)
		draw_line(Vector2(to_x, 0.0), Vector2(to_x, SHOWN_FROM + 4.0), Color(DIVIDER, DIVIDER.a * _get_strength_at(to_x)), 1.0)

## From where to where a mark reaches, half the gap on either side of it included.
func _get_mark_span(entry: Dictionary, mark_index: int) -> Vector2:
	var ends: PackedFloat32Array = entry["ends"]
	var half_gap: float = MatchLogPen.MARK_GAP * 0.5
	var left: float = entry["from"] if mark_index == 0 else ends[mark_index - 1] + half_gap
	var right: float = entry["to"] if mark_index == ends.size() - 1 else ends[mark_index] + half_gap
	return Vector2(left, right) + Vector2.ONE * (VIEW_LEFT - _scroll)

## From the top of the screen down to the paper's torn edge.
func _draw_tint(from_x: float, to_x: float, tint: Color) -> void:
	from_x = maxf(from_x, VIEW_LEFT)
	to_x = minf(to_x, size.x)
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var colors := PackedColorArray()
	var steps: int = maxi(1, ceili((to_x - from_x) / TINT_STEP))
	for step in range(steps + 1):
		var x: float = lerpf(from_x, to_x, float(step) / float(steps))
		var edge: float = strip.get_edge_at(x)
		if is_nan(edge):
			break
		upper.append(Vector2(x, 0.0))
		lower.append(Vector2(x, edge))
		colors.append(Color(tint, tint.a * _get_strength_over(x, edge)))
	strip.add_strip_colors(get_canvas_item(), upper, lower, colors, colors, maxf(size.x, 1.0))

## How much of what is at x shows: it fades out towards the left end once there
## is more that way, and comes up as the tear passes it.
func _get_strength_at(x: float) -> float:
	return _get_strength_over(x, strip.get_edge_at(x))

func _get_strength_over(x: float, edge: float) -> float:
	var strength: float = 1.0
	if _scroll > 0.0:
		strength = lerpf(1.0, smoothstep(VIEW_LEFT, VIEW_LEFT + FADE_WIDTH, x), minf(1.0, _scroll / FADE_WIDTH))
	if strip.is_tearing():
		strength *= 0.0 if is_nan(edge) else smoothstep(SHOWN_FROM, SHOWN_WHOLE, edge)
	return strength
