@tool
extends Button
class_name StampVisual

# A tool script only so Scenes/StampHalftonePreview.tscn can show real
# stamps in the editor. No scene instances this one at edit time, so
# nothing else runs here; _process stays off in the editor.

const BURN_SHADER = preload("res://Shaders/stamp_burn.gdshader")
const GRAYSCALE_SHADER = preload("res://Shaders/stamp_grayscale.gdshader")
const STAMP_ART_MASK_SHADER = preload("res://Shaders/stamp_art_mask.gdshader")
const STAMP_SQUARE_GRADIENT_SHADER = preload("res://Shaders/stamp_square_gradient.gdshader")
const FOIL_TINT_SHADER = preload("res://Shaders/stamp_foil_tint.gdshader")
const FOIL_SHINE_SHADER = preload("res://Shaders/stamp_foil_shine.gdshader")
const STAMP_LAYER_SHADER = preload("res://Shaders/stamp_layer.gdshader")
const DEFAULT_STAMP_SQUARE_COLOR: Color = Color(0.867, 0.561, 0.016, 1.0)
const STAMP_FRONT_TEXTURE = preload("res://Assets/stamp_base.svg")
## What a whole set's stamps share where neither the stamp nor its print sets its own: the
## names' font (Scripts/StampSetLooks.gd).
const STAMP_SET_LOOKS = preload("res://Data/stamp_set_looks.tres")
const STAMP_BACK_TEXTURE = preload("res://Assets/stamp_back.svg")
const BASIC_TYPE_FRAME_TEXTURE = preload("res://Assets/basic_frame.svg")
const SHARED_TYPE_FRAME_TEXTURE = preload("res://Assets/shared_frame.svg")
const RETURNER_TYPE_FRAME_TEXTURE = preload("res://Assets/returner_frame.svg")
const SE_TENANT_TYPE_FRAME_TEXTURE = preload("res://Assets/se_tenant_frame.svg")
const OVERSEAL_TYPE_FRAME_TEXTURE = preload("res://Assets/overseal_frame.svg")
const BASIC_TYPE_MASK_TEXTURE = preload("res://Assets/basic_mask.svg")
const SHARED_TYPE_MASK_TEXTURE = preload("res://Assets/shared_mask.svg")
const RETURNER_TYPE_MASK_TEXTURE = preload("res://Assets/returner_mask.svg")
const SE_TENANT_TYPE_MASK_TEXTURE = preload("res://Assets/se_tenant_mask.svg")
const OVERSEAL_TYPE_MASK_TEXTURE = preload("res://Assets/overseal_mask.svg")
## The size of Scenes/StampVisual.tscn at scale 1: change both together.
const STAMP_SIZE: Vector2 = Vector2(168.7, 229.0)
const STAMP_TEXTURE_FILTER: TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR
const STAMP_ART_TEXTURE_FILTER: TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const STAMP_SHIMMER_ENABLED: bool = false
const STAMP_MASK_ASPECT_TOLERANCE: float = 0.01
## The stamp height the ink blot's blotches are sized for
## (Shaders/stamp_ink_blot.gdshaderinc): a smaller stamp shows the same
## blotches, smaller.
const INK_BLOT_REFERENCE_HEIGHT: float = 229.0
const DRAG_TILT_FACTOR: float = 0.115
const DRAG_TILT_ROTATION_FACTOR: float = 0.0072
const DRAG_TILT_MAX: float = 46.0
const DRAG_TILT_SMOOTHING: float = 12.0
const DROP_TARGET_SCALE_IN_DURATION: float = 0.24
const DROP_TARGET_SCALE_OUT_DURATION: float = 0.12
const AMBIENT_MOTION_FLOAT_PIXELS: float = 5.5
const AMBIENT_MOTION_SIDE_PIXELS: float = 2.0
const AMBIENT_MOTION_ROTATION_DEGREES: float = 2.0
const AMBIENT_MOTION_X_TILT: float = 5.0
const AMBIENT_MOTION_Y_TILT: float = 6.0
## The foil and the shimmers take their colours from how the stamp faces the light
## (_get_sheen_view), never from how long it has moved, so a stamp tilted back shows
## the colours it had. A hover's full tilt to one side, in degrees, counts as 1.
const SHEEN_FULL_TILT_DEGREES: float = 13.0
## Past a hover's tilt a quick drag's steeper ones count less and less, up to about
## this, so a fast drag does not race through the colours.
const SHEEN_TILT_SOFT_LIMIT: float = 2.5
## How much the stamp's place turns it to the light, per screen height it is away from
## the middle: one flying across the board changes colour a little on the way.
const SHEEN_SCREEN_SHIFT: float = 0.6
## Where the turns' mark sits after the number, as on a stamp's price, both
## between the glyphs' ink, so any font or digit lines up: the space after the
## number, and how far below the number's top the mark's top lies.
const DURATION_UNIT_GAP: float = 1.5
const DURATION_UNIT_DROP: float = 0.0
## Sounds as a stamp starts to burn away (play_burn_away_and_free): it catches
## at once, flares about halfway, as the burn runs fastest, and crackles on
## a little after the stamp is gone. The file is loud; this brings it under
## the moves. A slight random pitch, as it plays often.
const BURN_SOUND: String = "stamp_burn"
const BURN_SOUND_VOLUME_DB: float = -12.0
const BURN_SOUND_PITCH_SPREAD: float = 0.04
## Stamps that start burning together (several running out at once) share
## one sound rather than piling up.
const BURN_SOUND_MIN_GAP_MSEC: int = 150

signal drag_started(stamp_visual: StampVisual)
signal drag_moved(stamp_visual: StampVisual)
signal drag_released(stamp_visual: StampVisual)
signal burn_finished(stamp_visual: StampVisual)

@export var angle_x_max: float = 13.0
@export var angle_y_max: float = 13.0
@export var hover_scale: float = 1.11
@export var drag_scale: float = 1.05
@export var drop_target_scale: float = 0.5
@export var drop_target_drag_offset_factor: float = 0.45

@onready var shadow: TextureRect = $Shadow
@onready var stamp_face: TextureRect = $StampFace
@onready var stamp_square: TextureRect = $StampSquare
@onready var type_frame: TextureRect = $TypeFrame
@onready var stamp_art: TextureRect = $StampArt
@onready var shimmer: ColorRect = $Shimmer
@onready var foil_tint: ColorRect = $FoilTint
@onready var foil_shine: ColorRect = $FoilShine
@onready var duration_label: Label = $DurationLabel
## The turns' mark after the number, raised like the currency on a stamp's price.
@onready var duration_unit_label: Label = $DurationLabel/UnitLabel
@onready var returner_icon_label: Label = $ReturnerIconLabel
@onready var effect_art: TextureRect = $EffectArt
@onready var trigger_art: TextureRect = $TriggerArt
@onready var name_label: Label = $NameLabel
@onready var description_label: RichTextLabel = get_node_or_null("DescriptionLabel") as RichTextLabel
@onready var pattern_view: StampPatternView = $PatternView

static var mask_uses_alpha_cache: Dictionary = {}
static var _last_burn_sound_msec: int = -BURN_SOUND_MIN_GAP_MSEC

var stamp: Stamp
var stamp_print: StampPrint
var face_material: ShaderMaterial
var stamp_square_material: ShaderMaterial
var stamp_art_material: ShaderMaterial
var shimmer_material: ShaderMaterial
# The shown print's foil while it can show, else null.
var foil_style: FoilStyle
var foil_tint_material: ShaderMaterial
var foil_shine_material: ShaderMaterial
var foil_on_white_enabled: bool = false
# Layers with no shader of their own, each with a material of its own: the ink
# blot always, the white-parts foil while one is on.
var layer_materials: Dictionary = {}
var tween_hover: Tween
var tween_reset: Tween
var tween_move: Tween
var tween_burn: Tween
var normal_shadow_alpha: float = 0.0
# How the stamp faces the light (_get_sheen_view), as its foil and shimmers last showed it.
var sheen_view: Vector2 = Vector2.ZERO
# A snapshot of a stamp keeps the view it was taken at (hold_sheen_view).
var sheen_view_held: bool = false
var home_position: Vector2 = Vector2.ZERO
var hand_index: int = -1
var owner_color: int = 0
var draggable: bool = true
var face_down: bool = false
var ambient_motion_enabled: bool = false
var ambient_motion_time: float = 0.0
var is_dragging: bool = false
var is_assigned: bool = false
var is_hovered: bool = false
var drop_target_active: bool = false
var drag_offset: Vector2 = Vector2.ZERO
var normal_drag_offset: Vector2 = Vector2.ZERO
var last_drag_global_position: Vector2 = Vector2.ZERO
var drag_motion_velocity: Vector2 = Vector2.ZERO
var collection_owned: bool = true
var hover_raise_enabled: bool = true
var rest_scale: Vector2 = Vector2.ONE
var preview_alpha_enabled: bool = false
var preview_alpha: float = 1.0
var default_name_color: Color
var default_name_font: Font
var default_name_font_size: int
var default_duration_color: Color
var default_duration_outline_color: Color
var default_duration_outline_size: int
var default_duration_unit_font: Font

func _ready() -> void:
	set_meta("sfx_click", "")
	_apply_texture_filter()
	shadow.self_modulate.a = normal_shadow_alpha
	pivot_offset = size * 0.5
	face_material = stamp_face.material.duplicate() as ShaderMaterial
	stamp_face.material = face_material
	stamp_square_material = ShaderMaterial.new()
	stamp_square_material.shader = STAMP_SQUARE_GRADIENT_SHADER
	stamp_square.material = stamp_square_material
	stamp_art_material = ShaderMaterial.new()
	stamp_art_material.shader = STAMP_ART_MASK_SHADER
	stamp_art.material = stamp_art_material
	resized.connect(_on_stamp_visual_resized)
	shimmer_material = shimmer.material.duplicate() as ShaderMaterial
	shimmer.material = shimmer_material
	_configure_shimmer_surface()
	shimmer.visible = _is_stamp_shimmer_enabled() && !face_down
	foil_tint_material = ShaderMaterial.new()
	foil_tint_material.shader = FOIL_TINT_SHADER
	foil_tint_material.set_shader_parameter("print_area_texture", stamp_square.texture)
	foil_tint.material = foil_tint_material
	foil_shine_material = ShaderMaterial.new()
	foil_shine_material.shader = FOIL_SHINE_SHADER
	foil_shine_material.set_shader_parameter("print_area_texture", stamp_square.texture)
	foil_shine.material = foil_shine_material
	for layer: CanvasItem in [name_label, duration_label, duration_unit_label, effect_art, trigger_art, type_frame]:
		var layer_material := ShaderMaterial.new()
		layer_material.shader = STAMP_LAYER_SHADER
		layer_materials[layer] = layer_material
		layer.material = layer_material
	# The effect's postmark was stamped on after the printing.
	for postmark: CanvasItem in [effect_art, trigger_art]:
		layer_materials[postmark].set_shader_parameter(&"printed_through_screen", false)
	_update_ink_blot_frames()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	gui_input.connect(_on_gui_input)
	set_process(!Engine.is_editor_hint())
	_capture_default_text_style()
	_apply_stamp()

func _apply_texture_filter() -> void:
	texture_filter = STAMP_TEXTURE_FILTER
	shadow.texture_filter = STAMP_TEXTURE_FILTER
	stamp_face.texture_filter = STAMP_TEXTURE_FILTER
	stamp_square.texture_filter = STAMP_TEXTURE_FILTER
	type_frame.texture_filter = STAMP_ART_TEXTURE_FILTER
	stamp_art.texture_filter = STAMP_ART_TEXTURE_FILTER
	stamp_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stamp_art.stretch_mode = TextureRect.STRETCH_SCALE
	effect_art.texture_filter = STAMP_ART_TEXTURE_FILTER
	trigger_art.texture_filter = STAMP_ART_TEXTURE_FILTER

func _configure_shimmer_surface() -> void:
	shimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	shimmer.offset_left = 0.0
	shimmer.offset_top = 0.0
	shimmer.offset_right = 0.0
	shimmer.offset_bottom = 0.0
	if shimmer_material != null:
		shimmer_material.set_shader_parameter("surface_mask_texture", STAMP_FRONT_TEXTURE)

func _on_stamp_visual_resized() -> void:
	pivot_offset = size * 0.5
	_update_stamp_art_sampling_uniforms(_get_stamp_art_texture())
	_update_foil_parameters()
	_update_ink_blot_frames()

## Where each inked layer sits in the stamp, for the ink blot: its blotches run
## across the layers as one print. The pattern's markers are left out - they
## are what the stamp does, and must read at a glance.
func _update_ink_blot_frames() -> void:
	var units: float = INK_BLOT_REFERENCE_HEIGHT / maxf(size.y, 1.0)
	var seed_value: float = _ink_blot_seed()
	var layers: Dictionary = layer_materials.duplicate()
	layers[stamp_square] = stamp_square_material
	layers[stamp_art] = stamp_art_material
	# The foil overlays end where the square does, so they follow its wandering edge.
	layers[foil_tint] = foil_tint_material
	layers[foil_shine] = foil_shine_material
	for layer: Control in layers:
		var place: Vector2 = _position_in_stamp(layer)
		layers[layer].set_shader_parameter(&"stamp_blot_frame", Vector4(place.x, place.y, units, seed_value))

## A layer's place in the stamp, through the layers it sits in (the turns' letter
## sits in the number).
func _position_in_stamp(layer: Control) -> Vector2:
	var place: Vector2 = layer.position
	var parent: Control = layer.get_parent() as Control
	while parent != null && parent != self:
		place += parent.position
		parent = parent.get_parent() as Control
	return place

## The blot's pattern comes from which print the stamp is, never from this
## node: a stamp keeps its worn look wherever it shows and however often it is
## drawn anew - in the hand, on the collection's pages, in a codex.
func _ink_blot_seed() -> float:
	var identity: String = ""
	if stamp_print != null:
		identity = stamp_print.print_id
	elif stamp != null:
		identity = stamp.stamp_code
	return float(posmod(identity.hash(), 997))

func _apply_foil_state(content_visible: bool = true) -> void:
	var style: FoilStyle = stamp_print.foil_style if stamp_print != null else null
	var can_show: bool = content_visible && !face_down && collection_owned && style != null
	foil_style = style if can_show else null
	var on_square: bool = foil_style != null && foil_style.area == FoilStyle.Area.PRINTED_SQUARE
	foil_tint.visible = on_square && foil_style.tint_strength > 0.0
	foil_shine.visible = on_square && (foil_style.shine_strength > 0.0 || foil_style.sparkle_amount > 0.0 || foil_style.square_glitter > 0.0 || _get_foil_mask() != null)
	_set_foil_on_white_enabled(foil_style != null && foil_style.area == FoilStyle.Area.WHITE_PARTS)
	_update_foil_parameters()

# On white parts the foil is drawn by every layer that can show white, each on its own
# pixels, rather than by an overlay reading the screen back.
func _set_foil_on_white_enabled(enabled: bool) -> void:
	foil_on_white_enabled = enabled

func _get_foil_on_white_layers() -> Dictionary:
	var layers: Dictionary = {stamp_art: stamp_art_material, pattern_view: pattern_view.material}
	layers.merge(layer_materials)
	return layers

func _update_foil_parameters() -> void:
	if foil_style != null && foil_style.area == FoilStyle.Area.PRINTED_SQUARE:
		for layer_material: ShaderMaterial in [foil_tint_material, foil_shine_material]:
			foil_style.apply_to(layer_material)
			layer_material.set_shader_parameter("foil_stamp_size", size)
			layer_material.set_shader_parameter("foil_view", sheen_view)
			_apply_foil_art_pattern(layer_material)
			_apply_foil_mask(layer_material)
			# The square's glitter flashes in the square's own colours.
			layer_material.set_shader_parameter("foil_square_color_a", _get_square_color_a())
			layer_material.set_shader_parameter("foil_square_color_b", _get_square_color_b())
			# The foil covers the print: the square, and the art's window where it reaches
			# past the square.
			layer_material.set_shader_parameter("has_art_area", stamp_art.visible && stamp_art.texture != null && _uses_masked_stamp_art())
			layer_material.set_shader_parameter("art_area_texture", _get_type_mask_texture())

	var layers: Dictionary = _get_foil_on_white_layers()
	for layer: Control in layers:
		var layer_material := layers[layer] as ShaderMaterial
		if layer_material == null:
			continue
		layer_material.set_shader_parameter("foil_on_white", foil_on_white_enabled)
		if !foil_on_white_enabled:
			continue
		foil_style.apply_to(layer_material)
		# Each layer's place in the stamp, so the foil runs across them as one.
		layer_material.set_shader_parameter("foil_layer_origin", _position_in_stamp(layer))
		layer_material.set_shader_parameter("foil_stamp_size", size)
		layer_material.set_shader_parameter("foil_view", sheen_view)
		_apply_foil_art_pattern(layer_material)

# A style with pattern_from_art takes its pattern from this stamp's art, laid where the art
# layer lays it (the same cover fit as stamp_art_mask.gdshader), so the foil's pattern
# lines up with the picture. Without art the style's height map is used.
func _apply_foil_art_pattern(layer_material: ShaderMaterial) -> void:
	var art_texture: Texture2D = stamp_art.texture
	var uses_art: bool = foil_style.pattern_from_art && art_texture != null
	layer_material.set_shader_parameter("foil_has_art_pattern", uses_art)
	if !uses_art:
		return
	layer_material.set_shader_parameter("foil_art_texture", art_texture)
	layer_material.set_shader_parameter("foil_art_uv_transform", _get_art_cover_transform(art_texture))
	layer_material.set_shader_parameter("foil_art_height_axis", _get_art_height_axis(art_texture))

# The print's glitter lines (StampPrint.foil_mask), while its style has them.
func _get_foil_mask() -> Texture2D:
	if foil_style == null || !foil_style.has_glitter_lines() || stamp_print == null:
		return null
	return stamp_print.foil_mask

# The glitter lines' picture is drawn over the art, so it is laid exactly as the art is.
func _apply_foil_mask(layer_material: ShaderMaterial) -> void:
	var mask: Texture2D = _get_foil_mask()
	layer_material.set_shader_parameter("foil_has_mask", mask != null)
	if mask == null:
		return
	layer_material.set_shader_parameter("foil_mask_texture", mask)
	layer_material.set_shader_parameter("foil_mask_uv_transform", _get_art_cover_transform(mask))

# Where a picture drawn for the art lies on the stamp, as the art layer lays the art
# (the cover fit of stamp_art_mask.gdshader): picture uv = stamp uv * zw + xy.
func _get_art_cover_transform(picture: Texture2D) -> Vector4:
	var texture_size: Vector2 = picture.get_size()
	var target_size: Vector2 = stamp_art.size if stamp_art.size.x > 0.0 && stamp_art.size.y > 0.0 else size
	var texture_aspect: float = texture_size.x / maxf(texture_size.y, 1.0)
	var target_aspect: float = target_size.x / maxf(target_size.y, 1.0)
	var art_scale := Vector2.ONE
	if texture_aspect > target_aspect:
		art_scale.x = target_aspect / texture_aspect
	elif texture_aspect < target_aspect:
		art_scale.y = texture_aspect / target_aspect
	var art_offset: Vector2 = (Vector2.ONE - art_scale) * 0.5
	return Vector4(art_offset.x, art_offset.y, art_scale.x, art_scale.y)

# For each art, the colour direction its pixels differ most in, scaled so its colours spread
# from 0 to 1 (2nd to 98th percentile): dot(colour, xyz) + w. A picture in two colours of
# about the same lightness (cyan and green) still gets two heights, so its pattern shows.
# Lighter is higher wherever the direction allows it. Worked out once per texture.
static var _art_height_axes: Dictionary = {}

static func _get_art_height_axis(art_texture: Texture2D) -> Vector4:
	if _art_height_axes.has(art_texture):
		return _art_height_axes[art_texture]
	var luminance := Vector3(0.2126, 0.7152, 0.0722)
	var axis_value := Vector4(luminance.x, luminance.y, luminance.z, 0.0)
	var image: Image = art_texture.get_image()
	if image != null && !image.is_empty():
		image = image.duplicate() as Image
		if image.is_compressed():
			image.decompress()
		# Nearest keeps a pixel picture's flat colours, with no blends between them.
		image.resize(48, 60, Image.INTERPOLATE_NEAREST)
		var colors: Array[Vector3] = []
		var mean := Vector3.ZERO
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a >= 0.5:
					var color := Vector3(pixel.r, pixel.g, pixel.b)
					colors.append(color)
					mean += color
		if colors.size() >= 16:
			mean /= float(colors.size())
			# The colours' covariance, and its main direction by power iteration.
			var c := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
			for color: Vector3 in colors:
				var d: Vector3 = color - mean
				c[0] += d.x * d.x
				c[1] += d.x * d.y
				c[2] += d.x * d.z
				c[3] += d.y * d.y
				c[4] += d.y * d.z
				c[5] += d.z * d.z
			var direction: Vector3 = luminance.normalized()
			for i in range(24):
				var next := Vector3(
					c[0] * direction.x + c[1] * direction.y + c[2] * direction.z,
					c[1] * direction.x + c[3] * direction.y + c[4] * direction.z,
					c[2] * direction.x + c[4] * direction.y + c[5] * direction.z)
				if next.length() <= 0.000001:
					break
				direction = next.normalized()
			if direction.dot(luminance) < 0.0:
				direction = -direction
			var heights := PackedFloat32Array()
			for color: Vector3 in colors:
				heights.append(color.dot(direction))
			heights.sort()
			var low: float = heights[int(heights.size() * 0.02)]
			var high: float = heights[int(heights.size() * 0.98) - 1]
			if high - low > 0.03:
				var spread: float = 1.0 / (high - low)
				axis_value = Vector4(direction.x * spread, direction.y * spread, direction.z * spread, -low * spread)
	_art_height_axes[art_texture] = axis_value
	return axis_value

func _update_foil_view() -> void:
	if foil_style == null:
		return
	var materials: Array = _get_foil_on_white_layers().values() if foil_on_white_enabled else [foil_tint_material, foil_shine_material]
	for layer_material in materials:
		if layer_material != null:
			layer_material.set_shader_parameter("foil_view", sheen_view)

func _update_stamp_art_sampling_uniforms(art_texture: Texture2D) -> void:
	if stamp_art_material == null:
		return

	var texture_size: Vector2 = Vector2.ONE
	if art_texture != null:
		texture_size = art_texture.get_size()

	var target_size: Vector2 = stamp_art.size
	if target_size.x <= 0.0 or target_size.y <= 0.0:
		target_size = size
	if target_size.x <= 0.0 or target_size.y <= 0.0:
		target_size = Vector2.ONE

	stamp_art_material.set_shader_parameter("art_texture_size", texture_size)
	stamp_art_material.set_shader_parameter("art_target_size", target_size)

func _process(_delta: float) -> void:
	if is_dragging:
		var target_global_position: Vector2 = get_global_mouse_position() - drag_offset
		update_drag_paper_motion(target_global_position, _delta)
		global_position = target_global_position
		drag_moved.emit(self)
	elif is_hovered and hover_raise_enabled:
		update_tilt_from_mouse()
	elif ambient_motion_enabled:
		update_ambient_motion(_delta)

	update_sheen_view()

func update_sheen_view() -> void:
	if shimmer_material == null or face_down or !visible or sheen_view_held:
		return
	var view: Vector2 = _get_sheen_view()
	if !view.is_equal_approx(sheen_view):
		_set_sheen_view(view)

# How the stamp faces the light: its tilt, the hover's or the drag's or the sway's, about 1
# at a hover's full tilt to one side (right and down positive, the way the mouse leans it),
# plus a little for where it is on the screen, as if under one lamp. The same tilt and
# place always give the same view, so the colours come and go back with the stamp.
func _get_sheen_view() -> Vector2:
	var tilt := Vector2(float(face_material.get_shader_parameter("y_rot")), -float(face_material.get_shader_parameter("x_rot"))) / SHEEN_FULL_TILT_DEGREES
	tilt /= sqrt(1.0 + tilt.length_squared() / (SHEEN_TILT_SOFT_LIMIT * SHEEN_TILT_SOFT_LIMIT))
	var viewport_size: Vector2 = get_viewport_rect().size
	var centre: Vector2 = get_global_transform_with_canvas() * (size * 0.5)
	var place: Vector2 = (centre - viewport_size * 0.5) / maxf(viewport_size.y, 1.0)
	return tilt + place * SHEEN_SCREEN_SHIFT

func _set_sheen_view(view: Vector2) -> void:
	sheen_view = view
	shimmer_material.set_shader_parameter("sheen_view", view)
	_update_foil_view()
	_update_pattern_shimmer_space()
	pattern_view.set_sheen_view(view)

# Keeps the foil and the shimmers at `view` from now on: a snapshot of a stamp shows them
# as the stamp did when it was taken, wherever the snapshot is drawn.
func hold_sheen_view(view: Vector2) -> void:
	sheen_view_held = true
	if shimmer_material != null:
		_set_sheen_view(view)

func _update_pattern_shimmer_space() -> void:
	var canvas_transform: Transform2D = get_global_transform_with_canvas()
	var visual_size: Vector2 = Vector2(canvas_transform.x.length() * size.x, canvas_transform.y.length() * size.y)
	pattern_view.set_shimmer_space(canvas_transform.origin, visual_size)

func _input(event: InputEvent) -> void:
	if not is_dragging:
		return

	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and not mouse_button.pressed:
			finish_drag()
			accept_event()

## A stamp that says which print it is in (meta "print_id", as a match's
## stamps do) is shown in that print.
func set_stamp(value: Stamp) -> void:
	stamp = value
	stamp_print = null
	_disconnect_drawing_wait()
	if value != null and value.has_meta("print_id"):
		var print_id: String = str(value.get_meta("print_id"))
		if DrawingStore.is_drawing_print_id(print_id):
			# A player's own drawing; until its picture is here, the standard
			# print, and this stamp redraws when it arrives.
			stamp_print = DrawingStore.instance().get_print(print_id, value.stamp_code)
			if stamp_print == null:
				_awaited_drawing_hash = DrawingStore.hash_of_print_id(print_id)
				DrawingStore.instance().drawing_ready.connect(_on_drawing_ready)
		else:
			var named_print: StampPrint = StampPrintLibrary.get_print(print_id)
			if named_print != null and named_print.stamp_code == value.stamp_code:
				stamp_print = named_print
	if is_node_ready():
		_apply_stamp()

var _awaited_drawing_hash: String = ""

func _disconnect_drawing_wait() -> void:
	if _awaited_drawing_hash.is_empty():
		return
	_awaited_drawing_hash = ""
	if DrawingStore.instance().drawing_ready.is_connected(_on_drawing_ready):
		DrawingStore.instance().drawing_ready.disconnect(_on_drawing_ready)

func _on_drawing_ready(drawing_hash: String) -> void:
	if drawing_hash == _awaited_drawing_hash and stamp != null:
		set_stamp(stamp)

func _exit_tree() -> void:
	_disconnect_drawing_wait()

func set_stamp_print(value: StampPrint) -> void:
	stamp_print = value
	stamp = StampPrintLibrary.get_stamp_for_print(value)
	if is_node_ready():
		_apply_stamp()

func set_collection_owned(value: bool) -> void:
	collection_owned = value
	if is_node_ready():
		_apply_collection_state()

func set_hover_raise_enabled(value: bool) -> void:
	hover_raise_enabled = value

func set_rest_scale(value: Vector2) -> void:
	rest_scale = value
	if !is_dragging and !is_assigned:
		scale = rest_scale

func set_face_down(value: bool) -> void:
	face_down = value
	if is_node_ready():
		_apply_face_state()
		_apply_collection_state()

func set_ambient_motion_enabled(value: bool) -> void:
	ambient_motion_enabled = value
	ambient_motion_time = randf() * TAU
	if !value and is_node_ready():
		position = home_position
		rotation = 0.0
		if face_material:
			face_material.set_shader_parameter("x_rot", 0.0)
			face_material.set_shader_parameter("y_rot", 0.0)

func apply_preview_alpha() -> void:
	apply_preview_alpha_to_node(self, preview_alpha)

func apply_preview_alpha_to_node(node: Node, alpha: float) -> void:
	if node != shadow and node is CanvasItem:
		var canvas_item := node as CanvasItem
		var color: Color = canvas_item.self_modulate
		color.a = alpha
		canvas_item.self_modulate = color

	for child: Node in node.get_children():
		apply_preview_alpha_to_node(child, alpha)

func set_hand_context(new_owner_color: int, new_hand_index: int, new_home_position: Vector2) -> void:
	owner_color = new_owner_color
	hand_index = new_hand_index
	set_meta("sfx_hover", "stamp_up")
	set_home_position(new_home_position, false)

func set_home_position(new_home_position: Vector2, animate: bool) -> void:
	home_position = new_home_position
	if is_dragging or is_assigned:
		return

	if animate:
		_kill_move_tween()
		tween_move = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween_move.tween_property(self, "position", home_position, 0.18)
	else:
		position = home_position

func set_drop_target_active(active: bool) -> void:
	if drop_target_active == active or is_assigned:
		return

	drop_target_active = active
	var target_scale: Vector2 = rest_scale * (drop_target_scale if active else drag_scale)
	if is_dragging:
		drag_offset = normal_drag_offset * (drop_target_drag_offset_factor if active else 1.0)
		global_position = get_global_mouse_position() - drag_offset
	_tween_scale(target_scale, DROP_TARGET_SCALE_IN_DURATION if active else DROP_TARGET_SCALE_OUT_DURATION)

func fly_home() -> void:
	_restore_default_cursor()
	is_dragging = false
	drop_target_active = false
	z_index = 0
	disabled = false
	_kill_move_tween()
	tween_move = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween_move.tween_property(self, "position", home_position, 0.26)
	tween_move.parallel().tween_property(self, "scale", rest_scale, 0.22)
	tween_move.parallel().tween_property(self, "rotation", 0.0, 0.22)
	tween_move.parallel().tween_property(face_material, "shader_parameter/x_rot", 0.0, 0.22)
	tween_move.parallel().tween_property(face_material, "shader_parameter/y_rot", 0.0, 0.22)
	tween_move.parallel().tween_property(shadow, "self_modulate:a", normal_shadow_alpha, 0.22)

func fly_from_global_position(start_global_position: Vector2) -> void:
	_restore_default_cursor()
	is_dragging = false
	drop_target_active = false
	_kill_hover_tweens()
	_kill_move_tween()

	global_position = start_global_position
	scale = rest_scale * 0.52
	rotation = deg_to_rad(-8.0 if owner_color == 1 else 8.0)
	z_index = 90
	shadow.self_modulate.a = 0.4

	tween_move = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween_move.tween_property(self, "position", home_position, 0.44)
	tween_move.parallel().tween_property(self, "scale", rest_scale, 0.38)
	tween_move.parallel().tween_property(self, "rotation", 0.0, 0.38)
	tween_move.parallel().tween_property(shadow, "self_modulate:a", normal_shadow_alpha, 0.38)
	tween_move.tween_callback(Callable(self, "_finish_draw_fly"))

func _finish_draw_fly() -> void:
	z_index = 0

func assign_and_hide() -> void:
	_restore_default_cursor()
	is_assigned = true
	is_dragging = false
	drop_target_active = false
	disabled = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func play_burn_away_and_free() -> void:
	_restore_default_cursor()
	is_assigned = true
	is_dragging = false
	is_hovered = false
	drop_target_active = false
	draggable = false
	disabled = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_down = false
	z_index = 980
	_kill_hover_tweens()
	_kill_move_tween()
	_kill_burn_tween()
	shadow.visible = false
	shadow.self_modulate.a = 0.0
	modulate.a = 1.0
	shimmer.visible = false

	await get_tree().process_frame
	if !is_inside_tree():
		return

	var burn_material: ShaderMaterial = ShaderMaterial.new()
	burn_material.shader = BURN_SHADER
	burn_material.set_shader_parameter("burn_progress", 0.0)
	burn_material.set_shader_parameter("seed", randf() * 1000.0)
	var burn_snapshot: TextureRect = await create_burn_snapshot_rect(burn_material)
	if burn_snapshot == null:
		stamp_face.material = burn_material

	_play_burn_sound()
	tween_burn = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tween_burn.tween_property(burn_material, "shader_parameter/burn_progress", 1.0, 1.15)
	tween_burn.parallel().tween_property(self, "position", position + Vector2(0.0, -28.0), 1.15)
	tween_burn.parallel().tween_property(self, "scale", scale * 0.82, 1.15)
	tween_burn.parallel().tween_property(self, "rotation", rotation + deg_to_rad(randf_range(-7.0, 7.0)), 1.15)
	tween_burn.tween_callback(Callable(self, "_finish_burn_away"))

## `fade_out` lets it thin away as it goes, so it is gone by the time it gets
## there instead of landing on top of whatever it was sent to.
func play_return_to_deck_and_free(target_global_position: Vector2, target_scale: Vector2, duration: float = 0.62, fade_out: bool = false) -> void:
	_restore_default_cursor()
	is_assigned = true
	is_dragging = false
	is_hovered = false
	drop_target_active = false
	draggable = false
	disabled = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_down = false
	z_index = 980
	_kill_hover_tweens()
	_kill_move_tween()
	_kill_burn_tween()
	shadow.visible = false
	shadow.self_modulate.a = 0.0
	modulate.a = 1.0
	shimmer.visible = false

	var lift_position: Vector2 = global_position + Vector2(0.0, -18.0)
	tween_burn = create_tween()
	tween_burn.tween_property(self, "global_position", lift_position, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween_burn.parallel().tween_property(self, "scale", scale * 1.05, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween_burn.parallel().tween_property(self, "rotation", rotation + deg_to_rad(randf_range(-3.0, 3.0)), 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween_burn.tween_property(self, "global_position", target_global_position, duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tween_burn.parallel().tween_property(self, "scale", target_scale, duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tween_burn.parallel().tween_property(self, "rotation", 0.0, duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	if fade_out:
		tween_burn.parallel().tween_property(self, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tween_burn.tween_callback(Callable(self, "_finish_burn_away"))

static func _play_burn_sound() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_burn_sound_msec < BURN_SOUND_MIN_GAP_MSEC:
		return
	_last_burn_sound_msec = now
	SFXManager.play_pitched(BURN_SOUND, 1.0 + randf_range(-BURN_SOUND_PITCH_SPREAD, BURN_SOUND_PITCH_SPREAD), BURN_SOUND_VOLUME_DB)

func _finish_burn_away() -> void:
	burn_finished.emit(self)
	queue_free()

func create_burn_snapshot_rect(burn_material: ShaderMaterial) -> TextureRect:
	var snapshot_texture: Texture2D = await create_stamp_snapshot_texture()
	if snapshot_texture == null:
		return null

	set_stamp_content_visible(false)
	var snapshot_rect := TextureRect.new()
	snapshot_rect.name = "BurnSnapshot"
	snapshot_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snapshot_rect.layout_mode = 1
	snapshot_rect.anchor_left = 0.0
	snapshot_rect.anchor_top = 0.0
	snapshot_rect.anchor_right = 1.0
	snapshot_rect.anchor_bottom = 1.0
	snapshot_rect.offset_left = 0.0
	snapshot_rect.offset_top = 0.0
	snapshot_rect.offset_right = 0.0
	snapshot_rect.offset_bottom = 0.0
	snapshot_rect.grow_horizontal = Control.GROW_DIRECTION_BOTH
	snapshot_rect.grow_vertical = Control.GROW_DIRECTION_BOTH
	snapshot_rect.texture = snapshot_texture
	snapshot_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	snapshot_rect.material = burn_material
	snapshot_rect.z_index = 500
	add_child(snapshot_rect)
	return snapshot_rect

func create_stamp_snapshot_texture() -> Texture2D:
	var viewport_size := Vector2i(maxi(1, int(ceil(size.x))), maxi(1, int(ceil(size.y))))
	var snapshot_viewport := SubViewport.new()
	snapshot_viewport.transparent_bg = true
	snapshot_viewport.size = viewport_size
	snapshot_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	snapshot_viewport.disable_3d = true

	var snapshot_source: StampVisual = duplicate() as StampVisual
	if snapshot_source == null:
		snapshot_viewport.queue_free()
		return null
	snapshot_source.position = Vector2.ZERO
	snapshot_source.rotation = 0.0
	snapshot_source.scale = Vector2.ONE
	snapshot_source.is_dragging = false
	snapshot_source.is_hovered = false
	snapshot_source.ambient_motion_enabled = false
	snapshot_source.drop_target_active = false
	snapshot_source.modulate = Color.WHITE
	snapshot_source.self_modulate = Color.WHITE
	if snapshot_source is Control:
		var source_control := snapshot_source as Control
		source_control.offset_left = 0.0
		source_control.offset_top = 0.0
		source_control.offset_right = size.x
		source_control.offset_bottom = size.y
		source_control.mouse_filter = Control.MOUSE_FILTER_IGNORE

	snapshot_viewport.add_child(snapshot_source)
	add_child(snapshot_viewport)
	await get_tree().process_frame
	if !is_inside_tree() or !is_instance_valid(snapshot_viewport) or !is_instance_valid(snapshot_source):
		if is_instance_valid(snapshot_viewport):
			snapshot_viewport.queue_free()
		return null

	prepare_stamp_snapshot_source(snapshot_source)

	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if !is_inside_tree() or !is_instance_valid(snapshot_viewport):
		return null

	var viewport_texture: ViewportTexture = snapshot_viewport.get_texture()
	if viewport_texture == null:
		snapshot_viewport.queue_free()
		return null

	var image: Image = viewport_texture.get_image()
	snapshot_viewport.queue_free()
	if image == null or image.get_width() <= 0 or image.get_height() <= 0:
		return null

	return ImageTexture.create_from_image(image)

func prepare_stamp_snapshot_source(snapshot_source: StampVisual) -> void:
	if snapshot_source == null or !is_instance_valid(snapshot_source):
		return

	snapshot_source.is_dragging = false
	snapshot_source.is_hovered = false
	snapshot_source.is_assigned = false
	snapshot_source.drop_target_active = false
	snapshot_source.ambient_motion_enabled = false
	snapshot_source.preview_alpha_enabled = false
	snapshot_source.collection_owned = true
	snapshot_source.face_down = face_down
	snapshot_source.modulate = Color.WHITE
	snapshot_source.self_modulate = Color.WHITE
	snapshot_source.position = Vector2.ZERO
	snapshot_source.rotation = 0.0
	snapshot_source.scale = Vector2.ONE
	snapshot_source.z_index = 0
	if snapshot_source is Control:
		var source_control := snapshot_source as Control
		source_control.offset_left = 0.0
		source_control.offset_top = 0.0
		source_control.offset_right = size.x
		source_control.offset_bottom = size.y
		source_control.pivot_offset = size * 0.5

	if stamp_print != null:
		snapshot_source.set_stamp_print(stamp_print)
	else:
		snapshot_source.set_stamp(stamp)
	snapshot_source.set_face_down(face_down)
	snapshot_source.set_stamp_content_visible(true)
	reset_snapshot_source_alpha(snapshot_source)
	snapshot_source.disabled = true
	snapshot_source.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snapshot_source.shimmer.visible = false
	snapshot_source.shadow.visible = false
	snapshot_source.shadow.self_modulate.a = 0.0
	if snapshot_source.face_material != null:
		snapshot_source.face_material.set_shader_parameter("x_rot", 0.0)
		snapshot_source.face_material.set_shader_parameter("y_rot", 0.0)
	# The foil as this stamp shows it now, not as the snapshot's own place would.
	snapshot_source.hold_sheen_view(sheen_view)

func reset_snapshot_source_alpha(node: Node) -> void:
	if node is CanvasItem:
		var canvas_item := node as CanvasItem
		var color: Color = canvas_item.self_modulate
		color.a = 1.0
		canvas_item.self_modulate = color

	for child: Node in node.get_children():
		reset_snapshot_source_alpha(child)

func set_stamp_content_visible(value: bool) -> void:
	stamp_face.visible = value
	stamp_square.visible = value && !face_down
	type_frame.visible = value && !face_down && stamp != null && type_frame.texture != null && !_art_draws_type_frame()
	stamp_art.visible = value && !face_down && stamp_art.texture != null
	duration_label.visible = value && !face_down
	effect_art.visible = value && !face_down && _get_effect_art_texture() != null
	trigger_art.visible = value && !face_down && _get_trigger_art_texture() != null
	returner_icon_label.visible = false
	name_label.visible = value && !face_down
	pattern_view.visible = value && !face_down
	_apply_foil_state(value)

func _apply_stamp() -> void:
	if stamp == null:
		name_label.text = ""
		duration_label.text = ""
		duration_unit_label.visible = false
		returner_icon_label.visible = false
		pattern_view.set_stamp(null)
	else:
		name_label.text = stamp.stamp_name
		duration_label.text = tr("INF") if stamp.duration < 0 else str(stamp.duration)
		duration_unit_label.visible = stamp.duration >= 0
		pattern_view.set_stamp(stamp)

	_apply_look_overrides()
	_apply_art_state()
	_apply_face_state()
	_apply_collection_state()
	_update_ink_blot_frames()
	if preview_alpha_enabled:
		apply_preview_alpha()

func _apply_art_state() -> void:
	stamp_square.visible = !face_down
	if stamp_square_material != null:
		stamp_square_material.set_shader_parameter("color_a", _get_square_color_a())
		stamp_square_material.set_shader_parameter("color_b", _get_square_color_b())

	var type_frame_texture: Texture2D = _get_type_frame_texture()
	var type_mask_texture: Texture2D = _get_type_mask_texture()
	var art_texture: Texture2D = _get_stamp_art_texture()
	var stamp_mask_texture: Texture2D = _get_stamp_art_mask_texture()
	var has_stamp_art: bool = art_texture != null
	var has_stamp_mask: bool = stamp_mask_texture != null
	var uses_masked_art: bool = _uses_masked_stamp_art()

	var has_type_frame: bool = stamp != null && type_frame_texture != null
	type_frame.texture = type_frame_texture

	stamp_art.texture = art_texture if has_stamp_art else null
	stamp_art.visible = !face_down && has_stamp_art
	_update_stamp_art_sampling_uniforms(art_texture)
	if uses_masked_art && stamp_art_material != null:
		stamp_art.stretch_mode = TextureRect.STRETCH_SCALE
		stamp_art.material = stamp_art_material
		stamp_art_material.set_shader_parameter("type_mask_texture", type_mask_texture)
		stamp_art_material.set_shader_parameter("type_frame_texture", type_frame_texture)
		stamp_art_material.set_shader_parameter("has_type_frame", has_type_frame)
		stamp_art_material.set_shader_parameter("stamp_mask_texture", stamp_mask_texture if has_stamp_mask else type_mask_texture)
		stamp_art_material.set_shader_parameter("has_stamp_mask", has_stamp_mask)
		stamp_art_material.set_shader_parameter("stamp_mask_follows_art", has_stamp_mask && _stamp_mask_follows_art(stamp_mask_texture, art_texture))
		stamp_art_material.set_shader_parameter("stamp_mask_uses_alpha", !has_stamp_mask || _mask_uses_alpha(stamp_mask_texture))
	else:
		stamp_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		stamp_art.material = null
	type_frame.visible = !face_down && has_type_frame && !_art_draws_type_frame()

	var effect_art_texture: Texture2D = _get_effect_art_texture()
	effect_art.texture = effect_art_texture
	effect_art.visible = !face_down && effect_art_texture != null
	# One of the blot's pale blotches lies under the effect's postmark, so it reads.
	for print_material: ShaderMaterial in [stamp_square_material, stamp_art_material]:
		if print_material != null:
			print_material.set_shader_parameter(&"stamp_corner_blotch", 1.0 if effect_art_texture != null else 0.0)

	var trigger_art_texture: Texture2D = _get_trigger_art_texture()
	trigger_art.texture = trigger_art_texture
	trigger_art.visible = !face_down && trigger_art_texture != null

# The labels' look set in StampVisual.tscn is the default a stamp or print can override.
func _capture_default_text_style() -> void:
	default_name_color = name_label.get_theme_color("font_color")
	default_name_font = name_label.get_theme_font("font")
	default_name_font_size = name_label.get_theme_font_size("font_size")
	default_duration_color = duration_label.get_theme_color("font_color")
	default_duration_outline_color = duration_label.get_theme_color("font_outline_color")
	default_duration_outline_size = duration_label.get_theme_constant("outline_size")
	default_duration_unit_font = duration_unit_label.get_theme_font("font")

func _apply_look_overrides() -> void:
	name_label.add_theme_color_override("font_color", _get_look_color(&"name_color", default_name_color))
	name_label.add_theme_font_override("font", _get_look_font(&"name_font", default_name_font))
	name_label.add_theme_font_size_override("font_size", _get_look_size(&"name_font_size", default_name_font_size))
	name_label.uppercase = stamp != null && STAMP_SET_LOOKS.is_name_uppercase(stamp.Set)
	duration_label.add_theme_color_override("font_color", _get_look_color(&"duration_color", default_duration_color))
	duration_label.add_theme_color_override("font_outline_color", _get_look_color(&"duration_outline_color", default_duration_outline_color))
	duration_label.add_theme_constant_override("outline_size", _get_look_size(&"duration_outline_size", default_duration_outline_size, 0))
	_apply_duration_unit_look()
	pattern_view.set_marker_color_override(_get_look_color(&"marker_color", Color(0, 0, 0, 0)))

## The turns' mark: the text set on DurationLabel/UnitLabel in StampVisual.tscn, the
## same in every language, as stamp names are. It is the number's ink at its own,
## smaller size, raised after the number like the currency on a stamp's price.
func _apply_duration_unit_look() -> void:
	var font: Font = duration_label.get_theme_font(&"font")
	var font_size: int = duration_label.get_theme_font_size(&"font_size")
	var unit_font: Font = _get_duration_unit_font(font)
	var unit_size: int = duration_unit_label.get_theme_font_size(&"font_size")
	duration_unit_label.add_theme_font_override(&"font", unit_font)
	duration_unit_label.add_theme_color_override(&"font_color", duration_label.get_theme_color(&"font_color"))
	duration_unit_label.add_theme_color_override(&"font_outline_color", duration_label.get_theme_color(&"font_outline_color"))
	var outline: int = duration_label.get_theme_constant(&"outline_size")
	var unit_outline: int = maxi(roundi(outline * float(unit_size) / float(font_size)), 1) if outline > 0 else 0
	duration_unit_label.add_theme_constant_override(&"outline_size", unit_outline)
	duration_unit_label.size = Vector2.ZERO
	if duration_label.text.is_empty() || duration_unit_label.text.is_empty():
		return
	# Where each line of text starts, inside its label's margins: the number is
	# centred in its label, the mark's line starts at its label's top.
	var number_style: StyleBox = duration_label.get_theme_stylebox(&"normal")
	var unit_style: StyleBox = duration_unit_label.get_theme_stylebox(&"normal")
	var number_line := Vector2(
		number_style.get_margin(SIDE_LEFT),
		number_style.get_margin(SIDE_TOP) + (duration_label.size.y - number_style.get_minimum_size().y - font.get_height(font_size)) * 0.5)
	var unit_line := Vector2(unit_style.get_margin(SIDE_LEFT), unit_style.get_margin(SIDE_TOP))
	var number_ink: Rect2 = _get_ink_box(duration_label.text, font, font_size)
	var unit_ink: Rect2 = _get_ink_box(duration_unit_label.text, unit_font, unit_size)
	duration_unit_label.position = number_line - unit_line + Vector2(
		number_ink.end.x + DURATION_UNIT_GAP - unit_ink.position.x,
		number_ink.position.y + DURATION_UNIT_DROP - unit_ink.position.y)

## The mark comes from its own font, set on DurationLabel/UnitLabel (StampMarks, the
## stamps' signs); what that font lacks, such as letters, comes in the number's face.
## One font for each pair, shared.
static var _duration_unit_fonts: Dictionary = {}

func _get_duration_unit_font(number_font: Font) -> Font:
	if default_duration_unit_font == null || default_duration_unit_font == number_font:
		return number_font
	var key: Array = [default_duration_unit_font, number_font]
	if !_duration_unit_fonts.has(key):
		var unit_font := FontVariation.new()
		unit_font.base_font = default_duration_unit_font
		var fallbacks: Array[Font] = [number_font]
		unit_font.fallbacks = fallbacks
		_duration_unit_fonts[key] = unit_font
	return _duration_unit_fonts[key]

## Where a line of text puts ink, from the line's top left: digits of one width and
## glyphs with room around them still meet where they look like they do, and a line
## whose glyph comes from a fallback font has that font's ascent.
static func _get_ink_box(line_text: String, font: Font, font_size: int) -> Rect2:
	var text_server: TextServer = TextServerManager.get_primary_interface()
	var line := TextLine.new()
	line.add_string(line_text, font, font_size)
	var baseline := Vector2(0.0, text_server.shaped_text_get_ascent(line.get_rid()))
	var pen: float = 0.0
	var box := Rect2()
	var has_ink: bool = false
	for glyph: Dictionary in text_server.shaped_text_get_glyphs(line.get_rid()):
		var glyph_font: RID = glyph["font_rid"]
		var glyph_size := Vector2i(int(glyph["font_size"]), 0)
		var index: int = int(glyph["index"])
		var ink := Rect2(
			baseline + Vector2(pen, 0.0) + glyph["offset"] + text_server.font_get_glyph_offset(glyph_font, glyph_size, index),
			text_server.font_get_glyph_size(glyph_font, glyph_size, index))
		pen += float(glyph["advance"])
		if ink.size.x <= 0.0 || ink.size.y <= 0.0:
			continue
		box = box.merge(ink) if has_ink else ink
		has_ink = true
	if !has_ink:
		return Rect2(0.0, 0.0, pen, baseline.y)
	return box

# A print's own look wins over its stamp's, the stamp's over its set's (STAMP_SET_LOOKS),
# and that over the scene default.
# Unset means a transparent color, no font or a size of 0.
func _get_look_color(property: StringName, default_color: Color) -> Color:
	for source: Resource in [stamp_print, stamp]:
		if source != null:
			var value: Color = source.get(property)
			if value.a > 0.0:
				return value
	return default_color

func _get_look_font(property: StringName, default_font: Font) -> Font:
	for source: Resource in [stamp_print, stamp]:
		if source != null && source.get(property) != null:
			return source.get(property)
	if property == &"name_font" && stamp != null:
		var set_font: Font = STAMP_SET_LOOKS.get_name_font(stamp.Set)
		if set_font != null:
			return set_font
	return default_font

# A size counts as set from min_set_size up: 1 for a font size, 0 for the duration
# outline, where 0 turns the outline off and -1 leaves it to the next source.
func _get_look_size(property: StringName, default_size: int, min_set_size: int = 1) -> int:
	for source: Resource in [stamp_print, stamp]:
		if source != null && int(source.get(property)) >= min_set_size:
			return int(source.get(property))
	if property == &"name_font_size" && stamp != null:
		var set_font_size: int = STAMP_SET_LOOKS.get_name_font_size(stamp.Set)
		if set_font_size >= min_set_size:
			return set_font_size
	return default_size

func _get_square_color_a() -> Color:
	if stamp_print != null && stamp_print.has_square_color_a():
		return stamp_print.square_color_a
	if stamp != null && stamp.has_square_color_a():
		return stamp.square_color_a
	return DEFAULT_STAMP_SQUARE_COLOR

func _get_square_color_b() -> Color:
	if stamp_print != null && stamp_print.has_square_color_b():
		return stamp_print.square_color_b
	if stamp != null && stamp.has_square_color_b():
		return stamp.square_color_b
	return DEFAULT_STAMP_SQUARE_COLOR

func _get_effect_art_texture() -> Texture2D:
	if stamp == null || !stamp.has_effect():
		return null
	return StampEffect.get_effect_icon_texture(stamp.effect_type)

func _get_trigger_art_texture() -> Texture2D:
	if stamp == null || !stamp.has_effect():
		return null
	return StampEffect.get_trigger_icon_texture(stamp.effect_trigger)

func _get_stamp_art_texture() -> Texture2D:
	if stamp_print != null && stamp_print.stamp_art != null:
		return stamp_print.stamp_art
	if stamp != null:
		return stamp.stamp_art
	return null

func _get_stamp_art_mask_texture() -> Texture2D:
	if stamp_print != null && stamp_print.stamp_art_mask != null:
		return stamp_print.stamp_art_mask
	if stamp_print != null && stamp_print.variant_id == "full_art":
		return STAMP_FRONT_TEXTURE
	if stamp != null:
		return stamp.stamp_art_mask
	return null

# The masked art draws the role's frame itself, so the art's edge and the frame line are antialiased together.
func _art_draws_type_frame() -> bool:
	return stamp_art.texture != null && stamp_art_material != null && stamp_art.material == stamp_art_material

# A mask drawn at the art's proportions is cropped together with the art; any other mask
# (e.g. the stamp face on full art prints) is laid over the whole stamp.
func _stamp_mask_follows_art(mask_texture: Texture2D, art_texture: Texture2D) -> bool:
	if mask_texture == null || art_texture == null:
		return false
	var mask_size: Vector2 = mask_texture.get_size()
	var art_size: Vector2 = art_texture.get_size()
	if mask_size.y <= 0.0 || art_size.y <= 0.0:
		return false
	return absf(mask_size.aspect() - art_size.aspect()) <= STAMP_MASK_ASPECT_TOLERANCE

# A mask with transparency marks its shape with opaque pixels; a fully opaque one
# (e.g. a PNG exported without transparency) draws it in black on white.
static func _mask_uses_alpha(mask_texture: Texture2D) -> bool:
	var cache_key: String = mask_texture.resource_path
	if cache_key.is_empty():
		cache_key = str(mask_texture.get_instance_id())
	if mask_uses_alpha_cache.has(cache_key):
		return mask_uses_alpha_cache[cache_key]

	var uses_alpha: bool = true
	var image: Image = mask_texture.get_image()
	if image != null && !image.is_empty():
		if image.is_compressed():
			image.decompress()
		uses_alpha = image.detect_alpha() != Image.ALPHA_NONE
	mask_uses_alpha_cache[cache_key] = uses_alpha
	return uses_alpha

func _uses_masked_stamp_art() -> bool:
	if stamp_print != null:
		return stamp_print.uses_masked_art()
	return true

func _is_stamp_shimmer_enabled() -> bool:
	if STAMP_SHIMMER_ENABLED:
		return true
	return stamp_print != null && stamp_print.stamp_shimmer_enabled

func _get_type_frame_texture() -> Texture2D:
	if stamp != null && MoveRules.is_shared_stamp(stamp):
		return SHARED_TYPE_FRAME_TEXTURE
	if stamp != null && MoveRules.is_returner_stamp(stamp):
		return RETURNER_TYPE_FRAME_TEXTURE
	if stamp != null && MoveRules.is_se_tenant_stamp(stamp):
		return SE_TENANT_TYPE_FRAME_TEXTURE
	if stamp != null && MoveRules.is_overseal_stamp(stamp):
		return OVERSEAL_TYPE_FRAME_TEXTURE

	return BASIC_TYPE_FRAME_TEXTURE

func _get_type_mask_texture() -> Texture2D:
	if stamp != null && MoveRules.is_shared_stamp(stamp):
		return SHARED_TYPE_MASK_TEXTURE
	if stamp != null && MoveRules.is_returner_stamp(stamp):
		return RETURNER_TYPE_MASK_TEXTURE
	if stamp != null && MoveRules.is_se_tenant_stamp(stamp):
		return SE_TENANT_TYPE_MASK_TEXTURE
	if stamp != null && MoveRules.is_overseal_stamp(stamp):
		return OVERSEAL_TYPE_MASK_TEXTURE

	return BASIC_TYPE_MASK_TEXTURE

func _apply_face_state() -> void:
	name_label.visible = !face_down
	duration_label.visible = !face_down
	returner_icon_label.visible = false
	pattern_view.visible = !face_down
	shimmer.visible = _is_stamp_shimmer_enabled() && !face_down
	_apply_foil_state()
	_apply_art_state()
	stamp_face.texture = STAMP_BACK_TEXTURE if face_down else STAMP_FRONT_TEXTURE
	stamp_face.material = null if face_down else face_material
	if face_down:
		rotation = 0.0
		scale = rest_scale

func _apply_collection_state() -> void:
	_apply_foil_state()
	if collection_owned:
		stamp_face.texture = STAMP_BACK_TEXTURE if face_down else STAMP_FRONT_TEXTURE
		stamp_face.material = null if face_down else face_material
		shimmer.visible = _is_stamp_shimmer_enabled() && !face_down
		self_modulate = Color.WHITE
		disabled = false
		mouse_filter = Control.MOUSE_FILTER_STOP
		return

	var grayscale_material := ShaderMaterial.new()
	grayscale_material.shader = GRAYSCALE_SHADER
	grayscale_material.set_shader_parameter("strength", 1.0)
	grayscale_material.set_shader_parameter("darken", 0.24)
	stamp_face.texture = STAMP_FRONT_TEXTURE
	stamp_face.material = grayscale_material
	self_modulate = Color.WHITE
	shimmer.visible = false
	draggable = false
	disabled = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and mouse_button.pressed:
			accept_event()
			start_drag()
		return

	if not event is InputEventMouseMotion:
		return
	if is_dragging:
		return
	if !hover_raise_enabled:
		return

	update_tilt_from_mouse()

func start_drag() -> void:
	if not draggable or is_assigned or face_down:
		return

	_kill_hover_tweens()
	_kill_move_tween()
	is_dragging = true
	is_hovered = false
	drop_target_active = false
	disabled = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	move_to_front()
	z_index = 100
	drag_offset = get_global_mouse_position() - global_position
	normal_drag_offset = drag_offset
	last_drag_global_position = global_position
	drag_motion_velocity = Vector2.ZERO
	scale = rest_scale * drag_scale
	_set_stamp_drag_cursor()
	SFXManager.play("stamp_tear_up")
	drag_started.emit(self)

func finish_drag() -> void:
	_restore_default_cursor()
	is_dragging = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	drag_motion_velocity = Vector2.ZERO
	reset_drag_paper_motion()
	drag_released.emit(self)

func _set_stamp_drag_cursor() -> void:
	var cursor_manager := get_node_or_null("/root/CursorManager")
	if cursor_manager != null and cursor_manager.has_method("set_stamp_drag_cursor"):
		cursor_manager.call("set_stamp_drag_cursor")

func _restore_default_cursor() -> void:
	if !is_dragging:
		return

	var cursor_manager := get_node_or_null("/root/CursorManager")
	if cursor_manager != null and cursor_manager.has_method("set_default_cursor"):
		cursor_manager.call("set_default_cursor")

func _on_mouse_entered() -> void:
	if is_dragging or is_assigned or face_down or !collection_owned:
		return

	is_hovered = true
	if !hover_raise_enabled:
		return
	if hover_raise_enabled:
		move_to_front()
		z_index = 50
	if tween_reset and tween_reset.is_running():
		tween_reset.kill()
	if tween_hover and tween_hover.is_running():
		tween_hover.kill()
	tween_hover = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween_hover.tween_property(self, "scale", rest_scale * hover_scale, 0.18)
	tween_hover.parallel().tween_property(shadow, "self_modulate:a", 0.34, 0.18)

func _on_mouse_exited() -> void:
	if is_dragging or is_assigned or face_down or !collection_owned:
		return

	is_hovered = false
	if !hover_raise_enabled:
		reset_tilt_without_scale()
		return
	if hover_raise_enabled:
		z_index = 0
	reset_tilt_and_scale()

func update_tilt_from_mouse() -> void:
	if face_down or !collection_owned:
		return

	var mouse_pos: Vector2 = get_local_mouse_position()
	var x_ratio: float = clampf(mouse_pos.x / size.x, 0.0, 1.0)
	var y_ratio: float = clampf(mouse_pos.y / size.y, 0.0, 1.0)
	var y_rot: float = lerpf(-angle_y_max, angle_y_max, x_ratio)
	var x_rot: float = lerpf(angle_x_max, -angle_x_max, y_ratio)

	face_material.set_shader_parameter("x_rot", x_rot)
	face_material.set_shader_parameter("y_rot", y_rot)
	rotation = deg_to_rad(y_rot * 0.08)

func update_drag_paper_motion(target_global_position: Vector2, delta: float) -> void:
	if face_down or !collection_owned or face_material == null:
		return

	var safe_delta: float = maxf(delta, 0.001)
	var instant_velocity: Vector2 = (target_global_position - last_drag_global_position) / safe_delta
	var smoothing_weight: float = 1.0 - exp(-DRAG_TILT_SMOOTHING * safe_delta)
	drag_motion_velocity = drag_motion_velocity.lerp(instant_velocity, smoothing_weight)
	last_drag_global_position = target_global_position

	var local_velocity: Vector2 = drag_motion_velocity.rotated(-get_global_transform().get_rotation())
	var x_rot: float = clampf(-local_velocity.y * DRAG_TILT_FACTOR, -DRAG_TILT_MAX, DRAG_TILT_MAX)
	var y_rot: float = clampf(local_velocity.x * DRAG_TILT_FACTOR, -DRAG_TILT_MAX, DRAG_TILT_MAX)

	face_material.set_shader_parameter("x_rot", x_rot)
	face_material.set_shader_parameter("y_rot", y_rot)
	rotation = deg_to_rad(clampf(local_velocity.x * DRAG_TILT_ROTATION_FACTOR, -14.0, 14.0))

func reset_drag_paper_motion() -> void:
	if face_material == null:
		return

	var tween_drag_reset: Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween_drag_reset.tween_property(self, "rotation", 0.0, 0.16)
	tween_drag_reset.parallel().tween_property(face_material, "shader_parameter/x_rot", 0.0, 0.16)
	tween_drag_reset.parallel().tween_property(face_material, "shader_parameter/y_rot", 0.0, 0.16)

func update_ambient_motion(delta: float) -> void:
	if !collection_owned:
		return

	ambient_motion_time += delta
	var sway: float = sin(ambient_motion_time * 1.35)
	var side_sway: float = sin(ambient_motion_time * 1.05 + 1.3)
	var tilt: float = sin(ambient_motion_time * 1.85 + 0.7)
	position = home_position + Vector2(side_sway * AMBIENT_MOTION_SIDE_PIXELS, sway * AMBIENT_MOTION_FLOAT_PIXELS)
	rotation = deg_to_rad(sway * AMBIENT_MOTION_ROTATION_DEGREES)
	if !face_down and face_material != null:
		face_material.set_shader_parameter("x_rot", tilt * AMBIENT_MOTION_X_TILT)
		face_material.set_shader_parameter("y_rot", sway * AMBIENT_MOTION_Y_TILT)

func reset_tilt_and_scale() -> void:
	if tween_hover and tween_hover.is_running():
		tween_hover.kill()
	if tween_reset and tween_reset.is_running():
		tween_reset.kill()
	tween_reset = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween_reset.tween_property(self, "scale", rest_scale, 0.24)
	tween_reset.parallel().tween_property(self, "rotation", 0.0, 0.24)
	tween_reset.parallel().tween_property(shadow, "self_modulate:a", normal_shadow_alpha, 0.24)
	if face_material:
		tween_reset.parallel().tween_property(face_material, "shader_parameter/x_rot", 0.0, 0.24)
		tween_reset.parallel().tween_property(face_material, "shader_parameter/y_rot", 0.0, 0.24)

func reset_tilt_without_scale() -> void:
	if tween_hover and tween_hover.is_running():
		tween_hover.kill()
	if tween_reset and tween_reset.is_running():
		tween_reset.kill()
	scale = rest_scale
	rotation = 0.0
	shadow.self_modulate.a = normal_shadow_alpha
	if face_material:
		face_material.set_shader_parameter("x_rot", 0.0)
		face_material.set_shader_parameter("y_rot", 0.0)

func _tween_scale(target_scale: Vector2, duration: float) -> void:
	if tween_hover and tween_hover.is_running():
		tween_hover.kill()
	tween_hover = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween_hover.tween_property(self, "scale", target_scale, duration)

func _kill_hover_tweens() -> void:
	if tween_hover and tween_hover.is_running():
		tween_hover.kill()
	if tween_reset and tween_reset.is_running():
		tween_reset.kill()

func _kill_move_tween() -> void:
	if tween_move and tween_move.is_running():
		tween_move.kill()

func _kill_burn_tween() -> void:
	if tween_burn and tween_burn.is_running():
		tween_burn.kill()
