extends Control
class_name ComicLamp

## The lamp over a story comic page: a soft pool of light on the panel that is
## drawing, with dust floating in it.
##
## The pool keeps the page as drawn, a shade warmer; the rest of the page goes
## a little darker and cooler. When the next panel starts drawing, the light
## glides over to it, so the eye is already there when the ink arrives. Once
## the page's last panel has drawn and the page has been left alone for a
## moment, the light opens up over everything still on the page, so it can be
## read as a whole before it is turned.
##
## The light sits on its own CanvasLayer in StoryComicScene, under the page
## fade and the paper finish, so it lights the paper and every fade covers it.
## The dust floats above the paper finish, on a layer of its own
## (dust_canvas_layer): it hangs in the air rather than being printed on the
## page, and the paper's grain would otherwise smother specks this small. Being
## above the fades, it fades itself out with them (fade_overlay) and drifts in
## slowly as a page arrives.
##
## StoryComicPlayer tells it where to shine; the page works out where its panels
## are (ComicPageView.get_group_light_rect). The paper finish is given the
## lamp's position too, so its folds catch the light from the lamp's side.
##
## Every value here is read each frame, so tuning it in the running game's
## remote inspector shows at once.

const SHADE_SHADER = preload("res://Shaders/comic_lamp.gdshader")
const DUST_SHADER = preload("res://Shaders/comic_lamp_dust.gdshader")

@export_group("Light")
## 0 turns the lamp, its dust and its light on the paper off.
@export_range(0.0, 1.0, 0.01) var strength: float = 1.0
## What the page is multiplied by inside the pool: white keeps it as drawn.
@export var lit_tint: Color = Color(1.0, 0.99, 0.965, 1.0)
## And outside it: the rest of the page, a little darker and cooler.
@export var shade_tint: Color = Color(0.89, 0.9, 0.925, 1.0)
## Room around the drawing inside the pool, in page units (1280x720 at the
## base window).
@export_range(0.0, 200.0, 1.0) var margin: float = 16.0
## The smallest pool, as half its width and height. A lone figure on an empty
## page gets a small pool, but not a pinhole.
@export var min_half_size: Vector2 = Vector2(110.0, 90.0)
@export_range(0.0, 300.0, 1.0) var corner_radius: float = 70.0
## How far beyond the pool's edge the light takes to fade out.
@export_range(1.0, 600.0, 1.0) var feather: float = 110.0

@export_group("Moving")
## How long the light takes to glide over to the next panel.
@export_range(0.0, 5.0, 0.05) var move_seconds: float = 1.1
## How long after the last panel has drawn the light opens up over the whole
## page. Negative keeps it on the last panel.
@export_range(-1.0, 20.0, 0.1) var overview_delay_seconds: float = 2.5
@export_range(0.0, 5.0, 0.05) var overview_seconds: float = 1.6

@export_group("Dust")
## 0 turns the dust off; above 1 makes every mote stronger.
@export_range(0.0, 3.0, 0.01) var dust_amount: float = 1.5
## How many motes there are.
@export_range(0.0, 2.0, 0.01) var dust_density: float = 1.0
@export_range(0.2, 3.0, 0.01) var dust_size: float = 1.3
## How fast the dust drifts and turns.
@export_range(0.0, 4.0, 0.01) var dust_speed: float = 1.0
@export var dust_color: Color = Color(1.0, 0.94, 0.78, 1.0)
## How long the dust takes to drift in as a page arrives.
@export_range(0.0, 10.0, 0.1) var dust_fade_in_seconds: float = 2.0
## The dust's CanvasLayer: just above the paper finish (1210).
@export var dust_canvas_layer: int = 1211

@export_group("Paper")
## How much the paper's folds are lit from the lamp rather than from the
## paper's own light direction.
@export_range(0.0, 1.0, 0.01) var paper_relief: float = 1.0
## How high above the page the lamp hangs, in screen heights. Lower rakes the
## light across the paper and shows more of its relief; much below 0.5 the
## paper away from the lamp starts to look rough and blotchy.
@export_range(0.05, 2.0, 0.01) var lamp_height: float = 0.7

## The scene's paper finish (a paper_texture.gdshader overlay). Optional.
var paper_overlay: CanvasItem
## The page fade. The dust is drawn above it, so it fades out as the fade
## comes in. Optional.
var fade_overlay: ColorRect

var _shade: ColorRect
var _dust: ColorRect
var _shade_material: ShaderMaterial
var _dust_material: ShaderMaterial
var _center: Vector2 = Vector2.ZERO
var _half_size: Vector2 = Vector2.ZERO
var _from_center: Vector2 = Vector2.ZERO
var _from_half_size: Vector2 = Vector2.ZERO
var _to_center: Vector2 = Vector2.ZERO
var _to_half_size: Vector2 = Vector2.ZERO
var _has_target: bool = false
var _move_tween: Tween
var _dust_time: float = 0.0
var _dust_layer: CanvasLayer
## 0..1: how much of the dust shows, following the page fade.
var _dust_presence: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade_material = ShaderMaterial.new()
	_shade_material.shader = SHADE_SHADER
	_shade = _build_layer("Shade", _shade_material, self)
	_dust_material = ShaderMaterial.new()
	_dust_material.shader = DUST_SHADER
	_dust_layer = CanvasLayer.new()
	_dust_layer.name = "DustLayer"
	_dust_layer.layer = dust_canvas_layer
	add_child(_dust_layer)
	_dust = _build_layer("Dust", _dust_material, _dust_layer)
	# Seeded from the clock so the dust is not the same at every page.
	_dust_time = float(Time.get_ticks_msec() % 100000) * 0.001
	visible = false
	_dust.visible = false

func _build_layer(layer_name: String, layer_material: ShaderMaterial, parent: Node) -> ColorRect:
	var layer := ColorRect.new()
	layer.name = layer_name
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.material = layer_material
	parent.add_child(layer)
	return layer

## Puts the light on this rect at once - for a page that is still under the
## fade. The rect is in the page's canvas units.
func snap_to(rect: Rect2) -> void:
	if !rect.has_area():
		return
	_kill_move()
	_set_target(rect)
	_center = _to_center
	_half_size = _to_half_size
	_has_target = true
	visible = true

## Glides the light over to this rect. A negative time uses move_seconds.
func move_to(rect: Rect2, seconds: float = -1.0) -> void:
	if !rect.has_area():
		return
	if !_has_target:
		snap_to(rect)
		return
	var duration: float = move_seconds if seconds < 0.0 else seconds
	_kill_move()
	_from_center = _center
	_from_half_size = _half_size
	_set_target(rect)
	if duration <= 0.0:
		_set_move_progress(1.0)
		return
	_move_tween = create_tween()
	_move_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move_tween.tween_method(_set_move_progress, 0.0, 1.0, duration)

## Opens the light over this rect - the whole page - at overview speed.
func open_over(rect: Rect2) -> void:
	move_to(rect, overview_seconds)

func _set_target(rect: Rect2) -> void:
	_to_center = rect.get_center()
	_to_half_size = Vector2(
		maxf(rect.size.x * 0.5 + margin, min_half_size.x),
		maxf(rect.size.y * 0.5 + margin, min_half_size.y))

func _set_move_progress(progress: float) -> void:
	_center = _from_center.lerp(_to_center, progress)
	_half_size = _from_half_size.lerp(_to_half_size, progress)

func _kill_move() -> void:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	_move_tween = null

func _process(delta: float) -> void:
	_dust_time += delta * dust_speed
	_update_dust_presence(delta)
	if !_has_target:
		return
	var overlay_size: Vector2 = size
	if overlay_size.x <= 0.0 or overlay_size.y <= 0.0:
		return

	for layer_material in [_shade_material, _dust_material]:
		layer_material.set_shader_parameter("overlay_size", overlay_size)
		layer_material.set_shader_parameter("lamp_center", _center)
		layer_material.set_shader_parameter("lamp_half_size", _half_size)
		layer_material.set_shader_parameter("lamp_corner_radius", corner_radius)
		layer_material.set_shader_parameter("lamp_feather", feather)
		layer_material.set_shader_parameter("lamp_strength", strength)
	_shade_material.set_shader_parameter("lit_tint", lit_tint)
	_shade_material.set_shader_parameter("shade_tint", shade_tint)
	_dust_material.set_shader_parameter("dust_color", dust_color)
	_dust_material.set_shader_parameter("dust_amount", dust_amount * _dust_presence)
	_dust_material.set_shader_parameter("dust_density", dust_density)
	_dust_material.set_shader_parameter("dust_size", dust_size)
	_dust_material.set_shader_parameter("dust_time", _dust_time)
	_dust.visible = dust_amount > 0.0 and strength > 0.0 and _dust_presence > 0.0
	_dust_layer.layer = dust_canvas_layer

	var paper_material: ShaderMaterial = paper_overlay.material as ShaderMaterial if paper_overlay != null else null
	if paper_material != null:
		paper_material.set_shader_parameter("lamp_relief", paper_relief * strength)
		paper_material.set_shader_parameter("lamp_uv", _center / overlay_size)
		paper_material.set_shader_parameter("lamp_height", lamp_height)

## The dust follows the page fade down at once - it is above the fade, so it
## would otherwise hang over the covered screen - and drifts back in slowly.
func _update_dust_presence(delta: float) -> void:
	var uncovered: float = 1.0
	if fade_overlay != null and is_instance_valid(fade_overlay):
		uncovered = 1.0 - fade_overlay.color.a
	if !_has_target:
		uncovered = 0.0
	if uncovered < _dust_presence or dust_fade_in_seconds <= 0.0:
		_dust_presence = uncovered
	else:
		_dust_presence = minf(uncovered, _dust_presence + delta / dust_fade_in_seconds)
