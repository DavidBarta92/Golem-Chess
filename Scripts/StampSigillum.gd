extends RefCounted

## The sigillum cut out of its stamp: the shape at the stamp's heart with the
## ground, the picture and the marks the stamp has in it, and a thin line of ink
## around it, so that a pale one reads on paper too. A small picture, for where
## a whole stamp would be too small to say anything (MatchLogPen).
##
## What the stamp looks like is asked of a StampVisual that is never shown, the
## marks of the StampPatternView in it.

const STAMP_SCENE: PackedScene = preload("res://Scenes/StampVisual.tscn")

## The picture's side in pixels: enough for the move strip on a 4K screen.
const SIDE: int = 120
## The part of the stamp in the picture, in StampVisual.tscn's own pixels: the
## widest shape (Assets/basic_mask.svg) and around it the room for the line.
const PART: Rect2 = Rect2(4.6, 15.3, 159.2, 159.2)
## The widest shape's share of the picture.
const SHAPE_SHARE: float = 0.94
## Across the stamp, from where to where its ground turns from one colour into
## the other (stamp_square_gradient.gdshader).
const GROUND_TURNS: Vector2 = Vector2(0.1021, 0.8969)
## The line around the shape, in the picture's pixels.
const LINE_WIDTH: float = 2.6
const LINE_STRENGTH: float = 0.5
const LINE_STEPS: int = 8

const WHOLE: Rect2i = Rect2i(0, 0, SIDE, SIDE)

## By stamp and print, kept as long as the game runs.
static var _pictures: Dictionary = {}
## By a shape's mask: {"inside": how much of each pixel is in it, "line": the
## picture of the line around it}.
static var _shapes: Dictionary = {}
static var _marks: Dictionary = {}

## A shape takes longer than all the rest of a sigillum. Called while a match
## comes up, so that none is left for the middle of a move.
static func prepare_shapes() -> void:
	for mask: Texture2D in [
		StampVisual.BASIC_TYPE_MASK_TEXTURE,
		StampVisual.SHARED_TYPE_MASK_TEXTURE,
		StampVisual.RETURNER_TYPE_MASK_TEXTURE,
		StampVisual.SE_TENANT_TYPE_MASK_TEXTURE,
		StampVisual.OVERSEAL_TYPE_MASK_TEXTURE,
	]:
		_get_shape(mask)

static func get_picture(stamp: Stamp, print_id: String) -> Texture2D:
	var stamp_print: StampPrint = _find_print(stamp, print_id)
	var key: String = "%s/%s" % [stamp.stamp_code, stamp_print.print_id if stamp_print != null else ""]
	if !_pictures.has(key):
		_pictures[key] = _paint(stamp, stamp_print)
	return _pictures[key]

## Null for the stamp's own look, and while a player's drawing has not arrived.
static func _find_print(stamp: Stamp, print_id: String) -> StampPrint:
	if print_id.is_empty():
		return null
	if DrawingStore.is_drawing_print_id(print_id):
		return DrawingStore.instance().get_print(print_id, stamp.stamp_code)
	return StampPrintLibrary.get_print(print_id)

static func _paint(stamp: Stamp, stamp_print: StampPrint) -> Texture2D:
	var look: StampVisual = STAMP_SCENE.instantiate()
	look.stamp = stamp
	look.stamp_print = stamp_print
	var picture: Image = _paint_ground(look._get_square_color_a(), look._get_square_color_b())
	var art: Texture2D = look._get_stamp_art_texture()
	if art != null:
		picture.blend_rect(_take_part(art), WHOLE, Vector2i.ZERO)
	var pattern: StampPatternView = look.get_node(^"PatternView")
	pattern.set_stamp(stamp)
	pattern.set_marker_color_override(look._get_look_color(&"marker_color", Color(0, 0, 0, 0)))
	_lay_marks(picture, pattern)
	var shape: Dictionary = _get_shape(look._get_type_mask_texture())
	look.free()

	var sigillum: Image = shape["line"].duplicate()
	sigillum.blend_rect(_with_alpha(picture, shape["inside"]), WHOLE, Vector2i.ZERO)
	sigillum.generate_mipmaps()
	return ImageTexture.create_from_image(sigillum)

static func _with_alpha(picture: Image, alpha: PackedByteArray) -> Image:
	var pixels: PackedByteArray = picture.get_data()
	for index in range(alpha.size()):
		pixels[index * 4 + 3] = alpha[index]
	return Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, pixels)

static func _get_alpha(picture: Image, strength: float) -> PackedByteArray:
	var pixels: PackedByteArray = picture.get_data()
	var alpha := PackedByteArray()
	alpha.resize(SIDE * SIDE)
	for index in range(alpha.size()):
		alpha[index] = int(pixels[index * 4 + 3] * strength)
	return alpha

static func _paint_ground(from: Color, to: Color) -> Image:
	var row := Image.create_empty(SIDE, 1, false, Image.FORMAT_RGBA8)
	for x in range(SIDE):
		var across: float = (PART.position.x + PART.size.x * (x + 0.5) / SIDE) / StampVisual.STAMP_SIZE.x
		row.set_pixel(x, 0, from.lerp(to, clampf(inverse_lerp(GROUND_TURNS.x, GROUND_TURNS.y, across), 0.0, 1.0)))
	row.resize(SIDE, SIDE, Image.INTERPOLATE_NEAREST)
	return row

static func _lay_marks(picture: Image, pattern: StampPatternView) -> void:
	var pixels_per_unit: float = SIDE / PART.size.x
	for marker: Dictionary in pattern.get_markers():
		var place: Rect2 = marker["rect"]
		var mark: Image = _get_mark(marker["texture"], maxi(1, roundi(place.size.x * pixels_per_unit)), marker["color"])
		var middle: Vector2 = (pattern.position + place.get_center() - PART.position) * pixels_per_unit
		picture.blend_rect(mark, Rect2i(Vector2i.ZERO, mark.get_size()), Vector2i((middle - Vector2(mark.get_size()) * 0.5).round()))

static func _get_mark(texture: Texture2D, side: int, color: Color) -> Image:
	var key: Array = [texture, side, color]
	if !_marks.has(key):
		var mark: Image = _read(texture)
		mark.resize(side, side, Image.INTERPOLATE_TRILINEAR)
		for y in range(side):
			for x in range(side):
				mark.set_pixel(x, y, mark.get_pixel(x, y) * color)
		_marks[key] = mark
	return _marks[key]

static func _get_shape(mask: Texture2D) -> Dictionary:
	if !_shapes.has(mask):
		var shape: Image = _take_part(mask)
		# The shape moved a little in every direction.
		var line := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		for step in range(LINE_STEPS):
			line.blend_rect(shape, WHOLE, Vector2i((Vector2.from_angle(TAU * step / LINE_STEPS) * LINE_WIDTH).round()))
		# Ink all over, so that none of it turns dark where it fades out.
		var ink := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		ink.fill(UiPalette.INK)
		_shapes[mask] = {
			"inside": _get_alpha(shape, 1.0),
			"line": _with_alpha(ink, _get_alpha(line, LINE_STRENGTH)),
		}
	return _shapes[mask]

## PART of a picture that covers the stamp, cropped as the stamp crops it
## (stamp_art_mask.gdshader).
static func _take_part(texture: Texture2D) -> Image:
	var image: Image = _read(texture)
	var extent := Vector2(image.get_size())
	var pixels_per_unit: float = minf(extent.x / StampVisual.STAMP_SIZE.x, extent.y / StampVisual.STAMP_SIZE.y)
	var corner: Vector2 = extent * 0.5 + (PART.position - StampVisual.STAMP_SIZE * 0.5) * pixels_per_unit
	var part: Image = image.get_region(Rect2i(Vector2i(corner.round()), Vector2i((PART.size * pixels_per_unit).round())))
	part.resize(SIDE, SIDE, Image.INTERPOLATE_TRILINEAR)
	return part

static func _read(texture: Texture2D) -> Image:
	var image: Image = texture.get_image()
	if image.is_compressed():
		image.decompress()
	# A part taken out of a picture has mipmaps if the picture did, but empty
	# ones, and it would be made small from those.
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	return image
