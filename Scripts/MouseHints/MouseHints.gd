extends CanvasLayer

## The line in the bottom left corner that says what the mouse buttons do on
## the thing under the cursor: a small mouse with its left or right button
## struck, and what a press does. See Docs/MouseHints/MOUSE_HINTS.md.
##
## A hint is a pair of texts [left, right] (translation keys, or text already
## translated); an empty one is not shown. Where it comes from, in order:
##   1. what set_hint() put on the hovered control, or on a control its clicks
##      pass on to;
##   2. the control's kind: a button's own text or tooltip, a list, a field...
##   3. the nodes in the group SOURCE_GROUP have the last word, through
##      get_mouse_hint(hovered, hint): a screen where a click is read off the
##      cursor's place (the match board), or means something else for a while
##      (the Collection with the magnifier out).

const HintItem = preload("res://Scripts/MouseHints/MouseHintItem.gd")

const META: StringName = &"mouse_hint"
const SOURCE_GROUP: StringName = &"mouse_hint_source"

## Over the pack opening (1205), under the paper grain (1210).
const HINT_LAYER: int = 1208
const MARGIN: Vector2 = Vector2(16.0, 12.0)
const ITEM_GAP: int = 4
const FADE_IN_SECONDS: float = 0.12
const FADE_OUT_SECONDS: float = 0.18
## Between two things next to each other the line stays rather than blinks.
const LINGER_SECONDS: float = 0.12
## A tooltip longer than this explains rather than names what a press does.
const MAX_BUTTON_TEXT: int = 48

## The right button's line under the left one's: side by side they would run
## into the Collection's search.
var _lines: VBoxContainer
var _left: HintItem
var _right: HintItem
var _shown: PackedStringArray = ["", ""]
var _empty_for: float = 0.0
var _mouse_in_window: bool = true

func _ready() -> void:
	layer = HINT_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_lines = VBoxContainer.new()
	_lines.name = "MouseHintLines"
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_theme_constant_override(&"separation", ITEM_GAP)
	_lines.modulate.a = 0.0
	add_child(_lines)
	_lines.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_lines.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lines.offset_left = MARGIN.x
	_lines.offset_bottom = -MARGIN.y
	_left = HintItem.new("mouse_left")
	_right = HintItem.new("mouse_right")
	_lines.add_child(_left)
	_lines.add_child(_right)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_ENTER:
		_mouse_in_window = true
	elif what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_in_window = false

## What a press on `control` does. Set again to change it.
func set_hint(control: Control, left: String, right: String = "") -> void:
	control.set_meta(META, PackedStringArray([left, right]))

## The same for a hint that changes: `source` is asked every frame while the
## cursor is there, and returns hint(left, right).
func set_hint_source(control: Control, source: Callable) -> void:
	control.set_meta(META, source)

func hint(left: String = "", right: String = "") -> PackedStringArray:
	return PackedStringArray([left, right])

## The pair on screen, for the checks.
func get_shown_hint() -> PackedStringArray:
	return _shown

func _process(delta: float) -> void:
	var found: PackedStringArray = hint()
	if _mouse_in_window and !SceneTransition.is_transition_in_progress():
		# A button held down is a drag or a press under way: its hint stays.
		if !_is_empty(_shown) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			return
		found = _find_hint()
	if _is_empty(found):
		_empty_for += delta
		if _empty_for >= LINGER_SECONDS:
			_shown = found
			_lines.modulate.a = move_toward(_lines.modulate.a, 0.0, delta / FADE_OUT_SECONDS)
		return
	_empty_for = 0.0
	_lines.modulate.a = move_toward(_lines.modulate.a, 1.0, delta / FADE_IN_SECONDS)
	if found == _shown:
		return
	_shown = found
	_left.show_text(tr(found[0]) if !found[0].is_empty() else "")
	_right.show_text(tr(found[1]) if !found[1].is_empty() else "")
	_place_lines()

static func _is_empty(pair: PackedStringArray) -> bool:
	return pair[0].is_empty() and pair[1].is_empty()

func _find_hint() -> PackedStringArray:
	var dialog: Window = _get_top_window()
	if dialog != null:
		# An open list or dialog takes every click; the screen under it none.
		var list := dialog as PopupMenu
		if list != null:
			return hint("MOUSE_HINT_CHOOSE") if list.get_focused_item() >= 0 else hint()
		return _get_control_hint(dialog.gui_get_hovered_control())
	var hovered: Control = get_viewport().gui_get_hovered_control()
	var found: PackedStringArray = _get_control_hint(hovered)
	for source in get_tree().get_nodes_in_group(SOURCE_GROUP):
		found = source.get_mouse_hint(hovered, found)
	return found

## How far up the line goes: a source whose screen keeps something in that
## corner (a match, the codex) can lift it over that with get_mouse_hint_lift().
func _place_lines() -> void:
	var lift: float = 0.0
	for source in get_tree().get_nodes_in_group(SOURCE_GROUP):
		if source.has_method(&"get_mouse_hint_lift"):
			lift = maxf(lift, source.get_mouse_hint_lift())
	_lines.offset_bottom = -MARGIN.y - lift
	_lines.offset_top = _lines.offset_bottom - _lines.get_combined_minimum_size().y

## The topmost open dialog or list. A tooltip is a window as well, but one that
## never takes the focus.
func _get_top_window() -> Window:
	var windows: Array[Window] = get_tree().root.get_embedded_subwindows()
	for index in range(windows.size() - 1, -1, -1):
		var window: Window = windows[index]
		if window.visible and !window.get_flag(Window.FLAG_NO_FOCUS):
			return window
	return null

## Follows a click's own way: from the control under the cursor up through its
## parents, until one that keeps the click.
func _get_control_hint(hovered: Control) -> PackedStringArray:
	var control: Control = hovered
	while control != null:
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			var found: PackedStringArray = _get_own_hint(control)
			if !_is_empty(found) or control.mouse_filter == Control.MOUSE_FILTER_STOP:
				return found
		control = control.get_parent() as Control
	return hint()

func _get_own_hint(control: Control) -> PackedStringArray:
	var button := control as BaseButton
	if button != null and (button.disabled or button.button_mask & MOUSE_BUTTON_MASK_LEFT == 0):
		return hint()
	if control.has_meta(META):
		var value: Variant = control.get_meta(META)
		return value.call() if value is Callable else value
	# A stamp is a button only by its class: where it can be used, its screen
	# says for what.
	if button != null and !(button is StampVisual):
		return hint(_get_button_text(button))
	if (control is LineEdit or control is TextEdit) and control.editable:
		return hint("MOUSE_HINT_TYPE")
	if control is Slider and control.editable:
		return hint("MOUSE_HINT_SLIDE")
	if control is TabBar:
		return hint("MOUSE_HINT_SWITCH_TAB")
	return hint()

func _get_button_text(button: BaseButton) -> String:
	if button is OptionButton or button is MenuButton:
		return "MOUSE_HINT_OPEN_LIST"
	if button is CheckBox or button is CheckButton:
		return "MOUSE_HINT_TURN_OFF" if button.button_pressed else "MOUSE_HINT_TURN_ON"
	var plain := button as Button
	for text: String in [plain.text if plain != null else "", button.tooltip_text]:
		var line: String = tr(text).strip_edges() if !text.is_empty() else ""
		if !line.is_empty() and line.length() <= MAX_BUTTON_TEXT and !line.contains("\n"):
			return line
	return "MOUSE_HINT_PRESS"
