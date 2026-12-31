extends Control

const STAMP_VISUAL = preload("res://Scenes/StampVisual.tscn")
const PACK_CONTROLLER_SCRIPT = preload("res://Scenes/CollectionPackController.gd")
const STAMP_BROWSER_CONTROLLER_SCRIPT = preload("res://Scenes/CollectionStampBrowserController.gd")
const SAVED_DECK_LIST_CONTROLLER_SCRIPT = preload("res://Scenes/CollectionSavedDeckListController.gd")
const INTRO_CONTROLLER_SCRIPT = preload("res://Scenes/CollectionIntroController.gd")
const ELASTIC_SCROLL_SCRIPT = preload("res://Scenes/CollectionElasticScroll.gd")
const CODEX_DRAWER_SCRIPT = preload("res://Scenes/CollectionCodexDrawer.gd")
const OPEN_CODEX_SCRIPT = preload("res://Scenes/CollectionOpenCodex.gd")
const WINDOW_CLOSE_ICON: Texture2D = preload("res://ui/themes/icons/window_close.svg")
const TOP_BAR_ICON_SCRIPT = preload("res://Scripts/TopBar/TopBarIcon.gd")
const COMIC_LAMP_SCRIPT = preload("res://Scripts/Story/ComicLamp.gd")
## While a stamp is dragged the room goes a little darker and a pool of light,
## the story comic pages' lamp, lies on the codex slot it would land in.
const DRAG_LAMP_FADE_IN_SECONDS: float = 0.18
const DRAG_LAMP_FADE_OUT_SECONDS: float = 0.35
const DRAG_LAMP_MOVE_SECONDS: float = 0.2
## After a drop the light stays on the slot a moment before it goes out.
const DRAG_LAMP_LINGER_SECONDS: float = 0.2
## The 15th stamp in: the light goes over to Done and rests there.
const CODEX_READY_LIGHT_MOVE_SECONDS: float = 0.35
const CODEX_READY_LIGHT_HOLD_SECONDS: float = 0.9
## A stamp dropped into the codex comes down onto its slot like a stamp on the
## board: a touch big, a little squashed, then at rest.
const DROP_PRESS_START_SCALE: float = 1.12
const DROP_PRESS_SQUASH_SCALE: float = 0.95
const DROP_PRESS_DOWN_SECONDS: float = 0.07
const DROP_PRESS_SETTLE_SECONDS: float = 0.18
const DROP_SOUND: String = "stamp_glue"
## An opened codex's stamps glue in one after another once it is down, each
## glue a little quieter than a drop and a little different in pitch.
const CODEX_GLUE_FIRST_DELAY: float = 0.05
const CODEX_GLUE_STAGGER_SECONDS: float = 0.07
const CODEX_GLUE_VOLUME_DB: float = -5.0
const CODEX_GLUE_PITCHES: Array[float] = [1.0, 1.06, 0.95, 1.03, 0.98, 1.08]
## An album stamp let go anywhere but the codex flies back to its place.
const FLY_BACK_SECONDS: float = 0.26
## A stamp the codex cannot take shakes its head, and says why.
const REFUSAL_SOUND: String = "ui_deny"
const REFUSAL_SHAKE_OFFSETS: Array[float] = [5.0, -5.0, 3.0, -2.0, 0.0]
const REFUSAL_SHAKE_STEP_SECONDS: float = 0.05
const REFUSAL_HINT_FADE_SECONDS: float = 0.12
const REFUSAL_HINT_HOLD_SECONDS: float = 1.8
const REFUSAL_HINT_GAP: float = 6.0
## The codex's "x/15" and Done jump a little when they change.
const COUNT_POP_SCALE: float = 1.25
const COUNT_POP_SECONDS: float = 0.24
const CODEX_READY_SOUND: String = "counter_pop"
## The magnifier case leans out a little under the mouse.
const MAGNIFIER_CASE_HOVER_TILT_DEGREES: float = -4.0
const MAGNIFIER_CASE_HOVER_IN_SECONDS: float = 0.14
const MAGNIFIER_CASE_HOVER_OUT_SECONDS: float = 0.18
## The pencil after the codex name in the editor: the name can be clicked.
const RENAME_PENCIL_SIZE: float = 18.0
const RENAME_PENCIL_GAP: float = 6.0
const MAIN_MENU_SCENE = "res://Scenes/MainMenu.tscn"
const STAMP_VISUAL_SIZE: Vector2 = Vector2(168.7, 229)
const TOP_BAR_HEIGHT: int = 60
const RIGHT_COLUMN_WIDTH: int = 360
# The album (book and tabs) is drawn bigger than the frame around it so the
# stamps read better. It is scaled about the book's left edge at the tabs' top,
# and that point is moved up so the tabs start where the search row's bottom
# used to be; the book's bottom then leaves room for the control bar under it.
const ALBUM_SCALE: float = 1.1
const ALBUM_PIVOT_DESIGN: Vector2 = Vector2(336, 230)
const ALBUM_PIVOT_TARGET_DESIGN: Vector2 = Vector2(336, 174)
const BROWSER_STAMPS_PER_PAGE: int = 9
const BROWSER_STAMP_COLUMNS: int = 3
# The stamp slots grow with the album.
const BROWSER_STAMP_SLOT_SIZE: Vector2 = Vector2(128, 142) * ALBUM_SCALE
const BROWSER_STAMP_GAP: Vector2 = Vector2(8, 2) * ALBUM_SCALE
const DECK_EDIT_STAMP_SLOT_SIZE: Vector2 = Vector2(100, 140)
## The X on a stamp in the open codex sits over the stamp's top-right corner,
## its middle this far in from the corner, so most of it hangs off the stamp:
## a click a little wide of it lands on nothing rather than picking the stamp
## up (a stamp is picked up as soon as it is pressed).
const DECK_SLOT_REMOVE_BUTTON_SIZE: Vector2 = Vector2(24, 24)
const DECK_SLOT_REMOVE_BUTTON_CORNER_PULL: Vector2 = Vector2(-4.0, 4.0)
const CODEX_PAGE_GRID_HORIZONTAL_GAP: int = 8
const CODEX_PAGE_BOTTOM_SPACING: int = 2
const PAGER_BUTTON_PRESSED_SCALE: float = 0.92
const PAGER_BUTTON_PRESS_IN_SECONDS: float = 0.055
const PAGER_BUTTON_PRESS_OUT_SECONDS: float = 0.075
const CODEX_EDITOR_LIST_SPACING: int = 4
const MAX_DECK_SIZE: int = 15
const CODEX_PAGE_COUNT: int = 5
const CODEX_STAMPS_PER_PAGE: int = 3
const MAX_COPIES_PER_STAMP: int = PlayerDeckStore.MAX_COPIES_PER_STAMP
# The book art (background, tags, book, codex) is drawn on one 1919x1079 frame;
# BookStage holds it at that size and is scaled to fit the viewport, and the
# rects below are in the frame's pixels.
const BOOK_DESIGN_SIZE: Vector2 = Vector2(1919, 1079)
const BOOK_LEFT_PAGE_DESIGN_RECT: Rect2 = Rect2(410, 302, 587, 655)
const BOOK_TOP_EDGE_DESIGN_Y: float = 298.0
const BOOK_BOTTOM_EDGE_DESIGN_Y: float = 966.0
const BOOK_LEFT_EDGE_DESIGN_X: float = 336.0
const CODEX_DESIGN_RECT: Rect2 = Rect2(1202, 594, 551, 208)
const SET_TAG_NODE_NAMES: Dictionary = {
	"Animals": "AnimalsTag",
	"Flora": "FloraTag",
	"Celestials": "CelestialsTag",
	"Archetypes": "ArchetypesTag",
	"Courtyard": "CourtyardTag",
	"Structures": "StructuresTag",
}
const SET_TAG_SHADOW_SHADER = preload("res://Shaders/collection_tag_shadow.gdshader")
const SET_TAG_SHADOW_COLOR: Color = Color8(211, 213, 216)
const SET_TAG_POP_SCALE: float = 1.06
const SET_TAG_POP_IN_SECONDS: float = 0.07
const SET_TAG_POP_OUT_SECONDS: float = 0.14
## The progress line over the tags ("Állatok: 9/15 bélyeg"): from the first
## tag's left edge, this far above the tags' top.
const SET_PROGRESS_GAP_ABOVE_TAGS: float = 6.0
const SET_PROGRESS_LEFT_INSET: float = 4.0
# The search tools and the pager share one bar under the album.
const CONTROL_BAR_GAP_BELOW_BOOK: float = 8.0
const CONTROL_BAR_GAP_BEFORE_PANEL: float = 16.0
const CONTROL_BAR_BOTTOM_MARGIN: float = 6.0
const CONTROL_BAR_MIN_GAP: float = 12.0
## The search field gives up width first when a longer translation of "My
## stamps" would push the tools into the pager.
const SEARCH_FIELD_WIDTH: float = 140.0
const SEARCH_FIELD_MIN_WIDTH: float = 90.0
const PACK_NOTICE_Z_INDEX: int = 25
const DECK_PANEL_Z_INDEX: int = PACK_NOTICE_Z_INDEX + 5
const DECK_PANEL_SIDE_PADDING: float = 10.0
# How far the panel sits left of where the codex art is placed in the frame.
const DECK_PANEL_LEFT_SHIFT: float = 40.0
const DECK_PANEL_CONTENT_TOP_MARGIN: float = 12.0
## Until the drawer is laid out; then the content ends at the drawer's front
## (_layout_deck_panel).
const DECK_PANEL_CONTENT_BOTTOM_MARGIN: float = 12.0
## "My codexes" and New codex sit this far in from the panel's sides, well
## clear of the drawer's walls, and this much lower than the editor's name, so
## the quest ribbons hanging from the top bar (longest while a quest waits to
## be claimed) end above them.
const DECK_HEADER_INSET: float = 20.0
const DECK_HEADER_DROP: float = 14.0
## Room under the panel. Small enough that the drawer's front hangs below the
## book's foot, so the two lines do not run on into each other.
const DECK_PANEL_BOTTOM_MARGIN: float = 10.0
## The open codex's line on its fold (CollectionOpenCodex): this far in from
## the fold's top and bottom; Done and Cancel this tall, with this much room
## either side of their text; Done while it cannot be pressed this faint.
const CODEX_STRIP_LINE_INSET: float = 8.0
const CODEX_STRIP_LINE_SEPARATION: int = 8
const CODEX_STRIP_BUTTON_HEIGHT: float = 36.0
const CODEX_STRIP_BUTTON_PADDING: float = 13.0
const CODEX_STRIP_BUTTON_DISABLED_ALPHA: float = 0.45
## The panel is the codex drawer and drops with its sound (drawer_open). Into
## the recording: the pull (heard at DECK_PANEL_SLIDE_DELAY, while the drawer
## is still under the top bar and the screen comes in), where the drawer
## starts to drop, and the knock - the one sharp click in it - where it hits
## its stop; the jolt back follows. Half a second from start to stop.
const DRAWER_OPEN_SOUND: String = "drawer_open"
const DRAWER_OPEN_SOUND_PULL: float = 0.08
const DRAWER_OPEN_SOUND_MOVE: float = 0.58
const DRAWER_OPEN_SOUND_STOP: float = 1.08
## Louder than recorded.
const DRAWER_OPEN_VOLUME_DB: float = 3.0
## The drawer's speed at the start and at the stop, in slide lengths per slide
## time: yanked, gliding a little slower, and hitting the stop at speed, so
## the stop lands on the knock and does not creep up to it.
const DRAWER_PULL_START_SPEED: float = 1.8
const DRAWER_PULL_END_SPEED: float = 1.2
## Leaving the Collection the drawer is shut (drawer_close), louder than
## recorded.
const DRAWER_CLOSE_SOUND: String = "drawer_close"
const DRAWER_CLOSE_VOLUME_DB: float = 7.0
const DECK_PANEL_SLIDE_DELAY: float = 0.2
## At the knock the drawer is only just past its place, and jolts back.
const DECK_PANEL_SLIDE_OVERSHOOT: float = 5.0
const DECK_PANEL_BOUNCE_OFFSETS: Array[float] = [-3.0, 1.0, 0.0]
const DECK_PANEL_BOUNCE_SECONDS: Array[float] = [0.08, 0.07, 0.06]
## The pager under the album (_configure_pager_buttons).
const PAGER_HOVER_SOUND: String = "flip"
const PAGER_TURN_SOUND: String = "codex_fold"
const MAGNIFIER_SHADER = preload("res://Shaders/collection_magnifier.gdshader")
const MAGNIFIER_GLASS_TEXTURE = preload("res://Assets/glass.png")
const MAGNIFIER_CASE_CLOSED_TEXTURE = preload("res://Assets/magnifying_glass_case_closed.png")
const MAGNIFIER_CASE_OPENED_TEXTURE = preload("res://Assets/magnifying_glass_case_opened.png")
const MAGNIFIER_CASE_DEFAULT_SIZE: Vector2 = Vector2(54, 121)
const MAGNIFIER_CASE_PRESSED_SCALE: float = 0.92
const MAGNIFIER_CASE_PRESS_IN_SECONDS: float = 0.055
const MAGNIFIER_CASE_PRESS_OUT_SECONDS: float = 0.075
## The case's own sounds: case_hover_1..3 at random under the mouse, and
## case_open whenever the lens comes out of it or goes back in, by a click on
## it, a right-click or Esc, or a question that needs the mouse. The stamp
## close-up hides the lens and gives it back without them: that is the
## close-up's own move, with its own sounds.
const MAGNIFIER_CASE_HOVER_SOUND: String = "case_hover"
const MAGNIFIER_CASE_SOUND: String = "case_open"
const MAGNIFIER_LENS_SIZE: Vector2 = Vector2(220, 220)
const MAGNIFIER_ZOOM: float = 1.85
const MAGNIFIER_DISTORTION: float = 0.12
## The lens view renders a little more than the lens itself, so the rim's
## barrel distortion still has picture to sample.
const MAGNIFIER_VIEW_COVERAGE: float = 1.0 + MAGNIFIER_DISTORTION
## Render layer (layer 20) of the lens and the description beside it. The lens
## view leaves this layer out, so the lens never draws itself into itself.
const MAGNIFIER_SELF_VISIBILITY_LAYER: int = 1 << 19
const MAGNIFIER_Z_INDEX: int = 1800
const MAGNIFIER_CASE_Z_INDEX: int = MAGNIFIER_Z_INDEX + 10
const MAGNIFIER_LENS_Z_INDEX: int = MAGNIFIER_Z_INDEX + 30
const DRAGGED_STAMP_Z_INDEX: int = MAGNIFIER_LENS_Z_INDEX + 40
## The close-up: with the magnifier out, a left click on a stamp lifts it off
## the page. The room goes dark as for a pack opening, the magnifier is put
## away, and the stamp shows at twice its album size, its description and
## details beside it. The top bar's Back, a right click or Esc put it down and
## give the magnifier back.
const STAMP_CLOSEUP_Z_INDEX: int = DRAGGED_STAMP_Z_INDEX + 10
## As the pack opening's (PackOpeningOverlay.PACK_OVERLAY_DIM).
const STAMP_CLOSEUP_DIM: Color = Color(0.0, 0.0, 0.0, 0.9)
## Of the album's stamps, as they show on the page.
const STAMP_CLOSEUP_SCALE: float = 2.0
const STAMP_CLOSEUP_PANEL_WIDTH: float = 360.0
const STAMP_CLOSEUP_GAP: float = 40.0
const STAMP_CLOSEUP_OPEN_SECONDS: float = 0.3
const STAMP_CLOSEUP_CLOSE_SECONDS: float = 0.22
const STAMP_CLOSEUP_PANEL_DELAY: float = 0.1
const STAMP_CLOSEUP_PANEL_SECONDS: float = 0.2
const STAMP_CLOSEUP_PANEL_SLIDE: float = 16.0
const STAMP_CLOSEUP_OPEN_SOUND: String = "stamp_up"
## Put back down on its page as a stamp is glued down. (Not "stamp_moves": that
## file is a 93-second recording, not a single sound.)
const STAMP_CLOSEUP_CLOSE_SOUND: String = "stamp_glue"
## The drag light shades everything under the lens and the dragged stamp.
const DRAG_LAMP_Z_INDEX: int = MAGNIFIER_LENS_Z_INDEX - 10
const REFUSAL_HINT_Z_INDEX: int = DRAGGED_STAMP_Z_INDEX - 5
## The pool of light around a codex slot (100x140), in screen units.
const DRAG_LAMP_MARGIN: float = 6.0
const DRAG_LAMP_MIN_HALF_SIZE: Vector2 = Vector2(48.0, 60.0)
const DRAG_LAMP_CORNER_RADIUS: float = 34.0
const DRAG_LAMP_FEATHER: float = 70.0
const DRAG_LAMP_DUST_FADE_IN_SECONDS: float = 0.3
## A slot scrolled mostly out of the codex's view lights the codex pages whole.
const DRAG_LAMP_MIN_VISIBLE_SLOT_SHARE: float = 0.4
const MAGNIFIER_GLASS_SOURCE_SIZE: Vector2 = Vector2(337, 570)
const MAGNIFIER_GLASS_LENS_SOURCE_RECT: Rect2 = Rect2(15, 15, 305, 305)
const MAGNIFIER_GLASS_ROTATION_DEGREES: float = -36.0
const HOVER_DESCRIPTION_WIDTH: float = 300.0
# Same line as beside the dialogue panels' text in the match.
const HOVER_DESCRIPTION_LINE_WIDTH: float = 1.5
const HOVER_DESCRIPTION_LINE_COLOR: Color = CollectionPalette.INK
## Between a description and the print's details under it, and between the
## details' lines.
const STAMP_INFO_GAP: int = 8
const STAMP_INFO_LINE_GAP: int = 3
const InkStampMaterial = preload("res://Scripts/InkStamp/InkStampMaterial.gd")
const STAMP_SLOT_SCALE_MULTIPLIER: float = 0.88
const BROWSER_STAMP_VERTICAL_OFFSET: float = -12.0
const DECK_EDIT_STAMP_VERTICAL_OFFSET: float = -8.0

var is_creating_deck: bool = false
var editing_deck_id: String = ""
var selected_deck_stamps: Array = []
var dragged_print_id: String = ""
var hovered_browser_stamp_name: String = ""
var is_editing_deck_name: bool = false
## The codex being edited as it was opened, to tell whether leaving it loses
## anything (_get_editing_codex_signature).
var editing_codex_opened_signature: Array = []
var confirm_dialog: ConfirmationDialog
var confirm_dialog_action: Callable = Callable()
var deck_name_pencil: Control
## While a codex is open the album turns to its set; the tag the album was on
## before comes back when the codex closes.
var album_filter_before_editor: String = ""
## The codex's set the album last turned to ("" while the codex has none).
var album_codex_set: String = ""
var drag_lamp
var drag_lamp_fade_tween: Tween
var drag_lamp_following: bool = false
## The stamp being dragged; the light goes out if it is gone or let go some
## other way than a drop.
var drag_lamp_stamp: StampVisual
var drag_lamp_rect: Rect2 = Rect2()
## The codex slot a dragged codex stamp came from; -1 for an album stamp.
var codex_drag_from_index: int = -1
## Where an album stamp lay before it was picked up, in the Collection's
## space: its top-left corner and its scale at rest, to fly it back to.
var drag_rest_origin: Vector2 = Vector2.ZERO
var drag_rest_scale: Vector2 = Vector2.ONE
var refusal_hint: PanelContainer
var refusal_hint_label: Label
var refusal_hint_tween: Tween
## The codex's stamp count as last shown; -1 right after it opened.
var shown_codex_count: int = -1
var stamp_closeup: Control
var stamp_closeup_dim: ColorRect
var stamp_closeup_visual: StampVisual
var stamp_closeup_panel: PanelContainer
## The stamp on the page it was lifted from, and where it lies there.
var stamp_closeup_origin: StampVisual
var stamp_closeup_origin_rect: Rect2 = Rect2()
var stamp_closeup_panel_x: float = 0.0
var stamp_closeup_tween: Tween
var stamp_closeup_closing: bool = false
var magnifier_case_rest_rotation: float = 0.0
var magnifier_case_hover_tween: Tween
var codex_scroll_motion
var deck_selector_scroll_motion

var right_column: VBoxContainer
var deck_panel_frame: PanelContainer
var stamp_grid: GridContainer
var search_field: LineEdit
var owned_only_check: CheckBox
var previous_button: Button
var next_button: Button
var page_label: Label
var new_deck_button: Button
var deck_editor_back_button: Button
var deck_title_label: Label
var deck_name_display: Label
var deck_name_edit: LineEdit
var deck_list_scroll: ScrollContainer
var deck_list: VBoxContainer
var deck_stamp_scroll: ScrollContainer
var deck_stamp_list: VBoxContainer
var deck_count_label: Label
var done_button: Button
var buy_packs_button: Button
var points_label: Label
var buy_packs_panel: PanelContainer
var pack_panel: Control
var pack_inventory: Control
var pack_controller
var stamp_browser_controller
var saved_deck_list_controller
var intro_controller
var collection_background: TextureRect
var book_stage: Control
var book_image: TextureRect
var book_shadow: TextureRect
var deck_header: HBoxContainer
var deck_panel_style: StyleBoxEmpty
## The drawer the codexes lie in, drawn behind the panel's content.
var codex_drawer: Node2D
## Above the header in the list view, to drop it clear of the quest ribbons.
var deck_header_drop: Control
## The codex open in the editor, over the drawer and under the editor.
var open_codex: Node2D
var deck_panel_spacer: Control
## The open codex's line, on its fold: the set's mark, the count, the win
## rate, delete, Done and Cancel, between spacers that line it up with the fold.
var deck_footer: HBoxContainer
var strip_lead: Control
var strip_tail: Control
var strip_set_icon: TextureRect
var strip_win_rate: Label
var strip_delete_button: Button
var set_tags: Dictionary = {}
var set_tag_pop_tween: Tween
var set_progress_label: Label
var browser_tools: HBoxContainer
var pager: HBoxContainer
var deck_panel_rest_position: Vector2 = Vector2.ZERO
var deck_panel_slide_offset: float = 0.0
var deck_panel_slide_tween: Tween
var magnifier_viewport: SubViewport
var magnifier_case_button: Control
var magnifier_case_click_area: Button
var magnifier_case_closed_image: TextureRect
var magnifier_case_opened_image: TextureRect
var magnifier_case_tween: Tween
var magnifier_group: Control
var magnifier_material: ShaderMaterial
var magnifier_screen_lens: ColorRect
var hover_description_panel: PanelContainer
var hover_description_label: RichTextLabel
var hover_stamp_info: VBoxContainer
## The stamp the description panel speaks of.
var hovered_description_visual: StampVisual
var magnifier_enabled: bool = false
var magnifier_previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	randomize()
	# Binding the tags already asks the browser for its active filter.
	stamp_browser_controller = STAMP_BROWSER_CONTROLLER_SCRIPT.new()
	_bind_scene_ui()
	_setup_drag_lamp()
	_setup_elastic_scrolls()
	_setup_pack_controller()
	_setup_stamp_browser_controller()
	_setup_saved_deck_list_controller()
	_setup_intro_controller()
	_connect_viewport_resize()
	_layout_collection_scene()
	_load_stamps()
	_populate_saved_decks_list()
	_show_page(0)
	_play_deck_panel_slide_in()
	add_to_group(MouseHints.SOURCE_GROUP)

func _process(delta: float) -> void:
	_update_drag_lamp()
	_update_browser_stamp_description_hover()
	codex_scroll_motion.update(delta)
	deck_selector_scroll_motion.update(delta)
	_update_magnifier_position()

## A right-click while the magnifier is out puts it back in its case, wherever
## the mouse is; before the GUI, so a stamp under it does not take it.
func _input(event: InputEvent) -> void:
	if stamp_closeup != null:
		if _is_right_click(event) or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close_stamp_closeup()
		return
	if _turn_page_by_key(event):
		return
	if !magnifier_enabled:
		return
	# A left click on a stamp under the lens lifts it into the close-up, before
	# the stamp itself could take the click as a drag.
	if _is_left_click(event) and (pack_controller == null or !pack_controller.is_buy_packs_modal_open()):
		var clicked_visual: StampVisual = _get_stamp_visual_at((event as InputEventMouseButton).position)
		if clicked_visual != null:
			get_viewport().set_input_as_handled()
			_open_stamp_closeup(clicked_visual)
		return
	if !_is_right_click(event):
		return
	get_viewport().set_input_as_handled()
	_set_magnifier_by_hand(false)

## What the mouse buttons do here (MouseHints), where that is more than the
## control under the cursor knows: on the stamps, with the magnifier out and in
## the close-up.
func get_mouse_hint(hovered: Control, control_hint: PackedStringArray) -> PackedStringArray:
	if stamp_closeup != null:
		return MouseHints.hint(control_hint[0], "Close")
	if magnifier_enabled:
		var shop_open: bool = pack_controller != null and pack_controller.is_buy_packs_modal_open()
		var on_stamp: bool = !shop_open and _get_stamp_visual_at(get_viewport().get_mouse_position()) != null
		return MouseHints.hint("MOUSE_HINT_CLOSER" if on_stamp else control_hint[0], "MOUSE_HINT_LENS_AWAY")
	var stamp_visual := hovered as StampVisual
	if stamp_visual == null or !(_is_album_stamp_visual(stamp_visual) or deck_stamp_list.is_ancestor_of(stamp_visual)):
		return control_hint
	var left: String = ""
	if stamp_visual.draggable:
		left = "MOUSE_HINT_INTO_CODEX" if _is_album_stamp_visual(stamp_visual) else "MOUSE_HINT_DRAG"
	return MouseHints.hint(left, "MOUSE_HINT_INSPECT")

## The left and right arrows turn the album's pages as its arrows do, with the
## same press and sound. Before the GUI, so a focused button does not take
## them for focus moves; not while typing in a field, holding a stamp, with
## the pack shop or a pack opening up, or while the screen changes. At the
## first or last page the key does nothing.
func _turn_page_by_key(event: InputEvent) -> bool:
	var button: Button = null
	if event.is_action_pressed("ui_left", false, true):
		button = previous_button
	elif event.is_action_pressed("ui_right", false, true):
		button = next_button
	if button == null or !_can_turn_page_by_key():
		return false
	get_viewport().set_input_as_handled()
	if !button.disabled and button.is_visible_in_tree():
		stamp_browser_controller.animate_pager_button_press(button)
		button.pressed.emit()
	return true

func _can_turn_page_by_key() -> bool:
	if SceneTransition.is_transition_in_progress() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return false
	if pack_controller != null and (pack_controller.is_buy_packs_modal_open() or pack_controller.is_opening_pack()):
		return false
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	return !(focus_owner is LineEdit or focus_owner is TextEdit)

func _is_right_click(event: InputEvent) -> bool:
	var mouse_button := event as InputEventMouseButton
	return mouse_button != null and mouse_button.button_index == MOUSE_BUTTON_RIGHT and mouse_button.pressed

func _is_left_click(event: InputEvent) -> bool:
	var mouse_button := event as InputEventMouseButton
	return mouse_button != null and mouse_button.button_index == MOUSE_BUTTON_LEFT and mouse_button.pressed

func _open_stamp_closeup(origin: StampVisual) -> void:
	if origin == null or origin.stamp == null or stamp_closeup != null:
		return
	var in_album: bool = _is_album_stamp_visual(origin)
	stamp_closeup_origin = origin
	stamp_closeup_origin_rect = stamp_browser_controller.get_stamp_visual_screen_rect(origin)
	stamp_closeup_closing = false
	_set_magnifier_enabled(false)
	SFXManager.play(STAMP_CLOSEUP_OPEN_SOUND)

	stamp_closeup = Control.new()
	stamp_closeup.name = "StampCloseUp"
	stamp_closeup.mouse_filter = Control.MOUSE_FILTER_STOP
	stamp_closeup.z_as_relative = false
	stamp_closeup.z_index = STAMP_CLOSEUP_Z_INDEX
	# The last child: on top for the mouse as well as to the eye.
	add_child(stamp_closeup)
	stamp_closeup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	stamp_closeup_dim = ColorRect.new()
	stamp_closeup_dim.name = "Dim"
	stamp_closeup_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_closeup_dim.color = Color(STAMP_CLOSEUP_DIM, 0.0)
	stamp_closeup.add_child(stamp_closeup_dim)
	stamp_closeup_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# The stamp on the left, its text on the right, the two centred together
	# under the top bar.
	var big_scale: float = _get_album_stamp_screen_scale() * STAMP_CLOSEUP_SCALE
	var stamp_size: Vector2 = STAMP_VISUAL_SIZE * big_scale
	var view_size: Vector2 = get_viewport_rect().size
	var area := Rect2(0.0, float(TOP_BAR_HEIGHT), view_size.x, view_size.y - float(TOP_BAR_HEIGHT))
	var group_left: float = area.position.x + (area.size.x - (stamp_size.x + STAMP_CLOSEUP_GAP + STAMP_CLOSEUP_PANEL_WIDTH)) * 0.5
	var stamp_top_left := Vector2(group_left, area.get_center().y - stamp_size.y * 0.5)
	stamp_closeup_panel_x = group_left + stamp_size.x + STAMP_CLOSEUP_GAP

	stamp_closeup_panel = _create_stamp_closeup_panel(origin.stamp, origin.stamp_print, in_album)
	stamp_closeup.add_child(stamp_closeup_panel)
	stamp_closeup_panel.modulate.a = 0.0
	stamp_closeup_panel.minimum_size_changed.connect(_layout_stamp_closeup_panel)
	_layout_stamp_closeup_panel()

	stamp_closeup_visual = STAMP_VISUAL.instantiate() as StampVisual
	stamp_closeup.add_child(stamp_closeup_visual)
	stamp_closeup_visual.name = "CloseUpStamp"
	stamp_closeup_visual.size = STAMP_VISUAL_SIZE
	if origin.stamp_print != null:
		stamp_closeup_visual.set_stamp_print(origin.stamp_print)
	else:
		stamp_closeup_visual.set_stamp(origin.stamp)
	stamp_closeup_visual.set_face_down(false)
	stamp_closeup_visual.set_collection_owned(origin.collection_owned)
	stamp_closeup_visual.draggable = false
	# Under the mouse it only tilts (and a foil catches the light); it does not
	# grow past twice its size.
	stamp_closeup_visual.hover_scale = 1.0
	stamp_closeup_visual.set_hover_raise_enabled(true)
	stamp_closeup_visual.set_rest_scale(Vector2.ONE * big_scale)
	stamp_closeup_visual.set_home_position(_get_stamp_visual_position_for_draw_top_left(stamp_closeup_visual, stamp_top_left, big_scale), false)
	# It comes up from where it lies on the page, which shows it gone meanwhile.
	var start_scale: float = stamp_closeup_origin_rect.size.x / STAMP_VISUAL_SIZE.x
	stamp_closeup_visual.scale = Vector2.ONE * start_scale
	stamp_closeup_visual.position = _get_stamp_visual_position_for_draw_top_left(stamp_closeup_visual, stamp_closeup_origin_rect.position, start_scale)
	stamp_closeup_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	origin.visible = false

	stamp_closeup_tween = create_tween()
	stamp_closeup_tween.set_parallel(true)
	stamp_closeup_tween.tween_property(stamp_closeup_dim, "color:a", STAMP_CLOSEUP_DIM.a, STAMP_CLOSEUP_OPEN_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	stamp_closeup_tween.tween_property(stamp_closeup_visual, "position", stamp_closeup_visual.home_position, STAMP_CLOSEUP_OPEN_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	stamp_closeup_tween.tween_property(stamp_closeup_visual, "scale", Vector2.ONE * big_scale, STAMP_CLOSEUP_OPEN_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	stamp_closeup_tween.tween_property(stamp_closeup_panel, "modulate:a", 1.0, STAMP_CLOSEUP_PANEL_SECONDS).set_delay(STAMP_CLOSEUP_PANEL_DELAY)
	stamp_closeup_tween.tween_property(stamp_closeup_panel, "position:x", stamp_closeup_panel_x, STAMP_CLOSEUP_PANEL_SECONDS) \
		.from(stamp_closeup_panel_x + STAMP_CLOSEUP_PANEL_SLIDE).set_delay(STAMP_CLOSEUP_PANEL_DELAY) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	stamp_closeup_tween.chain().tween_callback(_on_stamp_closeup_arrived)

## Up: from now on it tilts under the mouse. A stamp not owned stays still,
## as on the page.
func _on_stamp_closeup_arrived() -> void:
	if stamp_closeup_visual != null and stamp_closeup_visual.collection_owned:
		stamp_closeup_visual.mouse_filter = Control.MOUSE_FILTER_STOP

## The album's stamps as they show on the page: the page's scale times a
## stamp's own in its slot.
func _get_album_stamp_screen_scale() -> float:
	var page_scale: float = stamp_grid.get_global_transform().get_scale().x if stamp_grid != null else 1.0
	return page_scale * stamp_browser_controller.get_stamp_scale_for_slot_size(stamp_browser_controller.current_stamp_slot_size)

## The close-up's text: the stamp's name, its description, then the same
## details as under the description beside the lens.
func _create_stamp_closeup_panel(stamp: Stamp, stamp_print: StampPrint, in_album: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "CloseUpPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(STAMP_CLOSEUP_PANEL_WIDTH, 0.0)

	var box := VBoxContainer.new()
	box.name = "CloseUpText"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", STAMP_INFO_GAP)
	panel.add_child(box)

	var title := Label.new()
	title.name = "StampName"
	title.theme_type_variation = &"TitleLabel"
	title.text = tr(stamp.stamp_name)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)

	var description: String = stamp.get_display_description().strip_edges()
	if !description.is_empty():
		var description_label := RichTextLabel.new()
		description_label.name = "Description"
		box.add_child(description_label)
		description_label.bbcode_enabled = true
		description_label.fit_content = true
		description_label.scroll_active = false
		description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		description_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		description_label.theme_type_variation = &"StampDescriptionText"
		description_label.text = DescriptionMarkup.to_bbcode(description, description_label.get_theme_font_size("normal_font_size"))

	var info := _create_stamp_info_block()
	box.add_child(info)
	_fill_stamp_info_block(info, stamp, stamp_print, in_album, true)
	return panel

## The text is as tall as it needs, centred beside the stamp; it is measured
## again whenever its wrapped text settles.
func _layout_stamp_closeup_panel() -> void:
	if stamp_closeup_panel == null or !is_instance_valid(stamp_closeup_panel):
		return
	stamp_closeup_panel.size = Vector2(STAMP_CLOSEUP_PANEL_WIDTH, 0.0)
	var view_size: Vector2 = get_viewport_rect().size
	var area_top: float = float(TOP_BAR_HEIGHT) + 12.0
	var centre_y: float = (float(TOP_BAR_HEIGHT) + view_size.y) * 0.5
	var panel_y: float = clampf(centre_y - stamp_closeup_panel.size.y * 0.5, area_top, maxf(area_top, view_size.y - stamp_closeup_panel.size.y - 12.0))
	stamp_closeup_panel.position.y = panel_y
	if stamp_closeup_tween == null or !stamp_closeup_tween.is_running():
		stamp_closeup_panel.position.x = stamp_closeup_panel_x

## Puts the stamp back down on its page and gives the magnifier back; false
## when no close-up is open. `animate` false does it at once.
func _close_stamp_closeup(animate: bool = true) -> bool:
	if stamp_closeup == null:
		return false
	if stamp_closeup_closing and animate:
		return true
	stamp_closeup_closing = true
	if stamp_closeup_tween != null and stamp_closeup_tween.is_valid():
		stamp_closeup_tween.kill()
	if !animate:
		_finish_stamp_closeup()
		return true

	SFXManager.play(STAMP_CLOSEUP_CLOSE_SOUND)
	stamp_closeup_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_closeup_visual.set_hover_raise_enabled(false)
	stamp_closeup_visual.reset_tilt_without_scale()
	var end_scale: float = stamp_closeup_origin_rect.size.x / STAMP_VISUAL_SIZE.x
	var end_position: Vector2 = _get_stamp_visual_position_for_draw_top_left(stamp_closeup_visual, stamp_closeup_origin_rect.position, end_scale)
	stamp_closeup_tween = create_tween()
	stamp_closeup_tween.set_parallel(true)
	stamp_closeup_tween.tween_property(stamp_closeup_dim, "color:a", 0.0, STAMP_CLOSEUP_CLOSE_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	stamp_closeup_tween.tween_property(stamp_closeup_panel, "modulate:a", 0.0, STAMP_CLOSEUP_CLOSE_SECONDS * 0.6)
	stamp_closeup_tween.tween_property(stamp_closeup_visual, "position", end_position, STAMP_CLOSEUP_CLOSE_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	stamp_closeup_tween.tween_property(stamp_closeup_visual, "scale", Vector2.ONE * end_scale, STAMP_CLOSEUP_CLOSE_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	stamp_closeup_tween.chain().tween_callback(_finish_stamp_closeup)
	return true

func _finish_stamp_closeup() -> void:
	if stamp_closeup_origin != null and is_instance_valid(stamp_closeup_origin):
		stamp_closeup_origin.visible = true
	if stamp_closeup != null and is_instance_valid(stamp_closeup):
		stamp_closeup.queue_free()
	stamp_closeup = null
	stamp_closeup_dim = null
	stamp_closeup_visual = null
	stamp_closeup_panel = null
	stamp_closeup_origin = null
	stamp_closeup_closing = false
	_set_magnifier_enabled(true)

## A right-click on a stamp, in the album or in the codex, takes the magnifier
## out of its case straight onto it.
func _on_stamp_magnifier_input(event: InputEvent) -> void:
	if magnifier_enabled or !dragged_print_id.is_empty() or !_is_right_click(event):
		return
	get_viewport().set_input_as_handled()
	_set_magnifier_by_hand(true)

## As a click on the case, but at once: the case's sound and press, and the
## lens out (or back) in the same frame.
func _set_magnifier_by_hand(is_enabled: bool) -> void:
	if magnifier_case_tween != null and magnifier_case_tween.is_valid():
		magnifier_case_tween.kill()
	_set_magnifier_enabled(is_enabled)
	if magnifier_case_click_area != null:
		SFXManager.play(MAGNIFIER_CASE_SOUND)
	if magnifier_case_button == null:
		return
	magnifier_case_button.pivot_offset = magnifier_case_button.size * 0.5
	magnifier_case_tween = create_tween()
	magnifier_case_tween.set_trans(Tween.TRANS_SINE)
	magnifier_case_tween.set_ease(Tween.EASE_IN_OUT)
	magnifier_case_tween.tween_property(magnifier_case_button, "scale", Vector2.ONE * MAGNIFIER_CASE_PRESSED_SCALE, MAGNIFIER_CASE_PRESS_IN_SECONDS)
	magnifier_case_tween.tween_property(magnifier_case_button, "scale", Vector2.ONE, MAGNIFIER_CASE_PRESS_OUT_SECONDS)

func _unhandled_input(event: InputEvent) -> void:
	if magnifier_enabled && event.is_action_pressed("ui_cancel"):
		_set_magnifier_by_hand(false)
		get_viewport().set_input_as_handled()
		return
	if pack_controller != null and pack_controller.is_buy_packs_modal_open():
		if event is InputEventMouseButton or event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
			return
	if codex_scroll_motion.handle_unhandled_wheel(event) or deck_selector_scroll_motion.handle_unhandled_wheel(event):
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if magnifier_enabled:
		Input.set_mouse_mode(magnifier_previous_mouse_mode)

func _connect_viewport_resize() -> void:
	var resize_callable := Callable(self, "_on_viewport_size_changed")
	if !get_viewport().size_changed.is_connected(resize_callable):
		get_viewport().size_changed.connect(_on_viewport_size_changed)

func _connect_once(signal_value: Signal, callable: Callable) -> void:
	if !signal_value.is_connected(callable):
		signal_value.connect(callable)

func _setup_pack_controller() -> void:
	pack_controller = PACK_CONTROLLER_SCRIPT.new()
	pack_controller.bind({
		"collection": self,
		"points_label": points_label,
		"buy_packs_panel": buy_packs_panel,
		"pack_notice_panel": pack_panel,
		"pack_inventory": pack_inventory,
		"book_node": book_image,
	}, Callable(self, "_on_pack_opened"))

func _setup_elastic_scrolls() -> void:
	# The page editor scrolls while a codex is being made, the codex list otherwise.
	codex_scroll_motion = ELASTIC_SCROLL_SCRIPT.new(deck_stamp_scroll, deck_stamp_list,
		func() -> bool: return is_creating_deck and deck_stamp_scroll.visible)
	deck_selector_scroll_motion = ELASTIC_SCROLL_SCRIPT.new(deck_list_scroll, deck_list,
		func() -> bool: return !is_creating_deck and deck_list_scroll.visible)

func _setup_stamp_browser_controller() -> void:
	stamp_browser_controller.bind({
		"collection": self,
		"stamp_grid": stamp_grid,
		"search_field": search_field,
		"owned_only_check": owned_only_check,
		"previous_button": previous_button,
		"next_button": next_button,
		"page_label": page_label,
		"count_badge_font": get_theme_font("font", &"FieldLabel"),
		"count_badge_font_size": get_theme_font_size("font_size", &"FieldLabel"),
		"stamp_visual_size": STAMP_VISUAL_SIZE,
		"stamp_slot_scale_multiplier": STAMP_SLOT_SCALE_MULTIPLIER,
		"browser_stamp_vertical_offset": BROWSER_STAMP_VERTICAL_OFFSET,
		"deck_slot_remove_button_size": DECK_SLOT_REMOVE_BUTTON_SIZE,
		"pager_button_pressed_scale": PAGER_BUTTON_PRESSED_SCALE,
		"pager_button_press_in_seconds": PAGER_BUTTON_PRESS_IN_SECONDS,
		"pager_button_press_out_seconds": PAGER_BUTTON_PRESS_OUT_SECONDS,
		"clear_hover_callback": Callable(self, "_clear_browser_stamp_description"),
		"update_deck_editor_callback": Callable(self, "_update_deck_editor_state"),
		"stamp_mouse_entered_callback": Callable(self, "_on_browser_stamp_mouse_entered"),
		"stamp_mouse_exited_callback": Callable(self, "_on_browser_stamp_mouse_exited"),
		"stamp_drag_started_callback": Callable(self, "_on_stamp_drag_started"),
		"stamp_drag_released_callback": Callable(self, "_on_stamp_drag_released"),
		"deck_stamp_display_name_provider": Callable(self, "_get_deck_stamp_display_name"),
		"free_count_provider": Callable(self, "_get_album_free_count"),
		"stamp_blocked_reason_provider": Callable(self, "_get_album_stamp_blocked_reason"),
		"stamp_input_callback": Callable(self, "_on_album_stamp_input"),
	})
	stamp_browser_controller.apply_layout(
		BROWSER_STAMP_COLUMNS,
		BROWSER_STAMPS_PER_PAGE,
		BROWSER_STAMP_SLOT_SIZE,
		roundi(BROWSER_STAMP_GAP.x),
		roundi(BROWSER_STAMP_GAP.y)
	)
	_configure_pager_buttons()

func _setup_saved_deck_list_controller() -> void:
	saved_deck_list_controller = SAVED_DECK_LIST_CONTROLLER_SCRIPT.new()
	saved_deck_list_controller.bind({
		"collection": self,
		"deck_list": deck_list,
		"stamp_visual_size": STAMP_VISUAL_SIZE,
		"max_deck_size": MAX_DECK_SIZE,
		"reset_scroll_callback": Callable(deck_selector_scroll_motion, "reset"),
		"edit_deck_callback": Callable(self, "_open_saved_codex"),
		"editor_back_callback": Callable(self, "_on_deck_editor_back_pressed"),
		"print_for_deck_stamp_provider": Callable(self, "_get_print_for_deck_stamp"),
		"confirm_callback": Callable(self, "_ask_to_confirm"),
		"codex_size": _get_codex_row_size(),
		"codex_drawer": codex_drawer,
	})
	if open_codex != null:
		open_codex.bind({
			"panel": deck_panel_frame,
			"right_column": right_column,
			"drawer": codex_drawer,
			"list_controller": saved_deck_list_controller,
			"list_parts": [deck_header, deck_list_scroll],
			"editor_parts": [deck_name_display, deck_stamp_scroll, deck_footer],
			"list_scroll": deck_list_scroll,
			"list_scroll_reset": Callable(deck_selector_scroll_motion, "reset"),
			"glue_callback": Callable(self, "_glue_in_codex_stamps"),
		})
	_setup_codex_strip_line()

## The open codex's line on its fold (CollectionOpenCodex), built from the
## editor's footer: the set's mark, the count and the win rate as the codex
## shows them in the list, then delete, Done and Cancel as paper buttons on
## the black. Spacers at the ends line it up with the fold
## (_apply_deck_panel_margins).
func _setup_codex_strip_line() -> void:
	if deck_footer == null or saved_deck_list_controller == null:
		return
	deck_footer.alignment = BoxContainer.ALIGNMENT_BEGIN
	deck_footer.add_theme_constant_override("separation", CODEX_STRIP_LINE_SEPARATION)
	strip_lead = _ensure_strip_spacer("StripLead")
	deck_footer.move_child(strip_lead, 0)
	strip_set_icon = deck_footer.get_node_or_null("StripSetIcon") as TextureRect
	if strip_set_icon == null:
		strip_set_icon = saved_deck_list_controller.create_set_icon([])
		strip_set_icon.name = "StripSetIcon"
		deck_footer.add_child(strip_set_icon)
	deck_footer.move_child(strip_set_icon, 1)
	deck_footer.move_child(deck_count_label, 2)
	deck_count_label.custom_minimum_size = Vector2.ZERO
	deck_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_count_label.theme_type_variation = &"CodexRowCountLabel"
	strip_win_rate = deck_footer.get_node_or_null("StripWinRate") as Label
	if strip_win_rate == null:
		strip_win_rate = Label.new()
		strip_win_rate.name = "StripWinRate"
		strip_win_rate.theme_type_variation = &"CodexRowCountLabel"
		strip_win_rate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		strip_win_rate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		strip_win_rate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		strip_win_rate.mouse_filter = Control.MOUSE_FILTER_PASS
		deck_footer.add_child(strip_win_rate)
	deck_footer.move_child(strip_win_rate, 3)
	strip_delete_button = deck_footer.get_node_or_null("StripDeleteButton") as Button
	if strip_delete_button == null:
		strip_delete_button = saved_deck_list_controller.create_circle_icon_button(SAVED_DECK_LIST_CONTROLLER_SCRIPT.DELETE_ICON, tr("Delete codex"))
		strip_delete_button.name = "StripDeleteButton"
		deck_footer.add_child(strip_delete_button)
		_connect_once(strip_delete_button.pressed, Callable(self, "_on_strip_delete_pressed"))
	deck_footer.move_child(strip_delete_button, 4)
	deck_footer.move_child(done_button, 5)
	deck_footer.move_child(deck_editor_back_button, 6)
	for button in [done_button, deck_editor_back_button]:
		_style_codex_strip_button(button)
	strip_tail = _ensure_strip_spacer("StripTail")
	deck_footer.move_child(strip_tail, deck_footer.get_child_count() - 1)
	deck_footer.visible = is_creating_deck

func _ensure_strip_spacer(spacer_name: String) -> Control:
	var spacer := deck_footer.get_node_or_null(spacer_name) as Control
	if spacer == null:
		spacer = Control.new()
		spacer.name = spacer_name
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		deck_footer.add_child(spacer)
	return spacer

## A paper pill like the codex's delete button, its text in ink in every
## state; when it cannot be pressed it keeps its shape and goes faint
## (_update_deck_editor_state).
func _style_codex_strip_button(button: Button) -> void:
	button.theme_type_variation = &"CodexIconButton"
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for colour_name in [&"font_pressed_color", &"font_hover_pressed_color", &"font_disabled_color"]:
		button.add_theme_color_override(colour_name, UiPalette.INK)
	button.add_theme_stylebox_override(&"disabled", button.get_theme_stylebox(&"normal", &"CodexIconButton"))
	var font: Font = button.get_theme_font(&"font")
	var font_size: int = button.get_theme_font_size(&"font_size")
	var text_width: float = font.get_string_size(tr(button.text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x if font != null else 48.0
	button.custom_minimum_size = Vector2(ceilf(text_width + CODEX_STRIP_BUTTON_PADDING * 2.0), CODEX_STRIP_BUTTON_HEIGHT)

func _setup_intro_controller() -> void:
	intro_controller = INTRO_CONTROLLER_SCRIPT.new()
	var drawn_nodes: Array = [collection_background, book_image]
	drawn_nodes.append_array(set_tags.values())
	drawn_nodes.append(magnifier_case_closed_image)
	intro_controller.bind({
		"collection": self,
		"drawn_nodes": drawn_nodes,
		"fill_only_nodes": [book_shadow],
		"late_nodes": [stamp_grid, browser_tools, pager, pack_panel, set_progress_label],
	})
	intro_controller.prepare()

func _bind_set_tags() -> void:
	set_tags.clear()
	if book_stage == null:
		return
	for set_id in SET_TAG_NODE_NAMES:
		var tag := book_stage.get_node_or_null(str(SET_TAG_NODE_NAMES[set_id])) as TextureButton
		if tag == null:
			continue
		set_tags[set_id] = tag
		var tag_material := ShaderMaterial.new()
		tag_material.shader = SET_TAG_SHADOW_SHADER
		tag_material.set_shader_parameter("shadow_color", SET_TAG_SHADOW_COLOR)
		tag_material.set_shader_parameter("shadow_start", _get_set_tag_shadow_start(tag))
		tag.material = tag_material
		tag.focus_mode = Control.FOCUS_NONE
		tag.tooltip_text = tr(set_id)
		MouseHints.set_hint(tag, set_id)
		_build_set_tag_click_mask(tag)
		_connect_once(tag.pressed, Callable(self, "_on_set_tag_pressed").bind(set_id))
	_hide_empty_set_tags()
	_apply_set_tag_states()

## A set with no stamp in the game - a demo leaves whole sets out - has no tag;
## the others move up into the first places.
func _hide_empty_set_tags() -> void:
	var sets: Dictionary = {}
	for stamp in StampLibrary.all_stamps.values():
		sets[(stamp as Stamp).Set] = true
	var places: Array[float] = []
	for tag in set_tags.values():
		places.append((tag as Control).position.x)
	for set_id in set_tags.keys():
		var tag: Control = set_tags[set_id]
		tag.visible = sets.has(set_id)
		if tag.visible:
			tag.position.x = places.pop_front()
		else:
			set_tags.erase(set_id)

# The shade covers the lower third of the part of the tag that still shows
# above the book's top edge.
func _get_set_tag_shadow_start(tag: Control) -> float:
	if tag.size.y <= 0.0:
		return 1.0
	var visible_height: float = BOOK_TOP_EDGE_DESIGN_Y - tag.position.y
	var shadow_top: float = BOOK_TOP_EDGE_DESIGN_Y - visible_height / 3.0
	return clampf((shadow_top - tag.position.y) / tag.size.y, 0.0, 1.0)

# A tag only reacts where it shows above the book's top edge. Below that it is
# either hidden behind the book or, when pulled in front, lies over the page
# where the top row of stamps sits.
func _build_set_tag_click_mask(tag: TextureButton) -> void:
	if tag.texture_normal == null:
		return
	var image: Image = tag.texture_normal.get_image()
	if image == null or tag.size.y <= 0.0:
		return
	if image.is_compressed():
		image.decompress()

	var click_mask := BitMap.new()
	click_mask.create_from_image_alpha(image)
	var visible_rows: int = clampi(int(round((BOOK_TOP_EDGE_DESIGN_Y - tag.position.y) / tag.size.y * image.get_height())), 0, image.get_height())
	click_mask.set_bit_rect(Rect2i(0, visible_rows, image.get_width(), image.get_height() - visible_rows), false)
	tag.texture_click_mask = click_mask

func _on_set_tag_pressed(set_id: String) -> void:
	var next_filter: String = "" if stamp_browser_controller.active_set_filter == set_id else set_id
	stamp_browser_controller.set_active_set_filter(next_filter)
	_apply_set_tag_states()
	if set_tags.has(next_filter):
		_play_set_tag_pop(set_tags[next_filter] as Control)

func _apply_set_tag_states() -> void:
	if book_stage == null or book_image == null:
		return
	var active_filter: String = stamp_browser_controller.active_set_filter
	for set_id in set_tags:
		var tag: TextureButton = set_tags[set_id]
		var is_active: bool = set_id == active_filter
		var tag_material := tag.material as ShaderMaterial
		if tag_material != null:
			tag_material.set_shader_parameter("shadow_amount", 0.0 if is_active else 1.0)
		if is_active:
			book_stage.move_child(tag, book_stage.get_child_count() - 1)
			continue
		tag.scale = Vector2.ONE
		if tag.get_index() > book_image.get_index():
			book_stage.move_child(tag, book_image.get_index())

## A caption line over the tags: how much of the chosen set (or of the whole
## collection) the player has, and whether its free copies make a codex.
func _setup_set_progress_label() -> void:
	set_progress_label = Label.new()
	set_progress_label.name = "SetProgressLabel"
	set_progress_label.theme_type_variation = &"CaptionLabel"
	set_progress_label.add_theme_color_override("font_color", CollectionPalette.INK_SOFT)
	# PASS, so the line's tooltip shows; it covers nothing else.
	set_progress_label.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(set_progress_label)
	# Among the album's own tools, under the panels that open over the album.
	if browser_tools != null:
		move_child(set_progress_label, browser_tools.get_index() + 1)

func _refresh_set_progress() -> void:
	if set_progress_label == null or stamp_browser_controller == null:
		return
	var progress: Dictionary = stamp_browser_controller.get_set_progress()
	for set_id in set_tags:
		(set_tags[set_id] as Control).tooltip_text = _get_set_progress_text(set_id, progress.get(set_id, {}))

	var active_set: String = stamp_browser_controller.active_set_filter
	var active_progress: Dictionary = progress.get(active_set, {})
	var text: String = _get_set_progress_text(active_set, active_progress)
	var tooltip: String = ""
	# Whether the free copies make a new codex; a codex is of one set, and
	# while one is being edited its own copies blur the count.
	if !active_set.is_empty() and !is_creating_deck and !active_progress.is_empty():
		var missing: int = MAX_DECK_SIZE - int(active_progress.get("codex_slots", 0))
		if missing <= 0:
			text += " · " + tr("SET_PROGRESS_CODEX_READY")
		else:
			text += " · " + tr("SET_PROGRESS_CODEX_SHORT").format({"count": missing})
		tooltip = tr("SET_PROGRESS_CODEX_TOOLTIP").format({"size": MAX_DECK_SIZE, "max": MAX_COPIES_PER_STAMP})
	set_progress_label.text = text
	set_progress_label.tooltip_text = tooltip
	_layout_set_progress_label()

## "Állatok: 9/15 bélyeg", or the whole collection's for no set.
func _get_set_progress_text(set_id: String, progress: Dictionary) -> String:
	var values: Dictionary = {
		"set": tr(set_id),
		"owned": int(progress.get("owned", 0)),
		"total": int(progress.get("total", 0)),
	}
	return tr("SET_PROGRESS_ALL").format(values) if set_id.is_empty() else tr("SET_PROGRESS").format(values)

func _layout_set_progress_label() -> void:
	if set_progress_label == null or set_tags.is_empty():
		return
	var tags_top_left := Vector2(INF, INF)
	for tag in set_tags.values():
		tags_top_left.x = minf(tags_top_left.x, (tag as Control).position.x)
		tags_top_left.y = minf(tags_top_left.y, (tag as Control).position.y)
	var anchor: Vector2 = _album_to_screen(tags_top_left)
	var label_size: Vector2 = set_progress_label.get_combined_minimum_size()
	set_progress_label.size = label_size
	set_progress_label.position = Vector2(
		anchor.x + SET_PROGRESS_LEFT_INSET,
		anchor.y - SET_PROGRESS_GAP_ABOVE_TAGS - label_size.y
	).round()

func _play_set_tag_pop(tag: Control) -> void:
	if tag == null:
		return
	if set_tag_pop_tween != null and set_tag_pop_tween.is_valid():
		set_tag_pop_tween.kill()
	tag.pivot_offset = Vector2(tag.size.x * 0.5, tag.size.y)
	tag.scale = Vector2.ONE
	set_tag_pop_tween = create_tween()
	set_tag_pop_tween.set_trans(Tween.TRANS_SINE)
	set_tag_pop_tween.set_ease(Tween.EASE_OUT)
	set_tag_pop_tween.tween_property(tag, "scale", Vector2.ONE * SET_TAG_POP_SCALE, SET_TAG_POP_IN_SECONDS)
	set_tag_pop_tween.tween_property(tag, "scale", Vector2.ONE, SET_TAG_POP_OUT_SECONDS)

func _bind_scene_ui() -> void:
	_bind_book_stage()
	deck_panel_frame = $DeckPanelFrame
	# The panel is the codex drawer: its art (CollectionCodexDrawer) is drawn
	# behind the panel's content, so the panel itself draws nothing.
	deck_panel_style = StyleBoxEmpty.new()
	deck_panel_style.content_margin_left = DECK_PANEL_SIDE_PADDING
	deck_panel_style.content_margin_right = DECK_PANEL_SIDE_PADDING
	deck_panel_style.content_margin_top = TOP_BAR_HEIGHT + DECK_PANEL_CONTENT_TOP_MARGIN
	deck_panel_style.content_margin_bottom = DECK_PANEL_CONTENT_BOTTOM_MARGIN
	deck_panel_frame.add_theme_stylebox_override("panel", deck_panel_style)
	codex_drawer = deck_panel_frame.get_node_or_null("CodexDrawer") as Node2D
	if codex_drawer == null:
		codex_drawer = CODEX_DRAWER_SCRIPT.new()
		deck_panel_frame.add_child(codex_drawer)
		deck_panel_frame.move_child(codex_drawer, 0)
	open_codex = deck_panel_frame.get_node_or_null("OpenCodex") as Node2D
	if open_codex == null:
		open_codex = OPEN_CODEX_SCRIPT.new()
		deck_panel_frame.add_child(open_codex)
		deck_panel_frame.move_child(open_codex, codex_drawer.get_index() + 1)
	# The packs peek out from behind the codex panel, never across it.
	deck_panel_frame.z_as_relative = false
	deck_panel_frame.z_index = DECK_PANEL_Z_INDEX
	right_column = $DeckPanelFrame/RightColumn
	browser_tools = $BrowserTools
	_setup_set_progress_label()
	stamp_grid = $StampGrid
	stamp_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owned_only_check = $BrowserTools/OwnedOnlyCheck
	search_field = $BrowserTools/SearchField
	pager = $Pager
	previous_button = $Pager/PreviousButton
	page_label = $Pager/PageLabel
	next_button = $Pager/NextButton
	MouseHints.set_hint(previous_button, "MOUSE_HINT_PREVIOUS_PAGE")
	MouseHints.set_hint(next_button, "MOUSE_HINT_NEXT_PAGE")
	deck_header = $DeckPanelFrame/RightColumn/DeckHeader
	_setup_deck_header_place()
	new_deck_button = $DeckPanelFrame/RightColumn/DeckHeader/NewDeckButton
	deck_editor_back_button = $DeckPanelFrame/RightColumn/DeckFooter/DeckEditorBackButton
	deck_name_edit = $DeckPanelFrame/RightColumn/DeckNameEdit
	_ensure_deck_name_display()
	deck_list_scroll = $DeckPanelFrame/RightColumn/DeckListScroll
	# Codex rows are drawn at the codex art's width; a scrollbar would squeeze them.
	deck_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	deck_list = $DeckPanelFrame/RightColumn/DeckListScroll/DeckList
	deck_list.mouse_filter = Control.MOUSE_FILTER_PASS
	deck_stamp_scroll = $DeckPanelFrame/RightColumn/DeckStampScroll
	deck_stamp_list = $DeckPanelFrame/RightColumn/DeckStampScroll/DeckStampList
	deck_stamp_list.add_theme_constant_override("separation", CODEX_EDITOR_LIST_SPACING)
	deck_count_label = $DeckPanelFrame/RightColumn/DeckFooter/DeckCountLabel
	done_button = $DeckPanelFrame/RightColumn/DeckFooter/DoneButton
	deck_footer = $DeckPanelFrame/RightColumn/DeckFooter
	# The list ends at the drawer's front, the editor at the open codex's fold.
	deck_panel_spacer = right_column.get_node_or_null("DeckPanelSpacer") as Control
	if deck_panel_spacer != null:
		deck_panel_spacer.visible = false
	GlobalTopBar.show_collection(Callable(self, "_on_back_pressed"), Callable(self, "_on_buy_packs_pressed"))
	buy_packs_button = GlobalTopBar.get_button("buy_packs")
	if buy_packs_button != null:
		buy_packs_button.set_meta("sfx_click", "buy_packs_window_opening")
	points_label = GlobalTopBar.points_label
	pack_panel = $PackNoticePanel
	pack_inventory = $PackNoticePanel/PackNoticeRoot/PackInventory
	# The pack controller builds the shop window inside this panel.
	buy_packs_panel = $BuyPacksPanel
	deck_title_label = get_node_or_null("DeckPanelFrame/RightColumn/DeckHeader/DeckTitle") as Label
	if deck_title_label != null:
		deck_title_label.text = tr("My codexes")
	new_deck_button.text = "+ " + tr("New codex")
	deck_name_edit.placeholder_text = tr("Codex name")
	_configure_pack_notice_panel()
	_setup_hover_description_panel()

	_connect_once(owned_only_check.toggled, Callable(self, "_on_owned_only_toggled"))
	_connect_once(search_field.text_changed, Callable(self, "_on_search_text_changed"))
	_connect_once(previous_button.pressed, Callable(self, "_on_previous_pressed"))
	_connect_once(next_button.pressed, Callable(self, "_on_next_pressed"))
	_connect_once(new_deck_button.pressed, Callable(self, "_on_new_deck_pressed"))
	_connect_once(deck_editor_back_button.pressed, Callable(self, "_on_cancel_codex_edit_pressed"))
	_connect_once(deck_name_display.gui_input, Callable(self, "_on_deck_name_display_gui_input"))
	_connect_once(deck_name_edit.text_changed, Callable(self, "_on_deck_name_changed"))
	_connect_once(deck_name_edit.text_submitted, Callable(self, "_on_deck_name_edit_submitted"))
	_connect_once(deck_name_edit.focus_exited, Callable(self, "_finish_deck_name_edit"))
	_connect_once(done_button.pressed, Callable(self, "_on_done_pressed"))
	_connect_once(deck_stamp_scroll.resized, Callable(self, "_on_deck_stamp_scroll_resized"))

	buy_packs_panel.visible = false
	deck_list_scroll.clip_contents = true
	deck_list.clip_contents = false
	deck_stamp_scroll.visible = false
	deck_stamp_scroll.clip_contents = true
	deck_stamp_list.clip_contents = false
	deck_name_edit.visible = false
	deck_editor_back_button.visible = false
	deck_count_label.visible = false
	done_button.visible = false
	_setup_magnifier()


## The header is centred at the codexes' width less the inset (see
## _layout_deck_panel), with a spacer above it for the drop.
func _setup_deck_header_place() -> void:
	if deck_header == null or right_column == null:
		return
	deck_header.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	deck_header_drop = right_column.get_node_or_null("DeckHeaderDrop") as Control
	if deck_header_drop == null:
		deck_header_drop = Control.new()
		deck_header_drop.name = "DeckHeaderDrop"
		deck_header_drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_column.add_child(deck_header_drop)
		right_column.move_child(deck_header_drop, deck_header.get_index())
	# The column's own gap below the spacer is part of the drop.
	var column_gap: float = float(right_column.get_theme_constant(&"separation"))
	deck_header_drop.custom_minimum_size = Vector2(0.0, maxf(0.0, DECK_HEADER_DROP - column_gap))

func _configure_pager_buttons() -> void:
	stamp_browser_controller.configure_pager_buttons()
	# The arrow art is black; re-ink and stamp it like the UI's other ink - a
	# disc of ink, so with the fill's specks. PagerArrowButton keeps the icon
	# colours raised paper, not ink, so the theme's ink does not darken the
	# arrow's light chevron first.
	for button in [previous_button, next_button]:
		if button == null:
			continue
		InkStampMaterial.apply(button, true, true)
		button.theme_type_variation = &"PagerArrowButton"
		# The album's pages riffle under the mouse (flip_1..4, as on the codexes
		# and the main menu's Collection button) and turn as the board's codex
		# does (codex_fold_1..5). UIButtonSoundHook plays them.
		button.set_meta("sfx_hover", PAGER_HOVER_SOUND)
		button.set_meta("sfx_click", PAGER_TURN_SOUND)

func _configure_pack_notice_panel() -> void:
	if pack_panel == null:
		return
	pack_panel.clip_contents = false
	pack_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	pack_panel.z_as_relative = false
	pack_panel.z_index = PACK_NOTICE_Z_INDEX

	var pack_root := pack_panel.get_node_or_null("PackNoticeRoot") as Control
	if pack_root == null:
		return
	pack_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pack_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pack_root.mouse_filter = Control.MOUSE_FILTER_PASS

	if pack_inventory != null:
		pack_inventory.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pack_inventory.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pack_inventory.mouse_filter = Control.MOUSE_FILTER_PASS
		pack_inventory.clip_contents = false

func _setup_hover_description_panel() -> void:
	if hover_description_panel == null or !is_instance_valid(hover_description_panel):
		hover_description_panel = PanelContainer.new()
		hover_description_panel.name = "HoverDescriptionPanel"
		hover_description_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hover_description_panel.custom_minimum_size = Vector2(HOVER_DESCRIPTION_WIDTH, 0.0)
		hover_description_panel.z_as_relative = false
		hover_description_panel.z_index = MAGNIFIER_Z_INDEX + 12
		hover_description_panel.visible = false
		add_child(hover_description_panel)
		# A paper fade from the left, starting in the old panel colour.
		hover_description_panel.theme_type_variation = &"StampDescriptionPanel"
		hover_description_panel.draw.connect(_draw_hover_description_line)
		# The text decides the height; refit whenever it changes what it needs.
		hover_description_panel.minimum_size_changed.connect(_on_hover_description_minimum_size_changed)

		# The description, and under it what the player has of the print.
		var description_box := VBoxContainer.new()
		description_box.name = "DescriptionBox"
		description_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		description_box.add_theme_constant_override("separation", STAMP_INFO_GAP)
		hover_description_panel.add_child(description_box)

		hover_description_label = RichTextLabel.new()
		description_box.add_child(hover_description_label)
		hover_description_label.bbcode_enabled = true
		hover_description_label.fit_content = true
		hover_description_label.scroll_active = false
		var panel_style: StyleBox = hover_description_panel.get_theme_stylebox("panel")
		hover_description_label.custom_minimum_size = Vector2(HOVER_DESCRIPTION_WIDTH - panel_style.get_margin(SIDE_LEFT) - panel_style.get_margin(SIDE_RIGHT), 0.0)
		hover_description_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hover_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hover_description_label.theme_type_variation = &"StampDescriptionText"
		hover_stamp_info = _create_stamp_info_block()
		description_box.add_child(hover_stamp_info)
	elif hover_description_label == null or !is_instance_valid(hover_description_label):
		var labels: Array[Node] = hover_description_panel.find_children("*", "RichTextLabel", true, false)
		hover_description_label = labels[0] as RichTextLabel if !labels.is_empty() else null
		hover_stamp_info = hover_description_panel.find_child("StampInfo", true, false) as VBoxContainer

func _draw_hover_description_line() -> void:
	hover_description_panel.draw_rect(Rect2(0.0, 0.0, HOVER_DESCRIPTION_LINE_WIDTH, hover_description_panel.size.y), HOVER_DESCRIPTION_LINE_COLOR)

func _on_hover_description_minimum_size_changed() -> void:
	if hover_description_panel != null and hover_description_panel.visible:
		_layout_hover_description_panel()

func _layout_hover_description_panel() -> void:
	if hover_description_panel == null or !is_instance_valid(hover_description_panel):
		return

	# Asking for no height lets the panel settle at what its text needs.
	hover_description_panel.size = Vector2(HOVER_DESCRIPTION_WIDTH, 0.0)
	var panel_size: Vector2 = hover_description_panel.size
	var viewport_size: Vector2 = get_viewport_rect().size
	var target_position := Vector2(74.0, TOP_BAR_HEIGHT + 22.0)
	if magnifier_enabled and magnifier_group != null and is_instance_valid(magnifier_group):
		target_position = magnifier_group.position + Vector2(MAGNIFIER_LENS_SIZE.x + 12.0, 8.0)
		if target_position.x + panel_size.x > viewport_size.x - 12.0:
			target_position.x = magnifier_group.position.x - panel_size.x - 12.0
	elif magnifier_case_button != null and is_instance_valid(magnifier_case_button):
		var case_size := magnifier_case_button.size
		if case_size == Vector2.ZERO:
			case_size = MAGNIFIER_CASE_DEFAULT_SIZE
		target_position = magnifier_case_button.position + Vector2(case_size.x + 12.0, -2.0)

	target_position.x = clampf(target_position.x, 12.0, maxf(12.0, viewport_size.x - panel_size.x - 12.0))
	target_position.y = clampf(target_position.y, TOP_BAR_HEIGHT + 8.0, maxf(TOP_BAR_HEIGHT + 8.0, viewport_size.y - panel_size.y - 12.0))
	hover_description_panel.position = target_position

func _bind_book_stage() -> void:
	collection_background = get_node_or_null("CollectionBackground") as TextureRect
	book_stage = get_node_or_null("BookStage") as Control
	if book_stage == null:
		return
	book_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book_image = book_stage.get_node_or_null("BookImage") as TextureRect
	book_shadow = book_stage.get_node_or_null("BookShadow") as TextureRect
	_layout_book_stage()
	_bind_set_tags()

func _get_book_fit_scale() -> float:
	var viewport_size: Vector2 = get_viewport_rect().size
	return minf(viewport_size.x / BOOK_DESIGN_SIZE.x, viewport_size.y / BOOK_DESIGN_SIZE.y)

func _get_book_origin() -> Vector2:
	return ((get_viewport_rect().size - BOOK_DESIGN_SIZE * _get_book_fit_scale()) * 0.5).round()

func _design_to_screen(design_point: Vector2) -> Vector2:
	return _get_book_origin() + design_point * _get_book_fit_scale()

## Where a point of the book art lands once the album is scaled up.
func _album_to_screen(design_point: Vector2) -> Vector2:
	return _design_to_screen(ALBUM_PIVOT_TARGET_DESIGN + (design_point - ALBUM_PIVOT_DESIGN) * ALBUM_SCALE)

func _album_rect_to_screen(design_rect: Rect2) -> Rect2:
	return Rect2(_album_to_screen(design_rect.position), design_rect.size * _get_book_fit_scale() * ALBUM_SCALE)

func _get_codex_row_size() -> Vector2:
	return (CODEX_DESIGN_RECT.size * _get_book_fit_scale()).round()

func _layout_collection_scene() -> void:
	_layout_book_stage()
	_layout_stamp_browser()
	_layout_deck_panel()

func _layout_book_stage() -> void:
	if book_stage == null:
		return
	book_stage.size = BOOK_DESIGN_SIZE
	book_stage.scale = Vector2.ONE * _get_book_fit_scale() * ALBUM_SCALE
	book_stage.position = _album_to_screen(Vector2.ZERO)

# The stamps sit centred on the book's left page.
func _layout_stamp_browser() -> void:
	var page_rect: Rect2 = _album_rect_to_screen(BOOK_LEFT_PAGE_DESIGN_RECT)
	if stamp_grid != null:
		var stamp_bounds: Rect2 = stamp_browser_controller.get_page_stamp_bounds()
		stamp_grid.position = (page_rect.get_center() - stamp_bounds.get_center()).round()
	_layout_control_bar()
	_layout_set_progress_label()

# "My stamps", the search field and the pager share one bar under the
# album: the tools from the book's left edge, the pager up against the codex
# panel.
func _layout_control_bar() -> void:
	if browser_tools == null or pager == null:
		return
	var bar_left: float = _album_to_screen(Vector2(BOOK_LEFT_EDGE_DESIGN_X, 0.0)).x
	var bar_right: float = _get_deck_panel_left() - CONTROL_BAR_GAP_BEFORE_PANEL
	var pager_size: Vector2 = pager.get_combined_minimum_size()
	if search_field != null:
		search_field.custom_minimum_size.x = SEARCH_FIELD_WIDTH
		var overflow: float = browser_tools.get_combined_minimum_size().x + CONTROL_BAR_MIN_GAP + pager_size.x - (bar_right - bar_left)
		if overflow > 0.0:
			search_field.custom_minimum_size.x = maxf(SEARCH_FIELD_MIN_WIDTH, SEARCH_FIELD_WIDTH - overflow)
	var tools_size: Vector2 = browser_tools.get_combined_minimum_size()
	var bar_height: float = maxf(tools_size.y, pager_size.y)
	var book_bottom: float = _album_to_screen(Vector2(0.0, BOOK_BOTTOM_EDGE_DESIGN_Y)).y
	var bar_top: float = minf(book_bottom + CONTROL_BAR_GAP_BELOW_BOOK, get_viewport_rect().size.y - bar_height - CONTROL_BAR_BOTTOM_MARGIN)
	browser_tools.size = tools_size
	browser_tools.position = Vector2(bar_left, bar_top + (bar_height - tools_size.y) * 0.5).round()
	pager.size = pager_size
	pager.position = Vector2(bar_right - pager_size.x, bar_top + (bar_height - pager_size.y) * 0.5).round()

# The codex panel follows the codex art's place in the book frame horizontally
# and runs from behind the global top bar down to the bottom margin.
func _layout_deck_panel() -> void:
	if deck_panel_frame == null:
		return
	var codex_width: float = _get_codex_row_size().x
	var panel_size := Vector2(
		codex_width + DECK_PANEL_SIDE_PADDING * 2.0,
		maxf(0.0, get_viewport_rect().size.y - DECK_PANEL_BOTTOM_MARGIN)
	)
	if right_column != null:
		right_column.custom_minimum_size = Vector2(codex_width, 0.0)
	if deck_header != null:
		deck_header.custom_minimum_size.x = maxf(0.0, codex_width - DECK_HEADER_INSET * 2.0)
	# Codex rows built from now on take the new size.
	if saved_deck_list_controller != null:
		saved_deck_list_controller.codex_size = _get_codex_row_size()
	deck_panel_frame.custom_minimum_size = Vector2(panel_size.x, 0.0)
	deck_panel_frame.size = panel_size
	# The drawer fills the panel; the codexes go out of sight behind its front.
	if codex_drawer != null:
		codex_drawer.fit_panel(panel_size)
	_apply_deck_panel_margins()
	if open_codex != null:
		open_codex.refit()
	deck_panel_rest_position = Vector2(_get_deck_panel_left(), 0.0)
	_apply_deck_panel_slide_offset()

## The list runs from below the top bar to the drawer's front, where the
## codexes go out of sight. The editor runs from below the open codex's rings
## to its fold, and its line (the footer) lies on the fold.
func _apply_deck_panel_margins() -> void:
	if deck_panel_style == null or deck_panel_frame == null:
		return
	var panel_height: float = deck_panel_frame.size.y
	if !is_creating_deck or open_codex == null:
		deck_panel_style.content_margin_top = TOP_BAR_HEIGHT + DECK_PANEL_CONTENT_TOP_MARGIN
		var list_bottom: float = codex_drawer.get_front_top() if codex_drawer != null else panel_height - DECK_PANEL_CONTENT_BOTTOM_MARGIN
		deck_panel_style.content_margin_bottom = maxf(0.0, panel_height - list_bottom)
		return
	var strip: Rect2 = open_codex.get_open_strip_rect()
	deck_panel_style.content_margin_top = open_codex.get_editor_top()
	deck_panel_style.content_margin_bottom = maxf(0.0, panel_height - strip.end.y + CODEX_STRIP_LINE_INSET)
	if deck_footer == null:
		return
	deck_footer.custom_minimum_size.y = maxf(0.0, strip.size.y - CODEX_STRIP_LINE_INSET * 2.0)
	var line: Vector2 = open_codex.get_open_line_span()
	var column_left: float = deck_panel_style.content_margin_left
	var column_right: float = deck_panel_frame.size.x - deck_panel_style.content_margin_right
	var gap: float = float(deck_footer.get_theme_constant(&"separation"))
	if strip_lead != null:
		strip_lead.custom_minimum_size.x = maxf(0.0, line.x - column_left - gap)
	if strip_tail != null:
		strip_tail.custom_minimum_size.x = maxf(0.0, column_right - line.y - gap)

## The panel's left edge: where the codex art sits in the book frame, nudged
## a little left.
func _get_deck_panel_left() -> float:
	return roundf(_design_to_screen(CODEX_DESIGN_RECT.position).x - DECK_PANEL_SIDE_PADDING - DECK_PANEL_LEFT_SHIFT)

func _apply_deck_panel_slide_offset() -> void:
	if deck_panel_frame != null:
		deck_panel_frame.position = deck_panel_rest_position + Vector2(0.0, deck_panel_slide_offset)

func _set_deck_panel_slide_offset(value: float) -> void:
	deck_panel_slide_offset = value
	_apply_deck_panel_slide_offset()

# The panel drops out from under the global top bar like a drawer pulled open,
# with the drawer's sound: after the sound's pull, one quick slide just past
# its rest position, timed to hit the stop on the sound's knock, then a jolt
# back.
func _play_deck_panel_slide_in() -> void:
	if deck_panel_frame == null:
		return
	if deck_panel_slide_tween != null and deck_panel_slide_tween.is_valid():
		deck_panel_slide_tween.kill()

	var hidden_offset: float = -maxf(0.0, deck_panel_frame.size.y - TOP_BAR_HEIGHT)
	var slide_callable := Callable(self, "_set_deck_panel_slide_offset")
	_set_deck_panel_slide_offset(hidden_offset)
	# The first frames after a scene change can be long (loading, shader
	# warm-up) and would swallow most of the drop; start once they are through.
	await get_tree().process_frame
	await get_tree().process_frame
	if !is_inside_tree():
		return
	# The drawn parts of the room draw themselves while the panel drops.
	if intro_controller != null:
		intro_controller.play(DECK_PANEL_SLIDE_DELAY)
	deck_panel_slide_tween = create_tween()
	deck_panel_slide_tween.tween_interval(maxf(0.0, DECK_PANEL_SLIDE_DELAY - DRAWER_OPEN_SOUND_PULL))
	deck_panel_slide_tween.tween_callback(SFXManager.play_pitched.bind(DRAWER_OPEN_SOUND, 1.0, DRAWER_OPEN_VOLUME_DB))
	deck_panel_slide_tween.tween_interval(DRAWER_OPEN_SOUND_MOVE)
	deck_panel_slide_tween.tween_method(_set_deck_panel_pull.bind(hidden_offset), 0.0, 1.0, DRAWER_OPEN_SOUND_STOP - DRAWER_OPEN_SOUND_MOVE)
	var previous_offset: float = DECK_PANEL_SLIDE_OVERSHOOT
	for index in range(DECK_PANEL_BOUNCE_OFFSETS.size()):
		var next_offset: float = DECK_PANEL_BOUNCE_OFFSETS[index]
		deck_panel_slide_tween.tween_method(slide_callable, previous_offset, next_offset, DECK_PANEL_BOUNCE_SECONDS[index]) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		previous_offset = next_offset

## `progress` of the drawer's pull (0 to 1, even in time) puts the panel
## between `hidden_offset` and just past its rest position. The pull is a
## cubic from DRAWER_PULL_START_SPEED to DRAWER_PULL_END_SPEED.
func _set_deck_panel_pull(progress: float, hidden_offset: float) -> void:
	var t: float = clampf(progress, 0.0, 1.0)
	var t2: float = t * t
	var t3: float = t2 * t
	var pulled: float = (t3 - 2.0 * t2 + t) * DRAWER_PULL_START_SPEED + (3.0 * t2 - 2.0 * t3) + (t3 - t2) * DRAWER_PULL_END_SPEED
	_set_deck_panel_slide_offset(lerpf(hidden_offset, DECK_PANEL_SLIDE_OVERSHOOT, pulled))

func _setup_magnifier() -> void:
	# The lens shows a second render of the room's own canvas, zoomed in around
	# the lens, rather than the finished screen stretched: the stamps are drawn
	# again from their full-size art, so their detail is really there.
	if magnifier_viewport == null or !is_instance_valid(magnifier_viewport):
		magnifier_viewport = SubViewport.new()
		magnifier_viewport.name = "MagnifierView"
		magnifier_viewport.world_2d = get_viewport().find_world_2d()
		magnifier_viewport.canvas_cull_mask = 0xFFFFFFFF ^ MAGNIFIER_SELF_VISIBILITY_LAYER
		magnifier_viewport.transparent_bg = true
		magnifier_viewport.disable_3d = true
		magnifier_viewport.gui_disable_input = true
		magnifier_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(magnifier_viewport)

	if magnifier_material == null:
		magnifier_material = ShaderMaterial.new()
		magnifier_material.shader = MAGNIFIER_SHADER
		magnifier_material.set_shader_parameter("lens_texture", magnifier_viewport.get_texture())
		magnifier_material.set_shader_parameter("coverage", MAGNIFIER_VIEW_COVERAGE)
		magnifier_material.set_shader_parameter("distortion", MAGNIFIER_DISTORTION)
		magnifier_material.set_shader_parameter("edge_feather", 0.025)
		magnifier_material.set_shader_parameter("glass_tint", Color(0.9, 0.97, 1.0, 0.12))

	if magnifier_group == null or !is_instance_valid(magnifier_group):
		magnifier_group = Control.new()
		magnifier_group.name = "MagnifierLens"
		magnifier_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		magnifier_group.clip_contents = false
		magnifier_group.size = MAGNIFIER_LENS_SIZE
		magnifier_group.z_as_relative = false
		magnifier_group.z_index = MAGNIFIER_LENS_Z_INDEX
		magnifier_group.visible = false
		magnifier_group.visibility_layer = MAGNIFIER_SELF_VISIBILITY_LAYER
		add_child(magnifier_group)
		_build_magnifier_lens_visuals()
	if hover_description_panel != null and is_instance_valid(hover_description_panel):
		hover_description_panel.visibility_layer = MAGNIFIER_SELF_VISIBILITY_LAYER

	_bind_magnifier_case_button()
	_sync_magnifier_z_order()

	_layout_magnifier_case_button()
	_set_magnifier_enabled(magnifier_enabled)

func _sync_magnifier_z_order() -> void:
	if magnifier_case_button != null and is_instance_valid(magnifier_case_button):
		magnifier_case_button.z_as_relative = false
		magnifier_case_button.z_index = MAGNIFIER_CASE_Z_INDEX
	if magnifier_group != null and is_instance_valid(magnifier_group):
		magnifier_group.z_as_relative = false
		magnifier_group.z_index = MAGNIFIER_LENS_Z_INDEX

func _bind_magnifier_case_button() -> void:
	magnifier_case_button = $MagnifierCaseButton
	magnifier_case_closed_image = magnifier_case_button.get_node_or_null("ClosedImage") as TextureRect
	magnifier_case_opened_image = magnifier_case_button.get_node_or_null("OpenedImage") as TextureRect
	magnifier_case_click_area = magnifier_case_button.get_node_or_null("ClickArea") as Button

	if magnifier_case_closed_image != null:
		magnifier_case_closed_image.texture = MAGNIFIER_CASE_CLOSED_TEXTURE
		magnifier_case_closed_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if magnifier_case_opened_image != null:
		magnifier_case_opened_image.texture = MAGNIFIER_CASE_OPENED_TEXTURE
		magnifier_case_opened_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if magnifier_case_click_area != null:
		magnifier_case_click_area.tooltip_text = tr("Magnifier")
		magnifier_case_click_area.flat = true
		magnifier_case_click_area.focus_mode = Control.FOCUS_NONE
		magnifier_case_click_area.set_meta("sfx_hover", MAGNIFIER_CASE_HOVER_SOUND)
		magnifier_case_click_area.set_meta("sfx_click", MAGNIFIER_CASE_SOUND)
		_connect_once(magnifier_case_click_area.pressed, Callable(self, "_on_magnifier_case_pressed"))
		_connect_once(magnifier_case_click_area.mouse_entered, Callable(self, "_set_magnifier_case_hovered").bind(true))
		_connect_once(magnifier_case_click_area.mouse_exited, Callable(self, "_set_magnifier_case_hovered").bind(false))

	magnifier_case_rest_rotation = magnifier_case_button.rotation
	magnifier_case_button.z_as_relative = false
	magnifier_case_button.z_index = MAGNIFIER_CASE_Z_INDEX
	magnifier_case_button.pivot_offset = magnifier_case_button.size * 0.5
	_set_magnifier_case_opened(magnifier_enabled)

func _build_magnifier_lens_visuals() -> void:
	if magnifier_group == null:
		return

	for child in magnifier_group.get_children():
		magnifier_group.remove_child(child)
		child.queue_free()

	var lens := ColorRect.new()
	magnifier_group.add_child(lens)
	lens.name = "LensShader"
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.color = Color.WHITE
	lens.size = MAGNIFIER_LENS_SIZE
	lens.material = magnifier_material
	lens.z_index = 1
	magnifier_screen_lens = lens

	var glass_scale: float = MAGNIFIER_LENS_SIZE.x / MAGNIFIER_GLASS_LENS_SOURCE_RECT.size.x
	var glass_overlay := TextureRect.new()
	magnifier_group.add_child(glass_overlay)
	glass_overlay.name = "GlassOverlay"
	glass_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass_overlay.texture = MAGNIFIER_GLASS_TEXTURE
	glass_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glass_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glass_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	glass_overlay.size = MAGNIFIER_GLASS_SOURCE_SIZE * glass_scale
	glass_overlay.position = -MAGNIFIER_GLASS_LENS_SOURCE_RECT.position * glass_scale
	glass_overlay.pivot_offset = (MAGNIFIER_GLASS_LENS_SOURCE_RECT.position + MAGNIFIER_GLASS_LENS_SOURCE_RECT.size * 0.5) * glass_scale
	glass_overlay.rotation = deg_to_rad(MAGNIFIER_GLASS_ROTATION_DEGREES)
	glass_overlay.z_index = 3

func _layout_magnifier_case_button() -> void:
	if magnifier_case_button == null:
		return

	if magnifier_case_button.size == Vector2.ZERO:
		magnifier_case_button.size = MAGNIFIER_CASE_DEFAULT_SIZE
	magnifier_case_button.pivot_offset = magnifier_case_button.size * 0.5
	if hover_description_panel != null and hover_description_panel.visible:
		_layout_hover_description_panel()

func _on_magnifier_case_pressed() -> void:
	if magnifier_case_button == null:
		return

	var next_enabled := !magnifier_enabled
	if magnifier_case_tween != null and magnifier_case_tween.is_valid():
		magnifier_case_tween.kill()

	magnifier_case_button.pivot_offset = magnifier_case_button.size * 0.5
	magnifier_case_tween = create_tween()
	magnifier_case_tween.set_trans(Tween.TRANS_SINE)
	magnifier_case_tween.set_ease(Tween.EASE_IN_OUT)
	magnifier_case_tween.tween_property(magnifier_case_button, "scale", Vector2.ONE * MAGNIFIER_CASE_PRESSED_SCALE, MAGNIFIER_CASE_PRESS_IN_SECONDS)
	magnifier_case_tween.tween_callback(func():
		_set_magnifier_case_opened(next_enabled)
		_set_magnifier_enabled(next_enabled)
	)
	magnifier_case_tween.tween_property(magnifier_case_button, "scale", Vector2.ONE, MAGNIFIER_CASE_PRESS_OUT_SECONDS)

## The case leans out a little under the mouse, and back when it leaves. Its
## press is a scale, so the two never fight.
func _set_magnifier_case_hovered(is_hovered: bool) -> void:
	if magnifier_case_button == null:
		return
	if magnifier_case_hover_tween != null and magnifier_case_hover_tween.is_valid():
		magnifier_case_hover_tween.kill()
	var target_rotation: float = magnifier_case_rest_rotation + (deg_to_rad(MAGNIFIER_CASE_HOVER_TILT_DEGREES) if is_hovered else 0.0)
	magnifier_case_hover_tween = create_tween()
	magnifier_case_hover_tween.set_trans(Tween.TRANS_BACK if is_hovered else Tween.TRANS_SINE)
	magnifier_case_hover_tween.set_ease(Tween.EASE_OUT)
	magnifier_case_hover_tween.tween_property(magnifier_case_button, "rotation", target_rotation,
		MAGNIFIER_CASE_HOVER_IN_SECONDS if is_hovered else MAGNIFIER_CASE_HOVER_OUT_SECONDS)

func _set_magnifier_case_opened(is_opened: bool) -> void:
	if magnifier_case_closed_image != null and is_instance_valid(magnifier_case_closed_image):
		magnifier_case_closed_image.visible = !is_opened
	if magnifier_case_opened_image != null and is_instance_valid(magnifier_case_opened_image):
		magnifier_case_opened_image.visible = is_opened

func _set_magnifier_enabled(is_enabled: bool) -> void:
	var was_enabled: bool = magnifier_enabled
	if is_enabled && !was_enabled:
		magnifier_previous_mouse_mode = Input.get_mouse_mode()

	magnifier_enabled = is_enabled
	_sync_magnifier_z_order()
	_set_magnifier_case_opened(is_enabled)
	if magnifier_group != null:
		magnifier_group.visible = is_enabled
	if magnifier_viewport != null:
		magnifier_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_enabled else SubViewport.UPDATE_DISABLED

	_sync_album_stamp_tooltips()
	if is_enabled:
		if !was_enabled:
			Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		_update_magnifier_position(true)
		_update_browser_stamp_description_hover()
	elif was_enabled:
		Input.set_mouse_mode(magnifier_previous_mouse_mode)
		_clear_browser_stamp_description()

func _update_magnifier_position(force_update: bool = false) -> void:
	if !magnifier_enabled && !force_update:
		return
	if magnifier_group == null or magnifier_material == null:
		return

	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var mouse_position: Vector2 = get_viewport().get_mouse_position()
	var half_lens_size: Vector2 = MAGNIFIER_LENS_SIZE * 0.5
	var lens_position: Vector2 = mouse_position - half_lens_size
	lens_position.x = clampf(lens_position.x, 0.0, maxf(0.0, viewport_size.x - MAGNIFIER_LENS_SIZE.x))
	lens_position.y = clampf(lens_position.y, TOP_BAR_HEIGHT, maxf(TOP_BAR_HEIGHT, viewport_size.y - MAGNIFIER_LENS_SIZE.y))
	magnifier_group.position = lens_position

	_sync_magnifier_view(lens_position + half_lens_size)
	if hover_description_panel != null and hover_description_panel.visible:
		_layout_hover_description_panel()

## Points the lens view at the screen point under the lens centre. The view is
## rendered at the window's real pixel density, and its transform starts from
## the screen's own canvas transform, so what the lens shows stays exactly
## over what is beneath it - also during the scene-change zoom.
func _sync_magnifier_view(lens_center: Vector2) -> void:
	if magnifier_viewport == null:
		return
	var pixel_scale: float = maxf(1.0, float(get_window().size.x) / maxf(1.0, get_viewport_rect().size.x))
	var view_size := Vector2i((MAGNIFIER_LENS_SIZE * MAGNIFIER_VIEW_COVERAGE * pixel_scale).ceil())
	if magnifier_viewport.size != view_size:
		magnifier_viewport.size = view_size
	var zoom_into_view := Transform2D(0.0, Vector2.ONE * MAGNIFIER_ZOOM * pixel_scale, 0.0, Vector2(view_size) * 0.5)
	magnifier_viewport.canvas_transform = zoom_into_view * Transform2D(0.0, -lens_center) * get_viewport().canvas_transform

func _load_stamps() -> void:
	stamp_browser_controller.load_stamps()

func _on_buy_packs_pressed() -> void:
	_close_stamp_closeup(false)
	# Its button stays pressed while the shop is open; a second click is nothing.
	if pack_controller != null and !pack_controller.is_buy_packs_modal_open():
		pack_controller.show_buy_packs()

func _on_pack_opened(_rewards: Array[StampPrint], has_new_stamps: bool) -> void:
	# A codex that was short of a stamp can be whole now. Copies of stamps the
	# player already had change only the album's counts.
	if has_new_stamps:

		_populate_saved_decks_list()
	_update_deck_editor_state()
	_refresh_stamp_filter(false)

func _show_page(page_index: int) -> void:
	stamp_browser_controller.show_page(page_index)

func _refresh_stamp_filter(reset_page: bool = true) -> void:
	stamp_browser_controller.refresh_stamp_filter(reset_page)

func _get_stamp_scale_for_slot_size(slot_size: Vector2) -> float:
	return stamp_browser_controller.get_stamp_scale_for_slot_size(slot_size)

func _get_browser_stamp_visual(node: Node) -> StampVisual:
	return stamp_browser_controller.get_browser_stamp_visual(node)

func _get_hovered_stamp_visual(node: Node, mouse_position: Vector2) -> StampVisual:
	return stamp_browser_controller.get_hovered_stamp_visual(node, mouse_position)

func _on_viewport_size_changed() -> void:
	_layout_collection_scene()
	stamp_browser_controller.update_existing_stamp_sizes()
	_sync_deck_stamp_list_width()
	_layout_magnifier_case_button()
	_update_magnifier_position(true)
	_layout_hover_description_panel()

func _on_deck_stamp_scroll_resized() -> void:
	_sync_deck_stamp_list_width()

func _sync_deck_stamp_list_width() -> void:
	if deck_stamp_scroll == null or deck_stamp_list == null:
		return
	var content_width: float = deck_stamp_scroll.size.x
	if content_width <= 0.0:
		content_width = right_column.size.x if right_column != null else float(RIGHT_COLUMN_WIDTH)
	content_width = maxf(0.0, content_width)
	deck_stamp_list.custom_minimum_size = Vector2(content_width, deck_stamp_list.custom_minimum_size.y)
	for child in deck_stamp_list.get_children():
		if child is Control and child.has_meta("codex_page_grid_wrapper"):
			var wrapper := child as Control
			wrapper.custom_minimum_size = Vector2(content_width, DECK_EDIT_STAMP_SLOT_SIZE.y)

func _on_previous_pressed() -> void:
	stamp_browser_controller.show_previous_page()

func _on_next_pressed() -> void:
	stamp_browser_controller.show_next_page()

func _on_search_text_changed(_new_text: String) -> void:
	_refresh_stamp_filter(true)

func _on_owned_only_toggled(_pressed: bool) -> void:
	_refresh_stamp_filter(true)

func _ensure_deck_name_display() -> void:
	if deck_name_edit == null:
		return
	var parent := deck_name_edit.get_parent()
	if parent == null:
		return
	deck_name_display = parent.get_node_or_null("DeckNameDisplay") as Label
	if deck_name_display == null:
		deck_name_display = Label.new()
		deck_name_display.name = "DeckNameDisplay"
		parent.add_child(deck_name_display)
		parent.move_child(deck_name_display, deck_name_edit.get_index())
	_configure_deck_name_display()

func _configure_deck_name_display() -> void:
	if deck_name_display == null:
		return
	deck_name_display.custom_minimum_size = Vector2(0.0, 40.0)
	deck_name_display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_name_display.visible = false
	deck_name_display.mouse_filter = Control.MOUSE_FILTER_STOP
	deck_name_display.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	deck_name_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_name_display.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deck_name_display.clip_text = true
	deck_name_display.tooltip_text = tr("CODEX_RENAME_TOOLTIP")
	MouseHints.set_hint_source(deck_name_display, func() -> PackedStringArray:
		return MouseHints.hint("MOUSE_HINT_RENAME" if is_creating_deck else ""))
	if deck_name_pencil == null:
		deck_name_pencil = TOP_BAR_ICON_SCRIPT.new("pencil", RENAME_PENCIL_SIZE, UiPalette.INK, true)
		deck_name_pencil.name = "RenamePencil"
		deck_name_display.add_child(deck_name_pencil)
		_connect_once(deck_name_display.resized, Callable(self, "_layout_deck_name_pencil"))
	_sync_deck_name_display()

## A codex the player has not named takes its set's name with the first free
## number ("Állatok 3") as soon as it holds a stamp, and keeps following its set
## until the player types a name. Before its first stamp it shows a faded "New".
func _sync_deck_name_display() -> void:
	if deck_name_display == null or deck_name_edit == null:
		return
	var name_text: String = deck_name_edit.text.strip_edges()
	var has_name: bool = true
	if !name_text.is_empty():
		deck_name_display.text = name_text
	elif _get_selected_deck_sets().size() == 1:
		deck_name_display.text = _get_generated_codex_name()
	else:
		deck_name_display.text = tr("New")
		has_name = false
	deck_name_display.theme_type_variation = &"CodexNameLabel" if has_name else &"CodexNamePlaceholderLabel"
	_layout_deck_name_pencil()

## Right after the name's text, which stays centred like the page titles under
## it; a name too long for the panel keeps the pencil inside the panel's edge.
func _layout_deck_name_pencil() -> void:
	if deck_name_pencil == null or deck_name_display == null:
		return
	var font: Font = deck_name_display.get_theme_font("font")
	var font_size: int = deck_name_display.get_theme_font_size("font_size")
	var text_width: float = font.get_string_size(deck_name_display.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x if font != null else 0.0
	var pencil_size := Vector2.ONE * RENAME_PENCIL_SIZE
	var label_size: Vector2 = deck_name_display.size
	var text_left: float = (label_size.x - text_width) * 0.5
	deck_name_pencil.size = pencil_size
	deck_name_pencil.position = Vector2(
		clampf(text_left + text_width + RENAME_PENCIL_GAP, 0.0, maxf(0.0, label_size.x - pencil_size.x)),
		(label_size.y - pencil_size.y) * 0.5
	).round()

## The name a codex gets when the player gives it none: its set's, with the
## first number no other codex uses ("Animals 2").
func _get_generated_codex_name() -> String:
	var deck_sets: Array[String] = _get_selected_deck_sets()
	var base_name: String = tr(deck_sets[0]) if deck_sets.size() == 1 else tr("New")
	var taken_names: Array[String] = []
	for deck in PlayerDeckStore.list_decks():
		if deck is Dictionary and str(deck.get("deck_id", "")) != editing_deck_id:
			taken_names.append(PlayerDeckStore.get_deck_display_name(deck))
	var number: int = 1
	while taken_names.has("%s %d" % [base_name, number]):
		number += 1
	return "%s %d" % [base_name, number]

func _on_deck_name_display_gui_input(event: InputEvent) -> void:
	if !is_creating_deck:
		return
	if !(event is InputEventMouseButton):
		return
	var mouse_button := event as InputEventMouseButton
	if mouse_button.button_index != MOUSE_BUTTON_LEFT or !mouse_button.pressed:
		return
	accept_event()
	_start_deck_name_edit()

func _start_deck_name_edit() -> void:
	if !is_creating_deck:
		return
	# The name shown is the one to change, the set's own included.
	if deck_name_edit.text.strip_edges().is_empty() and _get_selected_deck_sets().size() == 1:
		deck_name_edit.text = _get_generated_codex_name()
	is_editing_deck_name = true
	_update_deck_editor_state()
	call_deferred("_focus_deck_name_edit")

func _focus_deck_name_edit() -> void:
	if deck_name_edit == null or !deck_name_edit.visible:
		return
	deck_name_edit.grab_focus()
	deck_name_edit.select_all()

func _finish_deck_name_edit() -> void:
	if !is_editing_deck_name:
		return
	is_editing_deck_name = false
	# Left as the set's name it was given, it goes on following the set; a
	# codex opened with a name of its own keeps it.
	var opened_name: String = str(editing_codex_opened_signature[0]) if !editing_codex_opened_signature.is_empty() else ""
	if opened_name.is_empty() and _get_selected_deck_sets().size() == 1 and deck_name_edit.text.strip_edges() == _get_generated_codex_name():
		deck_name_edit.text = ""
	_sync_deck_name_display()
	_update_deck_editor_state()

func _on_deck_name_edit_submitted(_new_text: String) -> void:
	_finish_deck_name_edit()

## New codex: an empty codex comes up out of the drawer and opens
## (CollectionOpenCodex), the editor coming on once the list is out of sight.
func _on_new_deck_pressed() -> void:
	if is_creating_deck or _is_codex_moving():
		return
	if open_codex == null:
		_start_new_codex()
		return
	open_codex.open({}, null, Callable(self, "_start_new_codex"))

## A codex in the list was clicked: it rises out of the drawer and opens.
func _open_saved_codex(deck_data: Dictionary) -> void:
	if is_creating_deck or _is_codex_moving():
		return
	if open_codex == null:
		_on_edit_deck_pressed(deck_data)
		return
	var row: Control = saved_deck_list_controller.find_deck_row(str(deck_data.get("deck_id", "")))
	open_codex.open(deck_data, row, Callable(self, "_on_edit_deck_pressed").bind(deck_data))

## While the codex opens or closes, the editor's buttons wait.
func _is_codex_moving() -> bool:
	return open_codex != null and open_codex.is_busy()

func _start_new_codex() -> void:
	_lend_album_to_codex()
	is_creating_deck = true
	editing_deck_id = ""
	is_editing_deck_name = false
	selected_deck_stamps.clear()
	_ensure_selected_deck_slots()
	dragged_print_id = ""
	deck_name_edit.text = ""
	_sync_deck_name_display()
	_refresh_selected_deck_stamps()
	_reset_codex_scroll()
	editing_codex_opened_signature = _get_editing_codex_signature()
	shown_codex_count = -1
	_update_deck_editor_state()
	_show_page(stamp_browser_controller.get_current_page())

## A codex opens on its first page, wherever the last one was left.
func _reset_codex_scroll() -> void:
	deck_stamp_scroll.scroll_vertical = 0
	codex_scroll_motion.reset()

## Cancel closes the codex; changes that were not saved are asked about first.
func _on_cancel_codex_edit_pressed() -> void:
	if _is_codex_moving():
		return
	if !_has_unsaved_codex_changes():
		_on_deck_editor_back_pressed()
		return
	_ask_to_confirm(tr("CODEX_DISCARD_TITLE"), tr("CODEX_DISCARD_TEXT"), tr("CODEX_DISCARD_OK"), tr("CODEX_KEEP_EDITING"),
		Callable(self, "_on_deck_editor_back_pressed"))

func _has_unsaved_codex_changes() -> bool:
	return is_creating_deck and _get_editing_codex_signature() != editing_codex_opened_signature

## The codex being edited, slot by slot, and its name: what saving it would keep.
func _get_editing_codex_signature() -> Array:
	var signature: Array = [deck_name_edit.text.strip_edges()]
	_ensure_selected_deck_slots()
	for deck_stamp in selected_deck_stamps:
		signature.append(StampPrintLibrary.resolve_print_id_alias(str(deck_stamp.get("print_id", ""))) if deck_stamp is Dictionary else "")
	return signature

## Asks before something that cannot be undone: deleting a codex, or leaving
## one with changes that were not saved. `action` runs only on the OK.
func _ask_to_confirm(title_text: String, body_text: String, ok_text: String, cancel_text: String, action: Callable) -> void:
	if confirm_dialog == null:
		confirm_dialog = ConfirmationDialog.new()
		confirm_dialog.exclusive = true
		add_child(confirm_dialog)
		confirm_dialog.confirmed.connect(_on_confirm_dialog_confirmed)
		confirm_dialog.canceled.connect(func() -> void: confirm_dialog_action = Callable())
	# The lens hides the mouse; the question needs it.
	if magnifier_enabled:
		_set_magnifier_by_hand(false)
	confirm_dialog_action = action
	confirm_dialog.title = title_text
	confirm_dialog.dialog_text = body_text
	confirm_dialog.ok_button_text = ok_text
	confirm_dialog.cancel_button_text = cancel_text
	confirm_dialog.popup_centered()

func _on_confirm_dialog_confirmed() -> void:
	var action: Callable = confirm_dialog_action
	confirm_dialog_action = Callable()
	if action.is_valid():
		action.call()

## The codex closes without saving (Cancel), or was deleted: it folds back up
## and sinks into its place in the list, or slides off if it is gone
## (CollectionOpenCodex); the editor goes once it is out of sight.
func _on_deck_editor_back_pressed() -> void:
	if open_codex == null or !open_codex.is_open():
		_close_codex_editor()
		return
	if open_codex.is_busy():
		return
	var deck_after: Dictionary = PlayerDeckStore.get_deck(editing_deck_id) if !editing_deck_id.is_empty() else {}
	var deleted: bool = !editing_deck_id.is_empty() and deck_after.is_empty()
	open_codex.close(deck_after, Callable(self, "_close_codex_editor"), deleted)

## The delete button on the open codex's fold: as on the codex in the list,
## asked first.
func _on_strip_delete_pressed() -> void:
	if _is_codex_moving() or editing_deck_id.is_empty():
		return
	var deck: Dictionary = PlayerDeckStore.get_deck(editing_deck_id)
	saved_deck_list_controller.on_delete_deck_pressed(editing_deck_id, PlayerDeckStore.get_deck_display_name(deck))

func _close_codex_editor() -> void:
	is_creating_deck = false
	editing_deck_id = ""
	is_editing_deck_name = false
	selected_deck_stamps.clear()
	dragged_print_id = ""
	_refresh_selected_deck_stamps()
	_update_deck_editor_state()
	_give_album_back()
	_show_page(stamp_browser_controller.get_current_page())

## A codex opens: the album will turn to its set (_follow_codex_set_in_album)
## and come back to this tag when the codex closes.
func _lend_album_to_codex() -> void:
	album_filter_before_editor = stamp_browser_controller.active_set_filter
	album_codex_set = ""

## The codex closed: the album goes back to the tag it was on before.
func _give_album_back() -> void:
	album_codex_set = ""
	if stamp_browser_controller.active_set_filter == album_filter_before_editor:
		return
	stamp_browser_controller.set_active_set_filter(album_filter_before_editor)
	_apply_set_tag_states()

## Once the open codex has a set, the album turns to that set's tag, once per
## set: the player may still leaf through other sets, whose stamps show faded.
func _follow_codex_set_in_album() -> void:
	if !is_creating_deck:
		return
	var deck_sets: Array[String] = _get_selected_deck_sets()
	var codex_set: String = deck_sets[0] if deck_sets.size() == 1 else ""
	if codex_set == album_codex_set:
		return
	album_codex_set = codex_set
	if !codex_set.is_empty() and stamp_browser_controller.active_set_filter != codex_set:
		# Not while the album is still building the page that asked.
		call_deferred("_turn_album_to_set", codex_set)

func _turn_album_to_set(set_id: String) -> void:
	if !is_creating_deck or stamp_browser_controller.active_set_filter == set_id:
		return
	stamp_browser_controller.set_active_set_filter(set_id)
	_apply_set_tag_states()
	if set_tags.has(set_id):
		_play_set_tag_pop(set_tags[set_id] as Control)

## While a codex is open, an album stamp it cannot take (another set, or two
## copies already in it) is faded like a used-up one; this says why.
func _get_album_stamp_blocked_reason(stamp: Stamp) -> String:
	if !is_creating_deck or stamp == null or _can_add_stamp_to_deck(stamp):
		return ""
	var deck_sets: Array[String] = _get_selected_deck_sets()
	if deck_sets.size() > 1:
		return tr("CODEX_MIXED_SETS_TOOLTIP")
	if !_selected_deck_accepts_set(stamp.Set):
		return tr("CODEX_ONLY_SET_TOOLTIP").format({"set": tr(deck_sets[0])})
	return tr("CODEX_DONE_TOO_MANY_COPIES").format({"max": MAX_COPIES_PER_STAMP})

func _on_deck_name_changed(_new_text: String) -> void:
	_sync_deck_name_display()
	_update_deck_editor_state()

## `in_album` is false for the open codex's stamps: they are already in it.
func _on_browser_stamp_mouse_entered(stamp: Stamp, stamp_print: StampPrint = null, in_album: bool = true) -> void:
	if stamp == null:
		return
	if !magnifier_enabled:
		return

	hovered_browser_stamp_name = stamp.stamp_name
	# The next frame's look under the lens finds the stamp itself again.
	hovered_description_visual = null
	_show_stamp_preview(stamp, stamp_print, in_album)

func _on_browser_stamp_mouse_exited(stamp_name: String) -> void:
	if hovered_browser_stamp_name != stamp_name:
		return

	_clear_browser_stamp_description()

func _update_browser_stamp_description_hover() -> void:
	if !magnifier_enabled:
		if !hovered_browser_stamp_name.is_empty() or (hover_description_panel != null and hover_description_panel.visible):
			_clear_browser_stamp_description()
		return
	if stamp_grid == null or hover_description_label == null:
		return

	var mouse_position: Vector2 = get_viewport().get_mouse_position()
	var hovered_stamp_visual: StampVisual = _get_stamp_visual_at(mouse_position)
	if hovered_stamp_visual == null:
		if !hovered_browser_stamp_name.is_empty():
			_clear_browser_stamp_description()
		return

	# By the stamp itself: two prints of one stamp say different things.
	if hovered_stamp_visual == hovered_description_visual:
		return

	hovered_description_visual = hovered_stamp_visual
	_show_stamp_preview(hovered_stamp_visual.stamp, hovered_stamp_visual.stamp_print, _is_album_stamp_visual(hovered_stamp_visual))

func _clear_browser_stamp_description() -> void:
	hovered_browser_stamp_name = ""
	hovered_description_visual = null
	if hover_description_label != null:
		hover_description_label.text = ""
	if hover_description_panel != null:
		hover_description_panel.visible = false

## The stamp under a point of the screen: on the album's page, or on the open
## codex's pages where they show.
func _get_stamp_visual_at(point: Vector2) -> StampVisual:
	var visual: StampVisual = _get_hovered_stamp_visual(stamp_grid, point) if stamp_grid != null else null
	if visual == null and deck_stamp_list != null and deck_stamp_scroll != null and deck_stamp_scroll.is_visible_in_tree() \
			and deck_stamp_scroll.get_global_rect().has_point(point):
		visual = _get_hovered_stamp_visual(deck_stamp_list, point)
	if visual == null or visual.stamp == null:
		return null
	return visual

func _is_album_stamp_visual(stamp_visual: StampVisual) -> bool:
	return stamp_grid != null and stamp_visual != null and stamp_grid.is_ancestor_of(stamp_visual)

## The description panel beside the lens: the stamp's description, then its
## print and what the player has of it (_fill_stamp_info_block).
func _show_stamp_preview(stamp: Stamp, stamp_print: StampPrint = null, in_album: bool = true) -> void:
	if stamp == null:
		return

	hovered_browser_stamp_name = stamp.stamp_name
	var description: String = stamp.get_display_description().strip_edges()
	if hover_description_label != null:
		hover_description_label.text = DescriptionMarkup.to_bbcode(description, hover_description_label.get_theme_font_size("normal_font_size"))
		hover_description_label.visible = !description.is_empty()
	var has_info: bool = false
	if hover_stamp_info != null:
		has_info = _fill_stamp_info_block(hover_stamp_info, stamp, stamp_print, in_album, !description.is_empty())
	if hover_description_panel != null:
		hover_description_panel.visible = !description.is_empty() or has_info
		if hover_description_panel.visible:
			_layout_hover_description_panel()

## Under a stamp's description: a hairline, the print's set and kind ("ÁLLATOK
## · FÓLIA"), then caption lines - why the open codex will not take it, how
## many copies the player has and how many are free, and where the others are.
func _create_stamp_info_block() -> VBoxContainer:
	var block := VBoxContainer.new()
	block.name = "StampInfo"
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_theme_constant_override("separation", STAMP_INFO_LINE_GAP)

	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = UiPalette.LINE_SOFT
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(rule)

	var kicker := Label.new()
	kicker.name = "Kicker"
	kicker.theme_type_variation = &"KickerLabel"
	kicker.uppercase = true
	kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(kicker)

	var lines := Label.new()
	lines.name = "Lines"
	lines.theme_type_variation = &"CaptionLabel"
	lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(lines)
	return block

## Fills the block for this print; false when there is nothing to say.
func _fill_stamp_info_block(block: Control, stamp: Stamp, stamp_print: StampPrint, in_album: bool, after_description: bool) -> bool:
	var rule := block.get_node("Rule") as Control
	var kicker := block.get_node("Kicker") as Label
	var lines := block.get_node("Lines") as Label
	kicker.text = _get_stamp_info_kicker(stamp, stamp_print)
	var info_lines: PackedStringArray = _get_stamp_info_lines(stamp, stamp_print, in_album)
	lines.text = "\n".join(info_lines)
	lines.visible = !info_lines.is_empty()
	kicker.visible = !kicker.text.is_empty()
	block.visible = kicker.visible or lines.visible
	rule.visible = after_description and block.visible
	return block.visible

func _get_stamp_info_kicker(stamp: Stamp, stamp_print: StampPrint) -> String:
	var parts: PackedStringArray = []
	if stamp != null and !str(stamp.Set).is_empty():
		parts.append(tr(str(stamp.Set)))
	parts.append(StampPrintLibrary.get_variant_name(stamp_print.variant_id if stamp_print != null else ""))
	return " · ".join(parts)

func _get_stamp_info_lines(stamp: Stamp, stamp_print: StampPrint, in_album: bool) -> PackedStringArray:
	var lines: PackedStringArray = []
	if stamp_print == null:
		return lines
	var print_id: String = stamp_print.print_id
	var owned_count: int = PlayerCollectionStore.get_owned_count_for_print_id(print_id)
	if owned_count <= 0:
		lines.append(tr("CODEX_STAMP_NOT_OWNED"))
		return lines
	if in_album:
		var blocked_reason: String = _get_album_stamp_blocked_reason(stamp)
		if !blocked_reason.is_empty():
			lines.append(blocked_reason)
	var free_count: int = stamp_browser_controller.get_free_count(print_id)
	if free_count >= owned_count:
		lines.append(tr("COPIES_OWNED").format({"owned": owned_count}))
	else:
		lines.append(tr("COPIES_FREE_OF_OWNED").format({"free": free_count, "owned": owned_count}))
	lines.append_array(stamp_browser_controller.get_copy_location_lines(print_id))
	return lines

## The album's stamps keep their copy lines out of their tooltips while the
## magnifier is out: the description panel beside the lens has them.
func _sync_album_stamp_tooltips() -> void:
	if stamp_grid == null:
		return
	for slot in stamp_grid.get_children():
		var visual: StampVisual = _get_browser_stamp_visual(slot)
		if visual != null and visual.has_meta("copy_tooltip"):
			visual.tooltip_text = "" if magnifier_enabled else str(visual.get_meta("copy_tooltip"))

func _on_stamp_drag_started(stamp_visual: StampVisual, print_id: String) -> void:
	dragged_print_id = print_id
	_remember_drag_rest_place(stamp_visual)
	_set_stamp_drag_floating(stamp_visual, true)
	if is_creating_deck:
		_start_drag_lamp(-1, stamp_visual)

## start_drag has already grown the stamp; its place at rest is worked out from
## its position and rest scale in the album slot.
func _remember_drag_rest_place(stamp_visual: StampVisual) -> void:
	var parent_item := stamp_visual.get_parent() as CanvasItem
	var parent_transform: Transform2D = parent_item.get_global_transform() if parent_item != null else Transform2D.IDENTITY
	var rest_origin: Vector2 = stamp_visual.position + stamp_visual.pivot_offset * (Vector2.ONE - stamp_visual.rest_scale)
	drag_rest_origin = parent_transform * rest_origin
	drag_rest_scale = parent_transform.get_scale() * stamp_visual.rest_scale

func _on_stamp_drag_released(stamp_visual: StampVisual, print_id: String) -> void:
	_release_album_stamp_at(stamp_visual, print_id, get_viewport().get_mouse_position())

func _release_album_stamp_at(stamp_visual: StampVisual, print_id: String, mouse_position: Vector2) -> void:
	var landed_index: int = -1
	if is_creating_deck:
		if deck_stamp_scroll.get_global_rect().has_point(mouse_position) && _can_add_print_to_deck(print_id):
			var drop_index: int = _get_deck_drop_index(mouse_position)
			if drop_index >= 0 && !_is_deck_slot_empty(drop_index):
				drop_index = -1
			if drop_index == -1:
				drop_index = _get_first_empty_deck_slot()
			if drop_index != -1:
				_set_deck_slot(drop_index, _create_deck_stamp_entry(print_id, drop_index))
				landed_index = drop_index
			_reindex_selected_deck_stamps()
			_refresh_selected_deck_stamps()
	dragged_print_id = ""

	if landed_index == -1:
		_stop_drag_lamp(0.0)
		_fly_album_stamp_back(stamp_visual)
		return

	# The light rests on the slot a moment; the 15th stamp sends it on to Done
	# (_update_deck_editor_state).
	_stop_drag_lamp(DRAG_LAMP_LINGER_SECONDS)
	_play_codex_slot_press(landed_index)
	_update_deck_editor_state()
	_set_stamp_drag_floating(stamp_visual, false)
	stamp_browser_controller.pop_badge_print_id = StampPrintLibrary.resolve_print_id_alias(print_id)
	# The page is read when the call runs: the album may have turned to the
	# codex's set in between, onto its first page.
	call_deferred("_show_current_page")

## An album stamp let go anywhere the codex would not take it flies back to
## its place; the page is built again once it is there.
func _fly_album_stamp_back(stamp_visual: StampVisual) -> void:
	if stamp_visual == null or !is_instance_valid(stamp_visual):
		call_deferred("_show_current_page")
		return
	stamp_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var target_position: Vector2 = drag_rest_origin - stamp_visual.pivot_offset * (Vector2.ONE - drag_rest_scale)
	var tween := stamp_visual.create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(stamp_visual, "position", target_position, FLY_BACK_SECONDS)
	tween.parallel().tween_property(stamp_visual, "scale", drag_rest_scale, FLY_BACK_SECONDS)
	tween.parallel().tween_property(stamp_visual, "rotation", 0.0, FLY_BACK_SECONDS)
	tween.tween_callback(_show_current_page)

## A stamp that has just landed in a codex slot comes down onto it as a stamp
## does on the board. Its slot is new and not laid out yet - laying it out
## sets its scale - so it shows from the tween's first step on.
func _play_codex_slot_press(deck_stamp_index: int) -> void:
	SFXManager.play(DROP_SOUND)
	_press_stamp_into_slot(_get_codex_slot_stamp_visual(deck_stamp_index))

## An opened codex is down (CollectionOpenCodex): the stamps in sight glue in
## one after another with the drop's press; the rest are simply there.
func _glue_in_codex_stamps() -> void:
	if deck_stamp_scroll == null:
		return
	var view: Rect2 = deck_stamp_scroll.get_global_rect()
	var order: int = 0
	for deck_stamp_index in range(MAX_DECK_SIZE):
		var stamp_visual: StampVisual = _get_codex_slot_stamp_visual(deck_stamp_index)
		if stamp_visual == null or !view.intersects(stamp_visual.get_global_rect()):
			continue
		stamp_visual.modulate.a = 0.0
		var delay: float = CODEX_GLUE_FIRST_DELAY + CODEX_GLUE_STAGGER_SECONDS * float(order)
		get_tree().create_timer(delay).timeout.connect(_glue_codex_stamp.bind(stamp_visual, order))
		order += 1

func _glue_codex_stamp(stamp_visual: StampVisual, order: int) -> void:
	if !is_instance_valid(stamp_visual) or !stamp_visual.is_inside_tree():
		return
	SFXManager.play_pitched(DROP_SOUND, CODEX_GLUE_PITCHES[order % CODEX_GLUE_PITCHES.size()], CODEX_GLUE_VOLUME_DB)
	_press_stamp_into_slot(stamp_visual)

func _press_stamp_into_slot(stamp_visual: StampVisual) -> void:
	if stamp_visual == null:
		return
	var rest: Vector2 = stamp_visual.rest_scale
	stamp_visual.modulate.a = 0.0
	var tween := stamp_visual.create_tween()
	tween.tween_property(stamp_visual, "modulate:a", 1.0, 0.0)
	tween.tween_property(stamp_visual, "scale", rest * DROP_PRESS_SQUASH_SCALE, DROP_PRESS_DOWN_SECONDS) \
		.from(rest * DROP_PRESS_START_SCALE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(stamp_visual, "scale", rest, DROP_PRESS_SETTLE_SECONDS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _get_codex_slot_stamp_visual(deck_stamp_index: int) -> StampVisual:
	var slot: Control = _find_deck_slot_control(deck_stamp_list, deck_stamp_index)
	if slot == null:
		return null
	for child in slot.get_children():
		if child is StampVisual:
			return child as StampVisual
	return null

func _find_deck_slot_control(node: Node, deck_stamp_index: int) -> Control:
	if node == null or deck_stamp_index < 0:
		return null
	for child in node.get_children():
		var control := child as Control
		if control != null and control.has_meta("deck_slot_index") and int(control.get_meta("deck_slot_index")) == deck_stamp_index:
			return control
		var nested: Control = _find_deck_slot_control(child, deck_stamp_index)
		if nested != null:
			return nested
	return null

## The drag light: the story comic pages' lamp over the whole Collection, under
## the lens and the dragged stamp. Out (strength 0, hidden) until a stamp is
## picked up while a codex is open.
func _setup_drag_lamp() -> void:
	drag_lamp = COMIC_LAMP_SCRIPT.new()
	drag_lamp.name = "DragLamp"
	add_child(drag_lamp)
	drag_lamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drag_lamp.z_as_relative = false
	drag_lamp.z_index = DRAG_LAMP_Z_INDEX
	drag_lamp.strength = 0.0
	drag_lamp.margin = DRAG_LAMP_MARGIN
	drag_lamp.min_half_size = DRAG_LAMP_MIN_HALF_SIZE
	drag_lamp.corner_radius = DRAG_LAMP_CORNER_RADIUS
	drag_lamp.feather = DRAG_LAMP_FEATHER
	drag_lamp.dust_fade_in_seconds = DRAG_LAMP_DUST_FADE_IN_SECONDS
	drag_lamp.overview_delay_seconds = -1.0

## A stamp was picked up: the room dims and the light lies on the slot it would
## land in. `from_codex_index` is the codex slot it came from, -1 for the album.
func _start_drag_lamp(from_codex_index: int, stamp_visual: StampVisual) -> void:
	if drag_lamp == null:
		return
	codex_drag_from_index = from_codex_index
	drag_lamp_stamp = stamp_visual
	drag_lamp_following = true
	var target: Rect2 = _get_drag_lamp_target()
	if !target.has_area():
		return
	drag_lamp_rect = target
	if drag_lamp.strength <= 0.0 or !drag_lamp.visible:
		drag_lamp.snap_to(target)
	else:
		drag_lamp.move_to(target, DRAG_LAMP_MOVE_SECONDS)
	drag_lamp.visible = true
	_fade_drag_lamp(1.0, DRAG_LAMP_FADE_IN_SECONDS)

## Each frame of a drag: the light glides after the slot the stamp would land in.
func _update_drag_lamp() -> void:
	if !drag_lamp_following or drag_lamp == null:
		return
	if !is_creating_deck or drag_lamp_stamp == null or !is_instance_valid(drag_lamp_stamp) or !drag_lamp_stamp.is_dragging:
		_stop_drag_lamp(0.0)
		return
	var target: Rect2 = _get_drag_lamp_target()
	if !target.has_area() or target.is_equal_approx(drag_lamp_rect):
		return
	drag_lamp_rect = target
	drag_lamp.move_to(target, DRAG_LAMP_MOVE_SECONDS)

## Where the dragged stamp would land, as the drop works it out: an album stamp
## in the empty slot under the mouse, else the first empty one; a codex stamp
## in the slot under the mouse, else back in its own. Cut to what the codex
## shows; a slot scrolled out of sight lights the codex pages whole. In the
## lamp's space.
func _get_drag_lamp_target() -> Rect2:
	if deck_stamp_scroll == null or !deck_stamp_scroll.is_visible_in_tree():
		return Rect2()
	var mouse_position: Vector2 = get_viewport().get_mouse_position()
	var pages_rect: Rect2 = deck_stamp_scroll.get_global_rect()
	var target_index: int = -1
	if pages_rect.has_point(mouse_position):
		var hovered_index: int = _get_deck_drop_index(mouse_position)
		if codex_drag_from_index >= 0 or _is_deck_slot_empty(hovered_index):
			target_index = hovered_index
	if target_index < 0:
		target_index = codex_drag_from_index if codex_drag_from_index >= 0 else _get_first_empty_deck_slot()
	var slot: Control = _find_deck_slot_control(deck_stamp_list, target_index)
	var lit_rect: Rect2 = pages_rect
	if slot != null:
		var slot_rect: Rect2 = slot.get_global_rect()
		var shown_rect: Rect2 = slot_rect.intersection(pages_rect)
		if slot_rect.has_area() and shown_rect.get_area() >= slot_rect.get_area() * DRAG_LAMP_MIN_VISIBLE_SLOT_SHARE:
			lit_rect = shown_rect
	return Rect2(lit_rect.position - drag_lamp.global_position, lit_rect.size)

## The drag is over: the light goes out, at once or after resting a moment.
func _stop_drag_lamp(linger_seconds: float) -> void:
	drag_lamp_following = false
	drag_lamp_stamp = null
	codex_drag_from_index = -1
	if drag_lamp != null and drag_lamp.visible:
		_fade_drag_lamp(0.0, DRAG_LAMP_FADE_OUT_SECONDS, linger_seconds)

func _fade_drag_lamp(target_strength: float, seconds: float, delay: float = 0.0) -> void:
	if drag_lamp == null:
		return
	if drag_lamp_fade_tween != null and drag_lamp_fade_tween.is_valid():
		drag_lamp_fade_tween.kill()
	drag_lamp_fade_tween = create_tween()
	if delay > 0.0:
		drag_lamp_fade_tween.tween_interval(delay)
	drag_lamp_fade_tween.tween_property(drag_lamp, "strength", target_strength, seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if target_strength <= 0.0:
		drag_lamp_fade_tween.tween_callback(func() -> void: drag_lamp.visible = false)

## The 15th stamp is in and the codex can be saved: the light, still on the
## slot it landed in, goes over to Done, rests there and goes out.
func _light_done_button() -> void:
	if drag_lamp == null or done_button == null or !done_button.is_visible_in_tree():
		return
	var done_rect: Rect2 = done_button.get_global_rect()
	done_rect.position -= drag_lamp.global_position
	drag_lamp_following = false
	if drag_lamp_fade_tween != null and drag_lamp_fade_tween.is_valid():
		drag_lamp_fade_tween.kill()
	if !drag_lamp.visible or drag_lamp.strength <= 0.0:
		drag_lamp.snap_to(done_rect)
	drag_lamp.visible = true
	drag_lamp_fade_tween = create_tween()
	drag_lamp_fade_tween.tween_property(drag_lamp, "strength", 1.0, DRAG_LAMP_FADE_IN_SECONDS)
	drag_lamp_fade_tween.tween_interval(DRAG_LAMP_LINGER_SECONDS)
	drag_lamp_fade_tween.tween_callback(func() -> void: drag_lamp.move_to(done_rect, CODEX_READY_LIGHT_MOVE_SECONDS))
	drag_lamp_fade_tween.tween_interval(CODEX_READY_LIGHT_MOVE_SECONDS + CODEX_READY_LIGHT_HOLD_SECONDS)
	drag_lamp_fade_tween.tween_property(drag_lamp, "strength", 0.0, DRAG_LAMP_FADE_OUT_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drag_lamp_fade_tween.tween_callback(func() -> void: drag_lamp.visible = false)

## Input on an album stamp: a right-click takes the magnifier out; a press on a
## stamp the open codex cannot take shakes it and says why.
func _on_album_stamp_input(event: InputEvent, stamp_visual: StampVisual) -> void:
	_on_stamp_magnifier_input(event)
	var mouse_button := event as InputEventMouseButton
	if mouse_button == null or mouse_button.button_index != MOUSE_BUTTON_LEFT or !mouse_button.pressed:
		return
	if !is_creating_deck or stamp_visual == null or stamp_visual.draggable or !dragged_print_id.is_empty():
		return
	var reason: String = _get_album_stamp_refusal_reason(stamp_visual)
	if !reason.is_empty():
		_play_stamp_refusal(stamp_visual, reason)

func _get_album_stamp_refusal_reason(stamp_visual: StampVisual) -> String:
	if !stamp_visual.collection_owned:
		return tr("CODEX_STAMP_NOT_OWNED")
	var blocked_reason: String = _get_album_stamp_blocked_reason(stamp_visual.stamp)
	if !blocked_reason.is_empty():
		return blocked_reason
	if stamp_visual.stamp_print != null and _get_album_free_count(stamp_visual.stamp_print.print_id) <= 0:
		return tr("CODEX_NO_FREE_COPY")
	if _get_selected_deck_stamp_count() >= MAX_DECK_SIZE:
		return tr("CODEX_FULL_HINT").format({"max": MAX_DECK_SIZE})
	return ""

## The stamp shakes its head; the reason shows above it for a moment.
func _play_stamp_refusal(stamp_visual: StampVisual, reason: String) -> void:
	SFXManager.play(REFUSAL_SOUND)
	if !stamp_visual.has_meta("refusal_rest_x"):
		stamp_visual.set_meta("refusal_rest_x", stamp_visual.position.x)
	var rest_x: float = float(stamp_visual.get_meta("refusal_rest_x"))
	var previous_shake = stamp_visual.get_meta("refusal_shake") if stamp_visual.has_meta("refusal_shake") else null
	if previous_shake is Tween and (previous_shake as Tween).is_valid():
		(previous_shake as Tween).kill()
	var shake := stamp_visual.create_tween()
	for offset in REFUSAL_SHAKE_OFFSETS:
		shake.tween_property(stamp_visual, "position:x", rest_x + offset, REFUSAL_SHAKE_STEP_SECONDS) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	stamp_visual.set_meta("refusal_shake", shake)
	_show_refusal_hint(stamp_visual.get_global_rect(), reason)

func _show_refusal_hint(stamp_rect: Rect2, reason: String) -> void:
	if refusal_hint == null:
		refusal_hint = PanelContainer.new()
		refusal_hint.name = "RefusalHint"
		refusal_hint.theme_type_variation = &"ShopTooltipPanel"
		refusal_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		refusal_hint.z_as_relative = false
		refusal_hint.z_index = REFUSAL_HINT_Z_INDEX
		refusal_hint_label = Label.new()
		refusal_hint_label.name = "HintLabel"
		refusal_hint_label.theme_type_variation = &"ShopTooltipLabel"
		refusal_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		refusal_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		refusal_hint.add_child(refusal_hint_label)
		add_child(refusal_hint)
	refusal_hint_label.text = reason
	refusal_hint.size = refusal_hint.get_combined_minimum_size()
	var hint_size: Vector2 = refusal_hint.size
	var view_size: Vector2 = get_viewport_rect().size
	var hint_position := Vector2(stamp_rect.get_center().x - hint_size.x * 0.5, stamp_rect.position.y - REFUSAL_HINT_GAP - hint_size.y)
	hint_position.x = clampf(hint_position.x, 4.0, maxf(4.0, view_size.x - hint_size.x - 4.0))
	hint_position.y = clampf(hint_position.y, float(TOP_BAR_HEIGHT) + 4.0, maxf(float(TOP_BAR_HEIGHT) + 4.0, view_size.y - hint_size.y - 4.0))
	refusal_hint.global_position = hint_position
	refusal_hint.visible = true
	if refusal_hint_tween != null and refusal_hint_tween.is_valid():
		refusal_hint_tween.kill()
	refusal_hint_tween = create_tween()
	refusal_hint_tween.tween_property(refusal_hint, "modulate:a", 1.0, REFUSAL_HINT_FADE_SECONDS).from(0.0 if refusal_hint.modulate.a >= 1.0 else refusal_hint.modulate.a)
	refusal_hint_tween.tween_interval(REFUSAL_HINT_HOLD_SECONDS)
	refusal_hint_tween.tween_property(refusal_hint, "modulate:a", 0.0, REFUSAL_HINT_FADE_SECONDS)
	refusal_hint_tween.tween_callback(func() -> void: refusal_hint.visible = false)

func _hide_refusal_hint() -> void:
	if refusal_hint_tween != null and refusal_hint_tween.is_valid():
		refusal_hint_tween.kill()
	if refusal_hint != null:
		refusal_hint.visible = false

## Pops a counter or button once its container has laid it out: containers set
## their children's scale back to 1 when they sort them.
func _pop_control(control: Control) -> void:
	if control == null or !is_instance_valid(control) or !control.is_visible_in_tree():
		return
	control.pivot_offset = control.size * 0.5
	var previous_pop = control.get_meta("count_pop") if control.has_meta("count_pop") else null
	if previous_pop is Tween and (previous_pop as Tween).is_valid():
		(previous_pop as Tween).kill()
	var pop := control.create_tween()
	pop.tween_property(control, "scale", Vector2.ONE * COUNT_POP_SCALE, COUNT_POP_SECONDS * 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pop.tween_property(control, "scale", Vector2.ONE, COUNT_POP_SECONDS * 0.65) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	control.set_meta("count_pop", pop)

## The codex's count changed: "x/15" pops; at 15 with nothing else missing Done
## pops too, with a sound, and the light goes over to it.
func _follow_codex_count() -> void:
	if !is_creating_deck:
		shown_codex_count = -1
		return
	var count: int = _get_selected_deck_stamp_count()
	if shown_codex_count >= 0 and count != shown_codex_count:
		call_deferred("_pop_control", deck_count_label)
		if count == MAX_DECK_SIZE and _can_complete_deck():
			SFXManager.play(CODEX_READY_SOUND)
			call_deferred("_pop_control", done_button)
			call_deferred("_light_done_button")
	shown_codex_count = count

func _show_current_page() -> void:
	_show_page(stamp_browser_controller.get_current_page())

func _get_deck_drop_index(mouse_position: Vector2) -> int:
	if deck_stamp_list == null:
		return -1
	return _find_deck_slot_index_at_position(deck_stamp_list, mouse_position)

func _find_deck_slot_index_at_position(node: Node, mouse_position: Vector2) -> int:
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			if control.has_meta("deck_slot_index") and control.get_global_rect().has_point(mouse_position):
				return int(control.get_meta("deck_slot_index"))
		var nested_index: int = _find_deck_slot_index_at_position(child, mouse_position)
		if nested_index != -1:
			return nested_index
	return -1

## Saves the codex; it then folds back up and sinks into its place in the
## list (CollectionOpenCodex), and the editor goes once it is out of sight.
func _on_done_pressed() -> void:
	if !_can_complete_deck() or _is_codex_moving():
		return

	var stamps_to_save: Array = _get_selected_deck_stamps_for_save()
	var deck_name: String = deck_name_edit.text.strip_edges()
	if deck_name.is_empty():
		deck_name = _get_generated_codex_name()
	var saved_deck: Dictionary = {}
	if editing_deck_id.is_empty():
		saved_deck = PlayerDeckStore.save_new_deck(deck_name, stamps_to_save)
	else:
		PlayerDeckStore.save_existing_deck(editing_deck_id, deck_name, stamps_to_save)
		saved_deck = PlayerDeckStore.get_deck(editing_deck_id)
	if open_codex == null:
		_close_codex_editor_after_save()
		return
	open_codex.close(saved_deck, Callable(self, "_close_codex_editor_after_save"))

func _close_codex_editor_after_save() -> void:
	is_creating_deck = false
	editing_deck_id = ""
	is_editing_deck_name = false
	selected_deck_stamps.clear()
	deck_name_edit.text = ""
	_sync_deck_name_display()
	_refresh_selected_deck_stamps()
	_populate_saved_decks_list()
	_update_deck_editor_state()
	_give_album_back()
	_show_page(stamp_browser_controller.get_current_page())

func _on_back_pressed() -> void:
	# Back from a close-up is back to the album.
	if _close_stamp_closeup():
		return
	if pack_controller != null and pack_controller.handle_back_pressed():
		return
	if _has_unsaved_codex_changes():
		_ask_to_confirm(tr("CODEX_DISCARD_TITLE"), tr("CODEX_DISCARD_TEXT"), tr("CODEX_DISCARD_OK"), tr("CODEX_KEEP_EDITING"),
			Callable(self, "_leave_collection"))
		return
	_leave_collection()

func _leave_collection() -> void:
	# Already on the way out (Back clicked twice): the drawer shuts once.
	if SceneTransition.is_transition_in_progress():
		return
	SFXManager.play_pitched(DRAWER_CLOSE_SOUND, 1.0, DRAWER_CLOSE_VOLUME_DB)
	# A story beat waiting in front of the hub comes straight on instead of
	# the menu: after Boss 2 the comic lands the player here, and the first way
	# back out is the thank-you screen. It completes there, so only once.
	if StoryManager.should_block_hub():
		StoryManager.start_current_node()
		return
	SceneTransition.change_scene(MAIN_MENU_SCENE)

func _update_deck_editor_state() -> void:
	if new_deck_button == null:
		return

	if deck_header != null:
		deck_header.visible = !is_creating_deck
	if deck_header_drop != null:
		deck_header_drop.visible = !is_creating_deck
	if deck_title_label != null:
		deck_title_label.visible = !is_creating_deck
	new_deck_button.visible = !is_creating_deck
	deck_editor_back_button.visible = is_creating_deck
	if !is_creating_deck:
		is_editing_deck_name = false
	if deck_name_display != null:
		deck_name_display.visible = is_creating_deck && !is_editing_deck_name
	deck_name_edit.visible = is_creating_deck && is_editing_deck_name
	deck_list_scroll.visible = !is_creating_deck
	deck_stamp_scroll.visible = is_creating_deck
	deck_count_label.visible = is_creating_deck
	done_button.visible = is_creating_deck
	if deck_footer != null:
		deck_footer.visible = is_creating_deck
	_apply_deck_panel_margins()
	_sync_deck_stamp_list_width()
	deck_count_label.text = "%d/%d" % [_get_selected_deck_stamp_count(), MAX_DECK_SIZE]
	done_button.disabled = !_can_complete_deck()
	done_button.self_modulate.a = CODEX_STRIP_BUTTON_DISABLED_ALPHA if done_button.disabled else 1.0
	done_button.tooltip_text = _get_done_blocker_text()
	_sync_codex_strip_line()
	if is_creating_deck:
		_sync_deck_name_display()
		_follow_codex_set_in_album()
	else:
		_hide_refusal_hint()
	_follow_codex_count()
	_refresh_set_progress()

	for child in stamp_grid.get_children():
		var visual: StampVisual = _get_browser_stamp_visual(child)
		if visual != null:
			var has_free_copy: bool = visual.stamp_print != null && _get_album_free_count(visual.stamp_print.print_id) > 0
			visual.draggable = is_creating_deck && visual.collection_owned && has_free_copy && _can_add_stamp_to_deck(visual.stamp) && _get_selected_deck_stamp_count() < MAX_DECK_SIZE
			visual.disabled = false
			# A stamp that cannot be picked up stays quiet under the mouse; an
			# empty name plays nothing, no meta falls back to the usual hover.
			if visual.draggable:
				visual.remove_meta("sfx_hover")
			else:
				visual.set_meta("sfx_hover", "")

## The open codex's line shows what the codex in the list shows: its set's
## mark as the stamps in it now make it, and the win rate it was saved with.
## Once the stamps or their order differ from the saved ones it is another
## codex, not played yet: its win rate shows as starting over, as saving it
## will make it (PlayerDeckStore.save_existing_deck).
## A new codex has no win rate yet and nothing to delete.
func _sync_codex_strip_line() -> void:
	if !is_creating_deck or saved_deck_list_controller == null:
		return
	if strip_set_icon != null:
		saved_deck_list_controller.apply_set_icon(strip_set_icon, _get_selected_deck_sets())
	var saved_deck: Dictionary = PlayerDeckStore.get_deck(editing_deck_id) if !editing_deck_id.is_empty() else {}
	if strip_win_rate != null:
		var shows_win_rate: bool = !saved_deck.is_empty() and PlayerDeckStore.is_deck_playable(saved_deck)
		var rated_deck: Dictionary = saved_deck
		if shows_win_rate and !PlayerDeckStore.has_same_stamps(saved_deck, _get_selected_deck_stamps_for_save()):
			rated_deck = saved_deck.duplicate(true)
			rated_deck.erase("stats")
		strip_win_rate.text = saved_deck_list_controller.get_win_rate_text(rated_deck) if shows_win_rate else ""
		if shows_win_rate:
			var stats: Dictionary = PlayerDeckStore.get_deck_stats(rated_deck)
			strip_win_rate.tooltip_text = tr("CODEX_WIN_RATE_TOOLTIP").format({"won": int(stats["won"]), "played": int(stats["played"])})
		else:
			strip_win_rate.tooltip_text = ""
	if strip_delete_button != null:
		strip_delete_button.visible = !saved_deck.is_empty()

## A codex with no name is saved under its set's (_get_generated_codex_name).
func _can_complete_deck() -> bool:
	return is_creating_deck && _get_selected_deck_stamp_count() == MAX_DECK_SIZE && !_has_too_many_stamp_copies() && _get_selected_deck_sets().size() <= 1

## What keeps Done from being pressed, one reason a line, for its tooltip.
func _get_done_blocker_text() -> String:
	if !is_creating_deck:
		return ""
	var reasons: PackedStringArray = []
	var stamps_needed: int = MAX_DECK_SIZE - _get_selected_deck_stamp_count()
	if stamps_needed > 0:
		reasons.append(tr("CODEX_DONE_NEEDS_STAMPS").format({"count": stamps_needed}))
	if _has_too_many_stamp_copies():
		reasons.append(tr("CODEX_DONE_TOO_MANY_COPIES").format({"max": MAX_COPIES_PER_STAMP}))
	if _get_selected_deck_sets().size() > 1:
		reasons.append(tr("CODEX_MIXED_SETS_TOOLTIP"))
	return "\n".join(reasons)

func _can_add_print_to_deck(print_id: String) -> bool:

	var stamp_print: StampPrint = StampPrintLibrary.get_print(print_id)
	var stamp: Stamp = StampPrintLibrary.get_stamp_for_print(stamp_print)
	return stamp != null && _get_album_free_count(print_id) > 0 && _can_add_stamp_to_deck(stamp) && _get_selected_deck_stamp_count() < MAX_DECK_SIZE

## The copies of a print the album counts as free. While a codex is being
## edited its saved copies are given back and the ones now on its pages taken,
## so dragging a stamp in lowers the count and taking it out raises it.
func _get_album_free_count(print_id: String) -> int:
	if !is_creating_deck:
		return PlayerCollectionStore.get_free_count_for_print_id(print_id)
	var stamp_print: StampPrint = StampPrintLibrary.get_print(print_id)
	if stamp_print == null:
		return 0
	var free_count: int = PlayerCollectionStore.get_free_count_for_print_id(stamp_print.print_id, editing_deck_id)
	for deck_stamp in selected_deck_stamps:
		if deck_stamp is Dictionary and StampPrintLibrary.resolve_print_id_alias(str(deck_stamp.get("print_id", ""))) == stamp_print.print_id:
			free_count -= 1
	return maxi(0, free_count)

## After a codex was deleted from the list: its copies are free again.
func refresh_album_counts() -> void:
	_show_page(stamp_browser_controller.get_current_page())

func _reindex_selected_deck_stamps() -> void:
	_ensure_selected_deck_slots()
	for index in range(selected_deck_stamps.size()):
		if selected_deck_stamps[index] is Dictionary:
			var deck_stamp: Dictionary = selected_deck_stamps[index]
			deck_stamp["slot"] = index
			selected_deck_stamps[index] = deck_stamp

func _ensure_selected_deck_slots() -> void:
	while selected_deck_stamps.size() < MAX_DECK_SIZE:
		selected_deck_stamps.append(null)
	if selected_deck_stamps.size() > MAX_DECK_SIZE:
		selected_deck_stamps.resize(MAX_DECK_SIZE)

func _get_selected_deck_stamp_count() -> int:
	var count: int = 0
	for deck_stamp in selected_deck_stamps:
		if deck_stamp is Dictionary:
			count += 1
	return count

func _get_first_empty_deck_slot() -> int:
	_ensure_selected_deck_slots()
	for index in range(selected_deck_stamps.size()):
		if _is_deck_slot_empty(index):
			return index
	return -1

func _is_deck_slot_empty(deck_stamp_index: int) -> bool:
	if deck_stamp_index < 0 or deck_stamp_index >= selected_deck_stamps.size():
		return true
	return !(selected_deck_stamps[deck_stamp_index] is Dictionary)

func _set_deck_slot(deck_stamp_index: int, deck_stamp) -> void:
	_ensure_selected_deck_slots()
	if deck_stamp_index < 0 or deck_stamp_index >= selected_deck_stamps.size():
		return
	if deck_stamp is Dictionary:
		var normalized_stamp: Dictionary = (deck_stamp as Dictionary).duplicate(true)
		normalized_stamp["slot"] = deck_stamp_index
		selected_deck_stamps[deck_stamp_index] = normalized_stamp
	else:
		selected_deck_stamps[deck_stamp_index] = null

func _swap_or_move_deck_slots(source_index: int, target_index: int) -> void:
	_ensure_selected_deck_slots()
	if source_index < 0 or source_index >= selected_deck_stamps.size():
		return
	if target_index < 0 or target_index >= selected_deck_stamps.size():
		return
	if source_index == target_index:
		return
	if !(selected_deck_stamps[source_index] is Dictionary):
		return

	var source_stamp = selected_deck_stamps[source_index]
	var target_stamp = selected_deck_stamps[target_index]
	selected_deck_stamps[target_index] = source_stamp
	selected_deck_stamps[source_index] = target_stamp if target_stamp is Dictionary else null
	_reindex_selected_deck_stamps()

func _get_selected_deck_stamps_for_save() -> Array:
	var stamps: Array = []
	_ensure_selected_deck_slots()
	for index in range(selected_deck_stamps.size()):
		var deck_stamp = selected_deck_stamps[index]
		if !(deck_stamp is Dictionary):
			continue
		var saved_stamp: Dictionary = (deck_stamp as Dictionary).duplicate(true)
		saved_stamp["slot"] = index
		stamps.append(saved_stamp)
	return stamps

func _refresh_selected_deck_stamps() -> void:
	_ensure_selected_deck_slots()
	_sync_deck_stamp_list_width()
	for child in deck_stamp_list.get_children():
		deck_stamp_list.remove_child(child)
		child.queue_free()

	for page_index in range(CODEX_PAGE_COUNT):
		_add_selected_deck_section(tr("Page %d") % (page_index + 1), page_index)

func _add_selected_deck_section(title: String, page_index: int) -> void:
	var section_title := Label.new()
	deck_stamp_list.add_child(section_title)
	section_title.text = title
	section_title.custom_minimum_size = Vector2(0.0, 28.0)
	section_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	section_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	section_title.theme_type_variation = &"CodexPageTitleLabel"

	var section_line := HSeparator.new()
	deck_stamp_list.add_child(section_line)

	var section_grid_wrapper := CenterContainer.new()
	deck_stamp_list.add_child(section_grid_wrapper)
	section_grid_wrapper.set_meta("codex_page_grid_wrapper", true)
	section_grid_wrapper.custom_minimum_size = Vector2(_get_deck_stamp_list_content_width(), DECK_EDIT_STAMP_SLOT_SIZE.y)
	section_grid_wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section_grid_wrapper.clip_contents = false

	var section_grid := GridContainer.new()
	section_grid_wrapper.add_child(section_grid)
	section_grid.columns = CODEX_STAMPS_PER_PAGE
	section_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	section_grid.clip_contents = false
	section_grid.add_theme_constant_override("h_separation", CODEX_PAGE_GRID_HORIZONTAL_GAP)
	section_grid.add_theme_constant_override("v_separation", 4)

	for page_slot in range(CODEX_STAMPS_PER_PAGE):
		var deck_stamp_index: int = page_index * CODEX_STAMPS_PER_PAGE + page_slot
		if deck_stamp_index < selected_deck_stamps.size() and selected_deck_stamps[deck_stamp_index] is Dictionary:
			var deck_stamp: Dictionary = selected_deck_stamps[deck_stamp_index]
			var stamp_print: StampPrint = _get_print_for_deck_stamp(deck_stamp)
			var stamp: Stamp = StampPrintLibrary.get_stamp_for_print(stamp_print)
			if stamp == null:
				stamp = StampLibrary.duplicate_stamp(str(deck_stamp.get("stamp_name", "")))
			if stamp != null:
				section_grid.add_child(_create_selected_deck_stamp_slot(stamp, stamp_print, deck_stamp_index))
				continue
		section_grid.add_child(_create_empty_codex_slot(deck_stamp_index))

	var bottom_spacer := Control.new()
	deck_stamp_list.add_child(bottom_spacer)
	bottom_spacer.custom_minimum_size = Vector2(0.0, CODEX_PAGE_BOTTOM_SPACING)

func _get_deck_stamp_list_content_width() -> float:
	if deck_stamp_scroll != null and deck_stamp_scroll.size.x > 0.0:
		return deck_stamp_scroll.size.x
	if deck_stamp_list != null and deck_stamp_list.size.x > 0.0:
		return deck_stamp_list.size.x
	if right_column != null and right_column.size.x > 0.0:
		return right_column.size.x
	return float(RIGHT_COLUMN_WIDTH)

func _create_empty_codex_slot(deck_stamp_index: int) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = DECK_EDIT_STAMP_SLOT_SIZE
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	slot.clip_contents = false
	slot.set_meta("deck_slot_index", deck_stamp_index)
	return slot

func _create_selected_deck_stamp_slot(stamp: Stamp, stamp_print: StampPrint, deck_stamp_index: int) -> Control:
	var stamp_slot := Control.new()
	stamp_slot.custom_minimum_size = DECK_EDIT_STAMP_SLOT_SIZE
	stamp_slot.mouse_filter = Control.MOUSE_FILTER_PASS
	stamp_slot.clip_contents = false
	stamp_slot.set_meta("deck_slot_index", deck_stamp_index)
	if stamp != null:
		stamp_slot.set_meta("stamp_name", stamp.stamp_name)

	var stamp_visual := STAMP_VISUAL.instantiate() as StampVisual
	stamp_slot.add_child(stamp_visual)
	stamp_visual.custom_minimum_size = STAMP_VISUAL_SIZE
	stamp_visual.size = STAMP_VISUAL_SIZE
	stamp_visual.set_hover_raise_enabled(false)
	if stamp_print != null:
		stamp_visual.set_stamp_print(stamp_print)
	else:
		stamp_visual.set_stamp(stamp)
	stamp_visual.set_face_down(false)
	stamp_visual.set_collection_owned(true)
	stamp_visual.draggable = is_creating_deck
	stamp_visual.disabled = false
	stamp_visual.mouse_filter = Control.MOUSE_FILTER_PASS
	stamp_visual.mouse_entered.connect(_on_browser_stamp_mouse_entered.bind(stamp, stamp_print, false))
	stamp_visual.mouse_exited.connect(_on_browser_stamp_mouse_exited.bind(stamp.stamp_name if stamp != null else ""))
	stamp_visual.drag_started.connect(_on_selected_deck_stamp_drag_started.bind(deck_stamp_index))
	stamp_visual.drag_released.connect(_on_selected_deck_stamp_drag_released.bind(deck_stamp_index))
	stamp_visual.gui_input.connect(_on_stamp_magnifier_input)

	var remove_button: Control = _create_deck_slot_remove_button(deck_stamp_index)
	stamp_slot.add_child(remove_button)
	stamp_slot.mouse_entered.connect(_set_slot_remove_button_visible.bind(remove_button, true))
	stamp_slot.mouse_exited.connect(_queue_slot_remove_button_hover_update.bind(stamp_slot, remove_button))
	stamp_visual.mouse_entered.connect(_set_slot_remove_button_visible.bind(remove_button, true))
	stamp_visual.mouse_exited.connect(_queue_slot_remove_button_hover_update.bind(stamp_slot, remove_button))
	remove_button.mouse_entered.connect(_set_slot_remove_button_visible.bind(remove_button, true))
	remove_button.mouse_exited.connect(_queue_slot_remove_button_hover_update.bind(stamp_slot, remove_button))

	stamp_slot.resized.connect(_layout_selected_deck_stamp_slot.bind(stamp_slot, stamp_visual, remove_button))
	_layout_selected_deck_stamp_slot(stamp_slot, stamp_visual, remove_button)

	return stamp_slot

func _layout_selected_deck_stamp_slot(stamp_slot: Control, stamp_visual: StampVisual, remove_button: Control = null) -> void:
	if stamp_slot == null or stamp_visual == null:
		return

	stamp_slot.custom_minimum_size = DECK_EDIT_STAMP_SLOT_SIZE
	var slot_size: Vector2 = stamp_slot.size
	if slot_size.x <= 0.0 or slot_size.y <= 0.0:
		slot_size = DECK_EDIT_STAMP_SLOT_SIZE
	var scale_factor: float = _get_stamp_scale_for_slot_size(DECK_EDIT_STAMP_SLOT_SIZE)
	stamp_visual.set_rest_scale(Vector2.ONE * scale_factor)
	stamp_visual.size = STAMP_VISUAL_SIZE
	var scaled_stamp_size: Vector2 = STAMP_VISUAL_SIZE * scale_factor
	var desired_draw_top_left: Vector2 = (slot_size - scaled_stamp_size) * 0.5 + Vector2(0.0, DECK_EDIT_STAMP_VERTICAL_OFFSET)
	var home_position: Vector2 = _get_stamp_visual_position_for_draw_top_left(stamp_visual, desired_draw_top_left, scale_factor)
	stamp_visual.set_home_position(home_position, false)
	_layout_deck_slot_remove_button(stamp_visual, remove_button)

func _get_stamp_visual_position_for_draw_top_left(stamp_visual: StampVisual, draw_top_left: Vector2, scale_factor: float) -> Vector2:
	var pivot: Vector2 = stamp_visual.pivot_offset
	if pivot == Vector2.ZERO:
		pivot = STAMP_VISUAL_SIZE * 0.5
	return draw_top_left - pivot * (Vector2.ONE - Vector2.ONE * scale_factor)

func _get_stamp_visual_draw_top_left(stamp_visual: StampVisual) -> Vector2:
	var pivot: Vector2 = stamp_visual.pivot_offset
	if pivot == Vector2.ZERO:
		pivot = STAMP_VISUAL_SIZE * 0.5
	return stamp_visual.position + pivot * (Vector2.ONE - stamp_visual.rest_scale)

func _create_deck_slot_remove_button(deck_stamp_index: int) -> Control:
	var root := Control.new()
	root.tooltip_text = tr("Remove stamp")
	MouseHints.set_hint(root, "Remove stamp")
	root.custom_minimum_size = DECK_SLOT_REMOVE_BUTTON_SIZE
	root.size = DECK_SLOT_REMOVE_BUTTON_SIZE
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	root.z_index = 80
	root.gui_input.connect(_on_deck_slot_remove_button_gui_input.bind(deck_stamp_index))

	var background := Panel.new()
	root.add_child(background)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", _create_deck_slot_remove_button_style(Color(CollectionPalette.INK, 0.96)))

	var icon := TextureRect.new()
	root.add_child(icon)
	icon.texture = WINDOW_CLOSE_ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 6.0
	icon.offset_top = 6.0
	icon.offset_right = -6.0
	icon.offset_bottom = -6.0
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return root

func _on_deck_slot_remove_button_gui_input(event: InputEvent, deck_stamp_index: int) -> void:
	if !(event is InputEventMouseButton):
		return
	var mouse_button := event as InputEventMouseButton
	if mouse_button.button_index != MOUSE_BUTTON_LEFT or !mouse_button.pressed:
		return
	accept_event()
	_on_remove_selected_deck_stamp_pressed(deck_stamp_index)

func _create_deck_slot_remove_button_style(bg_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.content_margin_left = 0
	style.content_margin_top = 0
	style.content_margin_right = 0
	style.content_margin_bottom = 0
	style.bg_color = bg_color
	style.border_width_left = 0
	style.border_width_top = 0
	style.border_width_right = 0
	style.border_width_bottom = 0
	var radius: int = int(DECK_SLOT_REMOVE_BUTTON_SIZE.x * 0.5)
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style

func _layout_deck_slot_remove_button(stamp_visual: StampVisual, remove_button: Control) -> void:
	if stamp_visual == null or remove_button == null or !is_instance_valid(remove_button):
		return

	remove_button.custom_minimum_size = DECK_SLOT_REMOVE_BUTTON_SIZE
	remove_button.size = DECK_SLOT_REMOVE_BUTTON_SIZE
	var scaled_stamp_size: Vector2 = STAMP_VISUAL_SIZE * stamp_visual.rest_scale
	var stamp_top_left: Vector2 = _get_stamp_visual_draw_top_left(stamp_visual)
	var corner: Vector2 = stamp_top_left + Vector2(scaled_stamp_size.x, 0.0) + DECK_SLOT_REMOVE_BUTTON_CORNER_PULL
	remove_button.position = corner - DECK_SLOT_REMOVE_BUTTON_SIZE * 0.5

func _set_slot_remove_button_visible(remove_button: Control, should_show: bool) -> void:
	if remove_button == null or !is_instance_valid(remove_button):
		return
	remove_button.visible = should_show && is_creating_deck

func _queue_slot_remove_button_hover_update(stamp_slot: Control, remove_button: Control) -> void:
	call_deferred("_update_slot_remove_button_hover", stamp_slot, remove_button)

func _update_slot_remove_button_hover(stamp_slot: Control, remove_button: Control) -> void:
	if stamp_slot == null or remove_button == null or !is_instance_valid(stamp_slot) or !is_instance_valid(remove_button):
		return
	var mouse_position: Vector2 = get_viewport().get_mouse_position()
	var is_hovered: bool = stamp_slot.get_global_rect().has_point(mouse_position) or (remove_button.visible and remove_button.get_global_rect().has_point(mouse_position))
	_set_slot_remove_button_visible(remove_button, is_hovered)

func _on_selected_deck_stamp_drag_started(_stamp_visual: StampVisual, deck_stamp_index: int) -> void:
	_set_stamp_drag_floating(_stamp_visual, true)
	if is_creating_deck:
		_start_drag_lamp(deck_stamp_index, _stamp_visual)

func _on_selected_deck_stamp_drag_released(stamp_visual: StampVisual, deck_stamp_index: int) -> void:
	_set_stamp_drag_floating(stamp_visual, false)
	if !is_creating_deck:
		_stop_drag_lamp(0.0)
		if stamp_visual != null and is_instance_valid(stamp_visual):
			stamp_visual.fly_home()
		return

	var mouse_position := get_viewport().get_mouse_position()
	if !deck_stamp_scroll.get_global_rect().has_point(mouse_position):
		_stop_drag_lamp(0.0)
		if stamp_visual != null and is_instance_valid(stamp_visual):
			stamp_visual.fly_home()
		return

	var target_index: int = _get_deck_drop_index(mouse_position)
	if target_index < 0 or target_index >= MAX_DECK_SIZE or target_index == deck_stamp_index:
		_stop_drag_lamp(0.0)
		if stamp_visual != null and is_instance_valid(stamp_visual):
			stamp_visual.fly_home()
		return

	_stop_drag_lamp(DRAG_LAMP_LINGER_SECONDS)
	_swap_or_move_deck_slots(deck_stamp_index, target_index)
	_refresh_selected_deck_stamps()
	_play_codex_slot_press(target_index)
	_update_deck_editor_state()

func _set_stamp_drag_floating(stamp_visual: StampVisual, floating: bool) -> void:
	if stamp_visual == null or !is_instance_valid(stamp_visual):
		return
	var previous_global_position: Vector2 = stamp_visual.global_position
	stamp_visual.top_level = floating
	stamp_visual.global_position = previous_global_position
	if floating:
		stamp_visual.z_as_relative = false
		stamp_visual.z_index = DRAGGED_STAMP_Z_INDEX
	else:
		stamp_visual.z_as_relative = true
		stamp_visual.z_index = 0

func _on_remove_selected_deck_stamp_pressed(deck_stamp_index: int) -> void:
	if deck_stamp_index < 0 or deck_stamp_index >= selected_deck_stamps.size():
		return

	# The copy goes back to the album, whose count for it pops.
	var removed_stamp = selected_deck_stamps[deck_stamp_index]
	if removed_stamp is Dictionary:
		stamp_browser_controller.pop_badge_print_id = StampPrintLibrary.resolve_print_id_alias(str(removed_stamp.get("print_id", "")))
	selected_deck_stamps[deck_stamp_index] = null
	_reindex_selected_deck_stamps()
	_refresh_selected_deck_stamps()
	_update_deck_editor_state()
	_show_page(stamp_browser_controller.get_current_page())

func _populate_saved_decks_list() -> void:
	saved_deck_list_controller.populate_saved_decks_list()

func _get_print_for_deck_stamp(deck_stamp: Dictionary) -> StampPrint:
	var print_id: String = str(deck_stamp.get("print_id", ""))
	if !print_id.is_empty():
		var stamp_print: StampPrint = StampPrintLibrary.get_print(print_id)
		if stamp_print != null:
			return stamp_print

	var stamp_code: String = str(deck_stamp.get("stamp_code", ""))
	if stamp_code.is_empty():
		var stamp: Stamp = StampLibrary.get_stamp(str(deck_stamp.get("stamp_name", "")))
		if stamp != null:
			stamp_code = PlayerCollectionStore.get_stamp_code(stamp)

	var variant_id: String = str(deck_stamp.get("variant_id", PlayerCollectionStore.DEFAULT_VARIANT_ID))
	return StampPrintLibrary.get_print(StampPrintLibrary.get_print_id(stamp_code, variant_id))

func _get_deck_stamp_display_name(stamp: Stamp, stamp_print: StampPrint) -> String:
	if stamp_print == null or stamp_print.variant_id == PlayerCollectionStore.DEFAULT_VARIANT_ID:
		return stamp.stamp_name
	return "%s - %s" % [stamp.stamp_name, stamp_print.get_display_name()]

func _create_deck_stamp_entry(print_id: String, slot: int) -> Dictionary:
	var stamp_print: StampPrint = StampPrintLibrary.get_print(print_id)
	var stamp: Stamp = StampPrintLibrary.get_stamp_for_print(stamp_print)
	if stamp == null:
		return {}

	var owned_item: Dictionary = PlayerCollectionStore.get_owned_item_for_print(stamp_print)
	var stamp_code: String = PlayerCollectionStore.get_stamp_code(stamp)
	var variant_id: String = str(owned_item.get("variant_id", stamp_print.variant_id))
	if variant_id.is_empty():
		variant_id = PlayerCollectionStore.DEFAULT_VARIANT_ID

	return {
		"slot": slot,
		"print_id": stamp_print.print_id,
		"stamp_code": stamp_code,
		"stamp_name": stamp.stamp_name,
		"variant_id": variant_id,
		"variant_name": str(owned_item.get("variant_name", stamp_print.get_display_name())),
		"collection_instance_id": str(owned_item.get("instance_id", "")),
		"item_def_key": str(owned_item.get("item_def_key", stamp_print.print_id)),
		"steam_item_instance_id": str(owned_item.get("steam_item_instance_id", "")),
		"steam_item_def_id": str(owned_item.get("steam_item_def_id", "")),
	}

func _can_add_stamp_to_deck(stamp: Stamp) -> bool:
	if stamp == null:
		return false

	return _get_selected_stamp_count(stamp) < MAX_COPIES_PER_STAMP && _selected_deck_accepts_set(stamp.Set)

## A codex holds stamps of one set: an empty one takes any set, after that
## only the set of the stamps already in it, until it is emptied again.
func _selected_deck_accepts_set(stamp_set: String) -> bool:
	var deck_sets: Array[String] = _get_selected_deck_sets()
	return deck_sets.is_empty() || (deck_sets.size() == 1 && deck_sets[0] == stamp_set)

## More than one only in a codex saved before the one-set rule.
func _get_selected_deck_sets() -> Array[String]:
	var deck_sets: Array[String] = []
	for deck_stamp in selected_deck_stamps:
		if !(deck_stamp is Dictionary):
			continue
		var stamp_set: String = PlayerDeckStore.get_deck_stamp_set(deck_stamp)
		if !stamp_set.is_empty() && !deck_sets.has(stamp_set):
			deck_sets.append(stamp_set)
	return deck_sets

func _get_selected_stamp_count(stamp: Stamp) -> int:
	if stamp == null:
		return 0

	var stamp_code: String = PlayerCollectionStore.get_stamp_code(stamp)
	var count: int = 0
	for deck_stamp in selected_deck_stamps:
		if deck_stamp is Dictionary && str(deck_stamp.get("stamp_code", "")) == stamp_code:
			count += 1
	return count

func _has_too_many_stamp_copies() -> bool:
	var stamp_counts: Dictionary = {}
	for deck_stamp in selected_deck_stamps:
		if !(deck_stamp is Dictionary):
			continue

		var stamp_code: String = str(deck_stamp.get("stamp_code", "")).strip_edges()
		if stamp_code.is_empty():
			continue

		var next_count: int = int(stamp_counts.get(stamp_code, 0)) + 1
		if next_count > MAX_COPIES_PER_STAMP:
			return true
		stamp_counts[stamp_code] = next_count
	return false

func _on_edit_deck_pressed(deck_data: Dictionary) -> void:
	# Opening another codex over an open one keeps the tag from before both.
	if !is_creating_deck:
		_lend_album_to_codex()
	else:
		album_codex_set = ""
	is_creating_deck = true
	is_editing_deck_name = false
	editing_deck_id = str(deck_data.get("deck_id", ""))
	deck_name_edit.text = PlayerDeckStore.get_deck_display_name(deck_data)
	_sync_deck_name_display()
	selected_deck_stamps.clear()
	_ensure_selected_deck_slots()
	var ownership_info: Dictionary = PlayerDeckStore.get_deck_ownership_info(deck_data)

	# A codex short of copies opens with what the player still has, leaving
	# the missing slots empty to fill again.
	var stamps: Array = []
	if int(ownership_info.get("missing_count", 0)) > 0:
		stamps = PlayerDeckStore.get_owned_stamps_from_deck(deck_data)
	else:
		var deck_stamps = deck_data.get("stamps", [])
		if deck_stamps is Array:
			stamps = deck_stamps

	for index in range(stamps.size()):
		var deck_stamp = stamps[index]
		if deck_stamp is Dictionary:
			var normalized_stamp: Dictionary = deck_stamp.duplicate(true)
			var slot_index: int = int(normalized_stamp.get("slot", index))
			if slot_index < 0 or slot_index >= MAX_DECK_SIZE or !_is_deck_slot_empty(slot_index):
				slot_index = _get_first_empty_deck_slot()
			if slot_index == -1:
				break
			_set_deck_slot(slot_index, normalized_stamp)

	dragged_print_id = ""
	_refresh_selected_deck_stamps()
	_reset_codex_scroll()
	editing_codex_opened_signature = _get_editing_codex_signature()
	# Opened, or switched to from another open codex: its count is not news.
	shown_codex_count = -1
	_update_deck_editor_state()
	_show_page(stamp_browser_controller.get_current_page())
