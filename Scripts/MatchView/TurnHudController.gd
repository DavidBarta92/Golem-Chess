extends RefCounted

const DIALOGUE_PANEL = preload("res://Scenes/DialoguePanel.tscn")

const TURN_TIMER_LIMIT_SECONDS: int = 600

# Two clocks now, one per player. The deck counters key themselves by owner
# colour (1 and -1), so these stay clear of those.
const TURN_TIMER_COUNTER_KEY: int = 0
const TURN_TIMER_OPPONENT_COUNTER_KEY: int = 2
const CLOCK_FRAME_TEXTURE: Texture2D = preload("res://Assets/clock_frame_double.png")
const CLOCK_BUTTON_TEXTURE: Texture2D = preload("res://Assets/clock_frame_button.png")
const CLOCK_BACK_TEXTURE: Texture2D = preload("res://Assets/clock_frame_back.png")
## From the top of the screen: clear of the move strip there (MatchLogStrip),
## open or not, so that the clock never has to move.
const TURN_TIMER_GAP: float = 41.0

# Under the stamp previews and the flash a played stamp makes, which run from
# 899 up to 980 - those always read over the clock.
const TURN_TIMER_Z_INDEX: int = 890
const PLAYER_PORTRAIT_Z_INDEX: int = 928

var canvas_layer: CanvasLayer
var tween_owner: Node

var _last_knocked_turn_color: int = 0
## Hands back the match background, for the pieces of interface that live
## inside it rather than in the HUD's own layer.
var match_background_provider: Callable
var result_rays_material_provider: Callable

var deck_counter_size: Vector2 = Vector2(82, 42)
## Where the two tabs stand on the 1920x1080 canvas the room is drawn on, so
## they stay under the board's near corners whatever shape the window is. The
## Turn Page tab's twin is set on the node in main.tscn.
const END_TURN_TAB_CANVAS_X: float = 1125.0

var player_portrait_size: Vector2 = Vector2(224, 89)
var player_portrait_top_position: Vector2 = Vector2(70, 4)

var create_digit_counter_callback: Callable
var set_digit_counter_value_callback: Callable
var end_turn_pressed_callback: Callable
var game_over_provider: Callable
var can_control_current_turn_provider: Callable
var tutorial_end_turn_allowed_provider: Callable
var show_first_turn_end_provider: Callable
var can_end_first_turn_provider: Callable
var can_switch_action_provider: Callable
var can_affix_action_provider: Callable
var can_move_action_provider: Callable
var current_turn_color_provider: Callable
var turn_timer_timeout_callback: Callable
## Off for a match that is not played against time at all (a puzzle): the
## clock stays out of sight.
var clock_enabled: bool = true
## Told the turn colour when the turn passes, and whether to animate it: the
## first call of a match only sets things in place.
var turn_changed_callback: Callable
var local_view_color_provider: Callable
var own_color_provider: Callable
var visible_viewport_size_provider: Callable
var board_screen_size_provider: Callable
var game_result_context_provider: Callable

var end_turn_button: Button
var turn_timer_counter_container: Control
var player_clock_seconds: Dictionary = {0: 300.0, 1: 300.0}
const INK_WRITE_SHADER = preload("res://Shaders/ink_write_reveal.gdshader")
const RESULT_RAYS_NAME: String = "ResultRays"
# The result screen's moods. Shades are the picture darkening behind the words;
# inks are the words' colour.
const RESULT_NEUTRAL_SHADE: Color = Color(0.0, 0.0, 0.0, 0.62)
const RESULT_NEUTRAL_INK: Color = Color(1.0, 1.0, 1.0)
const RESULT_WIN_SHADE: Color = Color(0.14, 0.08, 0.02, 0.56)
const RESULT_WIN_INK: Color = Color(1.0, 0.93, 0.72)
const RESULT_LOSS_SHADE: Color = Color(0.02, 0.04, 0.08, 0.72)
const RESULT_LOSS_INK: Color = Color(0.76, 0.82, 0.9)
const RESULT_SHADE_SECONDS: float = 0.5
const RESULT_WRITE_DELAY: float = 0.15
const RESULT_WRITE_SECONDS: float = 0.75
const RESULT_WIN_SWELL: float = 1.5
const RESULT_WIN_SWELL_SECONDS: float = 0.6
## How far above its place a loss's words start, in pixels, and how slowly they sink.
const RESULT_LOSS_SINK: float = 46.0
const RESULT_LOSS_SINK_SECONDS: float = 1.2
const RESULT_RAYS_SIZE: float = 640.0
const RESULT_RAYS_END_SIZE: float = 1.8
const RESULT_RAYS_ALPHA: float = 0.6
const RESULT_RAYS_BURST_SECONDS: float = 0.8
const RESULT_RAYS_TURN_SECONDS: float = 40.0
## The result's tunes (Audio/Jingles), as the words go up: a win's is the
## story's own in a story match. The tutorial and the puzzles play none
## (MatchBoard.plays_result_sound).
const RESULT_WON_STORY_SOUND: String = "story_match_won"
const RESULT_WON_SOUND: String = "random_match_won"
const RESULT_LOST_SOUND: String = "match_lost"
## As each turn is announced, the player's own and the opponent's (Audio/Jingles).
const TURN_START_SOUND: String = "turn_start"
## "Play again right away?" under a lost story fight's result (show_retry_prompt):
## it comes once the words have sunk into place and the reward line is stamped.
const RETRY_PROMPT_DELAY_SECONDS: float = 1.7
const RETRY_PROMPT_FADE_SECONDS: float = 0.45
const RETRY_PROMPT_FONT_SIZE: int = 38
const RETRY_PROMPT_BUTTON_SIZE: Vector2 = Vector2(150.0, 36.0)
## Below the result's words, or below the reward line when there is one
## (MatchRewardPresenter: its gap and its height).
const RETRY_PROMPT_GAP: float = 16.0
const RETRY_PROMPT_REWARD_LINE_ROOM: float = 14.0 + 52.0
## Where the paper scrap under the buttons comes from (ShopWindowPanel).
const RETRY_PROMPT_PANEL_THEME = preload("res://ui/themes/collection_theme.tres")

var result_overlay: ColorRect
var result_label: Label
var result_tween: Tween
var retry_prompt: Control
var turn_banner: TurnBanner
## Over the whole interface, under the result's overlay.
const TURN_BANNER_Z_INDEX: int = 1900
var player_name_labels: Dictionary = {}
var player_portrait_views: Dictionary = {}
## Set by BossDialogueDirector while it is showing a line in the opponent panel.
## The colour behind the opponent's face: plain white, where the mentor and
## the comics use a warm card.
const OPPONENT_PORTRAIT_BACKGROUND: Color = Color(1.0, 1.0, 1.0, 1.0)

## Drops the opponent's panel so its words land below the drawn window rather
## than across its lower frame. Only this panel: the comics and the tutorial
## use the same scene and want it where it is.
const OPPONENT_PANEL_DROP: float = 44.0

var opponent_panel: DialoguePanel
var opponent_panel_managed_by_hud: bool = false
## Owns when the opponent is on screen and for how long. Null for a panel the
## HUD did not build - the tutorial brings its own and drives it itself.
var opponent_speech: OpponentSpeechPanel
var current_player_names: Dictionary = {
	0: tr("Player"),
	1: tr("Opponent"),
}
var current_player_portraits: Dictionary = {
	0: PortraitLibrary.get_default_portrait_for_player_id(0),
	1: PortraitLibrary.get_default_portrait_for_player_id(1),
}

func configure(config: Dictionary) -> void:
	canvas_layer = config.get("canvas_layer", canvas_layer)
	tween_owner = config.get("tween_owner", tween_owner)
	match_background_provider = config.get("match_background_provider", match_background_provider)
	result_rays_material_provider = config.get("result_rays_material_provider", result_rays_material_provider)
	deck_counter_size = config.get("deck_counter_size", deck_counter_size)
	player_portrait_size = config.get("player_portrait_size", player_portrait_size)
	player_portrait_top_position = config.get("player_portrait_top_position", player_portrait_top_position)
	current_player_names = config.get("current_player_names", current_player_names)
	current_player_portraits = config.get("current_player_portraits", current_player_portraits)

	create_digit_counter_callback = config.get("create_digit_counter_callback", create_digit_counter_callback)
	set_digit_counter_value_callback = config.get("set_digit_counter_value_callback", set_digit_counter_value_callback)
	end_turn_pressed_callback = config.get("end_turn_pressed_callback", end_turn_pressed_callback)
	game_over_provider = config.get("game_over_provider", game_over_provider)
	can_control_current_turn_provider = config.get("can_control_current_turn_provider", can_control_current_turn_provider)
	tutorial_end_turn_allowed_provider = config.get("tutorial_end_turn_allowed_provider", tutorial_end_turn_allowed_provider)
	show_first_turn_end_provider = config.get("show_first_turn_end_provider", show_first_turn_end_provider)
	can_end_first_turn_provider = config.get("can_end_first_turn_provider", can_end_first_turn_provider)
	can_switch_action_provider = config.get("can_switch_action_provider", can_switch_action_provider)
	can_affix_action_provider = config.get("can_affix_action_provider", can_affix_action_provider)
	can_move_action_provider = config.get("can_move_action_provider", can_move_action_provider)
	current_turn_color_provider = config.get("current_turn_color_provider", current_turn_color_provider)
	turn_timer_timeout_callback = config.get("turn_timer_timeout_callback", turn_timer_timeout_callback)
	turn_changed_callback = config.get("turn_changed_callback", turn_changed_callback)
	local_view_color_provider = config.get("local_view_color_provider", local_view_color_provider)
	own_color_provider = config.get("own_color_provider", own_color_provider)
	visible_viewport_size_provider = config.get("visible_viewport_size_provider", visible_viewport_size_provider)
	board_screen_size_provider = config.get("board_screen_size_provider", board_screen_size_provider)
	game_result_context_provider = config.get("game_result_context_provider", game_result_context_provider)

func create_end_turn_ui() -> void:
	if canvas_layer == null or !is_instance_valid(canvas_layer):
		return

	# A tab under the right-hand end of the board: up when the turn can be
	# ended, gone below the edge when it cannot.
	var tab := MatchTabButton.new()
	tab.canvas_centre_x = END_TURN_TAB_CANVAS_X
	end_turn_button = tab
	canvas_layer.add_child(end_turn_button)
	end_turn_button.name = "EndTurnTab"
	end_turn_button.text = tr("END_TURN")
	end_turn_button.z_index = 960

	# Parented to the tab rather than placed beside it, so it rides along as
	# the tab slides instead of being re-measured on every move.
	if end_turn_pressed_callback.is_valid():
		end_turn_button.pressed.connect(func(): end_turn_pressed_callback.call())
	update_end_turn_button()

## Two clocks in one drawn frame: the opponent above, the player below. Each
## is a four digit counter with no frame and no colon of its own, because the
## drawing supplies both and is laid over the top.
func create_turn_timer_ui() -> void:
	if !create_digit_counter_callback.is_valid() or canvas_layer == null:
		return

	var clock := MatchClock.new()
	turn_timer_counter_container = clock
	canvas_layer.add_child(clock)
	clock.name = "ChessClock"
	clock.z_index = TURN_TIMER_Z_INDEX
	clock.modulate = MatchBackgroundController.PAPER_TINT
	clock.build(
		CLOCK_BACK_TEXTURE,
		CLOCK_FRAME_TEXTURE,
		CLOCK_BUTTON_TEXTURE,
		Callable(self, "_make_clock_counter"),
		deck_counter_size.y,
		TURN_TIMER_OPPONENT_COUNTER_KEY,
		TURN_TIMER_COUNTER_KEY
	)

	reset_turn_timer()
	arrange_turn_timer_ui()
	update_turn_timer_visibility()

## A four digit counter for one of the clock's faces: no frame and no colon of
## its own, because the drawn tag carries both. It works out its own colon gap
## from the width it is told to fill, since only it knows how wide a digit is.
func _make_clock_counter(counter_name: String, counter_key: int, span: float) -> Control:
	return create_digit_counter_callback.call(counter_name, counter_key, 4, true, {
		"show_frame": false,
		"separator_glyph": false,
		"span_width": span,
		"content_inset_x": 0.0,
	}) as Control

## Shows or hides one piece of the match interface by name.
##
## A match has all of it up from the first frame. The tutorial brings it in one
## piece at a time, as it teaches what each is for, so it needs to address them
## singly - and by something steadier than a node path, since several of these
## are built at runtime and live in different parts of the tree.
##
## Known names: codex, opponent_codex, page_counter, turn_page, end_turn,
## clock, opponent_panel.
func set_hud_element_visible(element: StringName, shown: bool) -> void:
	var node: CanvasItem = _find_hud_element(element)
	if node != null:
		node.visible = shown

func _find_hud_element(element: StringName) -> CanvasItem:
	match element:
		&"end_turn":
			return end_turn_button
		&"clock":
			return turn_timer_counter_container
		&"opponent_panel":
			return opponent_panel
		&"codex":
			return canvas_layer.get_node_or_null("Codex") as CanvasItem if canvas_layer != null else null
		&"opponent_codex":
			if match_background_provider.is_valid():
				var background = match_background_provider.call()
				if background != null:
					return background.get_node_or_null("OpponentCodexSlot/Codex") as CanvasItem
			return null
		&"page_counter", &"turn_page":
			var panel: Node = canvas_layer.get_node_or_null("CodexPanel") if canvas_layer != null else null
			if panel == null:
				return null
			var child_name: String = "PageMarks" if element == &"page_counter" else "TurnPageButton"
			return panel.get_node_or_null(child_name) as CanvasItem
	push_warning("Unknown HUD element: %s" % element)
	return null

func create_result_ui() -> void:
	if canvas_layer == null or !is_instance_valid(canvas_layer):
		return

	result_overlay = ColorRect.new()
	canvas_layer.add_child(result_overlay)
	result_overlay.visible = false
	result_overlay.color = Color(0.0, 0.0, 0.0, 0.62)
	result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	result_overlay.anchor_right = 1.0
	result_overlay.anchor_bottom = 1.0
	result_overlay.offset_left = 0.0
	result_overlay.offset_top = 0.0
	result_overlay.offset_right = 0.0
	result_overlay.offset_bottom = 0.0
	result_overlay.z_index = 2000

	result_label = Label.new()
	result_overlay.add_child(result_label)
	result_label.anchor_right = 1.0
	result_label.anchor_bottom = 1.0
	result_label.offset_left = 0.0
	result_label.offset_top = 0.0
	result_label.offset_right = 0.0
	result_label.offset_bottom = 0.0
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Display's face; the size is this line's own (see Docs/Style/OVERRIDES.md).
	result_label.theme_type_variation = &"DisplayLabel"
	result_label.label_settings = make_big_line_settings()

## The size and outline of the big lines in the middle of the screen: the
## result, and whose turn it is.
func make_big_line_settings() -> LabelSettings:
	var label_settings := LabelSettings.new()
	label_settings.font_size = 72
	label_settings.font_color = Color(1.0, 1.0, 1.0)
	label_settings.outline_size = 8
	label_settings.outline_color = UiPalette.INK
	return label_settings

func create_turn_banner_ui() -> void:
	if canvas_layer == null or !is_instance_valid(canvas_layer):
		return

	turn_banner = TurnBanner.new()
	canvas_layer.add_child(turn_banner)
	turn_banner.name = "TurnBanner"
	turn_banner.z_index = TURN_BANNER_Z_INDEX
	# Printed on the same paper as the room, like the rest of the interface.
	turn_banner.modulate = MatchBackgroundController.PAPER_TINT
	turn_banner.theme_type_variation = &"DisplayLabel"
	turn_banner.label_settings = make_big_line_settings()

## Says whose turn it is: the player's own, or the opponent's by name. Every
## turn begins with the same chime, for a player looking elsewhere.
func announce_turn(turn_color: int) -> void:
	if turn_banner == null or !is_instance_valid(turn_banner):
		return
	if turn_color == get_own_color():
		turn_banner.announce(tr("YOUR_TURN"))
	else:
		turn_banner.announce(tr("OPPONENT_TURN") % get_display_name_for_player(BoardConfig.get_player_id_for_color(turn_color)))
	SFXManager.play(TURN_START_SOUND)

## rating_change_text: an extra line under the result - the player's rating
## change after a rated match - or empty for none.
func show_result_message(winner_color: int, rating_change_text: String = "") -> void:
	if result_label == null or result_overlay == null:
		return
	var mood: int = 0
	if turn_banner != null and is_instance_valid(turn_banner):
		turn_banner.dismiss()

	var context: Dictionary = get_game_result_context()
	if bool(context.get("is_ai_vs_ai_batch", false)):
		result_label.text = tr("%s WINS!\nMATCH %d / %d") % [
			tr("WHITE") if winner_color == 1 else tr("BLACK"),
			int(context.get("ai_matches_played", 0)) + 1,
			int(context.get("ai_match_count", 0)),
		]
	elif bool(context.get("side_is_null", false)):
		result_label.text = tr("WHITE WINS!") if winner_color == 1 else tr("BLACK WINS!")
	else:
		var won: bool = winner_color == get_own_color()
		result_label.text = tr("YOU WON!") if won else tr("YOU LOST!")
		if bool(context.get("plays_result_sound", true)):
			if !won:
				SFXManager.play(RESULT_LOST_SOUND)
			else:
				SFXManager.play(RESULT_WON_STORY_SOUND if bool(context.get("is_story_match", false)) else RESULT_WON_SOUND)
		mood = 1 if won else -1
	if !rating_change_text.is_empty():
		result_label.text += "\n" + rating_change_text
	result_overlay.visible = true
	play_result_reveal(mood)

## The result comes on like the drawn world it ends: the picture darkens, warm
## for a win and cold for a loss, and the words are written in, in ink - a
## win's swelling up out of a blaze of gold, a loss's sinking into place.
## `mood` is 1 for the player's win, -1 for their loss, 0 for a match they
## only watched.
func play_result_reveal(mood: int) -> void:
	if result_tween != null and result_tween.is_valid():
		result_tween.kill()
	var old_rays: Node = result_overlay.get_node_or_null(RESULT_RAYS_NAME)
	if old_rays != null:
		old_rays.queue_free()

	var shade: Color = RESULT_NEUTRAL_SHADE
	var ink: Color = RESULT_NEUTRAL_INK
	if mood > 0:
		shade = RESULT_WIN_SHADE
		ink = RESULT_WIN_INK
	elif mood < 0:
		shade = RESULT_LOSS_SHADE
		ink = RESULT_LOSS_INK
	result_overlay.color = Color(shade, 0.0)
	result_label.label_settings.font_color = ink

	# The ink runs across the words only, not the whole width of the screen.
	var font: Font = result_label.get_theme_font(&"font")
	var text_width: float = font.get_multiline_string_size(result_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, result_label.label_settings.font_size).x if font != null else result_label.size.x
	var writing := ShaderMaterial.new()
	writing.shader = INK_WRITE_SHADER
	writing.set_shader_parameter(&"progress", 0.0)
	writing.set_shader_parameter(&"write_from", (result_label.size.x - text_width) * 0.5)
	writing.set_shader_parameter(&"write_to", (result_label.size.x + text_width) * 0.5)
	# The title's own stamp comes back once the words are written.
	var title_material: Material = result_label.material
	result_label.material = writing
	result_label.pivot_offset = result_label.size * 0.5
	result_label.scale = Vector2.ONE * (RESULT_WIN_SWELL if mood > 0 else 1.0)
	result_label.position.y = -RESULT_LOSS_SINK if mood < 0 else 0.0

	result_tween = result_overlay.create_tween()
	result_tween.tween_property(result_overlay, "color", shade, RESULT_SHADE_SECONDS)
	result_tween.parallel().tween_property(writing, "shader_parameter/progress", 1.0, RESULT_WRITE_SECONDS).set_delay(RESULT_WRITE_DELAY).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	if mood > 0:
		result_tween.parallel().tween_property(result_label, "scale", Vector2.ONE, RESULT_WIN_SWELL_SECONDS).set_delay(RESULT_WRITE_DELAY).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		add_result_rays()
	elif mood < 0:
		result_tween.parallel().tween_property(result_label, "position:y", 0.0, RESULT_LOSS_SINK_SECONDS).set_delay(RESULT_WRITE_DELAY).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	result_tween.tween_callback(func(): result_label.material = title_material)

## Puts "play again right away?" and its two buttons under a lost story
## fight's result, on the finished board - there is no screen of its own for
## it. `under_reward_line` leaves room for the reward line (the rating's
## change) between the words and the question. `on_yes` / `on_no` are called
## once, by whichever button is pressed first.
func show_retry_prompt(under_reward_line: bool, on_yes: Callable, on_no: Callable) -> void:
	if result_overlay == null or !is_instance_valid(result_overlay) or result_label == null:
		return
	if retry_prompt != null and is_instance_valid(retry_prompt):
		retry_prompt.queue_free()
	# Clicks go by tree order, not by z_index: HUD pieces added after the
	# overlay - the crown meter on the board's rim lies right beside the
	# buttons - would take their clicks although they are drawn under it.
	result_overlay.move_to_front()

	var prompt := VBoxContainer.new()
	prompt.name = "RetryPrompt"
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt.add_theme_constant_override("separation", 16)
	result_overlay.add_child(prompt)
	retry_prompt = prompt

	var question := Label.new()
	question.name = "Question"
	question.text = tr("RETRY_PROMPT_TITLE")
	question.mouse_filter = Control.MOUSE_FILTER_IGNORE
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.theme_type_variation = &"DisplayLabel"
	var question_settings: LabelSettings = make_big_line_settings()
	question_settings.font_size = RETRY_PROMPT_FONT_SIZE
	question_settings.outline_size = 6
	question_settings.font_color = result_label.label_settings.font_color
	question.label_settings = question_settings
	prompt.add_child(question)

	# The buttons sit on a scrap of paper, as the pack opening's do on its dark
	# (PackOpeningOverlay's footer): bare, the theme's ink buttons are lost on
	# the result's shade.
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_child(centre)
	var paper := PanelContainer.new()
	paper.name = "Paper"
	paper.theme = RETRY_PROMPT_PANEL_THEME
	paper.theme_type_variation = &"ShopWindowPanel"
	centre.add_child(paper)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 8)
	paper.add_child(margin)
	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	margin.add_child(buttons)
	var yes_button: Button = _make_retry_button("YesButton", tr("RETRY_PROMPT_YES"))
	var no_button: Button = _make_retry_button("NoButton", tr("RETRY_PROMPT_NO"))
	buttons.add_child(yes_button)
	buttons.add_child(no_button)
	var answered := [false]
	var answer := func(callback: Callable) -> void:
		if answered[0]:
			return
		answered[0] = true
		yes_button.disabled = true
		no_button.disabled = true
		if callback.is_valid():
			callback.call()
	yes_button.pressed.connect(answer.bind(on_yes))
	no_button.pressed.connect(answer.bind(on_no))

	# Under the words where they come to rest - not where they are sinking
	# from - and under the reward line if there is one.
	var font: Font = result_label.get_theme_font(&"font")
	var text_height: float = float(result_label.label_settings.font_size)
	if font != null:
		text_height = font.get_multiline_string_size(result_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, result_label.label_settings.font_size).y
	var area: Vector2 = result_overlay.size
	var top: float = area.y * 0.5 + text_height * 0.5 + RETRY_PROMPT_GAP
	if under_reward_line:
		top += RETRY_PROMPT_REWARD_LINE_ROOM
	prompt.reset_size()
	prompt.size.x = area.x
	prompt.position = Vector2(0.0, top)

	# Not to be pressed before it can be read.
	prompt.modulate.a = 0.0
	prompt.visible = false
	var tween := prompt.create_tween()
	tween.tween_interval(RETRY_PROMPT_DELAY_SECONDS)
	tween.tween_callback(func() -> void: prompt.visible = true)
	tween.tween_property(prompt, "modulate:a", 1.0, RETRY_PROMPT_FADE_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)

func _make_retry_button(button_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = RETRY_PROMPT_BUTTON_SIZE
	return button

## The win's gold blaze behind the words: the stamp affix's rays, bursting out
## and then turning slowly for as long as the result stays up.
func add_result_rays() -> void:
	if !result_rays_material_provider.is_valid():
		return
	var rays_material: ShaderMaterial = result_rays_material_provider.call() as ShaderMaterial
	if rays_material == null:
		return
	var rays := ColorRect.new()
	rays.name = RESULT_RAYS_NAME
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rays.material = rays_material
	rays.size = Vector2.ONE * RESULT_RAYS_SIZE
	rays.pivot_offset = rays.size * 0.5
	rays.position = result_overlay.size * 0.5 - rays.pivot_offset
	result_overlay.add_child(rays)
	result_overlay.move_child(rays, 0)

	var burst: Tween = rays.create_tween()
	burst.tween_property(rays_material, "shader_parameter/size", RESULT_RAYS_END_SIZE, RESULT_RAYS_BURST_SECONDS).set_delay(RESULT_WRITE_DELAY).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	burst.parallel().tween_property(rays_material, "shader_parameter/alpha_strength", RESULT_RAYS_ALPHA, RESULT_RAYS_BURST_SECONDS * 0.5).set_delay(RESULT_WRITE_DELAY)
	var turn: Tween = rays.create_tween().set_loops()
	turn.tween_property(rays, "rotation", TAU, RESULT_RAYS_TURN_SECONDS).from(0.0)

func initialize_player_portraits() -> void:
	current_player_portraits = {
		0: PortraitLibrary.get_default_portrait_for_player_id(0),
		1: PortraitLibrary.get_default_portrait_for_player_id(1),
	}

func create_player_portrait_ui() -> void:
	ensure_opponent_panel()
	update_opponent_panel()

func create_player_name_ui() -> void:
	ensure_opponent_panel()
	update_opponent_panel()

func ensure_opponent_panel() -> void:
	if opponent_panel != null and is_instance_valid(opponent_panel):
		return
	if canvas_layer == null or !is_instance_valid(canvas_layer):
		return

	var existing_panel := canvas_layer.get_node_or_null("DialoguePanel") as DialoguePanel
	if existing_panel != null:
		opponent_panel = existing_panel
		opponent_panel_managed_by_hud = false
		# A panel the scene brought itself - the tutorial's mentor - still has
		# to be printed on the room's paper, or its whites come out colder
		# than everything around it.
		opponent_panel.modulate = MatchBackgroundController.PAPER_TINT
		return

	opponent_panel = DIALOGUE_PANEL.instantiate() as DialoguePanel
	opponent_panel.name = "OpponentPanel"
	opponent_panel.z_index = PLAYER_PORTRAIT_Z_INDEX
	canvas_layer.add_child(opponent_panel)
	opponent_panel_managed_by_hud = true
	opponent_panel.set_portrait_background_color(OPPONENT_PORTRAIT_BACKGROUND)
	# Printed on the same paper as the room, or its whites come out colder
	# than everything around them.
	opponent_panel.modulate = MatchBackgroundController.PAPER_TINT
	opponent_panel.set_vertical_nudge(OPPONENT_PANEL_DROP)

	opponent_speech = OpponentSpeechPanel.new()
	opponent_speech.name = "OpponentSpeech"
	opponent_panel.add_child(opponent_speech)
	opponent_speech.setup(opponent_panel)

func update_player_name_labels() -> void:
	update_opponent_panel()

func update_player_portrait_views() -> void:
	update_opponent_panel()

## The opponent is not a standing part of a match's interface: they appear
## because they have something to say and leave once it has been read, which is
## `opponent_speech`'s business. All that is left here is keeping the face lit
## for whoever's turn it is, for a line that happens to be up.
func update_opponent_panel() -> void:
	ensure_opponent_panel()
	if opponent_panel == null or !is_instance_valid(opponent_panel) or !opponent_panel_managed_by_hud:
		return

	for owner_color in [1, -1]:
		if !is_stamp_hand_top(owner_color):
			continue
		opponent_panel.set_turn_focus(owner_color == get_current_turn_color())
		return

func get_portrait_config_for_player(player_id: int) -> PortraitConfig:
	if current_player_portraits.has(player_id):
		return PortraitLibrary.config_from_data_or_default(current_player_portraits[player_id], player_id)

	var string_key: String = str(player_id)
	if current_player_portraits.has(string_key):
		return PortraitLibrary.config_from_data_or_default(current_player_portraits[string_key], player_id)

	return PortraitLibrary.get_default_portrait_for_player_id(player_id)

func get_display_name_for_player(player_id: int) -> String:
	if current_player_names.has(player_id):
		return str(current_player_names[player_id])
	var string_key: String = str(player_id)
	if current_player_names.has(string_key):
		return str(current_player_names[string_key])
	return tr("Player")

func update_end_turn_button() -> void:
	if end_turn_button == null:
		return
	end_turn_button.visible = !is_game_over() and get_bool(show_first_turn_end_provider, false)
	end_turn_button.disabled = !can_control_current_turn() or !get_bool(can_end_first_turn_provider, false) or !is_tutorial_end_turn_allowed()

func reset_turn_timer() -> void:
	player_clock_seconds = {0: float(TURN_TIMER_LIMIT_SECONDS), 1: float(TURN_TIMER_LIMIT_SECONDS)}
	update_turn_timer_label()
	update_turn_timer_visibility()

func sync_player_clocks(clock_state: Dictionary) -> void:
	if clock_state.is_empty():
		return
	for player_id in [0, 1]:
		var value = clock_state.get(player_id, clock_state.get(str(player_id), TURN_TIMER_LIMIT_SECONDS))
		player_clock_seconds[player_id] = maxf(float(value), 0.0)
	update_turn_timer_label()

func update_turn_timer(delta: float) -> void:
	if turn_timer_counter_container == null:
		return
	if is_game_over():
		turn_timer_counter_container.visible = false
		return

	update_turn_timer_visibility()
	_handle_turn_change()
	if !should_run_turn_timer():
		return
	# Only the player on the move loses time. The host does the same sum and
	# its figures arrive with every state sync; this is here so the digits move
	# smoothly between those.
	var active_player_id: int = BoardConfig.get_player_id_for_color(get_current_turn_color())
	player_clock_seconds[active_player_id] = maxf(
		float(player_clock_seconds.get(active_player_id, TURN_TIMER_LIMIT_SECONDS)) - maxf(delta, 0.0), 0.0)
	update_turn_timer_label()

## Everything that happens when the turn passes: the hanging clocks take a push
## and the rocker is thrown - and the rocker is what makes the sound, so there
## is nothing to play from here - and the board's light goes over. Read from the
## turn colour rather than hooked to a signal, because this already runs every
## frame and there is no signal that fires on exactly this.
func _handle_turn_change() -> void:
	var turn_color: int = get_current_turn_color()
	if turn_color == _last_knocked_turn_color:
		return
	var had_previous: bool = _last_knocked_turn_color != 0
	_last_knocked_turn_color = turn_color

	var clock: MatchClock = turn_timer_counter_container as MatchClock
	if clock != null:
		clock.set_player_to_move(turn_color == get_own_color())
		if had_previous:
			clock.nudge(float(turn_color))
	if turn_changed_callback.is_valid():
		turn_changed_callback.call(turn_color, had_previous)

func update_turn_timer_label(animate: bool = true) -> void:
	var own_player_id: int = BoardConfig.get_player_id_for_color(get_own_color())
	_set_clock_digits(TURN_TIMER_COUNTER_KEY, own_player_id, animate)
	_set_clock_digits(TURN_TIMER_OPPONENT_COUNTER_KEY, 1 - own_player_id, animate)

func _set_clock_digits(counter_key: int, player_id: int, animate: bool) -> void:
	var total_seconds: int = maxi(ceili(float(player_clock_seconds.get(player_id, TURN_TIMER_LIMIT_SECONDS))), 0)
	var timer_digits: int = floori(float(total_seconds) / 60.0) * 100 + total_seconds % 60
	set_digit_counter_value(counter_key, timer_digits, animate)

func update_turn_timer_visibility() -> void:
	if turn_timer_counter_container == null:
		return
	turn_timer_counter_container.visible = !is_game_over() and should_show_turn_timer()

## Shown in a single player match as well as a networked one. Whoever is on
## the move loses time, an AI included: its clock runs while it thinks, the same
## as the host's own clock does (NetworkGameHost.process). A batch of
## AI-against-AI games has nobody to time, so that one still hides it, and so
## does a story boss met before the clock is introduced (BossDefinition.show_clock).
func should_show_turn_timer() -> bool:
	return clock_enabled and !GameConfig.is_ai_vs_ai_batch and StoryManager.should_show_match_clock()

## Both clocks are on show, so this is no longer about whose turn it is - that
## is decided per clock in update_turn_timer. It only asks whether the match is
## running at all.
func should_run_turn_timer() -> bool:
	return should_show_turn_timer() and !is_game_over()

func arrange_turn_timer_ui() -> void:
	if turn_timer_counter_container == null:
		return

	# Hung in the top right-hand corner. Across, it is placed from the canvas,
	# so it stays clear of the board at any window shape. Down, it is held
	# against the top of the screen instead: the canvas can run past that edge,
	# and the clock does not grow with it.
	var viewport_size: Vector2 = turn_timer_counter_container.get_viewport_rect().size
	var centre_x: float = BoardCanvas.to_viewport(Vector2(BoardCanvas.RIGHT_SIDE_X, 0.0), viewport_size).x
	# The clock drifts sideways on its own; its place is worked out here, so
	# the drift is added here rather than written into the node by the clock.
	var clock: MatchClock = turn_timer_counter_container as MatchClock
	if clock == null:
		return
	centre_x += clock.sway_offset
	var box: Vector2 = turn_timer_counter_container.size
	if box.x <= 0.0 or box.y <= 0.0:
		box = turn_timer_counter_container.get_combined_minimum_size()
	var top_left := Vector2(centre_x - clock.face_offset().x, TURN_TIMER_GAP)
	turn_timer_counter_container.anchor_left = 0.0
	turn_timer_counter_container.anchor_right = 0.0
	turn_timer_counter_container.anchor_top = 0.0
	turn_timer_counter_container.anchor_bottom = 0.0
	turn_timer_counter_container.offset_left = top_left.x
	turn_timer_counter_container.offset_right = top_left.x + box.x
	turn_timer_counter_container.offset_top = top_left.y
	turn_timer_counter_container.offset_bottom = top_left.y + box.y
func set_digit_counter_value(owner_key: int, count: int, animate: bool) -> void:
	if set_digit_counter_value_callback.is_valid():
		set_digit_counter_value_callback.call(owner_key, count, animate)

func is_game_over() -> bool:
	return get_bool(game_over_provider, false)

func can_control_current_turn() -> bool:
	return get_bool(can_control_current_turn_provider, false)

func is_tutorial_end_turn_allowed() -> bool:
	return get_bool(tutorial_end_turn_allowed_provider, true)

func get_current_turn_color() -> int:
	return get_int(current_turn_color_provider, 1)

func is_stamp_hand_top(owner_color: int) -> bool:
	return owner_color != get_local_view_color()

func get_local_view_color() -> int:
	return get_int(local_view_color_provider, 1)

func get_own_color() -> int:
	return get_int(own_color_provider, 1)

func get_visible_viewport_size() -> Vector2:
	if visible_viewport_size_provider.is_valid():
		return visible_viewport_size_provider.call()
	if canvas_layer != null and is_instance_valid(canvas_layer):
		return canvas_layer.get_viewport().get_visible_rect().size
	return Vector2.ZERO

func get_board_screen_size() -> float:
	if board_screen_size_provider.is_valid():
		return float(board_screen_size_provider.call())
	return 0.0

func get_game_result_context() -> Dictionary:
	if game_result_context_provider.is_valid():
		return game_result_context_provider.call()
	return {}

func get_bool(provider: Callable, fallback: bool) -> bool:
	if provider.is_valid():
		return bool(provider.call())
	return fallback

func get_int(provider: Callable, fallback: int) -> int:
	if provider.is_valid():
		return int(provider.call())
	return fallback
