extends Node2D

## The names of the squares, painted on the board so that the move strip can be
## read off it: the rows' numbers up the right-hand rim, the columns' letters
## along the front, under the rim with the pages and the crown points. A window
## so wide that it cuts the front off has the letters on that rim, close to the
## squares. They stand upright from either player's side; a1 is the same square
## for both (MatchRecord.square_name).

const BoardTileController = preload("res://Scripts/MatchView/BoardTileController.gd")

## The page marks' light ink (CodexPageMarks).
const INK: Color = Color(0.96, 0.95, 0.91, 0.6)
## In board units: how far from the grid the middle of the numbers is, and that
## of the letters while they are on the rim.
const NUMBER_DISTANCE: float = 5.6
const LETTER_DISTANCE: float = 2.2
## How far down the front the middle of the letters is, as a share of its
## height. The tabs come up over its lower half.
const LETTER_DOWN_SHARE: float = 0.3
const LETTER_SIZE: float = 4.4
## Drawn this large and scaled down: the camera's zoom would blur a font of
## LETTER_SIZE.
const FONT_SIZE: int = 32

var match_board

var _geometry
var _drawn_view: int = 0
var _drawn_on_front: bool = true

func setup(board) -> void:
	match_board = board
	_geometry = match_board.get_board_geometry()
	z_as_relative = false
	z_index = BoardGridOverlay.Z_INDEX - 1

func _process(_delta: float) -> void:
	# Comes in with the board (see CrownRim._process).
	modulate.a = match_board.board_tiles_node.modulate.a
	if _geometry.view_color != _drawn_view or _is_front_in_picture() != _drawn_on_front:
		queue_redraw()

func _draw() -> void:
	_drawn_view = _geometry.view_color
	_drawn_on_front = _is_front_in_picture()
	var font: Font = ThemeDB.get_project_theme().get_font(&"font", &"FieldLabel")
	var grid_edge: float = BoardConfig.get_board_pixel_size() * 0.5
	var right: float = 1.0 if _drawn_view >= 0 else -1.0
	var letters_y: float = _get_front_edge().y if _drawn_on_front else _geometry.get_near_direction_local().y * (grid_edge + LETTER_DISTANCE)
	var letters_offset: Vector2 = _get_way_down_front() if _drawn_on_front else Vector2.ZERO
	for index in range(BoardConfig.BOARD_SIZE):
		var square_name: String = MatchRecord.square_name(Vector2(index, index))
		var middle: Vector2 = BoardConfig.get_cell_center_local(Vector2(index, index))
		_write(font, square_name[0], Vector2(middle.x, letters_y), letters_offset)
		_write(font, square_name[1], Vector2(right * (grid_edge + NUMBER_DISTANCE), middle.y), Vector2.ZERO)

## The middle of the edge between the rim and the front, on the flat board.
func _get_front_edge() -> Vector2:
	return _geometry.get_near_direction_local() * (BoardConfig.get_board_pixel_size() * 0.5 + match_board.BOARD_FRAME_VERTICAL_EXTENSION)

func _get_way_down_front() -> Vector2:
	return _geometry.get_near_direction_local() * BoardTileController.BOARD_SIDE_THICKNESS * LETTER_DOWN_SHARE

## Whether there is room for the letters on it.
func _is_front_in_picture() -> bool:
	var foot: Vector2 = _geometry.project_point_local(_get_front_edge(), false) + _get_way_down_front() * 2.0
	return (get_global_transform_with_canvas() * foot).y <= get_viewport_rect().size.y

## `place` is on the flat board, `offset` as the board shows.
func _write(font: Font, letter: String, place: Vector2, offset: Vector2) -> void:
	var here: Vector2 = _geometry.project_point_local(place, false)
	var unit: float = _geometry.project_point_local(place + Vector2.RIGHT, false).x - here.x
	var extent: Vector2 = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	# The camera turns over for the black side.
	draw_set_transform(here + offset, 0.0 if _drawn_view >= 0 else PI, Vector2.ONE * unit * LETTER_SIZE / float(FONT_SIZE))
	draw_string(font, Vector2(-extent.x * 0.5, (font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) * 0.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
