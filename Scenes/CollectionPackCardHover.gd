extends Control

## A pack's picture on its card in the pack shop. Under the mouse the pack rises
## out of its card, only just over the card's frame, and leans after the mouse
## as it moves, with its shadow left on the card; when the mouse leaves it
## settles back.
##
## The picture and its shadow are children of this control, not of the card's
## container, so the container never resets their place, size or turn.

const FLAT_SHADOW_SHADER = preload("res://Shaders/flat_shadow.gdshader")

## How far the pack rises (px) and how much it grows from its bottom edge. With
## the pack art's own transparent edge, these put its top 3-5 px over the
## card's frame.
const LIFT: float = 7.0
const LIFT_SCALE: float = 1.08
## At the card's edge: how far it turns, and how far it follows the mouse (px).
const LEAN_DEGREES: float = 4.0
const FOLLOW: Vector2 = Vector2(3.0, 1.5)
const SHADOW_COLOR: Color = Color(UiPalette.INK, 0.22)
## Where the shadow falls once the pack is fully up (px).
const SHADOW_OFFSET: Vector2 = Vector2(2.0, 4.0)
## How quickly the pack follows (per second).
const EASE_RATE: float = 14.0

static var _shadow_material: ShaderMaterial

var art: TextureRect
var shadow: TextureRect
var _hovered: bool = false
## Up: 0 at rest, 1 fully lifted.
var _lift: float = 0.0
## Where the mouse is on the card, -1..1 on each axis.
var _lean: Vector2 = Vector2.ZERO
var _lean_target: Vector2 = Vector2.ZERO

func setup(texture: Texture2D, card: Control) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow = _create_picture("PackShadow", texture)
	shadow.material = _get_shadow_material()
	shadow.modulate.a = 0.0
	art = _create_picture("PackArt", texture)
	card.mouse_entered.connect(_set_hovered.bind(true))
	card.mouse_exited.connect(_set_hovered.bind(false))
	card.gui_input.connect(_on_card_gui_input.bind(card))
	set_process(false)

func _create_picture(picture_name: String, texture: Texture2D) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = picture_name
	add_child(picture)
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return picture

static func _get_shadow_material() -> ShaderMaterial:
	if _shadow_material == null:
		_shadow_material = ShaderMaterial.new()
		_shadow_material.shader = FLAT_SHADOW_SHADER
		_shadow_material.set_shader_parameter(&"shadow_color", SHADOW_COLOR)
	return _shadow_material

func _set_hovered(hovered: bool) -> void:
	_hovered = hovered
	if !hovered:
		_lean_target = Vector2.ZERO
	set_process(true)

func _on_card_gui_input(event: InputEvent, card: Control) -> void:
	if event is InputEventMouseMotion and card.size.x > 0.0 and card.size.y > 0.0:
		var point: Vector2 = (event as InputEventMouseMotion).position
		_lean_target = (point / card.size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
		set_process(true)

func _process(delta: float) -> void:
	var weight: float = 1.0 - exp(-EASE_RATE * delta)
	_lift = lerpf(_lift, 1.0 if _hovered else 0.0, weight)
	_lean = _lean.lerp(_lean_target if _hovered else Vector2.ZERO, weight)
	if !_hovered and _lift < 0.002 and _lean.length() < 0.002:
		_lift = 0.0
		_lean = Vector2.ZERO
		set_process(false)
	_apply()

func _apply() -> void:
	if art == null:
		return
	# Grows from its bottom edge, so all of the growth goes up.
	art.pivot_offset = Vector2(size.x * 0.5, size.y)
	art.scale = Vector2.ONE * lerpf(1.0, LIFT_SCALE, _lift)
	art.rotation = deg_to_rad(LEAN_DEGREES * _lean.x) * _lift
	art.position = Vector2(FOLLOW.x * _lean.x, -LIFT + FOLLOW.y * _lean.y) * _lift
	shadow.position = (SHADOW_OFFSET + Vector2(FOLLOW.x * _lean.x * 0.5, 0.0)) * _lift
	shadow.modulate.a = _lift
