extends "res://Scripts/TopBar/TornPaperStrip.gd"

## The match's moves, on a paper behind the picture. All that shows of it is the
## picture's top left corner, torn and curled up. A click there tears the top of
## the picture off all along, the way the top bar tears on, and the paper with
## the moves is there under it; the mark at its left end puts the picture back.
##
## The paper runs the whole width of the screen, over everything of the match's
## own interface, which is part of the picture. The edge is the picture's
## (lies_behind); PaperCurl draws what is torn off it, MatchLogMoves the moves,
## and MatchLogInfo is what comes up below the move under the cursor.

const PaperCurl = preload("res://Scripts/MatchView/PaperCurl.gd")
const MatchLogMoves = preload("res://Scripts/MatchView/MatchLogMoves.gd")
const MatchLogInfo = preload("res://Scripts/MatchView/MatchLogInfo.gd")
const PAPER_SHADER: Shader = preload("res://Shaders/top_bar_gradient.gdshader")

## From the top of the screen to about the torn edge.
const STRIP_HEIGHT: float = 46.0
## Everything in this script's own coordinates starts this far above the screen,
## as the edge is the top bar's, for a bar of TopBarStyle.BAR_HEIGHT.
const ABOVE_SCREEN: float = TopBarStyle.BAR_HEIGHT - STRIP_HEIGHT
## Over the clock, the portraits and the tabs, under the line saying whose turn
## it is.
const Z_INDEX: int = 1000
## The bar's paper darkens towards its counters; this one stays light.
const PAPER_RIGHT_END: Color = Color(0.914, 0.882, 0.804)

## How far the tear has got at rest, and with the cursor on the corner.
const CORNER: float = 58.0
const LIFTED_CORNER: float = 68.0
const CURL_REACH: float = 24.0
const LIFTED_CURL_REACH: float = 30.0
const TEARING_CURL_REACH: float = 34.0
const LIFT_SECONDS: float = 0.16
const CLOSE_SECONDS: float = 0.42
const CLOSE_SOUND: String = "codex_fold"
## What takes the click: the corner, and the closing mark in its place.
const CORNER_AREA: Vector2 = Vector2(66.0, 50.0)
const CLOSE_AREA: Vector2 = Vector2(MatchLogMoves.VIEW_LEFT - 2.0, 44.0)

var moves := MatchLogMoves.new()
var info := MatchLogInfo.new()

var _curl := PaperCurl.new()
var _corner := _CornerButton.new()
var _is_open: bool = false
var _lift_tween: Tween

func _init() -> void:
	super()
	lies_behind = true
	z_index = Z_INDEX
	var paper := ShaderMaterial.new()
	paper.shader = PAPER_SHADER
	paper.set_shader_parameter("dark_color", PAPER_RIGHT_END)
	material = paper

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_top = -ABOVE_SCREEN
	offset_bottom = STRIP_HEIGHT
	# Before super() adds the edge: the picture's shadow falls on the moves.
	moves.strip = self
	moves.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(moves, false, Node.INTERNAL_MODE_FRONT)
	moves.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	moves.offset_top = ABOVE_SCREEN
	super()
	_curl.strip = self
	add_child(_curl)
	_curl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_corner)
	_corner.position = Vector2(0.0, ABOVE_SCREEN)
	_corner.pressed.connect(toggle)
	_corner.mouse_entered.connect(_lift_corner.bind(true))
	_corner.mouse_exited.connect(_lift_corner.bind(false))
	MouseHints.set_hint_source(_corner, func() -> PackedStringArray:
		return MouseHints.hint("MOUSE_HINT_CLOSE_LOG" if _is_open else "MOUSE_HINT_OPEN_LOG"))
	# Under this paper's edge, and so under the boxes that explain its words.
	info.z_index = -1
	info.position.y = ABOVE_SCREEN + STRIP_HEIGHT
	info.mark_middle_provider = moves.get_hovered_middle
	info.cursor_left.connect(moves.let_go_of_cursor, CONNECT_DEFERRED)
	add_child(info)
	_front = CORNER
	_settle_corner()

func toggle() -> void:
	if _is_open:
		close()
	else:
		open()

func open() -> void:
	if _is_open:
		return
	_is_open = true
	moves.go_to_last()
	var torn_off: float = size.x + TopBarStyle.TEAR_TAPER + TopBarStyle.TEAR_SETTLE
	_run_tear(torn_off, TopBarStyle.TEAR_SECONDS, TEARING_CURL_REACH)
	_tear_tween.tween_callback(func() -> void: _front = INF)
	_sound_the_tear(_tear_tween, TopBarStyle.TEAR_SECONDS)

func close() -> void:
	if !_is_open:
		return
	_is_open = false
	if is_inf(_front):
		_front = size.x + TopBarStyle.TEAR_TAPER
	_run_tear(CORNER, CLOSE_SECONDS, CURL_REACH)
	SFXManager.play(CLOSE_SOUND)

func get_front() -> float:
	return _front

## The picture's edge is on its way.
func is_tearing() -> bool:
	return !is_inf(_front)

func shows_moves() -> bool:
	return is_inf(_front) or _front > LIFTED_CORNER

## The torn edge at x as it shows now, from the top of the screen; NAN where the
## picture is whole.
func get_edge_at(x: float) -> float:
	return shown_edge_y(x) - ABOVE_SCREEN

func _run_tear(to: float, seconds: float, curl_reach: float) -> void:
	for running in [_tear_tween, _lift_tween]:
		if running != null and running.is_valid():
			running.kill()
	_settle_corner()
	_tear_tween = create_tween()
	_tear_tween.tween_property(self, "_front", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tear_tween.parallel().tween_property(_curl, "reach", curl_reach, seconds * 0.5)

func _settle_corner() -> void:
	_corner.shows_closing_mark = _is_open
	_corner.size = CLOSE_AREA if _is_open else CORNER_AREA
	moves.mouse_filter = Control.MOUSE_FILTER_STOP if _is_open else Control.MOUSE_FILTER_IGNORE

func _lift_corner(lifted: bool) -> void:
	if _is_open or (_tear_tween != null and _tear_tween.is_running()):
		return
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = create_tween().set_parallel()
	_lift_tween.tween_property(self, "_front", LIFTED_CORNER if lifted else CORNER, LIFT_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_lift_tween.tween_property(_curl, "reach", LIFTED_CURL_REACH if lifted else CURL_REACH, LIFT_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)

func _redraw_all() -> void:
	super()
	moves.queue_redraw()
	_curl.queue_redraw()


## Clear over the curled corner; over the open strip, the mark that closes it:
## the way the tear runs back.
class _CornerButton:
	extends BaseButton

	const MARK_MIDDLE: Vector2 = Vector2(16.0, 23.0)
	const MARK_SIZE: Vector2 = Vector2(4.5, 7.0)
	const MARK_STROKE: float = 2.0

	var shows_closing_mark: bool = false:
		set(value):
			shows_closing_mark = value
			queue_redraw()

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		# The paper is heard instead.
		set_meta("sfx_click", "")
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		if !shows_closing_mark:
			return
		var ink: Color = UiPalette.INK if get_draw_mode() == DRAW_HOVER or get_draw_mode() == DRAW_HOVER_PRESSED else UiPalette.INK_SOFT
		var tip: Vector2 = MARK_MIDDLE - Vector2(MARK_SIZE.x * 0.5, 0.0)
		draw_polyline(PackedVector2Array([tip + Vector2(MARK_SIZE.x, -MARK_SIZE.y), tip, tip + MARK_SIZE]), ink, MARK_STROKE, true)
