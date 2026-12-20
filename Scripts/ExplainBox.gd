extends PanelContainer
class_name ExplainBox

## The small ink box beside the cursor that explains what is under it: a word
## in a description (GlossaryLabel) or something drawn on the match board
## (BoardExplainer). The same look as the pack shop's box for a stamp's name.
## It follows the cursor while it is open.

const BOX_THEME: Theme = preload("res://ui/themes/collection_theme.tres")
const CURSOR_OFFSET: Vector2 = Vector2(14.0, 14.0)
const TEXT_WIDTH: float = 236.0
const SCREEN_MARGIN: float = 8.0
const CLEAR_GAP: float = 6.0
const Z_INDEX: int = 1000
## The stamped fill lets what is under it through, which is fine behind a
## stamp's name but not behind sentences lying on other sentences. This much
## more ink goes inside its uneven edge.
const INK_ALPHA: float = 0.92
const INK_INSET: float = 3.0

var _title: Label
var _text: Label
var _clear_of: Rect2 = Rect2()

func _init() -> void:
	name = "ExplainBox"
	visible = false
	# Top level, so it neither fades with what it is in nor is clipped by it.
	top_level = true
	z_as_relative = false
	z_index = Z_INDEX
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = BOX_THEME
	theme_type_variation = &"ShopTooltipPanel"

	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 1)
	add_child(lines)
	_title = _add_line(lines)
	_text = _add_line(lines)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _add_line(lines: VBoxContainer) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme_type_variation = &"ShopTooltipLabel"
	# The texts come translated.
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lines.add_child(label)
	return label

func _ready() -> void:
	_title.add_theme_font_override("font", get_theme_font("font", "Button"))
	set_process(visible)

func _process(_delta: float) -> void:
	_place()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(-INK_INSET), Color(UiPalette.INK, INK_ALPHA))

## `title` names the thing where no word under the cursor does, and the box goes
## above or below `clear_of`, so as not to cover what it explains.
func open(text: String, title: String = "", clear_of: Rect2 = Rect2()) -> void:
	_clear_of = clear_of
	if visible and text == _text.text and title == _title.text:
		return
	_title.text = title
	_title.visible = !title.is_empty()
	_text.text = text
	var width: float = minf(_get_line_width(_text), TEXT_WIDTH)
	if _title.visible:
		width = maxf(width, _get_line_width(_title))
	_text.custom_minimum_size.x = width
	_text.size.x = width
	visible = true
	_place()
	set_process(true)

func close() -> void:
	visible = false
	set_process(false)

func get_text() -> String:
	return _text.text

func get_title() -> String:
	return _title.text

func _get_line_width(label: Label) -> float:
	return ceilf(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x) + 1.0

## Below and to the right of the cursor, and on the left or above it where the
## screen ends: pushed back instead, it would cover what it explains.
func _place() -> void:
	reset_size()
	var cursor: Vector2 = get_global_mouse_position()
	var screen: Vector2 = get_viewport_rect().size
	var place: Vector2 = cursor + CURSOR_OFFSET
	if place.x + size.x > screen.x - SCREEN_MARGIN:
		place.x = maxf(SCREEN_MARGIN, cursor.x - CURSOR_OFFSET.x * 0.5 - size.x)
	if _clear_of.has_area():
		place.y = _clear_of.end.y + CLEAR_GAP
	if place.y + size.y > screen.y - SCREEN_MARGIN:
		var above: float = _clear_of.position.y - CLEAR_GAP if _clear_of.has_area() else cursor.y - CURSOR_OFFSET.y * 0.5
		place.y = maxf(SCREEN_MARGIN, above - size.y)
	global_position = place
