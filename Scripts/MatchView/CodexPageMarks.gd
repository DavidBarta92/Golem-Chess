extends Control

## The codex's pages on the board's near rim: a little upright mark for every
## stamp a page still holds, a group of them per page. The open page's group
## stands in the codex's outline, which slides over to the next group as the
## page turns. A page that has run out is gone from the row and the rest close
## up around the middle; the open one keeps the codex there, empty, until the
## turn moves on from it. Changes run over a moment.

## page_marker_outline.png is the outline of page_marker.png: draw it again if
## that one changes. Its drawn part is this share of the picture's width.
const CODEX: Texture2D = preload("res://Assets/page_marker_outline.png")
const CODEX_SIZE: float = 45.0
const CODEX_DRAWN_WIDTH: float = 0.81
## The marks stand this share of the codex down from its top, clear of its
## curled corner, and the groups beside it in line with them.
const MARK_CENTRE_Y: float = 0.4
const MARK_SIZE: Vector2 = Vector2(3.5, 6.0)
const MARK_GAP: float = 2.5
const GROUP_GAP: float = 10.0
## The mark's picture: white with a clear rim, so its edges stay soft wherever
## it lands between pixels.
const MARK_PICTURE: Vector2i = Vector2i(12, 20)
const MARK_PICTURE_RIM: int = 2

const BRIGHT: Color = Color(0.96, 0.95, 0.91)
const PALE: Color = Color(0.82, 0.80, 0.74)
const CLOSED_ALPHA: float = 0.6

const CHANGE_SECONDS: float = 0.22

var _mark: Texture2D = _make_mark()

## Each page's state as it is drawn, on the way to what it should be.
var _counts: PackedFloat32Array = []
var _open: PackedFloat32Array = []
var _lit: PackedFloat32Array = []
## 1 for a page in the row, 0 for one that has run out.
var _present: PackedFloat32Array = []
var _target_counts: PackedFloat32Array = []
var _open_page: int = 0
var _lit_page: int = -1

func _init() -> void:
	_counts.resize(DeckManager.CODEX_PAGE_COUNT)
	_open.resize(DeckManager.CODEX_PAGE_COUNT)
	_lit.resize(DeckManager.CODEX_PAGE_COUNT)
	_present.resize(DeckManager.CODEX_PAGE_COUNT)
	_target_counts.resize(DeckManager.CODEX_PAGE_COUNT)
	var full_group: float = _get_group_width(DeckManager.CODEX_STAMPS_PER_PAGE)
	custom_minimum_size = Vector2(_get_codex_width() + (full_group + GROUP_GAP) * (DeckManager.CODEX_PAGE_COUNT - 1), CODEX_SIZE)
	size = custom_minimum_size
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _ready() -> void:
	set_process(false)

func show_pages(page_counts: Array[int], open_page: int) -> void:
	for index in range(DeckManager.CODEX_PAGE_COUNT):
		_target_counts[index] = page_counts[index] if index < page_counts.size() else 0
	_open_page = open_page
	set_process(true)

## The page the cursor is about to turn to; -1 for none.
func light_page(page_index: int) -> void:
	if page_index != _lit_page:
		_lit_page = page_index
		set_process(true)

func _process(delta: float) -> void:
	var step: float = delta / CHANGE_SECONDS
	var settled: bool = true
	for index in range(DeckManager.CODEX_PAGE_COUNT):
		var open: float = 1.0 if index == _open_page else 0.0
		var lit: float = 1.0 if index == _lit_page else 0.0
		var present: float = 1.0 if _target_counts[index] > 0.0 or index == _open_page else 0.0
		# A whole page that fills at once (a match beginning) takes no longer.
		var count_step: float = step * maxf(1.0, absf(_target_counts[index] - _counts[index]))
		_open[index] = move_toward(_open[index], open, step)
		_lit[index] = move_toward(_lit[index], lit, step)
		_present[index] = move_toward(_present[index], present, step)
		_counts[index] = move_toward(_counts[index], _target_counts[index], count_step)
		settled = settled and _open[index] == open and _lit[index] == lit and _present[index] == present and _counts[index] == _target_counts[index]
	queue_redraw()
	if settled:
		set_process(false)

## Only where there are pages: the row can be shorter than its place.
func _has_point(point: Vector2) -> bool:
	var row_width: float = _get_row_width()
	return Rect2((size.x - row_width) * 0.5, 0.0, row_width, size.y).has_point(point)

func _get_codex_width() -> float:
	return CODEX_SIZE * CODEX_DRAWN_WIDTH

func _get_group_width(count: float) -> float:
	return maxf(count * MARK_SIZE.x + (count - 1.0) * MARK_GAP, 0.0)

## A page's own width: its group's, or the codex's while it is open.
func _get_page_width(index: int) -> float:
	return lerpf(_get_group_width(_counts[index]), _get_codex_width(), smoothstep(0.0, 1.0, _open[index]))

func _get_row_width() -> float:
	var width: float = 0.0
	for index in range(DeckManager.CODEX_PAGE_COUNT):
		width += (_get_page_width(index) + GROUP_GAP) * smoothstep(0.0, 1.0, _present[index])
	return maxf(width - GROUP_GAP, 0.0)

func _draw() -> void:
	var left: float = (size.x - _get_row_width()) * 0.5
	var marks_y: float = (size.y - CODEX_SIZE) * 0.5 + CODEX_SIZE * MARK_CENTRE_Y
	# The codex stands where the open page is, between two while it turns.
	var codex_x: float = 0.0
	var codex_weight: float = 0.0
	for index in range(DeckManager.CODEX_PAGE_COUNT):
		var present: float = smoothstep(0.0, 1.0, _present[index])
		var open: float = smoothstep(0.0, 1.0, _open[index])
		var width: float = _get_page_width(index) * present
		var centre_x: float = left + width * 0.5
		left += width + GROUP_GAP * present
		codex_x += centre_x * open
		codex_weight += open
		if present > 0.0:
			_draw_marks(index, Vector2(centre_x, marks_y), present, open)
	if codex_weight > 0.0:
		var codex_centre := Vector2(codex_x / codex_weight, size.y * 0.5)
		var codex_rect := Rect2(codex_centre - Vector2.ONE * CODEX_SIZE * 0.5, Vector2.ONE * CODEX_SIZE)
		draw_texture_rect(CODEX, codex_rect, false, Color(BRIGHT, minf(codex_weight, 1.0)))

func _draw_marks(index: int, centre: Vector2, present: float, open: float) -> void:
	var lit: float = smoothstep(0.0, 1.0, _lit[index])
	var color: Color = Color(PALE, lerpf(CLOSED_ALPHA, 1.0, lit)).lerp(BRIGHT, open)
	var mark_size: Vector2 = MARK_SIZE * present
	var picture_size: Vector2 = mark_size * Vector2(MARK_PICTURE) / Vector2(MARK_PICTURE - Vector2i.ONE * MARK_PICTURE_RIM * 2)
	# What is left keeps to the middle of the group, and a mark on its way off
	# is not pushed out of the codex by that.
	var middle: float = (maxf(_counts[index], 1.0) - 1.0) * 0.5
	var outermost: float = (DeckManager.CODEX_STAMPS_PER_PAGE - 1) * 0.5
	for place in range(DeckManager.CODEX_STAMPS_PER_PAGE):
		var held: float = clampf(_counts[index] - place, 0.0, 1.0)
		if held <= 0.0:
			continue
		var mark_centre: Vector2 = centre + Vector2((MARK_SIZE.x + MARK_GAP) * present * minf(place - middle, outermost), 0.0)
		draw_texture_rect(_mark, Rect2(mark_centre - picture_size * 0.5, picture_size), false, Color(color, color.a * held))

static func _make_mark() -> Texture2D:
	var image := Image.create_empty(MARK_PICTURE.x, MARK_PICTURE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.0))
	image.fill_rect(Rect2i(Vector2i.ONE * MARK_PICTURE_RIM, MARK_PICTURE - Vector2i.ONE * MARK_PICTURE_RIM * 2), Color.WHITE)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
