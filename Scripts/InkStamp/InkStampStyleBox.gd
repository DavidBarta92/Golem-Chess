@tool
class_name InkStampStyleBox
extends StyleBox

## A StyleBoxFlat printed like a rubber stamp: the same shape and colours, with
## a little ink missing in small specks and slightly ragged edges (see
## Docs/Style/STYLE_PLAN.md, "Ink-stamp texture"). The prints are 9-patch PNGs
## baked by tools/generate_ink_stamps.py into ui/themes/stamp/, a few variants
## per style; each control draws the variant its canvas item picks, so two
## neighbours rarely share a pattern. Edges and centre tile instead of
## stretching, so the specks keep their size on a control of any size.
## Without baked prints it draws the plain shape.
##
## The content margins, expand margins and shadow all come from the shape.
## After changing the shape, run the tool again.

const STAMP_DIR: String = "res://ui/themes/stamp/"
## Transparent border around the shape in each print, room for ragged edges.
## Keep these two in step with PAD and CORNER_EXTRA in the tool.
const PAD: int = 2
const CORNER_EXTRA: int = 2

## What is printed: geometry, colours, margins, shadow. Also the fallback.
@export var shape: StyleBoxFlat:
	set(value):
		if shape != null and shape.changed.is_connected(_sync_from_shape):
			shape.changed.disconnect(_sync_from_shape)
		shape = value
		if shape != null:
			shape.changed.connect(_sync_from_shape)
		_sync_from_shape()
## The prints are <stamp_name>_<n>.png in STAMP_DIR, n from 0.
@export var stamp_name: String = "":
	set(value):
		stamp_name = value
		_prints_loaded = false
		emit_changed()
@export_range(1, 16) var variants: int = 4:
	set(value):
		variants = value
		_prints_loaded = false
		emit_changed()
## The ink blot's density (Docs/Style/INK_BLOT.md) is left out of the prints:
## the control draws it live (InkHoverFill gives the buttons it floods
## Shaders/ink_frame.gdshader), so the frame shares its blotches with the
## hover's ink. The wandering edge is baked either way. Run the tool after
## changing it.
@export var live_blot: bool = false

var _prints: Array[Texture2D] = []
var _prints_loaded: bool = false
var _shadow: StyleBoxFlat

## The corner size, per side, of a print of this shape: the 9-patch margins.
static func patch_margins(flat: StyleBoxFlat) -> Vector4i:
	var left: float = maxf(maxf(flat.corner_radius_top_left, flat.corner_radius_bottom_left), flat.border_width_left)
	var top: float = maxf(maxf(flat.corner_radius_top_left, flat.corner_radius_top_right), flat.border_width_top)
	var right: float = maxf(maxf(flat.corner_radius_top_right, flat.corner_radius_bottom_right), flat.border_width_right)
	var bottom: float = maxf(maxf(flat.corner_radius_bottom_left, flat.corner_radius_bottom_right), flat.border_width_bottom)
	return Vector4i(
		PAD + ceili(left) + CORNER_EXTRA,
		PAD + ceili(top) + CORNER_EXTRA,
		PAD + ceili(right) + CORNER_EXTRA,
		PAD + ceili(bottom) + CORNER_EXTRA
	)

func _sync_from_shape() -> void:
	_shadow = null
	if shape != null:
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			set_content_margin(side, shape.get_margin(side))
		if shape.shadow_size > 0 and shape.shadow_color.a > 0.0:
			_shadow = StyleBoxFlat.new()
			_shadow.bg_color = Color(0, 0, 0, 0)
			# As a StyleBoxFlat does: a box with a centre has its shadow under
			# all of it, not just around it - else an offset shadow leaves an
			# unshaded band along the box's edge.
			_shadow.draw_center = shape.draw_center
			_shadow.shadow_color = shape.shadow_color
			_shadow.shadow_size = shape.shadow_size
			_shadow.shadow_offset = shape.shadow_offset
			_shadow.corner_radius_top_left = shape.corner_radius_top_left
			_shadow.corner_radius_top_right = shape.corner_radius_top_right
			_shadow.corner_radius_bottom_right = shape.corner_radius_bottom_right
			_shadow.corner_radius_bottom_left = shape.corner_radius_bottom_left
	emit_changed()

func _area(rect: Rect2) -> Rect2:
	return rect.grow_individual(shape.expand_margin_left, shape.expand_margin_top, shape.expand_margin_right, shape.expand_margin_bottom)

func _get_draw_rect(rect: Rect2) -> Rect2:
	if shape == null:
		return rect
	return _area(rect).grow(PAD)

func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	# A flat box draws nothing in an empty rect (a scroll bar with nothing to
	# scroll asks for one); the padding around a print must not either.
	if shape == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var print_texture: Texture2D = _print_for(to_canvas_item)
	if print_texture == null:
		shape.draw(to_canvas_item, rect)
		return
	var area: Rect2 = _area(rect)
	if _shadow != null:
		_shadow.draw(to_canvas_item, area)
	var margins: Vector4i = patch_margins(shape)
	var target: Rect2 = area.grow(PAD)
	# A control smaller than the print's two corners together (a pill 36
	# high on corners of 20) would have them overlap, and each end would be
	# the top of one corner meeting the bottom of the other, as if cut in
	# half. The whole print is drawn that much smaller instead.
	var fit: float = minf(1.0, minf(target.size.x / float(margins.x + margins.z), target.size.y / float(margins.y + margins.w)))
	if fit < 1.0:
		_draw_print_scaled(to_canvas_item, target, print_texture, margins, fit)
		return
	RenderingServer.canvas_item_add_nine_patch(
		to_canvas_item,
		target,
		Rect2(Vector2.ZERO, print_texture.get_size()),
		print_texture.get_rid(),
		Vector2(margins.x, margins.y),
		Vector2(margins.z, margins.w),
		RenderingServer.NINE_PATCH_TILE,
		RenderingServer.NINE_PATCH_TILE
	)

## The print `fit` times its size, in nine pieces drawn one by one: a
## nine-patch draws its corners at full size. The edges and the middle are cut
## from the print at the same scale where it has enough of them, so the specks
## keep one size, and stretched where it has not. Drawn in the control's own
## units, so the live blot (Shaders/ink_frame.gdshader) still lines up with
## the hover's ink.
static func _draw_print_scaled(canvas_item: RID, target: Rect2, print_texture: Texture2D, margins: Vector4i, fit: float) -> void:
	var source_size: Vector2 = print_texture.get_size()
	var columns: Array = _piece_spans(target.position.x, target.size.x, source_size.x, margins.x, margins.z, fit)
	var rows: Array = _piece_spans(target.position.y, target.size.y, source_size.y, margins.y, margins.w, fit)
	for row: Array in rows:
		for column: Array in columns:
			if column[1] <= 0.01 or row[1] <= 0.01:
				continue
			RenderingServer.canvas_item_add_texture_rect_region(
				canvas_item,
				Rect2(column[0], row[0], column[1], row[1]),
				print_texture.get_rid(),
				Rect2(column[2], row[2], column[3], row[3])
			)

## Along one axis, the near corner, the middle and the far corner, each as
## [where it starts, how long it is drawn, where it starts in the print, how
## much of the print it takes].
static func _piece_spans(start: float, length: float, source_length: float, near: int, far: int, fit: float) -> Array:
	var near_drawn: float = float(near) * fit
	var far_drawn: float = float(far) * fit
	var middle_drawn: float = maxf(0.0, length - near_drawn - far_drawn)
	var middle_room: float = source_length - float(near + far)
	var middle_taken: float = minf(middle_room, middle_drawn / fit)
	return [
		[start, near_drawn, 0.0, float(near)],
		[start + near_drawn, middle_drawn, float(near) + (middle_room - middle_taken) * 0.5, middle_taken],
		[start + length - far_drawn, far_drawn, source_length - float(far), float(far)],
	]

func _print_for(canvas_item: RID) -> Texture2D:
	if !_prints_loaded:
		_load_prints()
	if _prints.is_empty():
		return null
	return _prints[canvas_item.get_id() % _prints.size()]

func _load_prints() -> void:
	_prints_loaded = true
	_prints.clear()
	if stamp_name.is_empty():
		return
	for index in range(variants):
		var path: String = "%s%s_%d.png" % [STAMP_DIR, stamp_name, index]
		if ResourceLoader.exists(path):
			var texture := load(path) as Texture2D
			if texture != null:
				_prints.append(texture)
