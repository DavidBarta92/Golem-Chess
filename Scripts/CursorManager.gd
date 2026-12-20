extends Node

const DEFAULT_CURSOR_TEXTURE := preload("res://Assets/curzor.svg")
const STAMP_DRAG_CURSOR_TEXTURE := preload("res://Assets/curzor_pickup.svg")
const DEFAULT_CURSOR_HOTSPOT := Vector2.ZERO

var _custom_cursor_enabled := false
var _hand_is_default := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return

	_custom_cursor_enabled = true
	set_default_cursor()


func set_default_cursor() -> void:
	if !_custom_cursor_enabled:
		return

	Input.set_custom_mouse_cursor(DEFAULT_CURSOR_TEXTURE, Input.CURSOR_ARROW, DEFAULT_CURSOR_HOTSPOT)


## The link hand (CURSOR_POINTING_HAND) drawn as the ordinary cursor, for text
## whose words can be hovered but not clicked (GlossaryLabel).
func set_hand_as_default(enabled: bool) -> void:
	if !_custom_cursor_enabled or enabled == _hand_is_default:
		return

	_hand_is_default = enabled
	Input.set_custom_mouse_cursor(DEFAULT_CURSOR_TEXTURE if enabled else null, Input.CURSOR_POINTING_HAND, DEFAULT_CURSOR_HOTSPOT)


func set_stamp_drag_cursor() -> void:
	if !_custom_cursor_enabled:
		return

	Input.set_custom_mouse_cursor(STAMP_DRAG_CURSOR_TEXTURE, Input.CURSOR_ARROW, DEFAULT_CURSOR_HOTSPOT)
