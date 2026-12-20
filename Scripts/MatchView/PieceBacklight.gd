extends Node

## A light that flashes on the board lights the backs of the pieces around it.
## Where it reaches a piece, the warm copy of the piece's back view
## (<name>_back_lit, built by tools/build_lit_backs.py) is laid over it, through
## Shaders/piece_backlight.gdshader. The shape map built with it says which way
## each part of the figure faces, so a light on the square behind a piece -
## nearer the viewer - lights its whole back but the edges, one beside it that
## side, and one beyond it only the top of its head and shoulders. Only back
## views have a lit copy, so only the player's own pieces are lit.
##
## A weaker or farther light lights less of the figure, never a paler copy:
## blue and peach half mixed is grey. So the flash's own rise and fall make the
## lit part grow out of the side facing the light and draw back into it.
##
## A piece standing between a light and a figure - of either side - keeps the
## light off the figure's lower part: its shadow climbs the figure's back from
## the foot, as high as that piece is tall and the nearer it stands to the
## line between them, so the middle stays blue and at most the head is lit.
## A light on a neighbouring square has nothing between, so it is never shaded.
##
## A light joins with watch(); it is followed while it lives, its energy read
## every frame. The node is made by PieceEffectAnimator on the first light of a
## match and goes with the board; between flashes it takes its copies off the
## pieces and does nothing. The lit copies it loaded stay with it till then, so
## only a piece's first flash in a match loads anything.
##
## The look was settled on mock-ups the user approved on 2026-12-08. They were
## lit from the side (1, -0.15, 0.25), from behind (0, -0.2, 1), diagonally
## from behind (0.75, -0.2, 0.75), from beyond (0, -0.8, -0.6), and two squares
## behind at 0.55 strength; light_direction() gives those for the neighbouring
## squares.

const NODE_NAME: String = "PieceBacklight"
const OVERLAY_NAME: String = "PieceBacklight"
const SHADER: Shader = preload("res://Shaders/piece_backlight.gdshader")

## The facing (dot of surface and light) at which a part of the figure starts
## and finishes turning lit, for a light at full strength. Narrow, so the
## change is quick; keep it no wider than the noise, or the flat middle of a
## figure, which faces every way alike, passes through a half mix all at once
## as a flash rises and falls.
const EDGE_LOW: float = 0.42
const EDGE_HIGH: float = 0.52
## How much higher both go for a light at nothing: at full strength none,
## in between in proportion. 0.6 is past the flat parts facing the viewer, so a
## rising light lights them last on the side away from it.
const WEAK_SHIFT: float = 0.6
## How much lower both go for a light beyond the figure, times how far beyond
## it points: otherwise its top rim alone faces it too little to show.
const BEYOND_DROP: float = 0.8
## How far the shape map's noise moves the edge (its deviation, in facing).
const NOISE_AMOUNT: float = 0.06
## tools/build_lit_backs.py NOISE_SCALE: the map stores noise / this.
const NOISE_SCALE: float = 8.0

## Strength by distance in squares: full on every square round the light,
## then down by FALLOFF per square, so two squares away is about 0.55, three
## about 0.2. Below MIN_STRENGTH a piece is not lit at all.
const NEAR_DISTANCE: float = 1.5
const FALLOFF: float = 1.1
const MIN_STRENGTH: float = 0.04

## The light comes from a little above the pieces (screen y is down), and from
## well above when it is beyond one: BEYOND_RISE more, and only BEYOND_DEPTH of
## the way round behind it.
const LIGHT_RISE: float = 0.2
const BEYOND_RISE: float = 0.6
const BEYOND_DEPTH: float = 0.6
## A light beside a piece still leans a little towards the viewer.
const SIDE_LEAN: float = 0.25

## How high a piece's shadow climbs the figure behind it, as a share of the
## shading piece's own height, when it stands right on the line between the
## figure and the light. Settled on a mock-up on 2026-12-08: one as tall as the
## figure leaves its head lit.
const SHADOW_REACH: float = 0.75
## How far beside that line a piece's middle may stand, in squares, and still
## shade fully, and from how far it shades nothing. A knight's move away the
## line passes 0.45 beside the two squares it crosses between: a low shadow.
## A diagonal neighbour stands 0.7 beside: none.
const SHADOW_ASIDE_FULL: float = 0.15
const SHADOW_ASIDE_NONE: float = 0.6
## The shadow's edge: how soft it is and how far the noise moves it, in
## shares of the picture's height.
const SHADOW_BAND: float = 0.04
const SHADOW_NOISE: float = 0.04
## A piece shown fainter than this (one waiting to come back) casts nothing.
const SHADOW_MIN_ALPHA: float = 0.25
## Where a figure begins and ends in its picture is read off a copy this many
## rows high, at this alpha.
const SPAN_ROWS: int = 64
const SPAN_ALPHA: float = 0.3

## The name of the shade a piece in front of a flash gets, given by
## PieceEffectAnimator, which lays it.
var shade_name: String = ""
## {light: PointLight2D, square: Vector2, full_energy: float}
var _sources: Array[Dictionary] = []
var _pieces_node: Node
var _view_flipped: bool = false
## The piece holders standing on the board this frame, those that cast shadows.
var _standing: Array[Sprite2D] = []

## Lit copy and shape map by back view path; [] where there are none.
var _copies: Dictionary = {}
## Top and bottom of the figure in a picture, as shares of its height, by
## texture: read only for pieces in a shadow or casting one.
var _spans: Dictionary = {}

## Follows `light`, standing on `square`, while it lives. Its energy over
## `full_energy` is how strong it is.
func watch(light: PointLight2D, square: Vector2, full_energy: float, pieces_node: Node, view_flipped: bool) -> void:
	if light == null or pieces_node == null or full_energy <= 0.0:
		return
	_pieces_node = pieces_node
	_view_flipped = view_flipped
	_sources.append({"light": light, "square": square, "full_energy": full_energy})
	set_process(true)

func _process(_delta: float) -> void:
	for index in range(_sources.size() - 1, -1, -1):
		if !is_instance_valid(_sources[index]["light"]):
			_sources.remove_at(index)
	if _sources.is_empty() or _pieces_node == null or !is_instance_valid(_pieces_node):
		_standing.clear()
		_clear()
		set_process(false)
		return
	# The board keeps a holder on every square; an empty one has no picture.
	var holders: Array[Sprite2D] = []
	_standing.clear()
	for child in _pieces_node.get_children():
		var holder: Sprite2D = child as Sprite2D
		if holder == null or holder.is_queued_for_deletion():
			continue
		holders.append(holder)
		if holder.texture != null and holder.visible and holder.self_modulate.a >= SHADOW_MIN_ALPHA and _board_square(holder) is Vector2:
			_standing.append(holder)
	for holder in holders:
		_light_holder(holder)

func _exit_tree() -> void:
	_clear()

## The square a holder stands on, or null for one that has none. get_meta()
## with a null default still reports a missing key as an error.
static func _board_square(holder: Node) -> Variant:
	return holder.get_meta("board_pos") if holder.has_meta("board_pos") else null

func _light_holder(holder: Sprite2D) -> void:
	var overlay: Sprite2D = holder.get_node_or_null(OVERLAY_NAME) as Sprite2D
	var copy: Array = lit_copy(holder.texture)
	var square_value = _board_square(holder)
	var strength: float = 0.0
	var toward_light: Vector2 = Vector2.ZERO
	var shadow: float = 0.0
	var best: float = 0.0
	if !copy.is_empty() and square_value is Vector2:
		for source: Dictionary in _sources:
			if source["square"] == square_value:
				continue
			var offset: Vector2 = squares_to(square_value, source["square"], _view_flipped)
			var light: PointLight2D = source["light"]
			var source_strength: float = reach(offset.length()) * clampf(light.energy / float(source["full_energy"]), 0.0, 1.0)
			if source_strength < MIN_STRENGTH:
				continue
			var source_shadow: float = _shadow_height(square_value, source["square"])
			# Of two lights the one that lights more of the figure wins.
			if source_strength * (1.0 - source_shadow) > best:
				best = source_strength * (1.0 - source_shadow)
				strength = source_strength
				toward_light = offset
				shadow = source_shadow
	if strength < MIN_STRENGTH:
		if overlay != null:
			overlay.visible = false
		return

	if overlay == null:
		overlay = Sprite2D.new()
		overlay.name = OVERLAY_NAME
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("edge_low", EDGE_LOW)
		material.set_shader_parameter("edge_high", EDGE_HIGH)
		material.set_shader_parameter("noise_amount", NOISE_AMOUNT * NOISE_SCALE)
		material.set_shader_parameter("shadow_band", SHADOW_BAND)
		material.set_shader_parameter("shadow_noise", SHADOW_NOISE * NOISE_SCALE)
		overlay.material = material
		holder.add_child(overlay)
	_order(overlay, holder)
	_fit(overlay, holder, copy)
	var direction: Vector3 = light_direction(toward_light)
	var shift: float = (1.0 - strength) * WEAK_SHIFT + minf(direction.z, 0.0) * BEYOND_DROP
	var overlay_material: ShaderMaterial = overlay.material as ShaderMaterial
	overlay_material.set_shader_parameter("light_direction", direction)
	overlay_material.set_shader_parameter("threshold_shift", shift)
	# The shadow climbs from the figure's foot, which may stand above the
	# picture's bottom edge.
	var shadow_line: float = 2.0
	if shadow > 0.0:
		shadow_line = figure_span(holder.texture).y - shadow
	overlay_material.set_shader_parameter("shadow_line", shadow_line)
	overlay.visible = true

## First among the piece's own layers, so the crown, the ice, the shield and
## the rest stay on top of it; but over the shade a piece in front of a flash
## gets (shade_name): against the light, the dark figure's rim shines.
func _order(overlay: Sprite2D, holder: Sprite2D) -> void:
	var shade: Node = holder.get_node_or_null(shade_name) if !shade_name.is_empty() else null
	var index: int = 0
	if shade != null:
		index = shade.get_index() + (0 if overlay.get_index() < shade.get_index() else 1)
	if overlay.get_index() != index:
		holder.move_child(overlay, index)

## The overlay on the piece's picture, its lit copy over it pixel for pixel.
func _fit(overlay: Sprite2D, holder: Sprite2D, copy: Array) -> void:
	var lit: Texture2D = copy[0]
	if overlay.texture != lit:
		overlay.texture = lit
		(overlay.material as ShaderMaterial).set_shader_parameter("shape_map", copy[1])
	var holder_size: Vector2 = holder.texture.get_size()
	var lit_size: Vector2 = lit.get_size()
	var fit: Vector2 = Vector2(holder_size.x / lit_size.x, holder_size.y / lit_size.y)
	overlay.scale = fit
	overlay.offset = Vector2(holder.offset.x / fit.x, holder.offset.y / fit.y)
	overlay.centered = holder.centered
	overlay.flip_h = holder.flip_h
	overlay.flip_v = holder.flip_v
	overlay.texture_filter = holder.texture_filter
	# The flash's own light on the pieces would wash the lit copy out to white.
	overlay.light_mask = 0
	overlay.self_modulate = holder.self_modulate

func _clear() -> void:
	if _pieces_node == null or !is_instance_valid(_pieces_node):
		return
	for child in _pieces_node.get_children():
		var overlay: Node = child.get_node_or_null(OVERLAY_NAME)
		if overlay != null:
			overlay.queue_free()

## From `square` to `light_square` in squares as the viewer sees the board:
## x to the right, y towards the viewer.
static func squares_to(square: Vector2, light_square: Vector2, view_flipped: bool) -> Vector2:
	var offset: Vector2 = (BoardConfig.get_cell_center_local(light_square) - BoardConfig.get_cell_center_local(square)) / float(BoardConfig.CELL_WIDTH)
	return -offset if view_flipped else offset

## How strong a light is `distance` squares away, at full energy.
static func reach(distance: float) -> float:
	if distance <= NEAR_DISTANCE:
		return 1.0
	return exp(-FALLOFF * (distance - NEAR_DISTANCE))

## Towards a light `toward_light` squares away (x right, y towards the viewer),
## as the shader takes it: x right, y down, z towards the viewer.
static func light_direction(toward_light: Vector2) -> Vector3:
	var flat: Vector2 = toward_light.normalized()
	var beyond: float = minf(flat.y, 0.0)
	var depth: float = flat.y if flat.y >= 0.0 else flat.y * BEYOND_DEPTH
	return Vector3(flat.x, -LIGHT_RISE + BEYOND_RISE * beyond, depth + SIDE_LEAN * (1.0 - absf(flat.y))).normalized()

## How far up the figure on `square` the pieces standing between it and a light
## on `light_square` shade it, as a share of its picture's height; 0 for none.
## Of several, the highest shadow.
func _shadow_height(square: Vector2, light_square: Vector2) -> float:
	var height: float = 0.0
	for other: Sprite2D in _standing:
		var cover: float = in_the_way(square, light_square, other.get_meta("board_pos"))
		if cover > 0.0:
			var span: Vector2 = figure_span(other.texture)
			height = maxf(height, cover * SHADOW_REACH * (span.y - span.x))
	return height

## How much a piece on `other` stands in the way of a light on `light_square`
## shining at `square`: 1 right on the line between them, less the farther
## beside it, nothing past SHADOW_ASIDE_NONE, nor anywhere but between them.
static func in_the_way(square: Vector2, light_square: Vector2, other: Vector2) -> float:
	if other == square or other == light_square:
		return 0.0
	var line: Vector2 = squares_to(square, light_square, false)
	var length_squared: float = line.length_squared()
	if length_squared <= 0.0:
		return 0.0
	var to_other: Vector2 = squares_to(square, other, false)
	var along: float = to_other.dot(line) / length_squared
	if along <= 0.0 or along >= 1.0:
		return 0.0
	var aside: float = (to_other - line * along).length()
	return 1.0 - smoothstep(SHADOW_ASIDE_FULL, SHADOW_ASIDE_NONE, aside)

## Where the figure in `texture` begins and ends, top and bottom as shares of
## the picture's height: the pictures are all fitted to one height, but some
## leave more room above the figure than others. The whole picture if it cannot
## be read.
func figure_span(texture: Texture2D) -> Vector2:
	if texture == null:
		return Vector2(0.0, 1.0)
	if _spans.has(texture):
		return _spans[texture]
	var span := Vector2(0.0, 1.0)
	var image: Image = texture.get_image()
	if image != null and !image.is_empty():
		if image.is_compressed():
			image.decompress()
		if !image.is_compressed() and image.get_height() > 0:
			image.clear_mipmaps()
			image.convert(Image.FORMAT_RGBA8)
			var columns: int = maxi(1, roundi(float(image.get_width()) * SPAN_ROWS / image.get_height()))
			image.resize(columns, SPAN_ROWS, Image.INTERPOLATE_BILINEAR)
			var top: int = -1
			var bottom: int = -1
			for y in SPAN_ROWS:
				for x in columns:
					if image.get_pixel(x, y).a >= SPAN_ALPHA:
						if top < 0:
							top = y
						bottom = y
						break
			if top >= 0:
				span = Vector2(float(top) / SPAN_ROWS, float(bottom + 1) / SPAN_ROWS)
	_spans[texture] = span
	return span

## [lit copy, shape map] for a back view picture, or [] if it has none (front
## views, drawings, stamps whose art has no lit copy yet).
func lit_copy(texture: Texture2D) -> Array:
	if texture == null or texture.resource_path.is_empty():
		return []
	var path: String = texture.resource_path
	if _copies.has(path):
		return _copies[path]
	var copy: Array = []
	var stem: String = path.get_basename()
	if stem.ends_with("_back"):
		var lit_path: String = stem + "_lit." + path.get_extension()
		var shape_path: String = stem + "_" + path.get_extension() + "_shape.png"
		if ResourceLoader.exists(lit_path) and ResourceLoader.exists(shape_path):
			var lit: Texture2D = load(lit_path) as Texture2D
			var shape: Texture2D = load(shape_path) as Texture2D
			if lit != null and shape != null:
				copy = [lit, shape]
	_copies[path] = copy
	return copy
