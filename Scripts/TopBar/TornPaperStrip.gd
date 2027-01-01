@tool
extends ColorRect

## The top bar's paper: a strip torn off a sheet. Its top runs off the top of
## the screen; its bottom edge is torn - long slow wander, mid-sized jags and
## a fine fibrous roughness - with a lighter band of lifted fibres along it, a
## few faint stray fibres sticking out, and a soft shadow beneath, since the
## strip lies on the scene. Here and there the paper has split in two as it
## tore: the top layer gave way higher up, and a wider, whiter band of the
## sheet's core shows below the top layer's own ragged edge (the "peel"
## stretches). The colour is the bar's paper gradient
## (Shaders/top_bar_gradient.gdshader, the node's material); the ColorRect's
## own rectangle is not drawn (its colour is clear), only the torn shape.
##
## The edge is the same on every run (fixed noise seeds, sampled by x), so it
## does not shift when the window is resized.
##
## As a scrap (scrap_left >= 0) only the part right of scrap_left is there, its
## left side torn too: the corner piece the match's result shows the counters
## on (GlobalTopBar.show_match_reward). Its bottom edge is the bar's own, so it
## looks like a piece of the same strip.
##
## tear_in() tears it on: a front runs across (left to right, or right to left
## for the scrap), the strip thins to a tongue just behind it, and what has
## just torn off sits a little high and settles. hold() keeps it out of sight
## until then.
##
## Lying behind (lies_behind) it is the other way round: what is below the edge
## is the sheet on top, torn away to show this one. The light fibres are that
## sheet's, and its shadow falls on the paper (MatchLogStrip).
##
## Sizes are in the base 1280x720 units, like the rest of the bar
## (TopBarStyle). The node keeps its 60-unit rect, which the main menu reads as
## the bar's height.

signal torn_in

const TopBarStyle = preload("res://Scripts/TopBar/TopBarStyle.gd")

## Points along an edge, in units.
const STEP: float = 2.0
## sample_xs() keeps its points as 32-bit floats, which can put the first or
## last one this far past the tear's front or the paper's left end. A point
## that close still counts as on the paper, or its edge would come out NAN.
const SAMPLE_ROUNDING: float = 0.01

## Where the scrap begins, in units from the left; below 0, the whole strip.
var scrap_left: float = -1.0:
	set(value):
		scrap_left = value
		_redraw_all()

var lies_behind: bool = false

var _noise_wander := FastNoiseLite.new()
var _noise_jag := FastNoiseLite.new()
var _noise_fibre := FastNoiseLite.new()
var _noise_band := FastNoiseLite.new()
var _noise_peel := FastNoiseLite.new()
var _noise_peel_edge := FastNoiseLite.new()
var _noise_side := FastNoiseLite.new()
var _detail: _EdgeDetail
## Where the tear has got to, in units from the left; INF: torn all along.
var _front: float = INF:
	set(value):
		_front = value
		_redraw_all()
## 1: tearing left to right; -1: right to left.
var _direction: int = 1
## Out of sight until the tear starts.
var _held: bool = false
var _tear_tween: Tween
## See get_edge_row(); empty until it is asked for.
var _edge_row := PackedVector2Array()
## The corners of the triangles in the longest strip drawn so far.
static var _strip_corners := PackedInt32Array()

func _init() -> void:
	_set_up_noise(_noise_wander, 0, FastNoiseLite.TYPE_SIMPLEX, 1, TopBarStyle.TORN_WANDER_LENGTH)
	_set_up_noise(_noise_jag, 1, FastNoiseLite.TYPE_SIMPLEX, 3, TopBarStyle.TORN_JAG_LENGTH)
	# Value noise: flat runs and sudden steps, as fibres give way.
	_set_up_noise(_noise_fibre, 2, FastNoiseLite.TYPE_VALUE, 1, TopBarStyle.TORN_FIBRE_LENGTH)
	_set_up_noise(_noise_band, 3, FastNoiseLite.TYPE_SIMPLEX, 2, 11.0)
	_set_up_noise(_noise_peel, 4, FastNoiseLite.TYPE_SIMPLEX, 1, TopBarStyle.TORN_PEEL_LENGTH)
	_set_up_noise(_noise_peel_edge, 5, FastNoiseLite.TYPE_SIMPLEX, 3, TopBarStyle.TORN_PEEL_EDGE_LENGTH)
	_set_up_noise(_noise_side, 6, FastNoiseLite.TYPE_SIMPLEX, 3, TopBarStyle.TORN_JAG_LENGTH)

func _set_up_noise(noise: FastNoiseLite, seed_offset: int, type: FastNoiseLite.NoiseType, octaves: int, length: float) -> void:
	noise.seed = TopBarStyle.TORN_SEED + seed_offset
	noise.noise_type = type
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	noise.fractal_octaves = maxi(1, octaves)
	noise.frequency = 1.0 / length

func _ready() -> void:
	color = Color(1.0, 1.0, 1.0, 0.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail = _EdgeDetail.new()
	_detail.strip = self
	add_child(_detail, false, Node.INTERNAL_MODE_FRONT)
	resized.connect(_on_resized)
	_on_resized()

func _on_resized() -> void:
	if _detail != null:
		_detail.size = size
		_detail.rebuild_fibres()
	_redraw_all()

func _redraw_all() -> void:
	_edge_row.clear()
	queue_redraw()
	if _detail != null:
		_detail.queue_redraw()

## Out of sight until tear_in().
func hold() -> void:
	if _tear_tween != null and _tear_tween.is_valid():
		_tear_tween.kill()
	_held = true
	_redraw_all()

## Tears the strip on - left to right, or right to left (direction -1, the
## scrap) - and emits torn_in when it is done.
func tear_in(seconds: float = TopBarStyle.TEAR_SECONDS, direction: int = 1) -> void:
	if _tear_tween != null and _tear_tween.is_valid():
		_tear_tween.kill()
	_held = false
	_direction = -1 if direction < 0 else 1
	var start_x: float = paper_left()
	var end_x: float = maxf(size.x, 1.0)
	var overshoot: float = TopBarStyle.TEAR_TAPER + TopBarStyle.TEAR_SETTLE
	var from: float = start_x - TopBarStyle.TEAR_TAPER if _direction > 0 else end_x + TopBarStyle.TEAR_TAPER
	var to: float = end_x + overshoot if _direction > 0 else start_x - overshoot
	_front = from
	_tear_tween = create_tween()
	_tear_tween.tween_property(self, "_front", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tear_tween.tween_callback(func() -> void:
		_front = INF
		torn_in.emit())
	_sound_the_tear(_tear_tween, seconds)

static func _sound_the_tear(tween: Tween, seconds: float) -> void:
	for index in range(TopBarStyle.TEAR_SOUNDS):
		var at: float = seconds * float(index) / float(TopBarStyle.TEAR_SOUNDS)
		tween.parallel().tween_callback(func() -> void:
			SFXManager.play_pitched("pack_tear", randf_range(0.95, 1.2), TopBarStyle.TEAR_VOLUME_DB)).set_delay(at)

## Held, or still tearing on: torn_in is yet to come.
func is_arriving() -> bool:
	return _held or (_tear_tween != null and _tear_tween.is_valid() and _tear_tween.is_running())

func is_scrap() -> bool:
	return scrap_left >= 0.0

## Where the body of the paper begins: 0, or just right of a scrap's torn side.
func paper_left() -> float:
	return scrap_left + TopBarStyle.SCRAP_SIDE_DEPTH if is_scrap() else 0.0

## The torn edge at rest: the y of the bottom at x, in units.
func rest_edge_y(x: float) -> float:
	return TopBarStyle.BAR_HEIGHT + TopBarStyle.TORN_EDGE_OFFSET \
		+ _noise_wander.get_noise_1d(x) * TopBarStyle.TORN_WANDER_DEPTH \
		+ _noise_jag.get_noise_1d(x) * TopBarStyle.TORN_JAG_DEPTH \
		+ _noise_fibre.get_noise_1d(x) * TopBarStyle.TORN_FIBRE_DEPTH

## A scrap's torn left side: its x at height y, slanting right going down.
func side_x(y: float) -> float:
	var down: float = clampf((y + TopBarStyle.RIBBON_OVERHANG) / (TopBarStyle.BAR_HEIGHT + TopBarStyle.RIBBON_OVERHANG), 0.0, 1.0)
	return scrap_left + TopBarStyle.SCRAP_SIDE_SLANT * down + _noise_side.get_noise_1d(y) * TopBarStyle.SCRAP_SIDE_WANDER

## How much the paper has split in two at x: 0 a plain tear, 1 a full peel.
func peel(x: float) -> float:
	return smoothstep(TopBarStyle.TORN_PEEL_START, TopBarStyle.TORN_PEEL_FULL, _noise_peel.get_noise_1d(x))

## How wide the light band along the edge is at x: the lifted fibres, or where
## the paper has split, the core showing below the top layer's edge.
func band_width(x: float) -> float:
	var thin: float = lerpf(TopBarStyle.TORN_BAND_MIN, TopBarStyle.TORN_BAND_MAX, _noise_band.get_noise_1d(x) * 0.5 + 0.5)
	var peeled: float = TopBarStyle.TORN_PEEL_WIDTH * (0.75 + 0.25 * _noise_band.get_noise_1d(x * 0.37 + 91.0)) \
		+ _noise_peel_edge.get_noise_1d(x) * TopBarStyle.TORN_PEEL_RAGGED
	return lerpf(thin, maxf(thin, peeled), peel(x))

## The edge as it shows now, mid-tear included; NAN where the paper is not
## there (yet).
func shown_edge_y(x: float) -> float:
	if _held or x < paper_left() - SAMPLE_ROUNDING:
		return NAN
	var edge: float = rest_edge_y(x)
	if is_inf(_front):
		return edge
	var behind: float = _front - x if _direction > 0 else x - _front
	if behind < -SAMPLE_ROUNDING:
		return NAN
	behind = maxf(behind, 0.0)
	# Just torn off: a little high, settling as the tear moves on.
	edge -= TopBarStyle.TEAR_RISE * (1.0 - smoothstep(0.0, TopBarStyle.TEAR_SETTLE, behind))
	# Right behind the front the strip narrows to a tongue.
	if behind < TopBarStyle.TEAR_TAPER:
		var into_tip: float = 1.0 - behind / TopBarStyle.TEAR_TAPER
		edge = lerpf(edge, TopBarStyle.TEAR_TIP_HEIGHT, into_tip * into_tip)
	return edge

## The x positions to draw the bottom at.
func sample_xs() -> PackedFloat32Array:
	var xs := PackedFloat32Array()
	if _held:
		return xs
	var start_x: float = paper_left()
	var end_x: float = size.x
	if !is_inf(_front):
		if _direction > 0:
			end_x = minf(end_x, _front)
		else:
			start_x = maxf(start_x, _front)
	if end_x <= start_x:
		return xs
	var x: float = start_x
	while x < end_x:
		xs.append(x)
		x += STEP
	xs.append(end_x)
	return xs

## The bottom as it shows now, point by point. Worked out once for all that is
## drawn along it: the whole strip is drawn again every frame while it tears.
func get_edge_row() -> PackedVector2Array:
	if _edge_row.is_empty():
		for x in sample_xs():
			_edge_row.append(Vector2(x, shown_edge_y(x)))
	return _edge_row

## The y positions down a scrap's torn side, once the tear has passed it.
func side_ys() -> PackedFloat32Array:
	var ys := PackedFloat32Array()
	if _held or !is_scrap() or (!is_inf(_front) and _front > paper_left()):
		return ys
	var bottom: float = shown_edge_y(paper_left())
	if is_nan(bottom):
		return ys
	var y: float = -TopBarStyle.RIBBON_OVERHANG
	while y < bottom:
		ys.append(y)
		y += STEP
	ys.append(bottom)
	return ys

func _draw() -> void:
	var width: float = maxf(size.x, 1.0)
	var solid := Color.WHITE
	var clear := Color(1.0, 1.0, 1.0, 0.0)
	var lower: PackedVector2Array = get_edge_row()
	if lower.size() >= 2:
		var top: float = -TopBarStyle.RIBBON_OVERHANG
		var upper := PackedVector2Array()
		var fringe := PackedVector2Array()
		for point in lower:
			upper.append(Vector2(point.x, top))
			fringe.append(Vector2(point.x, point.y + TopBarStyle.TORN_SOFT_EDGE))
		# The paper, and a one-unit soft fringe so the torn edge does not stair-step.
		add_strip(get_canvas_item(), upper, lower, solid, solid, width)
		add_strip(get_canvas_item(), lower, fringe, solid, clear, width)
	var ys: PackedFloat32Array = side_ys()
	if ys.size() >= 2:
		var side := PackedVector2Array()
		var inner := PackedVector2Array()
		var side_fringe := PackedVector2Array()
		for y in ys:
			var x: float = side_x(y)
			side.append(Vector2(x, y))
			inner.append(Vector2(paper_left(), y))
			side_fringe.append(Vector2(x - TopBarStyle.TORN_SOFT_EDGE, y))
		add_strip(get_canvas_item(), side, inner, solid, solid, width)
		add_strip(get_canvas_item(), side, side_fringe, solid, clear, width)

## Two rows of points as a triangle strip, one colour per row.
static func add_strip(canvas_item: RID, row_a: PackedVector2Array, row_b: PackedVector2Array, color_a: Color, color_b: Color, width: float) -> void:
	var colors_a := PackedColorArray()
	var colors_b := PackedColorArray()
	colors_a.resize(row_a.size())
	colors_a.fill(color_a)
	colors_b.resize(row_b.size())
	colors_b.fill(color_b)
	add_strip_colors(canvas_item, row_a, row_b, colors_a, colors_b, width)

## Two rows of points as a triangle strip, a colour per point; u runs across
## the bar for a shader that reads it.
static func add_strip_colors(canvas_item: RID, row_a: PackedVector2Array, row_b: PackedVector2Array, colors_a: PackedColorArray, colors_b: PackedColorArray, width: float) -> void:
	var count: int = mini(row_a.size(), row_b.size())
	if count < 2:
		return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	points.resize(count * 2)
	colors.resize(count * 2)
	uvs.resize(count * 2)
	for index in range(count):
		points[index * 2] = row_a[index]
		points[index * 2 + 1] = row_b[index]
		colors[index * 2] = colors_a[index]
		colors[index * 2 + 1] = colors_b[index]
		var u: float = row_a[index].x / width
		uvs[index * 2] = Vector2(u, 0.0)
		uvs[index * 2 + 1] = Vector2(u, 1.0)
	for index in range(_strip_corners.size() / 6, count - 1):
		var a: int = index * 2
		_strip_corners.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	RenderingServer.canvas_item_add_triangle_array(canvas_item, _strip_corners.slice(0, (count - 1) * 6), points, colors, uvs)


## What goes along the edges on top of the paper: the shadow, the light band
## (lifted fibres, or the split paper's core with the top layer's edge drawn
## over it) and the stray fibres. Its own canvas item, without the paper's
## shader, so it can be lighter than the paper.
class _EdgeDetail:
	extends Control

	const TopBarStyle = preload("res://Scripts/TopBar/TopBarStyle.gd")

	var strip
	## Stray fibres: [x, length, angle, alpha] each.
	var _fibres: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func rebuild_fibres() -> void:
		_fibres.clear()
		if strip == null:
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = TopBarStyle.TORN_SEED + 7
		var x: float = rng.randf_range(0.0, TopBarStyle.TORN_FIBRE_SPACING)
		while x < size.x:
			# More of them where the paper has split: the core's edge is the fuzzy one.
			var spacing: float = TopBarStyle.TORN_FIBRE_SPACING * lerpf(1.0, 0.4, strip.peel(x))
			var slant: float = rng.randf_range(0.3, 1.15) * (1.0 if rng.randf() < 0.5 else -1.0)
			_fibres.append([x, rng.randf_range(TopBarStyle.TORN_FIBRE_MIN, TopBarStyle.TORN_FIBRE_MAX), slant, rng.randf_range(TopBarStyle.TORN_FIBRE_ALPHA_MIN, TopBarStyle.TORN_FIBRE_ALPHA_MAX)])
			x += rng.randf_range(0.4, 1.6) * spacing

	func _draw() -> void:
		if strip == null:
			return
		var width: float = maxf(size.x, 1.0)
		var item: RID = get_canvas_item()
		var shadow: Color = TopBarStyle.TORN_SHADOW
		# Which way is off the sheet that lies on top.
		var out: float = -1.0 if strip.lies_behind else 1.0
		var edge_row: PackedVector2Array = strip.get_edge_row()
		if edge_row.size() >= 2:
			var shadow_row := PackedVector2Array()
			var band_row := PackedVector2Array()
			var band_colors := PackedColorArray()
			var edge_colors := PackedColorArray()
			var layer_colors := PackedColorArray()
			for point in edge_row:
				var peel: float = strip.peel(point.x)
				shadow_row.append(Vector2(point.x, point.y + out * TopBarStyle.TORN_SHADOW_DEPTH))
				band_row.append(Vector2(point.x, point.y - out * strip.band_width(point.x)))
				# A plain tear's band fades in from nothing; the split's core is
				# solid up to the top layer's edge.
				var light: Color = TopBarStyle.TORN_BAND.lerp(TopBarStyle.TORN_PEEL_CORE, peel)
				band_colors.append(Color(light, lerpf(0.0, TopBarStyle.TORN_PEEL_CORE.a, peel)))
				edge_colors.append(Color(light, lerpf(TopBarStyle.TORN_BAND.a, TopBarStyle.TORN_PEEL_CORE.a, peel)))
				layer_colors.append(Color(TopBarStyle.TORN_PEEL_LINE, TopBarStyle.TORN_PEEL_LINE.a * peel))
			strip.add_strip(item, edge_row, shadow_row, shadow, Color(shadow, 0.0), width)
			strip.add_strip_colors(item, band_row, edge_row, band_colors, edge_colors, width)
			# The top layer's own torn edge, where the paper split.
			draw_polyline_colors(band_row, layer_colors, TopBarStyle.TORN_PEEL_LINE_WIDTH, true)
			for entry in _fibres:
				var fibre_x: float = entry[0]
				var fibre_edge: float = strip.shown_edge_y(fibre_x)
				if is_nan(fibre_edge):
					continue
				var start := Vector2(fibre_x, fibre_edge - out * 0.4)
				var direction := Vector2(sin(entry[2]), out * cos(entry[2]))
				draw_line(start, start + direction * float(entry[1]), Color(TopBarStyle.TORN_BAND, float(entry[3])), TopBarStyle.TORN_FIBRE_WIDTH, true)

		# A scrap's torn left side: its band, and a faint shadow to the left.
		var ys: PackedFloat32Array = strip.side_ys()
		if ys.size() >= 2:
			var side := PackedVector2Array()
			var side_band := PackedVector2Array()
			var side_shadow := PackedVector2Array()
			for y in ys:
				var x: float = strip.side_x(y)
				side.append(Vector2(x, y))
				side_band.append(Vector2(x + strip.band_width(y + 400.0) * 0.8, y))
				side_shadow.append(Vector2(x - TopBarStyle.SCRAP_SIDE_SHADOW, y))
			strip.add_strip(item, side_shadow, side, Color(shadow, 0.0), Color(shadow, shadow.a * 0.6), width)
			strip.add_strip(item, side_band, side, Color(TopBarStyle.TORN_BAND, 0.0), TopBarStyle.TORN_BAND, width)
