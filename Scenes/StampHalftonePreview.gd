@tool
extends Node2D

# Standalone live preview for the stamps' halftone screen
# (Shaders/stamp_halftone.gdshaderinc). Open this scene in the editor and real
# stamps print right here, at the sizes the game shows them at -- no need to
# press Play.
#
# To tune it, pick Shaders/ink_blot_settings.tres in the FileSystem dock so the
# Inspector shows its "Stamp halftone" group, and drag. The InkBlot autoload is
# a tool script, so every slider lands here as you move it, and there is
# nothing to copy back afterwards: that resource is what the game loads.
#
# Judge it at 100% editor zoom. The 2D view's zoom scales these stamps like any
# other node, so at any other zoom the screen's dots are not the size the
# player will see -- which is the whole thing being judged. Press 1 in the 2D
# view, or View > Reset Zoom, before deciding.

const STAMP_VISUAL := preload("res://Scenes/StampVisual.tscn")
const SETTINGS := preload("res://Shaders/ink_blot_settings.tres")

## Stamps to print. Left empty, four from different sets, so that four of the
## square colours are on screen at once.
const DEFAULT_STAMPS: PackedStringArray = [
	"res://Stamps/Animals/bear.tres",
	"res://Stamps/Flora/cherry_tree.tres",
	"res://Stamps/Structures/fortress.tres",
	"res://Stamps/Celestials/sun.tres",
]

## The scale of each row and what the game uses it for. Keep these in step with
## the constants they name if those move.
const ROWS: Array = [
	[2.0, "close-up (magnifier, pack reveal)"],
	[1.0, "full size"],
	[0.648, "in hand (MatchBoard.STAMP_HAND_SCALE)"],
	[0.38, "codex row (CODEX_PREVIEW_STAMP_SCALE)"],
]

const LABEL_HEIGHT: float = 22.0
const ROW_GAP: float = 16.0
const STAMP_GAP: float = 6.0
const MARGIN: float = 10.0

@export var stamps: Array[Stamp] = []:
	set(value):
		stamps = value
		_rebuild()
## How many stamps a row shows. The close-up row halves this, since those are
## four times the area.
@export_range(1, 6, 1) var stamps_per_row: int = 4:
	set(value):
		stamps_per_row = value
		_rebuild()
## The paper the stamps sit on, so the screen is judged against the colour it
## will actually be seen against rather than against the editor's grid.
@export var background_color: Color = Color(0.878, 0.859, 0.792):
	set(value):
		background_color = value
		queue_redraw()

var _size: Vector2 = Vector2.ZERO

func _ready() -> void:
	if !SETTINGS.changed.is_connected(_on_settings_changed):
		SETTINGS.changed.connect(_on_settings_changed)
	_rebuild()

func _exit_tree() -> void:
	if SETTINGS.changed.is_connected(_on_settings_changed):
		SETTINGS.changed.disconnect(_on_settings_changed)

func _on_settings_changed() -> void:
	# The uniforms are global, so the stamps repaint themselves; this is only
	# for the numbers drawn beside them.
	queue_redraw()

func _rebuild() -> void:
	if !is_node_ready():
		return
	for child: Node in get_children():
		child.queue_free()
	var picks: Array[Stamp] = _picked_stamps()
	if picks.is_empty():
		_size = Vector2(320.0, 80.0)
		queue_redraw()
		return
	var y: float = MARGIN
	var widest: float = 0.0
	for row: Array in ROWS:
		var row_scale: float = float(row[0])
		var count: int = stamps_per_row if row_scale <= 1.0 else maxi(1, stamps_per_row / 2)
		y += LABEL_HEIGHT
		var x: float = MARGIN
		for i: int in mini(count, picks.size()):
			var visual: Control = STAMP_VISUAL.instantiate()
			# No owner, so these never get written into the scene file.
			add_child(visual)
			visual.scale = Vector2(row_scale, row_scale)
			# A stamp turns and lifts about its middle, so that is where its
			# pivot is; a scaled one has to be pushed back by what the pivot
			# takes off its corner.
			visual.position = Vector2(x, y) + visual.pivot_offset * (row_scale - 1.0)
			visual.set_stamp(picks[i])
			x += StampVisual.STAMP_SIZE.x * row_scale + STAMP_GAP
		widest = maxf(widest, x)
		y += StampVisual.STAMP_SIZE.y * row_scale + ROW_GAP
	_size = Vector2(widest - STAMP_GAP + MARGIN, y - ROW_GAP + MARGIN)
	queue_redraw()

func _picked_stamps() -> Array[Stamp]:
	var picks: Array[Stamp] = []
	for stamp: Stamp in stamps:
		if stamp != null:
			picks.append(stamp)
	if !picks.is_empty():
		return picks
	for path: String in DEFAULT_STAMPS:
		if ResourceLoader.exists(path):
			var stamp := load(path) as Stamp
			if stamp != null:
				picks.append(stamp)
	return picks

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, _size), background_color)
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 13
	var ink := Color(0.16, 0.13, 0.11)
	var y: float = MARGIN
	for row: Array in ROWS:
		var row_scale: float = float(row[0])
		draw_string(font, Vector2(MARGIN, y + font_size), "%s  -  x%s" % [row[1], String.num(row_scale, 3)], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ink)
		y += LABEL_HEIGHT + StampVisual.STAMP_SIZE.y * row_scale + ROW_GAP
	var lines: PackedStringArray = [
		"Shaders/ink_blot_settings.tres  >  Stamp halftone",
		"amount %.2f   pitch %.1f   angle %.0f   black %.2f" % [SETTINGS.halftone_amount, SETTINGS.halftone_pitch, SETTINGS.halftone_angle, SETTINGS.halftone_black_generation],
		"finest on screen %.1f px   misregister %.2f   ink %.2f" % [SETTINGS.halftone_min_screen_cell, SETTINGS.halftone_misregister, SETTINGS.halftone_ink_strength],
		"a row below full size prints at the floor, not the pitch",
		"judge at 100% editor zoom",
	]
	var line_step: float = float(font_size) + 6.0
	var panel := Rect2(Vector2(_size.x + MARGIN, MARGIN), Vector2(320.0, line_step * float(lines.size()) + MARGIN))
	draw_rect(panel, background_color)
	var text_y: float = panel.position.y + MARGIN * 0.5 + float(font_size)
	for line: String in lines:
		draw_string(font, Vector2(panel.position.x + MARGIN, text_y), line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ink)
		text_y += line_step
