extends RefCounted
class_name CollectionStampBrowserController

const TopBarIcons = preload("res://Scripts/TopBar/TopBarIcons.gd")
const STAMP_VISUAL = preload("res://Scenes/StampVisual.tscn")
const UNOWNED_STAMP_SHADER = preload("res://Shaders/collection_unowned_stamp.gdshader")
const UNOWNED_STAMP_OPACITY: float = 0.5
## A stamp the player owns but whose every copy is in a codex or on a lot:
## still in colour, so it does not read as missing, but faded.
const USED_UP_STAMP_OPACITY: float = 0.45
const InkStampMaterial = preload("res://Scripts/InkStamp/InkStampMaterial.gd")
## The print count sits on a pill centred under the stamp, hanging off its
## bottom edge: flat top and bottom, round ends.
const COUNT_BADGE_HEIGHT: float = 18.0
const COUNT_BADGE_PADDING: float = 7.0
## How far the pill reaches below the stamp's bottom edge.
const COUNT_BADGE_OVERHANG: float = 9.0
## The little codex drawn before "1/3" when a codex holds some of the copies
## (TopBarIcons' "codex"): its icon square, of which the drawing takes the
## middle 18 of 24 units across, and the room after it.
const COUNT_BADGE_CODEX_GLYPH_SIZE: Vector2 = Vector2(17.0, 17.0)
const COUNT_BADGE_CODEX_GLYPH_GAP: float = 3.0
## The "New" pill on a print that came in for the first time, on the stamp's
## top-right corner, as the letters screen marks a new letter: its middle on
## the top edge, reaching this far past the right edge.
const NEW_BADGE_OVERHANG_RIGHT: float = 5.0
const NEW_BADGE_FADE_SECONDS: float = 0.25
const COUNT_BADGE_POP_SCALE: float = 1.3
const COUNT_BADGE_POP_SECONDS: float = 0.26

var collection
var stamp_grid: GridContainer
var search_field: LineEdit
var owned_only_check: CheckBox
var previous_button: Button
var next_button: Button
var page_label: Label
## The count badges' "2 db": the FieldLabel type role, from the theme.
var count_badge_font: Font
var count_badge_font_size: int = 14

var clear_hover_callback: Callable = Callable()
var update_deck_editor_callback: Callable = Callable()
var stamp_mouse_entered_callback: Callable = Callable()
var stamp_mouse_exited_callback: Callable = Callable()
var stamp_drag_started_callback: Callable = Callable()
var stamp_drag_released_callback: Callable = Callable()
var deck_stamp_display_name_provider: Callable = Callable()
## print_id -> the copies the album shows as free (PlayerCollectionStore's,
## less what the codex being edited holds). Unset: the free copies as saved.
var free_count_provider: Callable = Callable()
## Stamp -> why the codex being edited cannot take it ("" when it can): such a
## stamp is drawn faded, as a used-up one, and its tooltip starts with why.
## Unset: none.
var stamp_blocked_reason_provider: Callable = Callable()
## (event, stamp_visual): every album stamp's gui_input - the right-click that
## takes the magnifier, the press on a stamp the codex cannot take.
var stamp_input_callback: Callable = Callable()
## The print whose count badge pops when the page is next shown: its count has
## just changed.
var pop_badge_print_id: String = ""

var all_stamp_prints: Array = []
var filtered_stamp_prints: Array = []
var active_set_filter: String = ""
var current_page: int = 0
var current_stamps_per_page: int = 9
var current_stamp_columns: int = 3
var current_stamp_slot_size: Vector2 = Vector2(128, 142)
var current_stamp_grid_horizontal_gap: int = 8
var current_stamp_grid_vertical_gap: int = 2
var pager_button_press_tweens: Dictionary = {}
var unowned_stamp_material: ShaderMaterial
var used_up_stamp_material: ShaderMaterial

var stamp_visual_size: Vector2 = Vector2(168.7, 229)
var stamp_slot_scale_multiplier: float = 0.88
var browser_stamp_vertical_offset: float = -12.0
var deck_slot_remove_button_size: Vector2 = Vector2(20, 20)
var pager_button_pressed_scale: float = 0.92
var pager_button_press_in_seconds: float = 0.055
var pager_button_press_out_seconds: float = 0.075

func bind(config: Dictionary) -> void:
	collection = config.get("collection", collection)
	stamp_grid = config.get("stamp_grid", stamp_grid) as GridContainer
	search_field = config.get("search_field", search_field) as LineEdit
	owned_only_check = config.get("owned_only_check", owned_only_check) as CheckBox
	previous_button = config.get("previous_button", previous_button) as Button
	next_button = config.get("next_button", next_button) as Button
	page_label = config.get("page_label", page_label) as Label
	count_badge_font = config.get("count_badge_font", count_badge_font) as Font
	count_badge_font_size = int(config.get("count_badge_font_size", count_badge_font_size))
	stamp_visual_size = config.get("stamp_visual_size", stamp_visual_size)
	stamp_slot_scale_multiplier = float(config.get("stamp_slot_scale_multiplier", stamp_slot_scale_multiplier))
	browser_stamp_vertical_offset = float(config.get("browser_stamp_vertical_offset", browser_stamp_vertical_offset))
	deck_slot_remove_button_size = config.get("deck_slot_remove_button_size", deck_slot_remove_button_size)
	pager_button_pressed_scale = float(config.get("pager_button_pressed_scale", pager_button_pressed_scale))
	pager_button_press_in_seconds = float(config.get("pager_button_press_in_seconds", pager_button_press_in_seconds))
	pager_button_press_out_seconds = float(config.get("pager_button_press_out_seconds", pager_button_press_out_seconds))
	clear_hover_callback = config.get("clear_hover_callback", clear_hover_callback)
	update_deck_editor_callback = config.get("update_deck_editor_callback", update_deck_editor_callback)
	stamp_mouse_entered_callback = config.get("stamp_mouse_entered_callback", stamp_mouse_entered_callback)
	stamp_mouse_exited_callback = config.get("stamp_mouse_exited_callback", stamp_mouse_exited_callback)
	stamp_drag_started_callback = config.get("stamp_drag_started_callback", stamp_drag_started_callback)
	stamp_drag_released_callback = config.get("stamp_drag_released_callback", stamp_drag_released_callback)
	deck_stamp_display_name_provider = config.get("deck_stamp_display_name_provider", deck_stamp_display_name_provider)
	free_count_provider = config.get("free_count_provider", free_count_provider)
	stamp_blocked_reason_provider = config.get("stamp_blocked_reason_provider", stamp_blocked_reason_provider)
	stamp_input_callback = config.get("stamp_input_callback", stamp_input_callback)

func load_stamps() -> void:
	if StampLibrary.all_stamps.is_empty():
		StampLibrary.load_all_stamps()
	StampPrintLibrary.ensure_loaded()
	PlayerCollectionStore.ensure_loaded()
	PlayerDeckStore.ensure_loaded()
	all_stamp_prints = StampPrintLibrary.get_all_prints()
	refresh_stamp_filter(false)

func show_page(page_index: int) -> void:
	current_page = clampi(page_index, 0, max(0, get_page_count() - 1))
	if clear_hover_callback.is_valid():
		clear_hover_callback.call()
	if stamp_grid == null:
		return
	for child in stamp_grid.get_children():
		stamp_grid.remove_child(child)
		child.queue_free()

	var start_index: int = current_page * current_stamps_per_page
	var end_index: int = min(start_index + current_stamps_per_page, filtered_stamp_prints.size())
	if filtered_stamp_prints.is_empty():
		stamp_grid.add_child(create_empty_page_note(tr("No stamps found")))

	for index in range(start_index, end_index):
		var stamp_print: StampPrint = filtered_stamp_prints[index] as StampPrint
		if stamp_print == null:
			continue
		var stamp: Stamp = StampPrintLibrary.get_stamp_for_print(stamp_print)
		if stamp == null:
			continue

		var stamp_visual: StampVisual = STAMP_VISUAL.instantiate() as StampVisual
		var owned_count: int = PlayerCollectionStore.get_owned_count_for_print_id(stamp_print.print_id)
		var free_count: int = get_free_count(stamp_print.print_id)
		var blocked_reason: String = str(stamp_blocked_reason_provider.call(stamp)) if stamp_blocked_reason_provider.is_valid() and owned_count > 0 else ""
		var stamp_slot: Control = create_browser_stamp_slot(stamp_visual, owned_count, free_count, get_lot_copy_count(stamp_print.print_id), !blocked_reason.is_empty())
		stamp_grid.add_child(stamp_slot)
		if owned_count > 0 and PlayerCollectionStore.is_print_unseen(stamp_print.print_id):
			stamp_slot.add_child(create_new_badge())
			update_new_badge_layout(stamp_slot, stamp_visual)
			stamp_visual.mouse_entered.connect(on_new_stamp_hovered.bind(stamp_slot, stamp_print.print_id), CONNECT_ONE_SHOT)
		var tooltip: String = get_copy_tooltip_text(stamp_print.print_id, owned_count, free_count) if owned_count > 0 else ""
		if !blocked_reason.is_empty():
			tooltip = blocked_reason + ("\n" + tooltip if !tooltip.is_empty() else "")
		# With the magnifier out the same lines stand in the description panel,
		# so the tooltip waits (Collection._sync_album_stamp_tooltips).
		stamp_visual.set_meta("copy_tooltip", tooltip)
		stamp_visual.tooltip_text = "" if collection != null and bool(collection.magnifier_enabled) else tooltip
		stamp_visual.draggable = collection != null and bool(collection.is_creating_deck)
		stamp_visual.set_hover_raise_enabled(false)
		stamp_visual.set_stamp_print(stamp_print)
		stamp_visual.set_face_down(false)
		stamp_visual.set_collection_owned(owned_count > 0)
		if stamp_mouse_entered_callback.is_valid():
			stamp_visual.mouse_entered.connect(stamp_mouse_entered_callback.bind(stamp, stamp_print))
		if stamp_mouse_exited_callback.is_valid():
			stamp_visual.mouse_exited.connect(stamp_mouse_exited_callback.bind(stamp.stamp_name))
		if stamp_drag_started_callback.is_valid():
			stamp_visual.drag_started.connect(stamp_drag_started_callback.bind(stamp_print.print_id))
		if stamp_drag_released_callback.is_valid():
			stamp_visual.drag_released.connect(stamp_drag_released_callback.bind(stamp_print.print_id))
		if stamp_input_callback.is_valid():
			stamp_visual.gui_input.connect(stamp_input_callback.bind(stamp_visual))
		if stamp_print.print_id == pop_badge_print_id:
			pop_count_badge(stamp_slot)

	pop_badge_print_id = ""
	if page_label != null:
		page_label.text = "%d / %d" % [current_page + 1, max(1, get_page_count())]
	if previous_button != null:
		previous_button.disabled = current_page <= 0
	if next_button != null:
		next_button.disabled = current_page >= get_page_count() - 1
	if update_deck_editor_callback.is_valid():
		update_deck_editor_callback.call()

## A note in the middle of an empty page. It fills the first cell of the grid
## and reaches over the room of a whole page, so it sits where the stamps would.
func create_empty_page_note(text: String) -> Control:
	var page_bounds: Rect2 = get_page_stamp_bounds()
	var page := Control.new()
	page.custom_minimum_size = page_bounds.end
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var note := Label.new()
	page.add_child(note)
	note.position = page_bounds.position
	note.size = page_bounds.size
	note.text = text
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.theme_type_variation = &"CodexNamePlaceholderLabel"
	return page

## The copies of a print out on Bourse lots; the rest of those not free are in
## codexes.
func get_lot_copy_count(print_id: String) -> int:
	var lot_count: int = 0
	for location in PlayerCollectionStore.get_copy_locations(print_id):
		if str(location.get("kind", "")) == "lot":
			lot_count += int(location.get("count", 0))
	return lot_count

## How far the player has got with each set, keyed by set id, and with the
## whole collection under "": how many stamps they have a print of, out of how
## many, and how many slots of a new codex the free copies could fill (two
## copies of a stamp at most; a codex is of one set, so only per set).
## {set_id: {"owned": n, "total": n, "codex_slots": n}}
func get_set_progress() -> Dictionary:
	var owned_by_set: Dictionary = {}
	var free_by_set: Dictionary = {}
	for stamp_print_value in all_stamp_prints:
		var stamp_print: StampPrint = stamp_print_value as StampPrint
		var stamp: Stamp = StampPrintLibrary.get_stamp_for_print(stamp_print) if stamp_print != null else null
		if stamp == null or !stamp.enabled:
			continue
		var set_id: String = str(stamp.Set)
		if !owned_by_set.has(set_id):
			owned_by_set[set_id] = {}
			free_by_set[set_id] = {}
		var stamp_code: String = PlayerCollectionStore.get_stamp_code(stamp)
		var owned_by_code: Dictionary = owned_by_set[set_id]
		var free_by_code: Dictionary = free_by_set[set_id]
		owned_by_code[stamp_code] = int(owned_by_code.get(stamp_code, 0)) + PlayerCollectionStore.get_owned_count_for_print_id(stamp_print.print_id)
		free_by_code[stamp_code] = int(free_by_code.get(stamp_code, 0)) + PlayerCollectionStore.get_free_count_for_print_id(stamp_print.print_id)

	var progress: Dictionary = {}
	var all_owned: int = 0
	var all_total: int = 0
	for set_id in owned_by_set.keys():
		var owned_by_code: Dictionary = owned_by_set[set_id]
		var free_by_code: Dictionary = free_by_set[set_id]
		var owned_stamps: int = 0
		var codex_slots: int = 0
		for stamp_code in owned_by_code.keys():
			if int(owned_by_code[stamp_code]) > 0:
				owned_stamps += 1
			codex_slots += mini(int(free_by_code[stamp_code]), PlayerDeckStore.MAX_COPIES_PER_STAMP)
		progress[set_id] = {
			"owned": owned_stamps,
			"total": owned_by_code.size(),
			"codex_slots": mini(codex_slots, PlayerDeckStore.MAX_DECK_SIZE),
		}
		all_owned += owned_stamps
		all_total += owned_by_code.size()
	progress[""] = {"owned": all_owned, "total": all_total, "codex_slots": 0}
	return progress

## The copies the album counts: neither in a codex nor on a lot.
func get_free_count(print_id: String) -> int:
	if free_count_provider.is_valid():
		return int(free_count_provider.call(print_id))
	return PlayerCollectionStore.get_free_count_for_print_id(print_id)

## The hover line of an owned stamp: once some copies are taken, which number
## of the badge is which, then where the taken ones are.
func get_copy_tooltip_text(print_id: String, owned_count: int, free_count: int) -> String:
	var locations_text: String = get_copy_locations_text(print_id)
	if free_count >= owned_count:
		return locations_text
	var free_line: String = tr("COPIES_FREE_OF_OWNED").format({"free": free_count, "owned": owned_count})
	return free_line if locations_text.is_empty() else free_line + "\n" + locations_text

## "Flora 1: 2 · Bourse: 1" - where the copies the count leaves out are.
func get_copy_locations_text(print_id: String) -> String:
	return " · ".join(get_copy_location_lines(print_id))

## The same, a place a line: "Flora 1: 2", "Bourse: 1".
func get_copy_location_lines(print_id: String) -> PackedStringArray:
	var parts: PackedStringArray = []
	for location in PlayerCollectionStore.get_copy_locations(print_id):
		if str(location.get("kind", "")) == "lot":
			parts.append(tr("COPIES_ON_BOURSE") % int(location.get("count", 0)))
		else:
			parts.append(tr("COPIES_IN_CODEX") % [str(location.get("name", "")), int(location.get("count", 0))])
	return parts

func get_page_count() -> int:
	return int(ceil(float(filtered_stamp_prints.size()) / float(current_stamps_per_page)))

func refresh_stamp_filter(reset_page: bool = true) -> void:
	filtered_stamp_prints.clear()
	var query: String = search_field.text.strip_edges().to_lower() if search_field != null else ""
	var owned_only: bool = owned_only_check.button_pressed if owned_only_check != null else false

	for stamp_print_value in all_stamp_prints:
		var stamp_print: StampPrint = stamp_print_value as StampPrint
		if stamp_print == null:
			continue
		var stamp: Stamp = StampPrintLibrary.get_stamp_for_print(stamp_print)
		if stamp == null:
			continue

		# Skip disabled stamps
		if not stamp.enabled:
			continue

		# Filter by "My stamps" owned-only
		var owned_count: int = PlayerCollectionStore.get_owned_count_for_print_id(stamp_print.print_id)
		if owned_only && owned_count <= 0:
			continue

		# Filter by active set filter if any
		if active_set_filter != "" and stamp.Set != active_set_filter:
			continue

		var display_name: String = get_deck_stamp_display_name(stamp, stamp_print).to_lower()
		if !query.is_empty() && display_name.find(query) == -1 && stamp.stamp_name.to_lower().find(query) == -1:
			continue

		filtered_stamp_prints.append(stamp_print)

	if stamp_grid != null:
		show_page(0 if reset_page else current_page)

func get_deck_stamp_display_name(stamp: Stamp, stamp_print: StampPrint) -> String:
	if deck_stamp_display_name_provider.is_valid():
		return str(deck_stamp_display_name_provider.call(stamp, stamp_print))
	if stamp_print == null or stamp_print.variant_id == PlayerCollectionStore.DEFAULT_VARIANT_ID:
		return stamp.stamp_name
	return "%s - %s" % [stamp.stamp_name, stamp_print.get_display_name()]

func set_active_set_filter(set_name: String) -> void:
	# set_name empty string clears filter
	active_set_filter = str(set_name)
	refresh_stamp_filter(true)

func create_browser_stamp_slot(stamp_visual: StampVisual, owned_count: int, free_count: int = -1, lot_count: int = 0, blocked: bool = false) -> Control:
	if free_count < 0:
		free_count = owned_count
	var stamp_slot := Control.new()
	stamp_slot.custom_minimum_size = current_stamp_slot_size
	# The top row's slots reach above the drawn stamps, over the set tags that
	# peek out above the book; only the stamp itself should catch the mouse.
	stamp_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_slot.clip_contents = false
	if owned_count <= 0:
		stamp_slot.add_child(create_unowned_stamp_group(stamp_visual))
	elif free_count <= 0 or blocked:
		stamp_slot.add_child(create_used_up_stamp_group(stamp_visual))
	else:
		stamp_slot.add_child(stamp_visual)
	stamp_slot.add_child(create_print_count_badge(owned_count, free_count, lot_count))
	stamp_slot.resized.connect(on_browser_stamp_slot_resized.bind(stamp_slot, stamp_visual))
	configure_browser_stamp_layout(stamp_slot, stamp_visual)
	return stamp_slot

## A stamp the player does not own is drawn through a CanvasGroup, so the whole
## stamp is flattened first and only then turned black and white and half
## see-through - its layers do not show through each other.
func create_unowned_stamp_group(stamp_visual: StampVisual) -> CanvasGroup:
	if unowned_stamp_material == null:
		unowned_stamp_material = ShaderMaterial.new()
		unowned_stamp_material.shader = UNOWNED_STAMP_SHADER
		unowned_stamp_material.set_shader_parameter("opacity", UNOWNED_STAMP_OPACITY)
	var group := CanvasGroup.new()
	group.name = "UnownedStampGroup"
	group.material = unowned_stamp_material
	group.add_child(stamp_visual)
	return group

## Owned, but every copy is taken: in colour, faded, through the same kind of
## group as an unowned stamp.
func create_used_up_stamp_group(stamp_visual: StampVisual) -> CanvasGroup:
	if used_up_stamp_material == null:
		used_up_stamp_material = ShaderMaterial.new()
		used_up_stamp_material.shader = UNOWNED_STAMP_SHADER
		used_up_stamp_material.set_shader_parameter("opacity", USED_UP_STAMP_OPACITY)
		used_up_stamp_material.set_shader_parameter("saturation", 1.0)
	var group := CanvasGroup.new()
	group.name = "UsedUpStampGroup"
	group.material = used_up_stamp_material
	group.add_child(stamp_visual)
	return group

func configure_browser_stamp_layout(stamp_slot: Control, stamp_visual: StampVisual) -> void:
	stamp_slot.custom_minimum_size = current_stamp_slot_size
	stamp_visual.custom_minimum_size = stamp_visual_size
	stamp_visual.size = stamp_visual_size
	var scale_factor: float = get_stamp_scale_for_slot_size(current_stamp_slot_size)
	stamp_visual.set_rest_scale(Vector2.ONE * scale_factor)
	var available_size: Vector2 = stamp_slot.size
	if available_size.x <= 0.0 or available_size.y <= 0.0:
		available_size = current_stamp_slot_size
	stamp_visual.position = (available_size - stamp_visual_size * scale_factor) * 0.5 + Vector2(0.0, browser_stamp_vertical_offset)
	update_print_count_badge_layout(stamp_slot, stamp_visual)
	update_new_badge_layout(stamp_slot, stamp_visual)

## The pill under a stamp the player owns. While every copy is free it reads
## "3 pcs" (and a lone free copy needs none); once some are in a codex or on a
## lot it reads free/owned, "1/3", with a little codex before it if a codex
## holds some of them.
func create_print_count_badge(owned_count: int, free_count: int, lot_count: int = 0) -> Control:
	var all_free: bool = free_count >= owned_count
	var badge_text: String = tr("%d pcs") % free_count if all_free else "%d/%d" % [free_count, owned_count]
	var shows_codex: bool = !all_free and owned_count - free_count - lot_count > 0
	var text_width: float = count_badge_font.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, count_badge_font_size).x if count_badge_font != null else 24.0
	if shows_codex:
		text_width += COUNT_BADGE_CODEX_GLYPH_SIZE.x + COUNT_BADGE_CODEX_GLYPH_GAP
	var badge_size := Vector2(maxf(COUNT_BADGE_HEIGHT, ceilf(text_width + COUNT_BADGE_PADDING * 2.0)), COUNT_BADGE_HEIGHT)
	var shown: bool = owned_count > 1 if all_free else owned_count > 0

	var badge := Control.new()
	badge.name = "CountBadge"
	badge.visible = shown

	badge.custom_minimum_size = badge_size
	badge.size = badge_size
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = 20

	var background := Panel.new()
	badge.add_child(background)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", create_count_badge_style())
	# A pill of ink, printed like the UI's other ink fills.
	InkStampMaterial.apply(background, true)

	var number := Control.new()
	badge.add_child(number)
	number.set_anchors_preset(Control.PRESET_FULL_RECT)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.draw.connect(func() -> void:
		draw_print_count_badge_number(number, badge_text, count_badge_font_size, shows_codex)
	)
	return badge

func create_count_badge_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = CollectionPalette.INK
	style.set_corner_radius_all(int(COUNT_BADGE_HEIGHT * 0.5))
	style.corner_detail = 12
	return style

func draw_print_count_badge_number(canvas: Control, text: String, font_size: int, with_codex_glyph: bool = false) -> void:
	if canvas == null or count_badge_font == null:
		return

	var canvas_size: Vector2 = canvas.size
	if canvas_size.x <= 0.0 or canvas_size.y <= 0.0:
		canvas_size = deck_slot_remove_button_size

	var text_size: Vector2 = count_badge_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var glyph_width: float = COUNT_BADGE_CODEX_GLYPH_SIZE.x + COUNT_BADGE_CODEX_GLYPH_GAP if with_codex_glyph else 0.0
	var ascent: float = count_badge_font.get_ascent(font_size)
	var descent: float = count_badge_font.get_descent(font_size)
	var text_height: float = ascent + descent
	var content_left: float = (canvas_size.x - text_size.x - glyph_width) * 0.5
	if with_codex_glyph:
		draw_codex_glyph(canvas, Vector2(content_left, (canvas_size.y - COUNT_BADGE_CODEX_GLYPH_SIZE.y) * 0.5), CollectionPalette.PAPER_LIGHT)
	var draw_position := Vector2(
		content_left + glyph_width,
		(canvas_size.y - text_height) * 0.5 + ascent
	)
	canvas.draw_string(count_badge_font, draw_position, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, CollectionPalette.PAPER_LIGHT)

## A codex as the drawer shows it, with rings and its fold (TopBarIcons'
## "codex"), in one colour.
func draw_codex_glyph(canvas: Control, top_left: Vector2, color: Color) -> void:
	TopBarIcons.draw_icon(canvas, "codex", Rect2(top_left, COUNT_BADGE_CODEX_GLYPH_SIZE), color, true)

## The "New" pill, as the letters screen's: ink, with the word in raised paper.
func create_new_badge() -> Control:
	var badge := PanelContainer.new()
	badge.name = "NewBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = 21
	var box := StyleBoxFlat.new()
	box.bg_color = CollectionPalette.INK
	box.set_corner_radius_all(9)
	box.corner_detail = 12
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 1
	box.content_margin_bottom = 2
	badge.add_theme_stylebox_override("panel", box)
	InkStampMaterial.apply(badge, true)
	var label := Label.new()
	label.text = tr("COLLECTION_NEW_BADGE")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme_type_variation = &"KickerLabel"
	label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	label.add_theme_color_override("font_color", CollectionPalette.PAPER_LIGHT)
	badge.add_child(label)
	return badge

## On the drawn stamp's top-right corner, hanging a little off it.
func update_new_badge_layout(stamp_slot: Control, stamp_visual: StampVisual) -> void:
	var badge: Control = stamp_slot.get_node_or_null("NewBadge") as Control
	if badge == null:
		return
	badge.size = badge.get_combined_minimum_size()
	var scaled_stamp_size: Vector2 = stamp_visual_size * stamp_visual.rest_scale
	var stamp_top_left: Vector2 = get_stamp_visual_draw_top_left(stamp_visual)
	badge.position = stamp_top_left + Vector2(
		scaled_stamp_size.x - badge.size.x + NEW_BADGE_OVERHANG_RIGHT,
		-badge.size.y * 0.5
	)

## The player has seen the print: it stops being new, and its pill fades.
func on_new_stamp_hovered(stamp_slot: Control, print_id: String) -> void:
	PlayerCollectionStore.mark_print_seen(print_id)
	if !is_instance_valid(stamp_slot):
		return
	var badge: Control = stamp_slot.get_node_or_null("NewBadge") as Control
	if badge == null:
		return
	badge.name = "NewBadgeFading"
	var tween: Tween = badge.create_tween()
	tween.tween_property(badge, "modulate:a", 0.0, NEW_BADGE_FADE_SECONDS)
	tween.tween_callback(badge.queue_free)

## The count under a stamp jumps a little when it changes.
func pop_count_badge(stamp_slot: Control) -> void:
	var badge: Control = stamp_slot.get_node_or_null("CountBadge") as Control
	if badge == null or !badge.visible:
		return
	badge.pivot_offset = badge.custom_minimum_size * 0.5
	badge.scale = Vector2.ONE
	var tween: Tween = badge.create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(badge, "scale", Vector2.ONE * COUNT_BADGE_POP_SCALE, COUNT_BADGE_POP_SECONDS * 0.4)
	tween.tween_property(badge, "scale", Vector2.ONE, COUNT_BADGE_POP_SECONDS * 0.6).set_trans(Tween.TRANS_BACK)

func update_print_count_badge_layout(stamp_slot: Control, stamp_visual: StampVisual) -> void:
	var badge: Control = stamp_slot.get_node_or_null("CountBadge") as Control
	if badge == null:
		return
	badge.size = badge.custom_minimum_size
	var scaled_stamp_size: Vector2 = stamp_visual_size * stamp_visual.rest_scale
	var stamp_top_left: Vector2 = get_stamp_visual_draw_top_left(stamp_visual)
	# Centred under the stamp with its middle on the bottom edge, so the pill
	# covers the perforation rather than the stamp's name.
	badge.position = stamp_top_left + Vector2(
		(scaled_stamp_size.x - badge.size.x) * 0.5,
		scaled_stamp_size.y - badge.size.y + COUNT_BADGE_OVERHANG
	)

func on_browser_stamp_slot_resized(stamp_slot: Control, stamp_visual: StampVisual) -> void:
	if stamp_visual != null:
		configure_browser_stamp_layout(stamp_slot, stamp_visual)

func get_stamp_scale_for_slot_size(slot_size: Vector2) -> float:
	if slot_size.x <= 0.0 or slot_size.y <= 0.0:
		return 1.0
	return minf(slot_size.x / stamp_visual_size.x, slot_size.y / stamp_visual_size.y) * stamp_slot_scale_multiplier

func get_browser_stamp_visual(node: Node) -> StampVisual:
	if node is StampVisual:
		return node as StampVisual

	for child in node.get_children():
		if child is StampVisual:
			return child as StampVisual
		# An unowned stamp sits one level down, in its greying CanvasGroup.
		if child is CanvasGroup:
			for grandchild in child.get_children():
				if grandchild is StampVisual:
					return grandchild as StampVisual

	return null

func get_hovered_stamp_visual(node: Node, mouse_position: Vector2) -> StampVisual:
	if node is StampVisual:
		var stamp_visual := node as StampVisual
		if stamp_visual.stamp != null and !stamp_visual.face_down and stamp_visual.is_visible_in_tree() and get_stamp_visual_screen_rect(stamp_visual).has_point(mouse_position):
			return stamp_visual
		return null

	for child in node.get_children():
		var hovered_stamp_visual: StampVisual = get_hovered_stamp_visual(child, mouse_position)
		if hovered_stamp_visual != null:
			return hovered_stamp_visual

	return null

func get_stamp_visual_screen_rect(stamp_visual: StampVisual) -> Rect2:
	var transform: Transform2D = stamp_visual.get_global_transform_with_canvas()
	var corner_a: Vector2 = transform * Vector2.ZERO
	var corner_b: Vector2 = transform * Vector2(stamp_visual.size.x, 0.0)
	var corner_c: Vector2 = transform * stamp_visual.size
	var corner_d: Vector2 = transform * Vector2(0.0, stamp_visual.size.y)
	var min_position := Vector2(
		minf(minf(corner_a.x, corner_b.x), minf(corner_c.x, corner_d.x)),
		minf(minf(corner_a.y, corner_b.y), minf(corner_c.y, corner_d.y))
	)
	var max_position := Vector2(
		maxf(maxf(corner_a.x, corner_b.x), maxf(corner_c.x, corner_d.x)),
		maxf(maxf(corner_a.y, corner_b.y), maxf(corner_c.y, corner_d.y))
	)
	return Rect2(min_position, max_position - min_position)

func get_stamp_visual_draw_top_left(stamp_visual: StampVisual) -> Vector2:
	var pivot: Vector2 = stamp_visual.pivot_offset
	if pivot == Vector2.ZERO:
		pivot = stamp_visual.size * 0.5
	return stamp_visual.position + pivot * (Vector2.ONE - stamp_visual.rest_scale)

func apply_layout(columns: int, stamps_per_page: int, slot_size: Vector2, horizontal_gap: int, vertical_gap: int) -> bool:
	var layout_changed: bool = columns != current_stamp_columns or stamps_per_page != current_stamps_per_page
	current_stamp_columns = columns
	current_stamps_per_page = stamps_per_page
	current_stamp_slot_size = slot_size
	current_stamp_grid_horizontal_gap = horizontal_gap
	current_stamp_grid_vertical_gap = vertical_gap
	if stamp_grid != null:
		stamp_grid.columns = current_stamp_columns
		stamp_grid.add_theme_constant_override("h_separation", horizontal_gap)
		stamp_grid.add_theme_constant_override("v_separation", vertical_gap)
		update_stamp_grid_reserved_size()
	return layout_changed

func update_stamp_grid_reserved_size() -> void:
	if stamp_grid == null:
		return
	var row_count: int = maxi(1, int(ceil(float(current_stamps_per_page) / float(maxi(1, current_stamp_columns)))))
	var reserved_height: float = current_stamp_slot_size.y * row_count + current_stamp_grid_vertical_gap * maxi(0, row_count - 1)
	stamp_grid.custom_minimum_size = Vector2(0.0, reserved_height)
	stamp_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

# Where a full page of stamps is actually drawn, relative to the grid's origin.
# configure_browser_stamp_layout() places each visual as if it scaled from its
# top-left corner, but it scales around its centre pivot, so every drawn stamp
# sits half of the shrunk size further right and down inside its slot.
func get_page_stamp_bounds() -> Rect2:
	var columns: int = maxi(1, current_stamp_columns)
	var rows: int = maxi(1, int(ceil(float(current_stamps_per_page) / float(columns))))
	var scale_factor: float = get_stamp_scale_for_slot_size(current_stamp_slot_size)
	var drawn_stamp_size: Vector2 = stamp_visual_size * scale_factor
	var first_stamp_center: Vector2 = current_stamp_slot_size * 0.5 \
		+ stamp_visual_size * (1.0 - scale_factor) * 0.5 \
		+ Vector2(0.0, browser_stamp_vertical_offset)
	var slot_pitch := Vector2(
		current_stamp_slot_size.x + current_stamp_grid_horizontal_gap,
		current_stamp_slot_size.y + current_stamp_grid_vertical_gap
	)
	var span: Vector2 = slot_pitch * Vector2(columns - 1, rows - 1) + drawn_stamp_size
	return Rect2(first_stamp_center - drawn_stamp_size * 0.5, span)

func update_existing_stamp_sizes() -> void:
	if stamp_grid == null:
		return
	for child in stamp_grid.get_children():
		var stamp_visual: StampVisual = get_browser_stamp_visual(child)
		if stamp_visual != null && child is Control:
			configure_browser_stamp_layout(child as Control, stamp_visual)

func configure_pager_buttons() -> void:
	connect_pager_button_animation(previous_button)
	connect_pager_button_animation(next_button)

func connect_pager_button_animation(button: Button) -> void:
	if button == null:
		return
	button.pivot_offset = button.custom_minimum_size * 0.5
	var callable := Callable(self, "on_pager_button_down").bind(button)
	if !button.button_down.is_connected(callable):
		button.button_down.connect(callable)

func on_pager_button_down(button: Button) -> void:
	animate_pager_button_press(button)

func animate_pager_button_press(button: Button) -> void:
	if collection == null or button == null:
		return
	if pager_button_press_tweens.has(button):
		var previous_tween: Tween = pager_button_press_tweens[button] as Tween
		if previous_tween != null and previous_tween.is_valid():
			previous_tween.kill()

	var button_size: Vector2 = button.size
	if button_size == Vector2.ZERO:
		button_size = button.custom_minimum_size
	button.pivot_offset = button_size * 0.5

	var tween: Tween = collection.create_tween()
	pager_button_press_tweens[button] = tween
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(button, "scale", Vector2.ONE * pager_button_pressed_scale, pager_button_press_in_seconds)
	tween.tween_property(button, "scale", Vector2.ONE, pager_button_press_out_seconds)

func show_previous_page() -> void:
	show_page(current_page - 1)

func show_next_page() -> void:
	show_page(current_page + 1)

func get_current_page() -> int:
	return current_page
