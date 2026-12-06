extends Node2D

## The drawer the codexes lie in, behind "My codexes". From the back: a paper
## fill in the panel's colour, the drawer's lines, and the shadow its left wall
## casts on the drawer's floor. The codexes lie on these, each drawing the
## same wall's shadow on itself (CollectionCodexRow and
## Shaders/codex_drawer_tilt.gdshader); the panel's header is above them all.
##
## The art is drawn at one scale, set so its outer walls are the codex panel's
## sides. Only its middle stretches with the panel's height: the walls' tops
## and the drawer's front keep their shape.
##
## The fill is built from the lines by tools/build_drawer_fill.py.

const LINE_TEXTURE: Texture2D = preload("res://Assets/drawer_line.png")
const FILL_TEXTURE: Texture2D = preload("res://Assets/drawer_fill.png")
const SHADOW_TEXTURE: Texture2D = preload("res://Assets/drawer _color.png")
## The book's pictures' ink and watercolour, letting the paper through where
## the ink thins: the lines and the shadow look like the book's.
const PICTURE_MATERIAL: Material = preload("res://Shaders/ink_blot_washes.tres")

## In the art's pixels: the outer walls' outer sides, the inner walls' inner
## sides, and the top of the drawer's front.
const OUTER_LEFT: float = 46.0
const OUTER_RIGHT: float = 565.0
const INNER_LEFT: float = 72.0
const INNER_RIGHT: float = 543.0
const FRONT_TOP: float = 887.0
## The bands at the top and bottom that do not stretch.
const BAND_TOP: int = 40
const BAND_BOTTOM: int = 86
## Where the left wall's shadow starts: the wall's inner side.
const SHADOW_WALL_X: float = 66.0
const FILL_COLOR: Color = UiPalette.PAPER_SHADE
## The shadow's grey (the book's shadow colour), over the paper it falls on:
## what the shadow multiplies a codex's colour by.
const SHADOW_COLOR: Color = Color(0.827451, 0.835294, 0.847059)

## A codex at rest fits between the inner walls with this much room (canvas
## units) on each side, and is tipped back this far (degrees).
const CODEX_REST_GAP: float = 2.0
const CODEX_REST_TILT_DEGREES: float = 14.0

## Moved or resized: the codexes' shadows follow.
signal placement_changed

## Canvas units per art pixel, and the art's drawn height in its pixels.
var art_scale: float = 1.0
var drawn_height: float = 956.0

var _fill: NinePatchRect
var _line: NinePatchRect
var _shadow: NinePatchRect
var _published_origin: Vector2 = Vector2.INF
var _published_scale: float = -1.0
var _published_height: float = -1.0

func _init() -> void:
	name = "CodexDrawer"
	_fill = _add_layer("Fill", FILL_TEXTURE)
	_fill.self_modulate = FILL_COLOR
	_line = _add_layer("Lines", LINE_TEXTURE)
	_line.material = PICTURE_MATERIAL
	_shadow = _add_layer("WallShadow", SHADOW_TEXTURE)
	_shadow.material = PICTURE_MATERIAL

func _add_layer(layer_name: String, texture: Texture2D) -> NinePatchRect:
	var layer := NinePatchRect.new()
	layer.name = layer_name
	layer.texture = texture
	layer.patch_margin_top = BAND_TOP
	layer.patch_margin_bottom = BAND_BOTTOM
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(layer)
	return layer

## Fits the art to the panel: its outer walls on the panel's sides, its front's
## bottom on the panel's bottom.
func fit_panel(panel_size: Vector2) -> void:
	art_scale = panel_size.x / (OUTER_RIGHT - OUTER_LEFT)
	drawn_height = maxf(float(BAND_TOP + BAND_BOTTOM), panel_size.y / art_scale)
	position = Vector2(-OUTER_LEFT * art_scale, 0.0)
	for layer in [_fill, _line, _shadow]:
		layer.position = Vector2.ZERO
		layer.size = Vector2(float(LINE_TEXTURE.get_width()), drawn_height)
		layer.scale = Vector2.ONE * art_scale
	_publish()

## In the panel's units: the top of the drawer's front, where the codexes go
## out of sight.
func get_front_top() -> float:
	return (drawn_height - (float(LINE_TEXTURE.get_height()) - FRONT_TOP)) * art_scale

## In the panel's units: the room between the inner walls.
func get_inner_width() -> float:
	return (INNER_RIGHT - INNER_LEFT) * art_scale

## A codex's size at rest against its full size: just inside the inner walls.
func get_codex_rest_scale(codex_width: float) -> float:
	if codex_width <= 0.0:
		return 1.0
	return clampf((get_inner_width() - CODEX_REST_GAP * 2.0) / codex_width, 0.5, 1.0)

func get_codex_rest_tilt() -> float:
	return CODEX_REST_TILT_DEGREES

## Gives a codex's material (Shaders/codex_drawer_tilt.gdshader) the drawer:
## its shadow and where it lies.
func apply_codex_material(codex_material: ShaderMaterial) -> void:
	codex_material.set_shader_parameter(&"shadow_texture", SHADOW_TEXTURE)
	codex_material.set_shader_parameter(&"drawer_texture_size", Vector2(LINE_TEXTURE.get_size()))
	codex_material.set_shader_parameter(&"drawer_bands", Vector2(BAND_TOP, BAND_BOTTOM))
	codex_material.set_shader_parameter(&"shadow_wall_x", SHADOW_WALL_X)
	var tint := Vector3(SHADOW_COLOR.r / FILL_COLOR.r, SHADOW_COLOR.g / FILL_COLOR.g, SHADOW_COLOR.b / FILL_COLOR.b)
	codex_material.set_shader_parameter(&"shadow_tint", Color(minf(tint.x, 1.0), minf(tint.y, 1.0), minf(tint.z, 1.0)))
	apply_codex_placement(codex_material)

func apply_codex_placement(codex_material: ShaderMaterial) -> void:
	codex_material.set_shader_parameter(&"drawer_origin", global_position)
	codex_material.set_shader_parameter(&"drawer_scale", art_scale)
	codex_material.set_shader_parameter(&"drawer_height", drawn_height)

## The panel slides in from under the top bar; the codexes' shadows go with it.
func _process(_delta: float) -> void:
	_publish()

func _publish() -> void:
	if !is_inside_tree():
		return
	if global_position == _published_origin and art_scale == _published_scale and drawn_height == _published_height:
		return
	_published_origin = global_position
	_published_scale = art_scale
	_published_height = drawn_height
	placement_changed.emit()
