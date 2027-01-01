extends RefCounted

## Writes one half-turn on the move strip, mark after mark from the left, and
## says how far each reaches. Without a canvas it only measures. Golems stand on
## the strip in the picture the info beside the board shows them in, a stamp is
## its sigillum, cut out of it; the squares go by the names on the board's rim.
## In the base 1280x720 units, 0 the top of the screen.

const MatchLogTurns = preload("res://Scripts/MatchView/MatchLogTurns.gd")
const CrownGold = preload("res://Scripts/MatchView/CrownGold.gd")
const CrownMark = preload("res://Scripts/MatchView/CrownMark.gd")
const TopBarIcons = preload("res://Scripts/TopBar/TopBarIcons.gd")
const StampSigillum = preload("res://Scripts/StampSigillum.gd")

## The middle of the text and of everything that is not a golem.
const MIDDLE: float = 22.0
const FEET: float = 42.0
const GOLEM_HEIGHT: float = 40.0
## What it took is a little smaller than the golem that moved.
const TAKEN_HEIGHT: float = 34.0
const CROWN_WIDTH: float = 13.0
## The widest one, the circle.
const SIGILLUM_SIZE: float = 34.0
const ICON_SIZE: float = 15.0
const HOURGLASS_SIZE: float = 14.0
const ARROW_LENGTH: float = 11.0
const CROSS_SIZE: float = 8.0
const STROKE: float = 1.6

const PADDING_LEFT: float = 8.0
const PADDING_RIGHT: float = 9.0
const MARK_GAP: float = 9.0
const PART_GAP: float = 3.0
const NUMBER_GAP: float = 5.0

## The golems' pictures are ten times the size and have no mipmaps: drawn this
## small as they are, they would be all jags. Small copies this many pixels high
## are drawn instead, enough for a 4K screen.
const SMALL_PICTURE_HEIGHT: int = 120

const UNKNOWN: String = "?"
const UNSEEN_GOLEM_ALPHA: float = 0.28

## (stamp, whose golem it is) -> the golem's picture; no stamp, a sleeping one's.
var golem_texture_provider: Callable
## Ink and pictures are this strong at an x: 1 all there, 0 not at all.
var strength_at: Callable

## Picture -> its small copy, kept as long as the game runs.
static var _small_pictures: Dictionary = {}
static var _figures: Dictionary = {}

var _canvas: CanvasItem = null
var _x: float = 0.0
var _small_font: Font
var _font: Font
var _small_size: int = 13
var _size: int = 14

func set_theme_from(control: Control) -> void:
	_font = control.get_theme_font(&"font", &"FieldLabel")
	_size = control.get_theme_font_size(&"font_size", &"FieldLabel")
	_small_font = control.get_theme_font(&"font", &"CaptionLabel")
	_small_size = control.get_theme_font_size(&"font_size", &"CaptionLabel")

## Writes the turn from `from_x` on, or only measures it with no canvas. `full`
## gives the names and the effects as well. Returns where the turn ends and
## where each of its marks does: [end, [mark's end, ...]].
func write_turn(canvas: CanvasItem, turn: Dictionary, full: bool, from_x: float) -> Array:
	_canvas = canvas
	_x = from_x + PADDING_LEFT
	var index: int = turn["index"]
	if index % 2 == 0:
		_write("%d." % (index / 2 + 1), _small_font, _small_size, UiPalette.INK_SOFT)
		_x += NUMBER_GAP
	var ends := PackedFloat32Array()
	var marks: Array = turn["marks"]
	if marks.is_empty():
		_write("–", _font, _size, UiPalette.INK_SOFT)
	for mark_index in range(marks.size()):
		if mark_index > 0:
			_x += MARK_GAP
		_write_mark(marks[mark_index], full)
		ends.append(_x)
	_canvas = null
	return [_x + PADDING_RIGHT, ends]

func _write_mark(mark: Dictionary, full: bool) -> void:
	var stamp: Stamp = StampLibrary.get_stamp(str(mark.get("stamp", "")))
	match str(mark["what"]):
		MatchLogTurns.AFFIXED:
			_draw_sigillum(stamp, str(mark.get("print", "")))
			_write_name(stamp, full)
			_write_square(mark.get("square", UNKNOWN))
		MatchLogTurns.CROWNED:
			_draw_crown(Vector2(_x + CROWN_WIDTH * 0.5, MIDDLE), 1.2)
			_x += CROWN_WIDTH + PART_GAP
			_write_square(mark.get("square", UNKNOWN))
		MatchLogTurns.MOVED:
			_draw_golem(mark, stamp, GOLEM_HEIGHT)
			_write_name(stamp, full)
			_write_way(mark)
		MatchLogTurns.TAKEN:
			_draw_cross()
			_draw_golem(mark, stamp, TAKEN_HEIGHT)
			if full and mark.has("back_at"):
				_draw_arrow()
				_write_square(mark["back_at"])
		MatchLogTurns.SHIELDED:
			_draw_icon(StampEffect.TYPE_UNCAPTURABLE)
			_draw_golem(mark, stamp, TAKEN_HEIGHT)
		MatchLogTurns.RETURNED:
			_draw_arrow()
			_draw_golem(mark, stamp, TAKEN_HEIGHT)
			_write_square(mark.get("square", UNKNOWN))
		_:
			_draw_sigillum(stamp, str(mark.get("print", "")))
			_write_square(mark.get("square", UNKNOWN))
	if full or mark["what"] == MatchLogTurns.EFFECT:
		for effect_type: String in mark["effects"]:
			_x += PART_GAP
			_draw_icon(effect_type)
	if mark.has("ran_out") and (full or mark["what"] == MatchLogTurns.RAN_OUT):
		_draw_hourglass()

# --- The parts, each moving on by its own width -------------------------------

func _write_name(stamp: Stamp, full: bool) -> void:
	if full and stamp != null:
		_write(stamp.stamp_name, _small_font, _small_size, UiPalette.INK)
		_x += PART_GAP + 1.0

func _write_square(square_name: String) -> void:
	_write(square_name, _font, _size, UiPalette.INK)

func _write_way(mark: Dictionary) -> void:
	if !mark.has("from") and !mark.has("to"):
		_write_square(UNKNOWN)
		return
	_write_square(mark.get("from", UNKNOWN))
	_x += PART_GAP
	_draw_arrow()
	_write_square(mark.get("to", UNKNOWN))

func _write(text: String, font: Font, font_size: int, ink: Color) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var strength: float = _get_strength(width)
	if strength > 0.0:
		var baseline: float = MIDDLE + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		_canvas.draw_string(font, Vector2(_x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(ink, ink.a * strength))
	_x += width

func _draw_golem(mark: Dictionary, stamp: Stamp, height: float) -> void:
	var texture: Texture2D = _get_small(golem_texture_provider.call(stamp, int(mark["player"])))
	var picture_scale: float = height / texture.get_size().y
	var extent: Vector2 = texture.get_size() * picture_scale
	var strength: float = _get_strength(extent.x) * (UNSEEN_GOLEM_ALPHA if MatchLogTurns.is_unknown_golem(mark) else 1.0)
	if strength > 0.0:
		var corner := Vector2(_x, FEET - extent.y)
		var head := Vector2.ZERO
		if mark.has("crown"):
			head = corner + CrownMark.get_head(texture) * picture_scale + Vector2(0.0, CROWN_WIDTH * CrownMark.SIT_SHARE)
			draw_crown_half(_canvas, head, CROWN_WIDTH, false, strength)
		_canvas.draw_texture_rect(texture, Rect2(corner, extent), false, Color(1.0, 1.0, 1.0, strength))
		if mark.has("crown"):
			draw_crown_half(_canvas, head, CROWN_WIDTH, true, strength)
	_x += extent.x + PART_GAP

func _draw_sigillum(stamp: Stamp, print_id: String) -> void:
	if stamp == null:
		return
	# Asked for while measuring too, so that it is ready when the strip opens.
	var picture: Texture2D = StampSigillum.get_picture(stamp, print_id)
	var strength: float = _get_strength(SIGILLUM_SIZE)
	if strength > 0.0:
		var shown: Vector2 = Vector2.ONE * SIGILLUM_SIZE / StampSigillum.SHAPE_SHARE
		var middle := Vector2(_x + SIGILLUM_SIZE * 0.5, MIDDLE)
		_canvas.draw_texture_rect(picture, Rect2(middle - shown * 0.5, shown), false, Color(1.0, 1.0, 1.0, strength))
	_x += SIGILLUM_SIZE + PART_GAP + 1.0

static func _get_small(picture: Texture2D) -> Texture2D:
	if !_small_pictures.has(picture):
		var image: Image = picture.get_image()
		if image == null or image.is_empty():
			return picture
		if image.is_compressed():
			image.decompress()
		image.resize(roundi(SMALL_PICTURE_HEIGHT * float(image.get_width()) / float(image.get_height())), SMALL_PICTURE_HEIGHT, Image.INTERPOLATE_TRILINEAR)
		image.generate_mipmaps()
		_small_pictures[picture] = ImageTexture.create_from_image(image)
	return _small_pictures[picture]

## The part of a golem's picture that has the golem in it, in shares of the
## picture: they leave room over the shorter ones.
static func get_figure(picture: Texture2D) -> Rect2:
	if !_figures.has(picture):
		var image: Image = _get_small(picture).get_image()
		var figure := Rect2(image.get_used_rect())
		var extent := Vector2(image.get_size())
		_figures[picture] = Rect2(figure.position / extent, figure.size / extent) if figure.has_area() else Rect2(0.0, 0.0, 1.0, 1.0)
	return _figures[picture]

func _draw_crown(middle: Vector2, size_share: float) -> void:
	var strength: float = _get_strength(CROWN_WIDTH)
	if strength > 0.0:
		draw_crown_half(_canvas, middle, CROWN_WIDTH * size_share, false, strength)
		draw_crown_half(_canvas, middle, CROWN_WIDTH * size_share, true, strength)

## The far half of the ring, which goes behind the head, or the near one.
static func draw_crown_half(canvas: CanvasItem, middle: Vector2, width: float, is_near: bool, strength: float) -> void:
	var picture: Texture2D = CrownGold.worn_ring_texture()
	var picture_size: Vector2 = picture.get_size()
	var shown: Vector2 = picture_size * width / picture_size.x
	var part := Rect2(0.0, 0.5 if is_near else 0.0, 1.0, 0.5)
	canvas.draw_texture_rect_region(
		picture,
		Rect2(middle - shown * 0.5 + part.position * shown, part.size * shown),
		Rect2(part.position * picture_size, part.size * picture_size),
		Color(1.0, 1.0, 1.0, strength)
	)

func _draw_arrow() -> void:
	var strength: float = _get_strength(ARROW_LENGTH)
	if strength > 0.0:
		var ink := Color(UiPalette.INK, strength)
		var tip := Vector2(_x + ARROW_LENGTH - 0.5, MIDDLE + 1.0)
		_canvas.draw_line(Vector2(_x, tip.y), tip - Vector2(0.8, 0.0), ink, STROKE, true)
		_canvas.draw_polyline(PackedVector2Array([tip + Vector2(-3.8, -3.3), tip, tip + Vector2(-3.8, 3.3)]), ink, STROKE, true)
	_x += ARROW_LENGTH + PART_GAP

func _draw_cross() -> void:
	var strength: float = _get_strength(CROSS_SIZE)
	if strength > 0.0:
		var ink := Color(UiPalette.INK, strength)
		var middle := Vector2(_x + CROSS_SIZE * 0.5, MIDDLE + 1.0)
		var arm := Vector2.ONE * CROSS_SIZE * 0.45
		_canvas.draw_line(middle - arm, middle + arm, ink, STROKE * 1.2, true)
		_canvas.draw_line(middle + Vector2(arm.x, -arm.y), middle + Vector2(-arm.x, arm.y), ink, STROKE * 1.2, true)
	_x += CROSS_SIZE + PART_GAP

func _draw_icon(effect_type: String) -> void:
	var icon: Texture2D = StampEffect.get_effect_icon_standalone_texture(effect_type)
	if icon == null:
		return
	var width: float = ICON_SIZE * icon.get_size().x / icon.get_size().y
	var strength: float = _get_strength(width)
	if strength > 0.0:
		_canvas.draw_texture_rect(icon, Rect2(_x, MIDDLE - ICON_SIZE * 0.5, width, ICON_SIZE), false, Color(1.0, 1.0, 1.0, strength))
	_x += width + PART_GAP

func _draw_hourglass() -> void:
	_x += PART_GAP
	var strength: float = _get_strength(HOURGLASS_SIZE)
	if strength > 0.0:
		TopBarIcons.draw_icon(_canvas, "hourglass", Rect2(_x, MIDDLE - HOURGLASS_SIZE * 0.5, HOURGLASS_SIZE, HOURGLASS_SIZE), Color(UiPalette.INK, strength))
	_x += HOURGLASS_SIZE

## Of something this wide that starts here; 0 while only measuring.
func _get_strength(width: float) -> float:
	return strength_at.call(_x + width * 0.5) if _canvas != null else 0.0
