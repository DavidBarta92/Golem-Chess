extends Node2D

## The codex open in the editor. It lies over the codex drawer
## (CollectionCodexDrawer) and under the editor (the panel's RightColumn): the
## editor's name and pages lie on its paper, and its line - the set's mark, the
## count, the win rate, delete, Done and Cancel - on its black fold.
##
## Opening, the codex rises out of its place in the list to the panel's top, a
## little bigger than in the list, while the list fades; then its fold drops to
## the drawer's front like a dropdown, stretching the paper, and the editor
## comes on, its stamps glued in one by one. A new codex comes up out of the
## drawer at the top. Closing runs the other way: the fold goes back up and
## the codex sinks into its place in the list; a deleted one slides off as a
## deleted row does.
##
## Only the picture moves here. The Collection switches the editor on or off
## (the `switch` callables) while the list and the editor are both out of
## sight; until a move is over, is_busy() is true.

const ListController = preload("res://Scenes/CollectionSavedDeckListController.gd")

## Rising out of the list (the list fades meanwhile), the fold dropping a
## little past the drawer's front and back, and the same back.
const RISE_SECONDS: float = 0.22
const DROP_SECONDS: float = 0.3
const DROP_OVERSHOOT: float = 8.0
const DROP_SETTLE_SECONDS: float = 0.1
const FOLD_UP_SECONDS: float = 0.24
const SINK_SECONDS: float = 0.24
## The editor coming on, or going, over the codex.
const FADE_SECONDS: float = 0.14
## Open, its top this far down the panel (below the top bar), this much bigger
## than in the list, and its fold this much taller, for Done and Cancel.
const OPEN_TOP: float = 74.0
const OPEN_SCALE: float = 1.04
const STRIP_GROW: float = 1.2
## The editor's name starts below the rings.
const NAME_BELOW_TOP: float = 24.0
## Where the editor's line on the fold ends, in the codex art's pixels.
const OPEN_LINE_ART_RIGHT: float = 532.0
## A new codex comes up from this far below, a little smaller, out of nothing.
const NEW_RISE_DISTANCE: float = 24.0
const NEW_START_SCALE: float = 0.96
## As a deleted row leaves.
const LEAVE_SLIDE_DISTANCE: float = 70.0
const LEAVE_SECONDS: float = 0.24
## Opening, it makes the board's page turn (codex_fold_1..5); folded back up
## (Done or Cancel), it riffles (flip_1..4) as the fold starts up.
const OPEN_SOUND: String = "codex_fold"
const CLOSE_SOUND: String = "flip"
## Risen out of the drawer it casts a soft shadow on it, under its paper (in
## the codex art's pixels: below the rings, the paper's sides), down and to the
## right; lying in the list it has none.
const SHADOW_ART_RECT: Rect2 = Rect2(6, 26, 534, 0)
const SHADOW_COLOR: Color = Color(UiPalette.INK, 0.3)
const SHADOW_SIZE: int = 12
const SHADOW_OFFSET: Vector2 = Vector2(3, 7)
const SHADOW_CORNER_RADIUS: int = 10

var _panel: Control
var _right_column: Control
var _drawer: Node2D
var _list_controller
## Faded while the codex rises: the header and the list.
var _list_parts: Array[Control] = []
## What the editor shows over the codex: its name, its pages, its line.
var _editor_parts: Array[Control] = []
var _list_scroll: ScrollContainer
var _list_scroll_reset: Callable = Callable()
## Glues the open codex's stamps in, once it has landed.
var _glue_callback: Callable = Callable()

var _face: Control
var _shadow: Panel
var _parts: Dictionary = {}
var _deck_data: Dictionary = {}
## 0 folded up as in the list, 1 dropped to the drawer's front.
var _unfold: float = 0.0
var _busy: bool = false
var _is_open: bool = false
var _tween: Tween

func _init() -> void:
	name = "OpenCodex"
	visible = false
	_shadow = Panel.new()
	_shadow.name = "Shadow"
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow_style := StyleBoxFlat.new()
	shadow_style.bg_color = Color(SHADOW_COLOR, 0.0)
	shadow_style.shadow_color = SHADOW_COLOR
	shadow_style.shadow_size = SHADOW_SIZE
	shadow_style.shadow_offset = SHADOW_OFFSET
	shadow_style.set_corner_radius_all(SHADOW_CORNER_RADIUS)
	_shadow.add_theme_stylebox_override(&"panel", shadow_style)
	add_child(_shadow)
	_set_shadow(0.0)

func bind(config: Dictionary) -> void:
	_panel = config.get("panel", _panel) as Control
	_right_column = config.get("right_column", _right_column) as Control
	_drawer = config.get("drawer", _drawer) as Node2D
	_list_controller = config.get("list_controller", _list_controller)
	_list_parts.assign(config.get("list_parts", _list_parts))
	_editor_parts.assign(config.get("editor_parts", _editor_parts))
	_list_scroll = config.get("list_scroll", _list_scroll) as ScrollContainer
	_list_scroll_reset = config.get("list_scroll_reset", _list_scroll_reset)
	_glue_callback = config.get("glue_callback", _glue_callback)

func is_busy() -> bool:
	return _busy

func is_open() -> bool:
	return _is_open

## In the panel's units: where the editor's name starts, below the rings.
func get_editor_top() -> float:
	return OPEN_TOP + NAME_BELOW_TOP

## In the panel's units: the open codex's black fold, down to the drawer's
## front.
func get_open_strip_rect() -> Rect2:
	var width: float = _get_codex_size().x * OPEN_SCALE
	var strip_height: float = _get_closed_strip_height() * STRIP_GROW * OPEN_SCALE
	var bottom: float = _get_front_top()
	return Rect2((_get_panel_width() - width) * 0.5, bottom - strip_height, width, strip_height)

## In the panel's units, left and right: the editor's line on the open fold.
## It starts where the codex's own line does in the list, so the set's mark
## and the count stay put as one gives way to the other, and runs a little
## further right, for Done and Cancel.
func get_open_line_span() -> Vector2:
	var face_left: float = (_get_panel_width() - _get_codex_size().x * OPEN_SCALE) * 0.5
	var units: float = _get_art_scale() * OPEN_SCALE
	return Vector2(face_left + ListController.CODEX_ART_FOOTER_RECT.position.x * units, face_left + OPEN_LINE_ART_RIGHT * units)

## Opens `deck_data` (empty: a new codex) out of `from_row` (null: out of the
## drawer at the top). `switch` turns the editor on.
func open(deck_data: Dictionary, from_row: Control, switch: Callable) -> void:
	if _busy:
		return
	_busy = true
	_kill_tween()
	SFXManager.play(OPEN_SOUND)
	_build(deck_data)
	_set_unfold(0.0)
	_set_shadow(0.0)
	_set_above_list(true)
	modulate.a = 1.0
	var row_content: Control = from_row.get("content") as Control if from_row != null else null
	if row_content != null:
		position = _to_panel(row_content.global_position)
		scale = Vector2.ONE
		from_row.call("hide_for_open")
	else:
		_place_at_drawer_top()
		modulate.a = 0.0
	visible = true
	_is_open = true

	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", _get_open_position(), RISE_SECONDS)
	_tween.tween_property(self, "scale", Vector2.ONE * OPEN_SCALE, RISE_SECONDS)
	_tween.tween_property(self, "modulate:a", 1.0, RISE_SECONDS * 0.6).set_trans(Tween.TRANS_SINE)
	_tween.tween_method(_set_shadow, 0.0, 1.0, RISE_SECONDS)
	for part in _list_parts:
		_tween.tween_property(part, "modulate:a", 0.0, RISE_SECONDS * 0.8).set_trans(Tween.TRANS_SINE)
	await _tween.finished
	if !is_inside_tree():
		return

	# The list is out of sight: the editor comes on, unseen until the fold is down.
	for part in _list_parts:
		part.modulate.a = 1.0
	for part in _editor_parts:
		part.modulate.a = 0.0
	if switch.is_valid():
		switch.call()
	_set_above_list(false)

	var past: float = 1.0 + DROP_OVERSHOOT / maxf(1.0, (_get_open_bottom() - _get_closed_bottom()) * OPEN_SCALE)
	_tween = create_tween()
	_tween.tween_method(_set_unfold, 0.0, past, DROP_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_unfold, past, 1.0, DROP_SETTLE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# The name and the three stamps on the paper give way to the editor's.
	var paper_fade := create_tween().set_parallel(true)
	for item in _get_paper_items():
		paper_fade.tween_property(item, "modulate:a", 0.0, FADE_SECONDS)
	await _tween.finished
	if !is_inside_tree():
		return

	# Down: the editor's line takes over the fold's, and the pages come on.
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_parts["footer"], "modulate:a", 0.0, FADE_SECONDS)
	for part in _editor_parts:
		_tween.tween_property(part, "modulate:a", 1.0, FADE_SECONDS)
	if _glue_callback.is_valid():
		_glue_callback.call()
	await _tween.finished
	_busy = false

## Closes the open codex. `deck_data_after` is the codex as it is now (saved,
## or as it was), empty for a new one that was not kept; `deleted` slides it
## off. `switch` turns the editor off and the list back on.
func close(deck_data_after: Dictionary, switch: Callable, deleted: bool = false) -> void:
	if _busy or !_is_open:
		if switch.is_valid():
			switch.call()
		return
	_busy = true
	_kill_tween()
	var deck_id: String = str(deck_data_after.get("deck_id", ""))
	if !deleted:
		# The codex as it is now, open, its line hidden under the editor's.
		_build(deck_data_after)
		_set_unfold(1.0)
		for item in _get_paper_items():
			item.modulate.a = 0.0
		(_parts["footer"] as Control).modulate.a = 0.0

	_tween = create_tween().set_parallel(true)
	for part in _editor_parts:
		_tween.tween_property(part, "modulate:a", 0.0, FADE_SECONDS)
	if !deleted:
		_tween.tween_property(_parts["footer"], "modulate:a", 1.0, FADE_SECONDS)
	await _tween.finished
	if !is_inside_tree():
		return

	if deleted:
		_switch_to_list(switch)
		_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_tween.tween_property(self, "position:x", position.x + LEAVE_SLIDE_DISTANCE, LEAVE_SECONDS)
		_tween.tween_property(self, "modulate:a", 0.0, LEAVE_SECONDS)
		_fade_list_in(_tween)
		await _tween.finished
		_finish_close()
		return

	# The fold goes back up; the name and the three stamps come back.
	SFXManager.play(CLOSE_SOUND)
	_tween = create_tween()
	_tween.tween_method(_set_unfold, 1.0, 0.0, FOLD_UP_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var paper_fade := create_tween().set_parallel(true)
	for item in _get_paper_items():
		paper_fade.tween_property(item, "modulate:a", 1.0, FADE_SECONDS).set_delay(FOLD_UP_SECONDS * 0.4)
	await _tween.finished
	if !is_inside_tree():
		return

	_switch_to_list(switch)
	# The list may have been built again: let it lay out, then show the row.
	await get_tree().process_frame
	if !is_inside_tree():
		return
	var row: Control = _list_controller.find_deck_row(deck_id) if !deck_id.is_empty() and _list_controller != null else null
	if row != null and (row.is_queued_for_deletion() or !row.has_method("show_risen")):
		row = null
	if row != null:
		row.call("hide_for_open")
		if _list_scroll != null and _list_scroll.is_ancestor_of(row):
			_list_scroll.ensure_control_visible(row)
			if _list_scroll_reset.is_valid():
				_list_scroll_reset.call()
		await get_tree().process_frame
		if !is_inside_tree():
			return
	var row_content: Control = row.get("content") as Control if row != null and is_instance_valid(row) else null

	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if row_content != null:
		_tween.tween_property(self, "position", _to_panel(row_content.global_position), SINK_SECONDS)
		_tween.tween_property(self, "scale", Vector2.ONE, SINK_SECONDS)
		_tween.tween_method(_set_shadow, 1.0, 0.0, SINK_SECONDS)
	else:
		# A new codex that was not kept goes back down into the drawer.
		var drawer_scale: float = OPEN_SCALE * NEW_START_SCALE
		_tween.tween_property(self, "position", _get_drawer_top_position(drawer_scale), SINK_SECONDS)
		_tween.tween_property(self, "scale", Vector2.ONE * drawer_scale, SINK_SECONDS)
		_tween.tween_property(self, "modulate:a", 0.0, SINK_SECONDS).set_trans(Tween.TRANS_SINE)
	_fade_list_in(_tween)
	await _tween.finished
	if row != null and is_instance_valid(row):
		row.call("show_risen")
	_finish_close()

## The panel was laid out again (a resize): an open codex keeps to its place.
func refit() -> void:
	if !_is_open or _busy or _list_controller == null:
		return
	_build(_deck_data)
	_set_unfold(1.0)
	for item in _get_paper_items():
		item.modulate.a = 0.0
	(_parts["footer"] as Control).modulate.a = 0.0
	position = _get_open_position()
	scale = Vector2.ONE * OPEN_SCALE
	_set_shadow(1.0)

func _switch_to_list(switch: Callable) -> void:
	for part in _list_parts:
		part.modulate.a = 0.0
	if switch.is_valid():
		switch.call()
	for part in _editor_parts:
		part.modulate.a = 1.0
	_set_above_list(true)

func _fade_list_in(tween: Tween) -> void:
	for part in _list_parts:
		tween.tween_property(part, "modulate:a", 1.0, SINK_SECONDS).set_trans(Tween.TRANS_SINE)

func _finish_close() -> void:
	visible = false
	modulate.a = 1.0
	_is_open = false
	_busy = false
	_unfold = 0.0
	_set_shadow(0.0)
	_set_above_list(false)
	if _face != null:
		_face.queue_free()
	_face = null
	_parts = {}

func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

## The codex drawn by the list's own builder, at the list's size; this node's
## scale makes it bigger. Nothing on it takes the mouse: the editor's line
## does the work while it is open.
func _build(deck_data: Dictionary) -> void:
	if _face != null:
		remove_child(_face)
		_face.queue_free()
	_deck_data = deck_data
	_face = Control.new()
	_face.name = "Face"
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.size = _get_codex_size()
	# This node is no Control, so the room's theme does not reach through it.
	_face.theme = _get_room_theme()
	add_child(_face)
	_parts = _list_controller.build_codex_face(_face, deck_data)
	for node in _face.find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

## Folds the codex from as in the list (0) down to the drawer's front (1); past
## 1 the fold goes a little further. Only the middles of the paper and the fold
## stretch (ListController.create_codex_band_art); the fold's line stays in its
## middle.
func _set_unfold(value: float) -> void:
	_unfold = value
	if _face == null or _parts.is_empty():
		return
	var closed_strip: float = _get_closed_strip_height()
	var bottom: float = lerpf(_get_closed_bottom(), _get_open_bottom(), value)
	var strip_height: float = lerpf(closed_strip, closed_strip * STRIP_GROW, clampf(value, 0.0, 1.0))
	var strip: Control = _parts["strip"]
	strip.position.y = bottom - strip_height
	strip.size.y = strip_height
	ListController.set_codex_band_art_height(strip.get_node("Fold") as NinePatchRect, strip_height)
	var footer: Control = _parts["footer"]
	footer.position.y = (strip_height - footer.size.y) * 0.5
	ListController.set_codex_band_art_height(_parts["paper"] as NinePatchRect, bottom)
	_face.size.y = bottom
	var art_scale: float = _get_art_scale()
	_shadow.position = SHADOW_ART_RECT.position * art_scale
	_shadow.size = Vector2(SHADOW_ART_RECT.size.x * art_scale, maxf(0.0, bottom - SHADOW_ART_RECT.position.y * art_scale - SHADOW_CORNER_RADIUS * 0.5))

## How much of its shadow the codex casts: 0 lying in the list, 1 risen.
func _set_shadow(amount: float) -> void:
	_shadow.self_modulate.a = clampf(amount, 0.0, 1.0)

func _get_paper_items() -> Array[Control]:
	var items: Array[Control] = []
	if _parts.has("name_label"):
		items.append(_parts["name_label"])
	for preview in _parts.get("previews", []):
		items.append(preview)
	return items

## Over the list while it rises out of it or sinks back into it; under the
## editor while open.
func _set_above_list(above: bool) -> void:
	if _right_column == null or get_parent() == null or _right_column.get_parent() != get_parent():
		return
	var column_index: int = _right_column.get_index()
	if above and get_index() < column_index:
		get_parent().move_child(self, column_index)
	elif !above and get_index() > column_index:
		get_parent().move_child(self, column_index)

func _place_at_drawer_top() -> void:
	var start_scale: float = OPEN_SCALE * NEW_START_SCALE
	scale = Vector2.ONE * start_scale
	position = _get_drawer_top_position(start_scale)

func _get_drawer_top_position(face_scale: float) -> Vector2:
	return Vector2((_get_panel_width() - _get_codex_size().x * face_scale) * 0.5, OPEN_TOP + NEW_RISE_DISTANCE)

func _get_open_position() -> Vector2:
	return Vector2((_get_panel_width() - _get_codex_size().x * OPEN_SCALE) * 0.5, OPEN_TOP)

func _to_panel(global_point: Vector2) -> Vector2:
	return get_parent().get_global_transform().affine_inverse() * global_point if get_parent() is CanvasItem else global_point

## The nearest theme above the panel: the room's (the codex's labels are
## styled there).
func _get_room_theme() -> Theme:
	var node: Node = _panel
	while node != null:
		if node is Control and (node as Control).theme != null:
			return (node as Control).theme
		node = node.get_parent()
	return null

func _get_panel_width() -> float:
	return _panel.size.x if _panel != null else 0.0

func _get_front_top() -> float:
	if _drawer != null and _drawer.has_method("get_front_top"):
		return float(_drawer.call("get_front_top"))
	return _panel.size.y if _panel != null else 0.0

func _get_codex_size() -> Vector2:
	return _list_controller.codex_size if _list_controller != null else Vector2(368, 139)

func _get_art_scale() -> float:
	return _get_codex_size().x / float(ListController.CODEX_TEXTURE.get_width())

## In the face's units (before this node's scale).
func _get_closed_bottom() -> float:
	return float(ListController.CODEX_TEXTURE.get_height()) * _get_art_scale()

func _get_closed_strip_height() -> float:
	return (float(ListController.CODEX_FOLD_TEXTURE.get_height()) - ListController.CODEX_ART_FOLD_TOP) * _get_art_scale()

func _get_open_bottom() -> float:
	return (_get_front_top() - OPEN_TOP) / OPEN_SCALE
