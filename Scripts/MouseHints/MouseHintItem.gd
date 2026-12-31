extends HBoxContainer

## One half of the mouse hint line: the small mouse, inked and stamped like the
## UI's other icons, and what its struck button does. Paper lies under the
## mouse and around the letters, so both read on any picture.

const TopBarIcon = preload("res://Scripts/TopBar/TopBarIcon.gd")
const TopBarIcons = preload("res://Scripts/TopBar/TopBarIcons.gd")

const ICON_SIZE: float = 34.0
const ICON_GAP: int = 2

var _label: Label

func _init(icon_name: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_theme_constant_override(&"separation", ICON_GAP)

	# The paper is a layer of its own: the stamp's specks are holes in the ink,
	# not in what the ink lies on.
	var paper := Control.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.custom_minimum_size = Vector2.ONE * ICON_SIZE
	paper.draw.connect(func() -> void:
		TopBarIcons.draw_icon(paper, icon_name + "_paper", Rect2(Vector2.ZERO, paper.size), UiPalette.PAPER))
	add_child(paper)
	var ink := TopBarIcon.new(icon_name, ICON_SIZE)
	paper.add_child(ink)
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.theme_type_variation = &"MouseHintLabel"
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Translated already, and a name in it is not a key.
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_label)

func show_text(text: String) -> void:
	visible = !text.is_empty()
	_label.text = text
