extends Control

## What a match paid and changed, shown on the result screen
## (Docs/TopBar/HANDOFF.md, "Match rewards"). Once the result's words are
## written:
##   1. a line is stamped in under them, an item at a time: "+50 (coin)" for
##      the win's coins, "+1 (pencil)" for its draw point, "(rank) +12" for
##      the rating's change in a rated match;
##   2. a torn scrap of the top bar tears on in the top-right corner with those
##      counters at their old values, and the ribbons of the quests the match
##      moved on hanging from it as they were before
##      (GlobalTopBar.show_match_reward);
##   3. the coins pop out of the line and fly into their counter, which climbs
##      as each lands;
##   4. the draw counter's number is written in, the pencil wiggling;
##   5. the rating rolls over like a mechanical counter, the counter stepping
##      up or down;
##   6. the quests' stitching grows, a quest done gets its seal.
## Each item of the line fades once it has been paid in. A click anywhere on
## the result finishes it at once. With nothing to show it does nothing.
##
## Everything is already in the stores when this starts (GameResultController
## pays first); the counters only show the old values until their turn.
## Started by GameResultController.present_match_reward, as a child of the
## result overlay, so it goes with the match.

const COIN_TEXTURE: Texture2D = preload("res://Assets/coin.svg")
const TOP_BAR_ICON_SCRIPT = preload("res://Scripts/TopBar/TopBarIcon.gd")
const RATING_BADGE_ICON_SCRIPT = preload("res://Scripts/Rating/RatingBadgeIcon.gd")

## After the result's words are written (TurnHudController: 0.15 + 0.75).
const LINE_DELAY_SECONDS: float = 1.0
const LINE_GAP: float = 14.0
const LINE_ITEM_GAP: int = 34
const LINE_FONT_SIZE: int = 46
const LINE_ICON_SIZE: float = 44.0
const LINE_STAMP_SECONDS: float = 0.38
const LINE_STAMP_STAGGER_SECONDS: float = 0.14
const LINE_STAMP_SCALE: float = 1.3
const LINE_STAMP_DEGREES: float = 3.5
## The scrap comes this long after the line.
const SCRAP_DELAY_SECONDS: float = 0.3
## How long to wait for the scrap at most, if the bar never says it has torn on.
const SCRAP_WAIT_MAX_SECONDS: float = 3.0
## One coin per COINS_PER_SPRITE coins, between these.
const COINS_PER_SPRITE: int = 10
const MIN_COIN_SPRITES: int = 3
const MAX_COIN_SPRITES: int = 8
const COIN_SIZE: float = 34.0
const POP_SECONDS: float = 0.22
const POP_HOP: float = 26.0
const FLY_SECONDS: float = 0.55
const FLY_STAGGER_SECONDS: float = 0.1
## How far the arc swings: sideways either way, and up.
const FLY_SWING_X: float = 70.0
const FLY_RISE_MIN: float = 110.0
const FLY_RISE_MAX: float = 180.0
const FLY_END_SCALE: float = 0.55
## Above the top bar (1200) and its paper (1210).
const FLY_LAYER: int = 1250
## The draw point's number is written in this long.
const WRITE_SECONDS: float = 0.6
## The rating rolls over this long.
const ROLL_SECONDS: float = 0.9
## Between one payout and the next.
const STEP_GAP_SECONDS: float = 0.2
## Between one quest ribbon moving on and the next.
const QUEST_STAGGER_SECONDS: float = 0.25
## An item of the line rests at this, once it has been paid in.
const ITEM_SPENT_ALPHA: float = 0.45
const SFX_LINE: String = "stamp_glue"
const SFX_FLY: String = "pack_whoosh"
const SFX_COUNT: String = "buy"
## As the rolling rating comes to rest on its new number.
const SFX_RANK_UP: String = "rank_up"
const SFX_RANK_DOWN: String = "rank_down"

var coins: int = 0
var draw_points: int = 0
var rating_change: int = 0
var rated: bool = false
var _progressed: Array = []
var _coin_start: int = 0
var _draw_start: int = 0
var _rank_start: int = 0
var _rank_end: int = 0
var _line: HBoxContainer
## Each item of the line by kind ("coin", "draw", "rank"), and its icon.
var _items: Dictionary = {}
var _icons: Dictionary = {}
var _fly_layer: CanvasLayer
var _coins: Array[TextureRect] = []
var _coins_arrived: int = 0
var _coin_sprites: int = 0
var _scrap_shown: bool = false
var _finished: bool = false
var _run_token: int = 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Shows what the match paid (coins, draw points), what it did to the rating
## (rated: whether it was rated at all) and the quests it moved on, under
## `result_label`, whose words have just started to be written.
func begin(result_label: Label, coins_awarded: int, draw_awarded: int, rating_delta: int, was_rated: bool) -> void:
	coins = maxi(0, coins_awarded)
	draw_points = maxi(0, draw_awarded)
	rating_change = rating_delta
	rated = was_rated
	_progressed = GlobalTopBar.get_progressed_quests()
	if coins == 0 and draw_points == 0 and !rated and _progressed.is_empty():
		queue_free()
		return
	_coin_start = PlayerProgressStore.get_points() - coins
	_draw_start = PlayerProgressStore.get_draw_points() - draw_points
	_rank_end = PlayerProgressStore.get_rating()
	_rank_start = _rank_end - rating_change
	var overlay := get_parent() as Control
	if overlay != null:
		overlay.gui_input.connect(_on_overlay_input)
		MouseHints.set_hint_source(overlay, func() -> PackedStringArray:
			return MouseHints.hint("" if _finished else "MOUSE_HINT_SKIP"))
	_build_line(result_label)
	_run_token += 1
	var token: int = _run_token

	await get_tree().create_timer(LINE_DELAY_SECONDS).timeout
	if token != _run_token:
		return
	_stamp_line_in()
	await get_tree().create_timer(SCRAP_DELAY_SECONDS + LINE_STAMP_STAGGER_SECONDS * maxf(0.0, _items.size() - 1.0)).timeout
	if token != _run_token:
		return
	_show_scrap()
	await _wait_for_scrap()
	if token != _run_token:
		return

	if coins > 0:
		await _pay_coins(token)
		if token != _run_token:
			return
		_spend_item("coin")
		await get_tree().create_timer(STEP_GAP_SECONDS).timeout
		if token != _run_token:
			return
	if draw_points > 0:
		GlobalTopBar.write_counter("draw", _draw_start + draw_points, WRITE_SECONDS)
		await get_tree().create_timer(WRITE_SECONDS + STEP_GAP_SECONDS).timeout
		if token != _run_token:
			return
		GlobalTopBar.bump_counter("draw", draw_points)
		_spend_item("draw")
	if rated:
		GlobalTopBar.roll_counter("rank", _rank_start, _rank_end, ROLL_SECONDS)
		if rating_change != 0:
			GlobalTopBar.nudge_counter("rank", signi(rating_change))
		await get_tree().create_timer(ROLL_SECONDS).timeout
		if token != _run_token:
			return
		if rating_change != 0:
			SFXManager.play(SFX_RANK_UP if rating_change > 0 else SFX_RANK_DOWN)
		await get_tree().create_timer(STEP_GAP_SECONDS).timeout
		if token != _run_token:
			return
		_spend_item("rank")
	if !_progressed.is_empty():
		GlobalTopBar.play_quest_progress(QUEST_STAGGER_SECONDS)
	_finish()

# --- The line ---------------------------------------------------------------------

## The items, centred under the result's words, waiting to be stamped.
func _build_line(result_label: Label) -> void:
	_line = HBoxContainer.new()
	_line.alignment = BoxContainer.ALIGNMENT_CENTER
	_line.add_theme_constant_override("separation", LINE_ITEM_GAP)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line)
	var ink: Color = result_label.label_settings.font_color if result_label != null and result_label.label_settings != null else Color.WHITE
	if coins > 0:
		var coin := TextureRect.new()
		coin.texture = COIN_TEXTURE
		coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_add_item("coin", "+%d" % coins, coin, ink, false)
	if draw_points > 0:
		var pencil = TOP_BAR_ICON_SCRIPT.new("draw", LINE_ICON_SIZE, UiPalette.INK)
		_add_item("draw", "+%d" % draw_points, pencil, ink, false)
	if rated:
		var badge = RATING_BADGE_ICON_SCRIPT.new()
		badge.color = ink
		var sign_text: String = "+" if rating_change >= 0 else "−"
		_add_item("rank", "%s%d" % [sign_text, absi(rating_change)], badge, ink, true)

	_line.reset_size()
	var text_height: float = LINE_FONT_SIZE
	if result_label != null and result_label.label_settings != null:
		var font: Font = result_label.get_theme_font(&"font")
		if font != null:
			text_height = font.get_multiline_string_size(result_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, result_label.label_settings.font_size).y
	var area: Vector2 = size if size != Vector2.ZERO else get_viewport_rect().size
	_line.position = Vector2((area.x - _line.size.x) * 0.5, area.y * 0.5 + text_height * 0.5 + LINE_GAP)

## One item: its amount and its icon (the rank's icon first, as on the bar).
func _add_item(kind: String, text: String, icon: Control, ink: Color, icon_first: bool) -> void:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 10)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.modulate.a = 0.0
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"DisplayLabel"
	var settings := LabelSettings.new()
	settings.font_size = LINE_FONT_SIZE
	settings.font_color = ink
	settings.outline_size = 6
	settings.outline_color = UiPalette.INK
	label.label_settings = settings
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2.ONE * LINE_ICON_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon_first:
		item.add_child(icon)
		item.add_child(label)
	else:
		item.add_child(label)
		item.add_child(icon)
	_line.add_child(item)
	_items[kind] = item
	_icons[kind] = icon

## Each item stamped onto the result like the top bar's items: from a third
## larger and a little turned, down onto its place, inked halfway down. The
## line itself is the one stamped (the row would undo a child's scale), its
## items fading in one after another.
func _stamp_line_in() -> void:
	SFXManager.play(SFX_LINE)
	_line.pivot_offset = _line.size * 0.5
	_line.scale = Vector2.ONE * LINE_STAMP_SCALE
	_line.rotation = deg_to_rad(LINE_STAMP_DEGREES * (1.0 if randf() < 0.5 else -1.0))
	var stamp := _line.create_tween()
	stamp.set_parallel(true)
	stamp.tween_property(_line, "scale", Vector2.ONE, LINE_STAMP_SECONDS).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	stamp.tween_property(_line, "rotation", 0.0, LINE_STAMP_SECONDS).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	var index: int = 0
	for kind in _items:
		var item: Control = _items[kind]
		stamp.tween_property(item, "modulate:a", 1.0, LINE_STAMP_SECONDS * 0.5).set_delay(index * LINE_STAMP_STAGGER_SECONDS)
		index += 1

## An item paid in fades back.
func _spend_item(kind: String) -> void:
	var item: Control = _items.get(kind, null)
	if item != null and is_instance_valid(item):
		item.create_tween().tween_property(item, "modulate:a", ITEM_SPENT_ALPHA, 0.4)

# --- The scrap --------------------------------------------------------------------

## The corner scrap with the counters this match changes, at their old values,
## and the ribbons of the quests it moved on.
func _show_scrap() -> void:
	if _scrap_shown:
		return
	_scrap_shown = true
	var kinds: Array[String] = []
	if coins > 0:
		kinds.append("coin")
	if draw_points > 0:
		kinds.append("draw")
	if rated:
		kinds.append("rank")
	GlobalTopBar.show_match_reward(kinds, _progressed)
	GlobalTopBar.set_displayed_counter("coin", _coin_start)
	GlobalTopBar.set_displayed_counter("draw", _draw_start)
	if rated:
		GlobalTopBar.set_displayed_counter("rank", _rank_start)

func _wait_for_scrap() -> void:
	var arrived: Array[bool] = [false]
	var on_arrived := func() -> void: arrived[0] = true
	GlobalTopBar.bar_arrived.connect(on_arrived, CONNECT_ONE_SHOT)
	var started_msec: int = Time.get_ticks_msec()
	while !arrived[0] and Time.get_ticks_msec() - started_msec < int(SCRAP_WAIT_MAX_SECONDS * 1000.0):
		await get_tree().process_frame
	if GlobalTopBar.bar_arrived.is_connected(on_arrived):
		GlobalTopBar.bar_arrived.disconnect(on_arrived)

# --- Coins ------------------------------------------------------------------------

## The coins pop out of the line's coin one by one, hop, and fly in arcs to
## the counter; returns when the last has landed.
func _pay_coins(token: int) -> void:
	_fly_layer = CanvasLayer.new()
	_fly_layer.layer = FLY_LAYER
	add_child(_fly_layer)
	_coin_sprites = clampi(int(ceil(float(coins) / float(COINS_PER_SPRITE))), MIN_COIN_SPRITES, MAX_COIN_SPRITES)
	var source: Vector2 = (_icons["coin"] as Control).get_global_rect().get_center()
	var target: Vector2 = GlobalTopBar.get_coin_global_center()
	SFXManager.play(SFX_FLY)
	for index in range(_coin_sprites):
		var coin := TextureRect.new()
		coin.texture = COIN_TEXTURE
		coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.size = Vector2.ONE * COIN_SIZE
		coin.pivot_offset = coin.size * 0.5
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.scale = Vector2.ZERO
		var start: Vector2 = source - coin.size * 0.5 + Vector2(randf_range(-10.0, 10.0), randf_range(-4.0, 4.0))
		coin.position = start
		_fly_layer.add_child(coin)
		_coins.append(coin)

		var popped: Vector2 = start + Vector2(randf_range(-14.0, 14.0), -POP_HOP)
		var end: Vector2 = target - coin.size * 0.5
		var swing := Vector2(randf_range(-FLY_SWING_X, FLY_SWING_X), -randf_range(FLY_RISE_MIN, FLY_RISE_MAX))
		var tween := coin.create_tween()
		tween.tween_interval(index * FLY_STAGGER_SECONDS)
		tween.tween_property(coin, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(coin, "position", popped, POP_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_method(_fly_step.bind(coin, popped, popped.lerp(end, 0.5) + swing, end), 0.0, 1.0, FLY_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_callback(_on_coin_arrived.bind(coin))
	while _coins_arrived < _coin_sprites and token == _run_token:
		await get_tree().process_frame

## One step along a quadratic arc: up and over, then into the counter.
func _fly_step(t: float, coin: TextureRect, p0: Vector2, p1: Vector2, p2: Vector2) -> void:
	if !is_instance_valid(coin):
		return
	coin.position = p0.lerp(p1, t).lerp(p1.lerp(p2, t), t)
	coin.scale = Vector2.ONE.lerp(Vector2.ONE * FLY_END_SCALE, t)
	coin.rotation = t * TAU * 1.5

func _on_coin_arrived(coin: TextureRect) -> void:
	if _finished:
		return
	_coins_arrived += 1
	if is_instance_valid(coin):
		coin.queue_free()
	SFXManager.play(SFX_COUNT)
	var shown: int = _coin_start + int(round(float(coins) * float(_coins_arrived) / float(maxi(1, _coin_sprites))))
	GlobalTopBar.set_displayed_counter("coin", shown)
	GlobalTopBar.pulse_counter("coin")
	if _coins_arrived >= _coin_sprites:
		# Only the coins: the draw points and the rank wait for their own turn.
		GlobalTopBar.set_displayed_counter("coin", PlayerProgressStore.get_points())
		GlobalTopBar.bump_counter("coin", coins)

# --- The end ----------------------------------------------------------------------

## Done: the counters at their real values, and the quests as they are now
## the base the next match's result compares against.
func _finish() -> void:
	_finished = true
	GlobalTopBar.refresh_points()
	GlobalTopBar.remember_quest_progress()

## A click skips to the end: the line and the scrap are there, the coins in,
## every number at its new value, the quests moved on.
func _on_overlay_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or !click.pressed or click.button_index != MOUSE_BUTTON_LEFT or _finished:
		return
	_run_token += 1
	for coin in _coins:
		if is_instance_valid(coin):
			coin.queue_free()
	if is_instance_valid(_line):
		_line.scale = Vector2.ONE
		_line.rotation = 0.0
	for kind in _items:
		var item: Control = _items[kind]
		item.modulate.a = ITEM_SPENT_ALPHA
	_show_scrap()
	GlobalTopBar.refresh_rating()
	GlobalTopBar.play_quest_progress(0.0, true)
	_finish()
