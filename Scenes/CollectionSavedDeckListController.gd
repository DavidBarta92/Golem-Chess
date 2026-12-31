extends RefCounted
class_name CollectionSavedDeckListController

const STAMP_VISUAL = preload("res://Scenes/StampVisual.tscn")
const CODEX_TEXTURE: Texture2D = preload("res://Assets/collection_codex.png")
const CODEX_FOLD_TEXTURE: Texture2D = preload("res://Assets/collection_codex_folder.png")
const CODEX_ROW_SCRIPT = preload("res://Scenes/CollectionCodexRow.gd")
const DELETE_ICON: Texture2D = preload("res://Assets/delete.png")
const InkStampMaterial = preload("res://Scripts/InkStamp/InkStampMaterial.gd")
## A warm dark grey, a little lighter than the ink of the buttons.
## Small enough for most names to fit; a long one wraps onto a second line
## before it is cut.
const CODEX_NAME_MAX_LINES: int = 2
const MIN_MATCHES_FOR_WIN_RATE: int = 3
## "győzelmi arány" before the win rate: caption type, the count's paper a
## step quieter, so the numbers stay the line's loudest.
const CODEX_WIN_RATE_CAPTION_COLOR: Color = Color(UiPalette.PAPER, 0.72)
const CODEX_WIN_RATE_CAPTION_GAP: int = 5
const CODEX_PREVIEW_STAMP_SCALE: float = 0.38
const CODEX_ICON_BUTTON_SIZE: Vector2 = Vector2(40, 40)
const CODEX_ICON_BUTTON_ICON_MARGIN: float = 10.0
## A codex holds stamps of one set; its mark sits on the fold before the count.
const SET_ICONS: Dictionary = {
	"Animals": preload("res://Assets/animals_icon.png"),
	"Flora": preload("res://Assets/flora_icon.png"),
	"Celestials": preload("res://Assets/celestials_icon.png"),
	"Archetypes": preload("res://Assets/archetypes_icon.png"),
	"Courtyard": preload("res://Assets/courtyard_icon.png"),
	"Structures": preload("res://Assets/structures_icon.png"),
}
const CODEX_SET_ICON_SIZE: Vector2 = Vector2(34, 44)
# Layout inside a codex, in the codex art's own pixels (the art is 551 x 208:
# rings along the top, paper down to y 110, the fold below that). The name
# sits on the paper, the stamps peek out of the fold, count and buttons sit
# on the fold.
const CODEX_ART_NAME_RECT: Rect2 = Rect2(30, 38, 256, 74)
const CODEX_ART_FOOTER_RECT: Rect2 = Rect2(30, 122, 494, 72)
const CODEX_ART_PREVIEW_STAMP_TOP_LEFTS: Array[Vector2] = [Vector2(292, 40), Vector2(364, 34), Vector2(436, 40)]
const CODEX_PREVIEW_STAMP_ROTATIONS: Array[float] = [-8.0, 8.0, -4.0]
# The codex's paper and its fold can stretch downwards (an open codex,
# CollectionOpenCodex): where the fold starts, and the bands at the top and
# bottom of each that keep their shape - the rings and the rounded corners.
const CODEX_ART_FOLD_TOP: float = 108.0
const CODEX_PAPER_BANDS: Vector2i = Vector2i(60, 40)
const CODEX_FOLD_BANDS: Vector2i = Vector2i(14, 30)

var collection
var deck_list: VBoxContainer
var stamp_visual_size: Vector2 = Vector2(168.7, 229)
var max_deck_size: int = 6
var codex_size: Vector2 = Vector2(368, 139)
## The drawer the codexes lie in (CollectionCodexDrawer), if there is one.
var codex_drawer: Node2D

var reset_scroll_callback: Callable = Callable()
var edit_deck_callback: Callable = Callable()
var editor_back_callback: Callable = Callable()
var print_for_deck_stamp_provider: Callable = Callable()
## (title, text, ok text, cancel text, action): asks before the action runs.
## Unset, a delete goes through at once.
var confirm_callback: Callable = Callable()

func bind(config: Dictionary) -> void:
	collection = config.get("collection", collection)
	deck_list = config.get("deck_list", deck_list) as VBoxContainer
	stamp_visual_size = config.get("stamp_visual_size", stamp_visual_size)
	max_deck_size = int(config.get("max_deck_size", max_deck_size))
	codex_size = config.get("codex_size", codex_size)
	codex_drawer = config.get("codex_drawer", codex_drawer) as Node2D
	reset_scroll_callback = config.get("reset_scroll_callback", reset_scroll_callback)
	edit_deck_callback = config.get("edit_deck_callback", edit_deck_callback)
	editor_back_callback = config.get("editor_back_callback", editor_back_callback)
	print_for_deck_stamp_provider = config.get("print_for_deck_stamp_provider", print_for_deck_stamp_provider)
	confirm_callback = config.get("confirm_callback", confirm_callback)

func populate_saved_decks_list() -> void:
	if deck_list == null:
		return

	for child in deck_list.get_children():
		deck_list.remove_child(child)
		child.queue_free()

	if reset_scroll_callback.is_valid():
		reset_scroll_callback.call()

	var saved_decks: Array = PlayerDeckStore.list_decks()
	if saved_decks.is_empty():
		var empty_label := Label.new()
		deck_list.add_child(empty_label)
		empty_label.text = tr("No saved codexes")
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return

	for deck_data in saved_decks:
		if !(deck_data is Dictionary):
			continue
		deck_list.add_child(create_saved_deck_row(deck_data))

func create_saved_deck_row(deck_data: Dictionary) -> Control:
	# The whole row opens the codex in the editor (CollectionCodexRow).
	var row_frame := CODEX_ROW_SCRIPT.new()
	row_frame.custom_minimum_size = codex_size
	row_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_frame.clip_contents = false
	row_frame.tooltip_text = tr("Edit codex")
	MouseHints.set_hint(row_frame, "Edit codex")
	row_frame.set_meta("deck_id", str(deck_data.get("deck_id", "")))
	if edit_deck_callback.is_valid():
		row_frame.open_callback = edit_deck_callback.bind(deck_data.duplicate(true))
	var row_content: Control = row_frame.content
	row_content.size = codex_size
	if codex_drawer != null:
		row_frame.setup_drawer(codex_drawer, codex_size, codex_drawer.get_codex_rest_scale(codex_size.x), codex_drawer.get_codex_rest_tilt())
	build_codex_face(row_content, deck_data)
	return row_frame

## Draws a codex onto `face` (sized codex_size): its paper with the name and
## three of its stamps, and its fold with the set's mark, the count, the win
## rate and the delete button. An empty `deck_data` is a new codex: no name,
## no stamps, no win rate, nothing to delete. Returns the parts an open codex
## moves (CollectionOpenCodex): "paper", "previews", "strip" (the fold and its
## line), "footer", "name_label", "win_rate_caption", "delete_button".
func build_codex_face(face: Control, deck_data: Dictionary) -> Dictionary:
	var is_new: bool = deck_data.is_empty()
	var ownership_info: Dictionary = PlayerDeckStore.get_deck_ownership_info(deck_data) if !is_new else {}
	var is_playable: bool = bool(ownership_info.get("is_playable", false))
	var owned_count: int = int(ownership_info.get("owned_count", 0))
	var art_scale: float = codex_size.x / float(CODEX_TEXTURE.get_width())
	var parts: Dictionary = {}

	var paper := create_codex_band_art(CODEX_TEXTURE, Rect2(Vector2.ZERO, CODEX_TEXTURE.get_size()), CODEX_PAPER_BANDS, art_scale)
	paper.name = "Paper"
	face.add_child(paper)
	parts["paper"] = paper

	var previews: Array[Control] = []
	var preview_prints: Array = get_deck_preview_prints(deck_data)
	for index in range(preview_prints.size()):
		var preview_print: StampPrint = preview_prints[index] as StampPrint
		if preview_print == null:
			continue
		var preview_visual := create_small_deck_preview_stamp(preview_print)
		face.add_child(preview_visual)
		# The visual scales around its centre, so offset its position to put the
		# drawn stamp's top-left corner where the layout wants it.
		var drawn_top_left: Vector2 = CODEX_ART_PREVIEW_STAMP_TOP_LEFTS[index] * art_scale
		preview_visual.position = drawn_top_left - preview_visual.pivot_offset * (1.0 - CODEX_PREVIEW_STAMP_SCALE)
		preview_visual.rotation = deg_to_rad(CODEX_PREVIEW_STAMP_ROTATIONS[index])
		previews.append(preview_visual)
	parts["previews"] = previews

	# The fold and the line on it move as one: an open codex slides it down.
	var strip := Control.new()
	strip.name = "Strip"
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	face.add_child(strip)
	strip.position = Vector2(0.0, CODEX_ART_FOLD_TOP * art_scale)
	strip.size = Vector2(codex_size.x, (float(CODEX_FOLD_TEXTURE.get_height()) - CODEX_ART_FOLD_TOP) * art_scale)
	var fold := create_codex_band_art(CODEX_FOLD_TEXTURE,
		Rect2(0.0, CODEX_ART_FOLD_TOP, CODEX_FOLD_TEXTURE.get_width(), CODEX_FOLD_TEXTURE.get_height() - CODEX_ART_FOLD_TOP),
		CODEX_FOLD_BANDS, art_scale)
	fold.name = "Fold"
	strip.add_child(fold)
	parts["strip"] = strip

	var name_label := Label.new()
	face.add_child(name_label)
	name_label.position = CODEX_ART_NAME_RECT.position * art_scale
	name_label.size = CODEX_ART_NAME_RECT.size * art_scale
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.text = PlayerDeckStore.get_deck_display_name(deck_data) if !is_new else ""
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.max_lines_visible = CODEX_NAME_MAX_LINES
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.theme_type_variation = &"CodexRowNameLabel"
	parts["name_label"] = name_label

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	strip.add_child(footer)
	footer.position = (CODEX_ART_FOOTER_RECT.position - Vector2(0.0, CODEX_ART_FOLD_TOP)) * art_scale
	footer.size = CODEX_ART_FOOTER_RECT.size * art_scale
	footer.mouse_filter = Control.MOUSE_FILTER_PASS
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 8)
	parts["footer"] = footer

	footer.add_child(create_set_icon(ownership_info.get("stamp_sets", [])))

	var count_label := Label.new()
	footer.add_child(count_label)
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_label.text = "%d/%d" % [owned_count if !is_playable else max_deck_size, max_deck_size]
	if !is_new and !is_playable and !bool(ownership_info.get("is_single_set", true)):
		count_label.tooltip_text = tr("CODEX_MIXED_SETS_TOOLTIP")
		count_label.mouse_filter = Control.MOUSE_FILTER_PASS
	count_label.theme_type_variation = &"CodexRowCountIncompleteLabel" if (!is_new and !is_playable) else &"CodexRowCountLabel"

	# The rest of the line up to the buttons: the win rate, after a small
	# caption that says what the number is.
	var win_rate_box := HBoxContainer.new()
	footer.add_child(win_rate_box)
	win_rate_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	win_rate_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win_rate_box.add_theme_constant_override("separation", CODEX_WIN_RATE_CAPTION_GAP)
	if is_playable:
		var stats: Dictionary = PlayerDeckStore.get_deck_stats(deck_data)
		win_rate_box.tooltip_text = tr("CODEX_WIN_RATE_TOOLTIP").format({"won": int(stats["won"]), "played": int(stats["played"])})
		win_rate_box.mouse_filter = Control.MOUSE_FILTER_PASS
		var caption := Label.new()
		win_rate_box.add_child(caption)
		caption.text = tr("CODEX_WIN_RATE_CAPTION")
		caption.theme_type_variation = &"CaptionLabel"
		caption.add_theme_color_override("font_color", CODEX_WIN_RATE_CAPTION_COLOR)
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parts["win_rate_caption"] = caption
		var win_rate_label := Label.new()
		win_rate_box.add_child(win_rate_label)
		win_rate_label.text = get_win_rate_text(deck_data)
		win_rate_label.theme_type_variation = &"CodexRowCountLabel"
		win_rate_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		win_rate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if !is_new:
		var delete_button := create_circle_icon_button(DELETE_ICON, tr("Delete codex"))
		footer.add_child(delete_button)
		delete_button.pressed.connect(on_delete_deck_pressed.bind(str(deck_data.get("deck_id", "")), PlayerDeckStore.get_deck_display_name(deck_data)))
		parts["delete_button"] = delete_button
	return parts

## The mark of the codex's set. The art is a little woodcut with its own
## printed grain, so it takes no ink stamp (thin lines would break up). A codex
## with no stamps yet, or one saved with mixed sets, keeps the room but shows
## none, so the counts still line up.
func create_set_icon(stamp_sets: Array) -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = CODEX_SET_ICON_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# The art is pure white; the lightest the UI goes is its paper, as the count.
	icon.self_modulate = UiPalette.PAPER
	apply_set_icon(icon, stamp_sets)
	return icon

## Shows the mark of `stamp_sets`' one set on an icon from create_set_icon, or
## none.
func apply_set_icon(icon: TextureRect, stamp_sets: Array) -> void:
	var has_one_set: bool = stamp_sets.size() == 1 and SET_ICONS.has(stamp_sets[0])
	icon.texture = SET_ICONS[stamp_sets[0]] if has_one_set else null
	icon.tooltip_text = tr(str(stamp_sets[0])) if has_one_set else ""
	icon.mouse_filter = Control.MOUSE_FILTER_PASS if has_one_set else Control.MOUSE_FILTER_IGNORE

## Share of the matches won with the codex since it last changed. Too few to
## mean anything shows a dash rather than a 100% after a single win.
func get_win_rate_text(deck_data: Dictionary) -> String:
	var stats: Dictionary = PlayerDeckStore.get_deck_stats(deck_data)
	var played: int = int(stats["played"])
	if played < MIN_MATCHES_FOR_WIN_RATE:
		return "-%"
	return "%d%%" % int(round(100.0 * float(stats["won"]) / float(played)))

## A piece of the codex art (`region`, in the art's pixels) at `art_scale`. It
## can be made taller (set_codex_band_art_height): only the middle between the
## top and bottom `bands` stretches. At its own height it is the art as drawn.
## The codex and its fold are cut from the same frame, so their pieces line up.
func create_codex_band_art(texture: Texture2D, region: Rect2, bands: Vector2i, art_scale: float) -> NinePatchRect:
	var art := NinePatchRect.new()
	art.texture = texture
	art.region_rect = region
	art.patch_margin_top = bands.x
	art.patch_margin_bottom = bands.y
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = region.size
	art.scale = Vector2.ONE * art_scale
	return art

## Makes a piece from create_codex_band_art `height` tall, in its parent's units.
static func set_codex_band_art_height(art: NinePatchRect, height: float) -> void:
	if art == null or art.scale.y <= 0.0:
		return
	art.size = Vector2(art.size.x, maxf(float(art.patch_margin_top + art.patch_margin_bottom), height / art.scale.y))

func get_deck_preview_prints(deck_data: Dictionary) -> Array:
	var preview_prints: Array = []
	var deck_stamps = deck_data.get("stamps", [])
	if !(deck_stamps is Array):
		return preview_prints

	var candidate_indexes: Array = [0, int(deck_stamps.size() / 2), maxi(0, deck_stamps.size() - 1)]
	for candidate_index in candidate_indexes:
		if candidate_index < 0 or candidate_index >= deck_stamps.size():
			continue
		var deck_stamp = deck_stamps[candidate_index]
		if !(deck_stamp is Dictionary):
			continue
		var stamp_print: StampPrint = get_print_for_deck_stamp(deck_stamp)
		if stamp_print != null && !preview_prints.has(stamp_print):
			preview_prints.append(stamp_print)
		if preview_prints.size() >= 3:
			break
	return preview_prints

func create_small_deck_preview_stamp(stamp_print: StampPrint) -> StampVisual:
	var stamp_visual := STAMP_VISUAL.instantiate() as StampVisual
	stamp_visual.custom_minimum_size = stamp_visual_size
	stamp_visual.size = stamp_visual_size
	stamp_visual.set_hover_raise_enabled(false)
	stamp_visual.set_stamp_print(stamp_print)
	stamp_visual.set_face_down(false)
	stamp_visual.set_collection_owned(true)
	stamp_visual.pivot_offset = stamp_visual_size * 0.5
	stamp_visual.set_rest_scale(Vector2.ONE * CODEX_PREVIEW_STAMP_SCALE)
	stamp_visual.draggable = false
	stamp_visual.disabled = true
	stamp_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return stamp_visual

## A round version of the UI's buttons (the global theme's CodexIconButton),
## its black icon art re-inked and stamped like the rest of the UI's ink.
func create_circle_icon_button(icon: Texture2D, tooltip: String) -> Button:
	var button := Button.new()
	button.tooltip_text = tooltip
	button.custom_minimum_size = CODEX_ICON_BUTTON_SIZE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = &"CodexIconButton"

	var icon_rect := TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.texture = icon
	InkStampMaterial.apply(icon_rect, false, true)
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon_rect)
	icon_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(CODEX_ICON_BUTTON_ICON_MARGIN))
	return button

## Asks first: a deleted codex, and the order of its pages, cannot be brought
## back.
func on_delete_deck_pressed(deck_id: String, deck_name: String) -> void:
	if deck_id.is_empty():
		return
	if !confirm_callback.is_valid():
		delete_deck(deck_id)
		return
	confirm_callback.call(
		tr("Delete codex"),
		tr("CODEX_DELETE_CONFIRM_TEXT").format({"name": deck_name}) + "\n" + tr("CODEX_DELETE_CONFIRM_NOTE"),
		tr("CODEX_DELETE_CONFIRM_OK"),
		tr("Cancel"),
		delete_deck.bind(deck_id))

func delete_deck(deck_id: String) -> void:
	if deck_id.is_empty():
		return
	PlayerDeckStore.delete_deck(deck_id)
	# Its copies are free again: the album counts go up.
	if collection != null and collection.has_method("refresh_album_counts"):
		collection.refresh_album_counts()

	if collection != null and str(collection.editing_deck_id) == deck_id and editor_back_callback.is_valid():
		editor_back_callback.call()
	# Its row slides off and the list closes up; without one, the list is
	# built again.
	var row: Control = find_deck_row(deck_id)
	if row == null or !row.has_method("leave"):
		populate_saved_decks_list()
		return
	row.leave(Callable(self, "on_deleted_row_gone"))

func find_deck_row(deck_id: String) -> Control:
	if deck_list == null:
		return null
	for child in deck_list.get_children():
		if child is Control and str(child.get_meta("deck_id", "")) == deck_id:
			return child as Control
	return null

## The last codex gone: the list says there are none.
func on_deleted_row_gone() -> void:
	if PlayerDeckStore.list_decks().is_empty():
		populate_saved_decks_list()

func get_print_for_deck_stamp(deck_stamp: Dictionary) -> StampPrint:
	if print_for_deck_stamp_provider.is_valid():
		return print_for_deck_stamp_provider.call(deck_stamp) as StampPrint
	return null
