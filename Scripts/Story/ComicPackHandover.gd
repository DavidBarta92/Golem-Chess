@tool
extends ComicPanelView
class_name ComicPackHandover

## A beat on a comic page in which someone hands the player a pack, and the
## player opens it there and then. Nothing is drawn for it: the pack is the
## real one, laid over the drawing of it, and the opening is the collection's
## own (PackOpeningOverlay.present_handed_pack, Docs/PackOpening/PACK_OPENING.md).
##
## In order:
##   1. the player is given the pack - once per save, guarded by `gift_id`
##   2. it fades in over the drawing of it (`appear_seconds`)
##   3. it turns upright and settles in the middle, where a single pack stands
##      in the collection (`travel_seconds`). Meanwhile the panels in
##      `fade_away` and the line on the page go, the lamp goes out and the dark
##      comes up behind it
##   4. the player opens it as in the collection
##   5. once its stamps have gone, the overlay fades and this panel counts as
##      revealed. An `auto_advance_after_seconds` of 0 ends the page there
##
## Keep `locks_input` on, so that no click reaches the page meanwhile, and
## `keeps_previous_line` on, so that the last line stays up until the pack has
## appeared. The pack's pose is in the page's 1280x720 design space, like a text
## box; the editor outlines it over the page.

const COLLECTION_THEME = preload("res://ui/themes/collection_theme.tres")
const EDITOR_OUTLINE_COLOR: Color = Color(0.85, 0.3, 0.2, 0.9)

@export_group("Pack")
@export var pack_id: String = "citadel_guard"
## Pays the pack out once per save (StoryProgressStore's granted reward ids).
## A save that has it already opens the one it was given, if it still has it.
@export var gift_id: String = ""
## Where the face of the drawn pack is: its middle and its height, in design units.
@export var start_centre: Vector2 = Vector2(640.0, 360.0):
	set(value):
		start_centre = value
		queue_redraw()
@export var start_face_height: float = 160.0:
	set(value):
		start_face_height = value
		queue_redraw()
## How it is turned in the drawing, in degrees, clockwise.
@export var start_rotation_degrees: float = 0.0:
	set(value):
		start_rotation_degrees = value
		queue_redraw()
## How it leans out of the paper in the drawing, in degrees: pitch, yaw, roll.
@export var start_tilt_degrees: Vector3 = Vector3.ZERO
## The drawn pack's height against its width, next to the real pack's: above 1
## stretches the pack's picture along its own length, below 1 squashes it, for
## a drawing of other proportions. It eases back to 1 as the pack settles.
@export_range(0.5, 1.5, 0.01) var start_squash: float = 1.0:
	set(value):
		start_squash = value
		queue_redraw()
@export_range(0.0, 3.0, 0.05) var appear_seconds: float = 0.5
@export_range(0.2, 8.0, 0.1) var travel_seconds: float = 2.6
## Played as the pack starts to appear, the same tune as a reward screen's.
@export var appear_sound: String = "reward_obtained"
## The panels that make way for it while it settles.
@export var fade_away: Array[NodePath] = []

var _overlay: PackOpeningOverlay

func reveal() -> void:
	if Engine.is_editor_hint() or is_revealing() or is_revealed():
		return
	_is_revealing = true
	reveal_started.emit()
	_hand_over()

## A pack on its way to being opened cannot be skipped to its end.
func finish_reveal_now() -> void:
	pass

func _hand_over() -> void:
	_give_pack()
	if PlayerProgressStore.get_unopened_pack_count(pack_id) <= 0:
		# Given on an earlier run and opened since: the page just moves on.
		push_warning("ComicPackHandover '%s': the player has no '%s' pack left to open." % [name, pack_id])
		_make_way(appear_seconds)
		await get_tree().create_timer(appear_seconds).timeout
		_on_reveal_complete()
		return

	var to_canvas: Transform2D = _get_design_to_canvas()
	# The overlay hangs its own layer under this panel and takes its theme.
	theme = COLLECTION_THEME
	_overlay = PackOpeningOverlay.new(self, null)
	_overlay.closed.connect(_on_overlay_closed, CONNECT_ONE_SHOT)
	_overlay.present_handed_pack(
		pack_id,
		to_canvas * start_centre,
		start_face_height * to_canvas.get_scale().y,
		deg_to_rad(start_rotation_degrees),
		start_tilt_degrees,
		start_squash,
		appear_seconds,
		travel_seconds
	)
	if !appear_sound.strip_edges().is_empty():
		SFXManager.play(appear_sound.strip_edges())
	await get_tree().create_timer(appear_seconds).timeout
	if is_instance_valid(self):
		_make_way(travel_seconds)

func _give_pack() -> void:
	var guard_id: String = gift_id.strip_edges()
	if guard_id.is_empty():
		push_error("ComicPackHandover '%s' has no gift_id; not handing out an unguarded pack." % name)
		return
	if StoryProgressStore.mark_reward_granted(guard_id):
		PlayerProgressStore.add_unopened_packs(1, pack_id)

## The drawings and the words go, and the lamp with its dust: what is left is
## the pack on the dark, as in the collection.
func _make_way(seconds: float) -> void:
	for path in fade_away:
		var panel := get_node_or_null(path) as ComicPanelView
		if panel == null or panel.is_hidden_by_other() or panel.is_fading_out():
			continue
		panel.fade_out_seconds = seconds
		panel.fade_out()
	var page := _find_page()
	if page != null:
		page.hide_dialogue()
	var lamp := _find_lamp()
	if lamp != null:
		create_tween().tween_property(lamp, "strength", 0.0, seconds).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

func _on_overlay_closed() -> void:
	_overlay = null
	_on_reveal_complete()

## Design units (the page's ArtFrame) to this canvas, where the overlay's layer
## places things too.
func _get_design_to_canvas() -> Transform2D:
	var page := _find_page()
	var frame: Control = page.get_node_or_null("ArtFrame") as Control if page != null else null
	return frame.get_global_transform() if frame != null else get_global_transform()

func _find_page() -> ComicPageView:
	var node: Node = get_parent()
	while node != null and !(node is ComicPageView):
		node = node.get_parent()
	return node as ComicPageView

func _find_lamp() -> ComicLamp:
	var node: Node = get_parent()
	while node != null and !(node is StoryComicPlayer):
		node = node.get_parent()
	return (node as StoryComicPlayer).lamp if node != null else null

## In the editor: the face of the pack where it starts, to line it up with the
## drawing. It is a flat outline, so the lean is not shown.
func _draw() -> void:
	if !Engine.is_editor_hint():
		return
	var to_local: Transform2D = get_global_transform().affine_inverse() * _get_design_to_canvas()
	var half := Vector2(start_face_height * Pack3DView.PACK_WIDTH / Pack3DView.PACK_HEIGHT, start_face_height * start_squash) * 0.5
	var turn: float = deg_to_rad(start_rotation_degrees)
	var corners: PackedVector2Array = []
	for corner in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y), Vector2(-half.x, -half.y)]:
		corners.append(to_local * (start_centre + (corner as Vector2).rotated(turn)))
	draw_polyline(corners, EDITOR_OUTLINE_COLOR, 2.0)
	draw_line(corners[0], corners[1], EDITOR_OUTLINE_COLOR, 4.0)
