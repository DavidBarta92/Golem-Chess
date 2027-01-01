extends Control

## The torn-off top of the picture where it curls up: at rest a small corner in
## the top left of the screen, and while the picture tears the same curl running
## along with the tear (MatchLogStrip). What shows of it is the back of the
## paper, blank, bent over its fold: the light catches it just past the fold and
## fades towards the free edge, which throws a shadow on the picture.

const TornPaperStrip = preload("res://Scripts/TopBar/TornPaperStrip.gd")
const TopBarStyle = preload("res://Scripts/TopBar/TopBarStyle.gd")

## How far back along the tear the fold runs.
const FOLD_LENGTH: float = 62.0
const FOLD_STEPS: int = 24
const ACROSS_STEPS: int = 10
## Where along the fold, from the tear's tip, the free corner stands out most.
const CORNER_AT: float = 0.7
## Off the fold, down and to the right.
const LEAN: Vector2 = Vector2(0.5, 0.866)
const PAPER: Color = Color(0.957, 0.937, 0.89)
const SHADE: Color = Color(0.5, 0.42, 0.33)
const SHADOW_DEPTH: float = 9.0
const SHADOW_FALL: Vector2 = Vector2(2.0, 3.0)

## The strip whose tear it follows.
var strip
## How far the free corner stands off the fold.
var reach: float = 24.0:
	set(value):
		reach = value
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if !strip.is_tearing():
		return
	var fold: PackedVector2Array = _fold()
	if fold.size() < 2:
		return
	var rim: PackedVector2Array = PackedVector2Array()
	for index in range(fold.size()):
		var along: float = float(index) / float(fold.size() - 1)
		rim.append(fold[index] + LEAN * reach * _width_at(along))
	_draw_shadow(rim)
	_draw_paper(fold, rim)

## From the tear's tip back to where the paper lies flat again.
func _fold() -> PackedVector2Array:
	var points := PackedVector2Array()
	var front: float = strip.get_front()
	points.append(Vector2(front + 2.5, TopBarStyle.TEAR_TIP_HEIGHT - 12.0))
	var length: float = minf(FOLD_LENGTH, front)
	for index in range(FOLD_STEPS + 1):
		var x: float = front - length * float(index) / float(FOLD_STEPS)
		var y: float = strip.shown_edge_y(x)
		if !is_nan(y):
			points.append(Vector2(x, y))
	return points

func _width_at(along: float) -> float:
	var share: float = along / CORNER_AT if along < CORNER_AT else (1.0 - along) / (1.0 - CORNER_AT)
	return pow(clampf(share, 0.0, 1.0), 0.8)

func _draw_shadow(rim: PackedVector2Array) -> void:
	var near := PackedVector2Array()
	var far := PackedVector2Array()
	for point in rim:
		near.append(point)
		far.append(point + SHADOW_FALL + LEAN * SHADOW_DEPTH)
	var dark := Color(TopBarStyle.TORN_SHADOW, 0.38)
	TornPaperStrip.add_strip(get_canvas_item(), near, far, dark, Color(dark, 0.0), 1.0)

func _draw_paper(fold: PackedVector2Array, rim: PackedVector2Array) -> void:
	var row: PackedVector2Array = fold
	for step in range(1, ACROSS_STEPS + 1):
		var across: float = float(step) / float(ACROSS_STEPS)
		var next := PackedVector2Array()
		for index in range(fold.size()):
			next.append(fold[index].lerp(rim[index], across))
		TornPaperStrip.add_strip(get_canvas_item(), row, next, _shade(float(step - 1) / float(ACROSS_STEPS)), _shade(across), 1.0)
		row = next
	draw_polyline(rim, Color(TopBarStyle.TORN_PEEL_LINE, 0.55), 0.8, true)
	draw_polyline(fold, Color(TopBarStyle.TORN_PEEL_LINE, 0.3), 0.7, true)

static func _shade(across: float) -> Color:
	var dark: float = lerpf(0.22, 0.0, smoothstep(0.0, 0.3, across)) if across < 0.3 else lerpf(0.0, 0.34, smoothstep(0.3, 1.0, across))
	return PAPER.lerp(SHADE, dark)

