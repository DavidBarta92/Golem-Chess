extends Control

## A codex in the "My codexes" list. The whole row opens it in the editor: it
## rises a little under the mouse and sinks when pressed, as a button would.
## The delete button on it still takes its own clicks.
##
## Everything drawn on the row goes into `content`; the list's container keeps
## the row itself in place, so only `content` moves.
##
## In the codex drawer (setup_drawer) the content is drawn as one picture and
## laid into the drawer by Shaders/codex_drawer_tilt.gdshader: at rest a little
## smaller and tipped back, with the drawer wall's shadow across it; under the
## mouse it rises out of the drawer, flat, at its full size and out of the
## shadow.

const TILT_SHADER: Shader = preload("res://Shaders/codex_drawer_tilt.gdshader")
## How quickly it rises under the mouse, and settles back when the mouse leaves.
const RISE_SECONDS: float = 0.16
const SETTLE_SECONDS: float = 0.24
## Room around the content's drawn picture: the preview stamps stand out a
## little past the codex.
const GROUP_FIT_MARGIN: float = 12.0
const HOVER_LIFT: float = 3.0
const PRESS_SINK: float = 1.0
const MOVE_SECONDS: float = 0.08
## Rising under the mouse it riffles its pages (flip_1..4, one at random, as
## the main menu's Collection button does). Swept across several codexes at
## once, they riffle no closer together than this. Opened, it makes the
## board's page turn, which CollectionOpenCodex plays.
const HOVER_SOUND: String = "flip"
const HOVER_SOUND_MIN_GAP_MSEC: int = 70
## A deleted codex slides off to the right and fades; then its room in the list
## closes and the codexes under it move up.
const LEAVE_SLIDE_DISTANCE: float = 70.0
const LEAVE_SLIDE_SECONDS: float = 0.24
const LEAVE_CLOSE_SECONDS: float = 0.2
const LEAVE_SOUND: String = "field_slips"

var open_callback: Callable = Callable()
var content: Control

var _hovered: bool = false
var _pressed: bool = false
var _leaving: bool = false
var _tween: Tween
## The drawer it lies in (CollectionCodexDrawer), or null for a plain row.
var _drawer: Node2D
var _material: ShaderMaterial
## 0 lying in the drawer, 1 risen out of it.
var _lift: float = 0.0
var _lift_tween: Tween
## When any codex last riffled.
static var _last_hover_sound_msec: int = -100000

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	content = Control.new()
	content.name = "Content"
	# PASS, so hovering the name or the counts still counts as the row.
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(content)

## Lays the codex into the drawer. `rest_scale` is its size at rest against
## its size under the mouse.
func setup_drawer(drawer: Node2D, codex_size: Vector2, rest_scale: float, rest_tilt_degrees: float) -> void:
	_drawer = drawer
	_material = ShaderMaterial.new()
	_material.shader = TILT_SHADER
	_material.set_shader_parameter(&"codex_size", codex_size)
	_material.set_shader_parameter(&"rest_scale", rest_scale)
	_material.set_shader_parameter(&"rest_tilt_degrees", rest_tilt_degrees)
	_drawer.call("apply_codex_material", _material)
	_drawer.connect("placement_changed", _on_drawer_placement_changed)
	content.material = _material
	# Drawn as one picture, which the material then lays into the drawer.
	RenderingServer.canvas_item_set_canvas_group_mode(content.get_canvas_item(),
		RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT, 0.0, true, GROUP_FIT_MARGIN, false)
	_set_lift(_lift)

func _on_drawer_placement_changed() -> void:
	if _drawer != null and _material != null:
		_drawer.call("apply_codex_placement", _material)

func _set_lift(value: float) -> void:
	_lift = value
	if _material != null:
		_material.set_shader_parameter(&"lift", value)

## The codex was taken out to be opened (CollectionOpenCodex): its place in
## the list stays, empty.
func hide_for_open() -> void:
	content.modulate.a = 0.0

## The open codex has sunk back into its place: the row shows again risen out
## of the drawer, flat and full size as the open codex was, and settles back
## into the drawer unless the mouse is on it.
func show_risen() -> void:
	content.modulate.a = 1.0
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()
	_set_lift(1.0)
	_move_content()

## The children pass their hover up; the delete button (STOP) does not, so the
## row settles back while that button is under the mouse.
func _notification(what: int) -> void:
	if _leaving:
		return
	match what:
		NOTIFICATION_MOUSE_ENTER:
			_hovered = true
			_move_content()
			_play_hover_sound()
		NOTIFICATION_MOUSE_EXIT:
			_hovered = false
			_pressed = false
			_move_content()

func _gui_input(event: InputEvent) -> void:
	var mouse_button := event as InputEventMouseButton
	if _leaving or mouse_button == null or mouse_button.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if mouse_button.pressed:
		_pressed = true
		_move_content()
		return
	if !_pressed:
		return
	_pressed = false
	_move_content()
	# Let go over the row: open. Dragged off it first: nothing.
	if Rect2(Vector2.ZERO, size).has_point(mouse_button.position) and open_callback.is_valid():
		open_callback.call()

## Only for a codex that shows: one taken out to be opened is not under the mouse.
func _play_hover_sound() -> void:
	if content.modulate.a < 0.5 or !is_visible_in_tree():
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_hover_sound_msec < HOVER_SOUND_MIN_GAP_MSEC:
		return
	_last_hover_sound_msec = now
	SFXManager.play(HOVER_SOUND)

## The codex was deleted: nothing on the row takes the mouse any more, it
## slides off and fades, its room closes, and it is freed. `on_gone` runs
## after that.
func leave(on_gone: Callable = Callable()) -> void:
	if _leaving:
		return
	_leaving = true
	_hovered = false
	_pressed = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node in find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if node is BaseButton:
			(node as BaseButton).disabled = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	SFXManager.play(LEAVE_SOUND)
	# The list keeps the row at its minimum height; from its laid-out height it
	# closes to nothing.
	custom_minimum_size.y = size.y
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE)
	_tween.set_ease(Tween.EASE_IN)
	_tween.tween_property(content, "position:x", LEAVE_SLIDE_DISTANCE, LEAVE_SLIDE_SECONDS)
	_tween.parallel().tween_property(content, "modulate:a", 0.0, LEAVE_SLIDE_SECONDS)
	_tween.tween_property(self, "custom_minimum_size:y", 0.0, LEAVE_CLOSE_SECONDS).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(queue_free)
	if on_gone.is_valid():
		_tween.tween_callback(on_gone)

func _move_content() -> void:
	var target_y: float = 0.0
	if _pressed:
		target_y = PRESS_SINK
	elif _hovered:
		target_y = -HOVER_LIFT
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var target_lift: float = 1.0 if (_hovered or _pressed) else 0.0
	if !is_inside_tree():
		content.position.y = target_y
		_set_lift(target_lift)
		return
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(content, "position:y", target_y, MOVE_SECONDS)
	if _material == null or is_equal_approx(_lift, target_lift):
		return
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = create_tween()
	_lift_tween.set_trans(Tween.TRANS_SINE)
	_lift_tween.set_ease(Tween.EASE_OUT if target_lift > _lift else Tween.EASE_IN_OUT)
	var seconds: float = (RISE_SECONDS if target_lift > _lift else SETTLE_SECONDS) * absf(target_lift - _lift)
	_lift_tween.tween_method(_set_lift, _lift, target_lift, maxf(seconds, 0.01))
