extends Control

## What the mark under the cursor on the move strip (MatchLogStrip) is about, on
## a paper right below it: the stamp or the golem, and what its description says.
## The cursor can go down to it, and the description's underlined words explain
## themselves there; once it is neither on the mark nor on this, the paper goes.

signal cursor_left

const MatchLogPen = preload("res://Scripts/MatchView/MatchLogPen.gd")
const CrownMark = preload("res://Scripts/MatchView/CrownMark.gd")
const STAMP_SCENE: PackedScene = preload("res://Scenes/StampVisual.tscn")
## As the golems on the board and in the info beside it.
const PIECE_WATERCOLOUR: Material = preload("res://Shaders/watercolour_piece.tres")

## From the strip down to the paper. It belongs to this control: the cursor
## crosses it on its way down.
const GAP: float = 10.0
const SCREEN_MARGIN: float = 10.0
const PADDING: Vector2 = Vector2(14.0, 11.0)
const PICTURE_GAP: float = 15.0
## Low enough to end above the board on a 16:9 screen.
const PICTURE_HEIGHT: float = 164.0
const STAMP_ROTATION_DEGREES: float = -2.5
const GOLEM_MAX_WIDTH: float = 132.0
const CROWN_SHARE: float = CrownMark.WIDTH_UNITS / CrownMark.PIECE_HEIGHT_UNITS
## A golem that wears it leaves this much over its head for it.
const CROWN_ROOM: float = 12.0
## The narrowest of these on which the text is no taller than the picture.
const TEXT_WIDTHS: Array[float] = [204.0, 240.0, 280.0, 320.0, 356.0]
const TEXT_SIZE: int = 16
const TITLE_GAP: float = 3.0

## Comes out from under the strip, by this much; straight on to the next mark.
const DROP: float = 8.0
const APPEAR_SECONDS: float = 0.14
const SWITCH_FROM_ALPHA: float = 0.35
const SWITCH_SECONDS: float = 0.1
const LEAVE_SECONDS: float = 0.1

## Where the middle of the mark is now, across this control's parent: the strip
## can be scrolled under the cursor.
var mark_middle_provider: Callable

var _paper := Panel.new()
var _stamp: StampVisual
var _crown_behind := _CrownHalf.new()
var _golem := TextureRect.new()
var _crown_before := _CrownHalf.new()
var _title := Label.new()
var _text := GlossaryLabel.new()
var _has_cursor: bool = false
var _is_leaving: bool = false
var _tween: Tween

func _init() -> void:
	name = "Info"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.theme_type_variation = &"TopBarDropdown"
	_paper.mouse_filter = Control.MOUSE_FILTER_PASS
	_paper.position.y = GAP
	add_child(_paper)
	_stamp = STAMP_SCENE.instantiate()
	_stamp.scale = Vector2.ONE * PICTURE_HEIGHT / StampVisual.STAMP_SIZE.y
	_stamp.rotation_degrees = STAMP_ROTATION_DEGREES
	_golem.material = PIECE_WATERCOLOUR
	_golem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_golem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_crown_before.is_near = true
	_title.theme_type_variation = &"QuestTitleLabel"
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for part: Control in [_stamp, _crown_behind, _golem, _crown_before, _title]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paper.add_child(part)
	_text.mouse_filter = Control.MOUSE_FILTER_PASS
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override(&"normal_font_size", TEXT_SIZE)
	_text.add_theme_color_override(&"default_color", UiPalette.INK)
	# In line with the title.
	_text.add_theme_stylebox_override(&"normal", StyleBoxEmpty.new())
	_paper.add_child(_text)

func _ready() -> void:
	_stamp.draggable = false
	set_process(false)

func _process(_delta: float) -> void:
	if !_has_cursor:
		_stand_under_mark()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_MOUSE_ENTER:
			_has_cursor = true
		NOTIFICATION_MOUSE_EXIT:
			if _has_cursor:
				_has_cursor = false
				cursor_left.emit()

func has_cursor() -> bool:
	return _has_cursor

func is_showing() -> bool:
	return visible and !_is_leaving

func show_stamp(stamp: Stamp) -> void:
	_stamp.set_stamp(stamp)
	_stamp.set_rest_scale(_stamp.scale)
	# Set again with every stamp.
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.visible = true
	for part: Control in [_crown_behind, _golem, _crown_before]:
		part.visible = false
	# It is scaled about its middle.
	var shown: Vector2 = StampVisual.STAMP_SIZE * _stamp.scale
	_stamp.position = PADDING + (shown - StampVisual.STAMP_SIZE) * 0.5
	_lay_out(shown.x, "", stamp.get_display_description().strip_edges())

func show_golem(picture: Texture2D, title: String, description: String, wears_crown: bool, strength: float) -> void:
	_stamp.visible = false
	var figure: Rect2 = MatchLogPen.get_figure(picture)
	var figure_size: Vector2 = figure.size * picture.get_size()
	var room: float = PICTURE_HEIGHT - (CROWN_ROOM if wears_crown else 0.0)
	var picture_scale: float = minf(room / figure_size.y, GOLEM_MAX_WIDTH / figure_size.x)
	_golem.texture = picture
	_golem.visible = true
	_golem.modulate.a = strength
	_golem.size = picture.get_size() * picture_scale
	_golem.position = PADDING + Vector2(0.0, PICTURE_HEIGHT) - Vector2(figure.position.x, figure.end.y) * _golem.size
	var crown_width: float = _golem.size.y * CROWN_SHARE
	for half: _CrownHalf in [_crown_behind, _crown_before]:
		half.visible = wears_crown
		if wears_crown:
			half.width = crown_width
			half.position = _golem.position + CrownMark.get_head(picture) * picture_scale + Vector2(0.0, crown_width * CrownMark.SIT_SHARE)
			half.queue_redraw()
	_lay_out(figure_size.x * picture_scale, title, description)

func leave() -> void:
	if !is_showing():
		return
	_is_leaving = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.close_box()
	_run_tween()
	_tween.tween_property(self, "modulate:a", 0.0, LEAVE_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(func() -> void:
		visible = false
		set_process(false))

## The picture is in; the text goes beside it, and the paper around both.
func _lay_out(picture_width: float, title: String, description: String) -> void:
	_text.close_box()
	_text.text = DescriptionMarkup.to_bbcode(description, TEXT_SIZE, true)
	_title.text = title
	_title.visible = !title.is_empty()
	var title_height: float = _title.get_combined_minimum_size().y + TITLE_GAP if _title.visible else 0.0
	var text_width: float = 0.0
	var text_height: float = 0.0
	for width: float in TEXT_WIDTHS:
		text_width = maxf(width, _title.get_combined_minimum_size().x if _title.visible else 0.0)
		_text.size = Vector2(text_width, 0.0)
		text_height = _text.get_content_height()
		if title_height + text_height <= PICTURE_HEIGHT:
			break
	var height: float = maxf(PICTURE_HEIGHT, title_height + text_height)
	var corner := Vector2(PADDING.x + picture_width + PICTURE_GAP, PADDING.y + (height - title_height - text_height) * 0.5)
	_title.position = corner
	_title.size = Vector2(text_width, 0.0)
	_text.position = corner + Vector2(0.0, title_height)
	_text.size = Vector2(text_width, text_height)
	_paper.size = Vector2(corner.x + text_width + PADDING.x, height + PADDING.y * 2.0)
	size = _paper.size + Vector2(0.0, GAP)
	_stand_under_mark()
	_appear()

func _stand_under_mark() -> void:
	var room: float = get_parent_control().size.x - SCREEN_MARGIN - size.x
	position.x = clampf(mark_middle_provider.call() - size.x * 0.5, SCREEN_MARGIN, maxf(SCREEN_MARGIN, room))

func _appear() -> void:
	var is_first: bool = !visible
	visible = true
	_is_leaving = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	_run_tween()
	modulate.a = 0.0 if is_first else minf(modulate.a, SWITCH_FROM_ALPHA)
	_tween.tween_property(self, "modulate:a", 1.0, APPEAR_SECONDS if is_first else SWITCH_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	if is_first:
		_paper.position.y = GAP - DROP
		_tween.parallel().tween_property(_paper, "position:y", GAP, APPEAR_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	else:
		_paper.position.y = GAP

func _run_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()


## The part of the ring behind the golem's head, or the one before it.
class _CrownHalf:
	extends Control

	var width: float = 0.0
	var is_near: bool = false

	func _draw() -> void:
		MatchLogPen.draw_crown_half(self, Vector2.ZERO, width, is_near, 1.0)
