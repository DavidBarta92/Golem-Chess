extends HBoxContainer

## One counter of the top bar's block - rank, coin or draw points: an icon and
## a number in tabular figures, with no frame around it. It sits free in the
## bar (not in a container), so it can scale for its pop and pulse; its size
## follows its contents.

const TopBarStyle = preload("res://Scripts/TopBar/TopBarStyle.gd")
const TOP_BAR_ICON_SCRIPT = preload("res://Scripts/TopBar/TopBarIcon.gd")
const RATING_BADGE_ICON_SCRIPT = preload("res://Scripts/Rating/RatingBadgeIcon.gd")
const COIN_TEXTURE: Texture2D = preload("res://Assets/coin.svg")
const INK_WRITE_SHADER: Shader = preload("res://Shaders/ink_write_reveal.gdshader")
## The written-in number's ragged front: small, for a small number.
const WRITE_RAGGEDNESS: float = 3.0
const WRITE_SOFTNESS: float = 2.5
const WRITE_ERASE_SECONDS: float = 0.15
## The pencil's wiggle while it writes.
const WRITE_WIGGLE_DEGREES: float = 14.0
const NUDGE_DISTANCE: float = 4.0

const TOOLTIP_KEY: Dictionary = {
	"rank": "RATING_NAME",
	"coin": "TOPBAR_COINS",
	"draw": "TOPBAR_DRAW_POINTS",
}
const FLOAT_SECONDS: float = 1.1
## The counter appearing, and its number hopping. A coin's hop has the landing
## coin's own sound instead.
const POP_SOUND: String = "counter_pop"

var kind: String = "coin"
var icon_control: Control
var value_label: Label

func _init(counter_kind: String = "coin") -> void:
	kind = counter_kind
	name = "%sCounter" % kind.capitalize()
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override("separation", 6)
	tooltip_text = TOOLTIP_KEY.get(kind, "")

	match kind:
		"coin":
			var coin := TextureRect.new()
			coin.texture = COIN_TEXTURE
			coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_control = coin
		"rank":
			var badge = RATING_BADGE_ICON_SCRIPT.new()
			badge.color = TopBarStyle.INK
			icon_control = badge
		_:
			icon_control = TOP_BAR_ICON_SCRIPT.new("draw", TopBarStyle.ICON_STAT, TopBarStyle.INK)
	icon_control.custom_minimum_size = Vector2.ONE * TopBarStyle.ICON_STAT
	icon_control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon_control)

	value_label = TopBarStyle.make_label("0", &"TopBarStatLabel")
	value_label.custom_minimum_size = Vector2(20.0, 0.0)
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(value_label)

func set_value(value: int) -> void:
	set_value_text(TopBarStyle.format_number(value))

func set_value_text(text: String) -> void:
	if value_label.text == text:
		return
	value_label.text = text
	reset_size()

## Appearing for the first time: grows in from small with a slight overshoot.
func play_pop() -> void:
	SFXManager.play(POP_SOUND)
	pivot_offset = size * 0.5
	scale = Vector2.ONE * 0.6
	modulate.a = 0.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.27)
	tween.tween_property(self, "scale", Vector2.ONE * 1.08, 0.27).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(self, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## A quick grow-and-settle, for when a coin lands in it.
func pulse() -> void:
	pivot_offset = size * 0.5
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * 1.18, 0.07).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

## The number rolls from `from` to `to` like a mechanical counter: each digit
## turns over as the one to its right passes nine, upward for a rise and back
## down for a fall. A fall is shown in a muted ink while it rolls.
func roll_to(from: int, to: int, seconds: float) -> void:
	set_value(to)
	var odometer := _Odometer.new()
	odometer.label = value_label
	odometer.digits = maxi(str(absi(from)).length(), str(absi(to)).length())
	odometer.falling = to < from
	value_label.add_child(odometer)
	value_label.self_modulate.a = 0.0
	odometer.value = float(from)
	var roll := create_tween()
	roll.tween_property(odometer, "value", float(to), seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	roll.tween_callback(func() -> void:
		odometer.queue_free()
		value_label.self_modulate.a = 1.0)

## The old number fades off and the new one is written in, left to right,
## with the ink front of the result's words, while the icon (the pencil)
## wiggles as if writing it.
func write_in(to: int, seconds: float) -> void:
	var erase := create_tween()
	erase.tween_property(value_label, "self_modulate:a", 0.0, WRITE_ERASE_SECONDS)
	erase.tween_callback(func() -> void:
		set_value(to)
		value_label.self_modulate.a = 1.0
		var writing := ShaderMaterial.new()
		writing.shader = INK_WRITE_SHADER
		writing.set_shader_parameter(&"progress", 0.0)
		writing.set_shader_parameter(&"write_from", 0.0)
		writing.set_shader_parameter(&"write_to", value_label.size.x)
		writing.set_shader_parameter(&"raggedness", WRITE_RAGGEDNESS)
		writing.set_shader_parameter(&"softness", WRITE_SOFTNESS)
		value_label.material = writing
		var write := create_tween()
		write.tween_property(writing, "shader_parameter/progress", 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		write.tween_callback(func() -> void: value_label.material = null)
		icon_control.pivot_offset = icon_control.size * 0.5
		var wiggle := create_tween()
		var step: float = seconds / 6.0
		for index in range(5):
			var degrees: float = WRITE_WIGGLE_DEGREES * (1.0 if index % 2 == 0 else -1.0)
			wiggle.tween_property(icon_control, "rotation", deg_to_rad(degrees), step).set_trans(Tween.TRANS_SINE)
		wiggle.tween_property(icon_control, "rotation", 0.0, step).set_trans(Tween.TRANS_SINE))

## A small step up (a rise) or down (a fall) and back, as the rating changes.
func nudge(direction: int) -> void:
	var rest_y: float = position.y
	var step := create_tween()
	step.tween_property(self, "position:y", rest_y - NUDGE_DISTANCE * float(signi(direction)), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	step.tween_property(self, "position:y", rest_y, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## The value changed by delta: the number hops and "+50" floats up beside it,
## in the counter's own text colour.
func play_bump(delta: int) -> void:
	if delta == 0:
		return
	if kind != "coin":
		SFXManager.play(POP_SOUND)
	var hop := create_tween()
	hop.tween_property(value_label, "position:y", value_label.position.y - 3.0, 0.11).set_ease(Tween.EASE_OUT)
	hop.tween_property(value_label, "position:y", value_label.position.y, 0.15).set_ease(Tween.EASE_IN)

	var float_color: Color = TopBarStyle.INK
	if kind == "coin":
		float_color = TopBarStyle.COIN_DEEP
	elif kind == "draw":
		float_color = TopBarStyle.DRAW
	var text: String = ("+" if delta > 0 else "−") + TopBarStyle.format_number(absi(delta))
	var floater := TopBarStyle.make_label(text, &"TopBarFloatLabel")
	floater.add_theme_color_override("font_color", float_color)
	# Top level, so the row does not lay it out and a pop or pulse leaves it alone.
	floater.top_level = true
	add_child(floater)
	var start: Vector2 = global_position + Vector2(22.5, 0.0)
	floater.global_position = start
	floater.modulate.a = 0.0
	var rise := floater.create_tween()
	rise.tween_property(floater, "global_position:y", start.y - 18.0, FLOAT_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	var fade := floater.create_tween()
	fade.tween_property(floater, "modulate:a", 1.0, FLOAT_SECONDS * 0.2)
	fade.tween_property(floater, "modulate:a", 0.0, FLOAT_SECONDS * 0.8)
	fade.tween_callback(floater.queue_free)

## The rolling number of roll_to: drawn over the label (whose own text is
## hidden meanwhile) in its font, size and colour, one digit cell per place,
## clipped to the label's height so the turning digits slide in and out of
## sight. It reaches SIDE_ROOM past the label on either side, so a digit
## wider than the label's own text is not cut. It ticks as each whole number
## comes up, a little lower on a fall.
class _Odometer:
	extends Control

	const TopBarStyle = preload("res://Scripts/TopBar/TopBarStyle.gd")

	const SIDE_ROOM: float = 12.0
	const TICK_SOUND: String = "counter_tick"
	const FALLING_TICK_PITCH: float = 0.9
	## Numbers passing faster than this tick only now and then, so a big jump
	## rattles rather than buzzes.
	const TICK_MIN_GAP_MSEC: int = 45

	var label: Label
	var digits: int = 1
	var falling: bool = false
	var value: float = 0.0:
		set(new_value):
			value = new_value
			_tick_on_new_number()
			queue_redraw()
	var _whole: int = 0
	var _has_whole: bool = false
	var _last_tick_msec: int = -TICK_MIN_GAP_MSEC

	func _tick_on_new_number() -> void:
		var whole: int = int(floor(value))
		if !_has_whole:
			_has_whole = true
			_whole = whole
			return
		if whole == _whole:
			return
		_whole = whole
		var now: int = Time.get_ticks_msec()
		if now - _last_tick_msec < TICK_MIN_GAP_MSEC:
			return
		_last_tick_msec = now
		SFXManager.play_pitched(TICK_SOUND, FALLING_TICK_PITCH if falling else 1.0)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		offset_left = -SIDE_ROOM
		offset_right = SIDE_ROOM

	func _draw() -> void:
		if label == null:
			return
		var font: Font = label.get_theme_font(&"font")
		var font_size: int = label.get_theme_font_size(&"font_size")
		var color: Color = label.get_theme_color(&"font_color")
		if falling:
			color = color.lerp(TopBarStyle.INK_SOFT, 0.6)
		var cell: float = font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		var line: float = font.get_height(font_size)
		var baseline: float = (size.y - line) * 0.5 + font.get_ascent(font_size)
		var whole: int = int(floor(value))
		var shown_digits: int = maxi(str(absi(whole)).length(), str(absi(whole + 1)).length())
		var left: float = size.x - SIDE_ROOM - float(digits) * cell
		for place in range(digits):
			var power: float = pow(10.0, place)
			var digit: int = int(floor(value / power)) % 10
			# A place turns over only while every place to its right shows nine.
			var turn: float = value - floor(value) if place == 0 else clampf(fmod(value, power) - (power - 1.0), 0.0, 1.0)
			var x: float = left + float(digits - 1 - place) * cell
			if place >= shown_digits and digit == 0:
				continue
			draw_string(font, Vector2(x, baseline - turn * line), str(digit), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
			draw_string(font, Vector2(x, baseline + (1.0 - turn) * line), str((digit + 1) % 10), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
