extends RefCounted

const INVALID_BOARD_POS = Vector2(-1, -1)
const STAMP_TILT_SHADER = preload("res://Shaders/stamp_tilt.gdshader")

const STAMP_BURN_SEQUENCE_GAP: float = 0.08
const STAMP_RETURN_TO_DECK_START_SCALE: float = 0.74 * 0.75
const STAMP_RETURN_TO_DECK_DURATION: float = 0.62

## Lifts the big stamp that appears at the side when one is played, so it
## clears the clock below it.
const STAMP_SIDE_REVEAL_VERTICAL_OFFSET: float = -28.0
## The played stamp flies along the way from its owner's codex - this
## player's at the foot of the screen, the opponent's across the table - to
## the side, so the side it comes in from says whose it is (it only comes into
## sight halfway, see APPEAR below). Its path bows out away from the middle of
## the screen by this share of its length, so it goes round the board rather
## than over the pieces; it turns sideways along the way by up to this much.
const STAMP_AFFIX_REVEAL_FLIGHT_SECONDS: float = 0.5
const STAMP_AFFIX_REVEAL_ARC_SHARE: float = 0.22
const STAMP_AFFIX_REVEAL_TURN_PEAK_DEGREES: float = 30.0
## It is unseen for the first part of the way and comes into sight over the
## rest: shown leaving the codex, it drew the eye off the board, and it read
## as the stamp flying away when it has just been pressed onto a golem. From
## and to these shares of the way.
const STAMP_AFFIX_REVEAL_APPEAR_FROM: float = 0.45
const STAMP_AFFIX_REVEAL_APPEAR_TO: float = 1.0

var canvas_layer: CanvasLayer
var tween_owner: Node
var stamp_visual_scene: PackedScene
var stamp_ui_size: Vector2 = Vector2(168.7, 229)
var return_to_deck_end_scale: float = 0.324
## A stamp leaving a piece - a returner that ran out or was taken - is quicker
## about it than one handed back from the hand, and fades on the way, so it
## reads as going home rather than as something to follow.
var piece_stamp_return_duration: float = 0.4
var stamp_side_reveal_scale: float = 0.82
var stamp_side_reveal_z_index: int = 905
var stamp_affix_reveal_settle_duration: float = 0.36
var stamp_affix_reveal_overshoot_ratio: float = 1.22
## About the size of a stamp in the codex, which it leaves.
var stamp_affix_reveal_start_scale_ratio: float = 0.4
var stamp_affix_reveal_fade_out_duration: float = 0.25
var stamp_affix_reveal_tilt_peak_degrees: float = 46.0
var stamp_affix_reveal_warp_strength: float = 0.16

var _active_affix_reveal_visuals: Array = []

var color_for_player_provider: Callable
var local_view_color_provider: Callable
var board_screen_position_provider: Callable
var stamp_draw_start_position_provider: Callable
var stamp_return_to_deck_target_position_provider: Callable
var stamp_codex_return_target_position_provider: Callable
var stamp_hand_source_position_provider: Callable
var deck_visual_provider: Callable
var viewport_size_provider: Callable
var board_screen_size_provider: Callable
var stamp_visuals_provider: Callable

var pending_stamp_burn_animations: Array = []
var stamp_burn_animation_sequence_running: bool = false
## Burns played outside that line (animate_recent_stamp_expirations at_once)
## and not over yet.
var _burns_out_of_line: int = 0

func configure(config: Dictionary) -> void:
	canvas_layer = config.get("canvas_layer", canvas_layer)
	tween_owner = config.get("tween_owner", tween_owner)
	stamp_visual_scene = config.get("stamp_visual_scene", stamp_visual_scene)
	stamp_ui_size = config.get("stamp_ui_size", stamp_ui_size)
	return_to_deck_end_scale = float(config.get("return_to_deck_end_scale", return_to_deck_end_scale))
	stamp_side_reveal_scale = float(config.get("stamp_side_reveal_scale", stamp_side_reveal_scale))
	stamp_side_reveal_z_index = int(config.get("stamp_side_reveal_z_index", stamp_side_reveal_z_index))
	stamp_affix_reveal_settle_duration = float(config.get("stamp_affix_reveal_settle_duration", stamp_affix_reveal_settle_duration))
	stamp_affix_reveal_overshoot_ratio = float(config.get("stamp_affix_reveal_overshoot_ratio", stamp_affix_reveal_overshoot_ratio))
	stamp_affix_reveal_start_scale_ratio = float(config.get("stamp_affix_reveal_start_scale_ratio", stamp_affix_reveal_start_scale_ratio))
	stamp_affix_reveal_fade_out_duration = float(config.get("stamp_affix_reveal_fade_out_duration", stamp_affix_reveal_fade_out_duration))
	stamp_affix_reveal_tilt_peak_degrees = float(config.get("stamp_affix_reveal_tilt_peak_degrees", stamp_affix_reveal_tilt_peak_degrees))
	stamp_affix_reveal_warp_strength = float(config.get("stamp_affix_reveal_warp_strength", stamp_affix_reveal_warp_strength))
	color_for_player_provider = config.get("color_for_player_provider", color_for_player_provider)
	local_view_color_provider = config.get("local_view_color_provider", local_view_color_provider)
	board_screen_position_provider = config.get("board_screen_position_provider", board_screen_position_provider)
	stamp_draw_start_position_provider = config.get("stamp_draw_start_position_provider", stamp_draw_start_position_provider)
	stamp_return_to_deck_target_position_provider = config.get("stamp_return_to_deck_target_position_provider", stamp_return_to_deck_target_position_provider)
	stamp_codex_return_target_position_provider = config.get("stamp_codex_return_target_position_provider", stamp_codex_return_target_position_provider)
	stamp_hand_source_position_provider = config.get("stamp_hand_source_position_provider", stamp_hand_source_position_provider)
	deck_visual_provider = config.get("deck_visual_provider", deck_visual_provider)
	viewport_size_provider = config.get("viewport_size_provider", viewport_size_provider)
	board_screen_size_provider = config.get("board_screen_size_provider", board_screen_size_provider)
	stamp_visuals_provider = config.get("stamp_visuals_provider", stamp_visuals_provider)

func has_pending_animations() -> bool:
	return stamp_burn_animation_sequence_running or !pending_stamp_burn_animations.is_empty() or _burns_out_of_line > 0

func animate_stamp_draw(owner_color: int, stamp_visual: StampVisual) -> void:
	if stamp_visual == null or !is_instance_valid(stamp_visual):
		return

	var deck_visual: StampVisual = get_deck_visual(owner_color)
	if deck_visual and is_instance_valid(deck_visual):
		deck_visual.play_draw_pulse()
	stamp_visual.fly_from_global_position(get_stamp_draw_start_position(owner_color))

func animate_state_draw_if_needed(owner_color: int, previous_names: Array, current_names: Array) -> void:
	if previous_names.is_empty() or arrays_match(previous_names, current_names):
		return
	if current_names.size() < previous_names.size():
		return

	var visuals: Array[StampVisual] = get_stamp_visuals(owner_color)
	if visuals.is_empty():
		return

	animate_stamp_draw(owner_color, visuals[visuals.size() - 1])

func animate_recent_stamp_transfers(recent_stamp_transfers: Array, previous_white_names: Array, current_white_names: Array, previous_black_names: Array, current_black_names: Array) -> void:
	var used_indices_by_owner: Dictionary = {
		1: [],
		-1: [],
	}

	for transfer_value in recent_stamp_transfers:
		if !(transfer_value is Dictionary):
			continue

		var transfer: Dictionary = transfer_value
		var target_zone: String = str(transfer.get("target_zone", ""))
		if target_zone == "deleted":
			play_transfer_source_pulse(transfer)
			queue_stamp_transfer_burn_animation(transfer)
			continue
		# Off a piece into its owner's codex: a returner going home when it runs
		# out or its piece is taken, or a stamp a grant_stamp effect glues onto
		# a codex page. Without a codex it goes to the deck, the same trip.
		if (target_zone == "deck" or target_zone == "codex") and str(transfer.get("source_zone", "")) == "piece":
			queue_stamp_return_to_deck_animation(transfer)
			continue
		if target_zone != "hand":
			continue

		var target_player_id: int = int(transfer.get("target_player_id", -1))
		if target_player_id < 0:
			continue

		var owner_color: int = get_color_for_player_id(target_player_id)
		var stamp_name: String = str(transfer.get("stamp_name", ""))
		if stamp_name.is_empty():
			continue

		var previous_names: Array = previous_white_names if owner_color == 1 else previous_black_names
		var current_names: Array = current_white_names if owner_color == 1 else current_black_names
		var used_indices: Array = used_indices_by_owner.get(owner_color, [])
		var target_visual: StampVisual = find_transfer_target_visual(owner_color, previous_names, current_names, stamp_name, used_indices)
		if target_visual == null:
			continue

		used_indices_by_owner[owner_color] = used_indices
		play_transfer_source_pulse(transfer)
		target_visual.fly_from_global_position(get_stamp_transfer_source_position(transfer))

func find_transfer_target_visual(owner_color: int, previous_names: Array, current_names: Array, stamp_name: String, used_indices: Array) -> StampVisual:
	var visuals: Array[StampVisual] = get_stamp_visuals(owner_color)
	if visuals.is_empty():
		return null

	var previous_count: int = count_stamp_name(previous_names, stamp_name)
	var seen_count: int = 0
	for index in range(current_names.size()):
		if str(current_names[index]) != stamp_name:
			continue
		seen_count += 1
		if seen_count <= previous_count:
			continue
		if used_indices.has(index) or index >= visuals.size():
			continue
		used_indices.append(index)
		return visuals[index]

	var last_index: int = mini(current_names.size(), visuals.size()) - 1
	for index in range(last_index, -1, -1):
		if used_indices.has(index):
			continue
		if str(current_names[index]) == stamp_name:
			used_indices.append(index)
			return visuals[index]

	return null

## Burns the stamps that ran out, one after another. `at_once` burns them now
## instead, alongside any still in that line: for a stamp whose burn belongs
## with its golem turning back at this moment.
func animate_recent_stamp_expirations(recent_stamp_expirations: Array, at_once: bool = false) -> void:
	for expiration_value in recent_stamp_expirations:
		if !(expiration_value is Dictionary):
			continue

		var expiration: Dictionary = expiration_value
		var stamp_name: String = str(expiration.get("stamp_name", ""))
		if stamp_name.is_empty():
			continue

		var piece_pos: Vector2 = BoardConfig.value_to_vector2(expiration.get("piece_pos", INVALID_BOARD_POS), INVALID_BOARD_POS)
		if !MoveRules.is_valid_position(piece_pos):
			continue

		var expired_stamp: Stamp = StampLibrary.duplicate_stamp(stamp_name)
		if expired_stamp == null:
			continue
		if !str(expiration.get("print_id", "")).is_empty():
			expired_stamp.set_meta("print_id", str(expiration.get("print_id", "")))
		if MoveRules.is_returner_stamp(expired_stamp):
			continue
		if expired_stamp.effect_type == StampEffect.TYPE_GIVE_STAMP && expired_stamp.effect_trigger == StampEffect.TRIGGER_ON_EXPIRE:
			continue

		if at_once:
			_burn_out_of_line(piece_pos, expired_stamp)
		else:
			queue_stamp_expire_animation(piece_pos, expired_stamp)

func _burn_out_of_line(piece_position: Vector2, expired_stamp: Stamp) -> void:
	var stamp_visual: StampVisual = play_stamp_expire_animation(piece_position, expired_stamp)
	if stamp_visual == null or !is_instance_valid(stamp_visual):
		return
	_burns_out_of_line += 1
	var done := func() -> void:
		_burns_out_of_line = maxi(0, _burns_out_of_line - 1)
	# It frees itself once burnt away.
	stamp_visual.tree_exiting.connect(done, CONNECT_ONE_SHOT)

func arrays_match(left: Array, right: Array) -> bool:
	if left.size() != right.size():
		return false
	for i in left.size():
		if str(left[i]) != str(right[i]):
			return false
	return true

func count_stamp_name(stamp_names: Array, stamp_name: String) -> int:
	var count: int = 0
	for stamp_name_value in stamp_names:
		if str(stamp_name_value) == stamp_name:
			count += 1
	return count

func queue_stamp_transfer_burn_animation(transfer: Dictionary) -> void:
	pending_stamp_burn_animations.append({
		"type": "transfer",
		"transfer": transfer.duplicate(true),
	})
	process_stamp_burn_animation_queue()

func queue_stamp_return_to_deck_animation(transfer: Dictionary) -> void:
	pending_stamp_burn_animations.append({
		"type": "return_to_deck",
		"transfer": transfer.duplicate(true),
	})
	process_stamp_burn_animation_queue()

func queue_stamp_expire_animation(piece_position: Vector2, expired_stamp: Stamp) -> void:
	if expired_stamp == null:
		return

	var queued_stamp: Stamp = expired_stamp.duplicate() as Stamp
	if queued_stamp == null:
		queued_stamp = expired_stamp
	pending_stamp_burn_animations.append({
		"type": "expire",
		"piece_position": piece_position,
		"expired_stamp": queued_stamp,
	})
	process_stamp_burn_animation_queue()

func process_stamp_burn_animation_queue() -> void:
	if stamp_burn_animation_sequence_running:
		return

	stamp_burn_animation_sequence_running = true
	while !pending_stamp_burn_animations.is_empty():
		var animation_data: Dictionary = pending_stamp_burn_animations.pop_front()
		var stamp_visual: StampVisual = null
		var animation_type: String = str(animation_data.get("type", ""))
		if animation_type == "transfer":
			stamp_visual = play_stamp_transfer_burn_animation(animation_data.get("transfer", {}))
		elif animation_type == "return_to_deck":
			stamp_visual = play_stamp_return_to_deck_animation(animation_data.get("transfer", {}))
		elif animation_type == "expire":
			var piece_position: Vector2 = BoardConfig.value_to_vector2(animation_data.get("piece_position", INVALID_BOARD_POS), INVALID_BOARD_POS)
			var expired_stamp: Stamp = animation_data.get("expired_stamp", null) as Stamp
			stamp_visual = play_stamp_expire_animation(piece_position, expired_stamp)
		if stamp_visual != null and is_instance_valid(stamp_visual):
			await stamp_visual.burn_finished
		if !pending_stamp_burn_animations.is_empty() and tween_owner != null and is_instance_valid(tween_owner) and tween_owner.get_tree() != null:
			await tween_owner.get_tree().create_timer(STAMP_BURN_SEQUENCE_GAP).timeout

	stamp_burn_animation_sequence_running = false

func play_stamp_transfer_burn_animation(transfer: Dictionary) -> StampVisual:
	if canvas_layer == null or stamp_visual_scene == null:
		return null

	var stamp_name: String = str(transfer.get("stamp_name", ""))
	var stamp: Stamp = StampLibrary.duplicate_stamp(stamp_name)
	if stamp == null:
		return null

	var stamp_visual: StampVisual = stamp_visual_scene.instantiate() as StampVisual
	canvas_layer.add_child(stamp_visual)
	stamp_visual.set_stamp(stamp)
	stamp_visual.set_face_down(false)
	stamp_visual.draggable = false
	stamp_visual.disabled = true
	stamp_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var animation_scale: float = 0.74
	var source_position: Vector2 = get_stamp_transfer_source_position(transfer)
	var visual_size: Vector2 = stamp_ui_size * animation_scale
	stamp_visual.global_position = source_position - visual_size * 0.5
	stamp_visual.scale = Vector2.ONE * animation_scale
	stamp_visual.rotation = deg_to_rad(randf_range(-4.0, 4.0))
	stamp_visual.z_index = 980
	stamp_visual.play_burn_away_and_free()
	return stamp_visual

func play_stamp_expire_animation(piece_position: Vector2, expired_stamp: Stamp) -> StampVisual:
	if expired_stamp == null or canvas_layer == null or stamp_visual_scene == null or !MoveRules.is_valid_position(piece_position):
		return null

	var display_stamp: Stamp = expired_stamp.duplicate() as Stamp
	if display_stamp == null:
		display_stamp = expired_stamp
	display_stamp.duration = 0

	var stamp_visual: StampVisual = stamp_visual_scene.instantiate() as StampVisual
	canvas_layer.add_child(stamp_visual)
	stamp_visual.set_stamp(display_stamp)
	stamp_visual.set_face_down(false)
	stamp_visual.draggable = false
	stamp_visual.disabled = true
	stamp_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var animation_scale: float = 0.74 * 0.75
	var piece_screen_position: Vector2 = get_board_position_screen_position(piece_position)
	var visual_size: Vector2 = stamp_ui_size * animation_scale
	stamp_visual.global_position = piece_screen_position - visual_size * 0.5 + Vector2(0.0, -visual_size.y * 0.72)
	stamp_visual.scale = Vector2.ONE * animation_scale
	stamp_visual.rotation = deg_to_rad(randf_range(-4.0, 4.0))
	stamp_visual.z_index = 980
	stamp_visual.play_burn_away_and_free()
	return stamp_visual

func play_stamp_return_to_deck_animation(transfer: Dictionary) -> StampVisual:
	if canvas_layer == null or stamp_visual_scene == null:
		return null

	var stamp_name: String = str(transfer.get("stamp_name", ""))
	var stamp: Stamp = StampLibrary.duplicate_stamp(stamp_name)
	if stamp == null:
		return null

	var target_player_id: int = int(transfer.get("target_player_id", transfer.get("source_player_id", -1)))
	var owner_color: int = get_color_for_player_id(target_player_id) if target_player_id >= 0 else get_local_view_color()
	var animation_scale: float = STAMP_RETURN_TO_DECK_START_SCALE
	var visual_size: Vector2 = stamp_ui_size * animation_scale
	var source_position: Vector2 = get_stamp_transfer_source_position(transfer)

	var stamp_visual: StampVisual = stamp_visual_scene.instantiate() as StampVisual
	canvas_layer.add_child(stamp_visual)
	stamp_visual.set_stamp(stamp)
	stamp_visual.set_face_down(false)
	stamp_visual.draggable = false
	stamp_visual.disabled = true
	stamp_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_visual.global_position = source_position - visual_size * 0.5 + Vector2(0.0, -visual_size.y * 0.72)
	stamp_visual.scale = Vector2.ONE * animation_scale
	stamp_visual.rotation = deg_to_rad(randf_range(-4.0, 4.0))
	stamp_visual.z_index = 980

	var target_scale: Vector2 = Vector2.ONE * return_to_deck_end_scale
	var from_piece: bool = str(transfer.get("source_zone", "")) == "piece"
	var target_position: Vector2 = get_stamp_codex_return_target_position(owner_color, return_to_deck_end_scale) if from_piece else get_stamp_return_to_deck_target_position(owner_color, return_to_deck_end_scale)
	var deck_visual: StampVisual = get_deck_visual(owner_color)
	if deck_visual != null and is_instance_valid(deck_visual):
		stamp_visual.burn_finished.connect(func(_finished_stamp):
			if deck_visual != null and is_instance_valid(deck_visual):
				deck_visual.play_draw_pulse()
		)
	if from_piece:
		stamp_visual.play_return_to_deck_and_free(target_position, target_scale, piece_stamp_return_duration, true)
	else:
		stamp_visual.play_return_to_deck_and_free(target_position, target_scale, STAMP_RETURN_TO_DECK_DURATION)
	return stamp_visual

func _create_reveal_stamp_visual(stamp: Stamp) -> StampVisual:
	if stamp == null or canvas_layer == null or stamp_visual_scene == null:
		return null

	var stamp_visual: StampVisual = stamp_visual_scene.instantiate() as StampVisual
	if stamp_visual == null:
		return null

	canvas_layer.add_child(stamp_visual)
	stamp_visual.set_stamp(stamp)
	stamp_visual.set_face_down(false)
	stamp_visual.draggable = false
	stamp_visual.disabled = true
	stamp_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_visual.set_rest_scale(Vector2.ONE * stamp_side_reveal_scale)
	stamp_visual.scale = Vector2.ONE * stamp_side_reveal_scale
	stamp_visual.z_index = stamp_side_reveal_z_index

	var final_position: Vector2 = get_stamp_side_reveal_position(stamp_side_reveal_scale)
	stamp_visual.home_position = final_position
	stamp_visual.position = final_position
	return stamp_visual

func capture_stamp_front_snapshot(stamp: Stamp) -> Texture2D:
	if stamp == null or canvas_layer == null or stamp_visual_scene == null:
		return null

	var snapshot_source: StampVisual = stamp_visual_scene.instantiate() as StampVisual
	if snapshot_source == null:
		return null

	canvas_layer.add_child(snapshot_source)
	snapshot_source.position = Vector2(-8000.0, -8000.0)
	snapshot_source.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snapshot_source.draggable = false
	snapshot_source.disabled = true
	snapshot_source.set_stamp(stamp)
	snapshot_source.set_face_down(false)

	var snapshot_texture: Texture2D = await snapshot_source.create_stamp_snapshot_texture()

	if is_instance_valid(snapshot_source):
		snapshot_source.queue_free()

	return snapshot_texture

func is_stamp_affix_reveal_active() -> bool:
	return !_active_affix_reveal_visuals.is_empty()

func play_stamp_affix_reveal(stamp: Stamp, owner_color: int) -> StampVisual:
	var stamp_visual: StampVisual = _create_reveal_stamp_visual(stamp)
	if stamp_visual == null:
		return null

	_active_affix_reveal_visuals.append(stamp_visual)

	# The live StampVisual stays hidden until the intro below hands off to it
	# -- the "bend" only reads clearly on a single flattened snapshot of the
	# whole card (see _play_stamp_affix_intro), not on the live node, whose
	# tilt shader only covers its background layer and leaves the art/text on
	# top rigid.
	stamp_visual.visible = false
	_play_stamp_affix_intro(stamp, stamp_visual, owner_color)
	return stamp_visual

func _play_stamp_affix_intro(stamp: Stamp, stamp_visual: StampVisual, owner_color: int) -> void:
	var front_snapshot: Texture2D = await capture_stamp_front_snapshot(stamp)
	if !is_instance_valid(stamp_visual):
		return
	if front_snapshot == null or canvas_layer == null or !is_instance_valid(canvas_layer):
		_reveal_settled_stamp_visual(stamp_visual)
		return

	var final_position: Vector2 = stamp_visual.home_position
	# Up out of this player's codex, down out of the opponent's.
	var direction_sign: float = 1.0 if owner_color == get_local_view_color() else -1.0
	# The intro is a full-size card scaled about its middle, so its top left
	# at scale 1 puts that middle on the codex.
	var start_position: Vector2 = get_stamp_codex_return_target_position(owner_color, 1.0)
	var arc_control: Vector2 = get_stamp_affix_reveal_arc_control(start_position, final_position)
	var turn_sign: float = signf(final_position.x - start_position.x)
	var final_scale: Vector2 = Vector2.ONE * stamp_side_reveal_scale
	var overshoot_scale: Vector2 = final_scale * stamp_affix_reveal_overshoot_ratio

	var intro_material := ShaderMaterial.new()
	intro_material.shader = STAMP_TILT_SHADER
	intro_material.set_shader_parameter("x_rot", stamp_affix_reveal_tilt_peak_degrees * direction_sign)
	intro_material.set_shader_parameter("y_rot", STAMP_AFFIX_REVEAL_TURN_PEAK_DEGREES * turn_sign)
	intro_material.set_shader_parameter("warp_strength", stamp_affix_reveal_warp_strength)

	var intro_rect := TextureRect.new()
	canvas_layer.add_child(intro_rect)
	intro_rect.name = "StampAffixRevealIntro"
	intro_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_rect.texture = front_snapshot
	intro_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	intro_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	intro_rect.stretch_mode = TextureRect.STRETCH_SCALE
	intro_rect.material = intro_material
	intro_rect.z_index = stamp_side_reveal_z_index
	intro_rect.size = stamp_ui_size
	intro_rect.pivot_offset = stamp_ui_size * 0.5
	intro_rect.position = start_position
	intro_rect.scale = final_scale * stamp_affix_reveal_start_scale_ratio
	intro_rect.modulate.a = 0.0
	stamp_visual.set_meta("affix_intro_rect", intro_rect)

	var total_duration: float = STAMP_AFFIX_REVEAL_FLIGHT_SECONDS + stamp_affix_reveal_settle_duration

	# It flies along the bowed path growing past its final size, arriving as
	# it peaks, then settles back down to it; the tilt eases out over the
	# whole span so it lands flat with the end of the settle.
	var fly := func(progress: float) -> void:
		intro_rect.position = start_position.bezier_interpolate(arc_control, arc_control, final_position, progress)
		intro_rect.modulate.a = smoothstep(STAMP_AFFIX_REVEAL_APPEAR_FROM, STAMP_AFFIX_REVEAL_APPEAR_TO, progress)
	var reveal_tween: Tween = intro_rect.create_tween()
	# Eased at both ends: out of the codex slowly enough to be seen leaving it.
	reveal_tween.tween_method(fly, 0.0, 1.0, STAMP_AFFIX_REVEAL_FLIGHT_SECONDS).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	reveal_tween.parallel().tween_property(intro_rect, "scale", overshoot_scale, STAMP_AFFIX_REVEAL_FLIGHT_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	reveal_tween.parallel().tween_property(intro_material, "shader_parameter/x_rot", 0.0, total_duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	reveal_tween.parallel().tween_property(intro_material, "shader_parameter/y_rot", 0.0, total_duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	# The settle starts as it arrives, not once the tilt is done.
	reveal_tween.parallel().tween_property(intro_rect, "scale", final_scale, stamp_affix_reveal_settle_duration).set_delay(STAMP_AFFIX_REVEAL_FLIGHT_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	reveal_tween.tween_callback(Callable(self, "_finish_stamp_affix_intro").bind(intro_rect, stamp_visual))

## The bend of a played stamp's path from `start` to `end`: their middle,
## pushed out away from the middle of the screen, so the path goes round the
## board on the side away from it.
func get_stamp_affix_reveal_arc_control(start: Vector2, end: Vector2) -> Vector2:
	var middle: Vector2 = (start + end) * 0.5
	var across: Vector2 = (end - start).orthogonal().normalized()
	var screen_middle: Vector2 = get_viewport_size() * 0.5 - stamp_ui_size * 0.5
	if across.dot(middle - screen_middle) < 0.0:
		across = -across
	return middle + across * start.distance_to(end) * STAMP_AFFIX_REVEAL_ARC_SHARE

func _finish_stamp_affix_intro(intro_rect: TextureRect, stamp_visual: StampVisual) -> void:
	if is_instance_valid(intro_rect):
		intro_rect.queue_free()
	if is_instance_valid(stamp_visual):
		stamp_visual.remove_meta("affix_intro_rect")
	_reveal_settled_stamp_visual(stamp_visual)

func _reveal_settled_stamp_visual(stamp_visual: StampVisual) -> void:
	if stamp_visual == null or !is_instance_valid(stamp_visual):
		return

	stamp_visual.visible = true
	stamp_visual.set_ambient_motion_enabled(true)

func finish_stamp_affix_reveal(stamp_visual: StampVisual) -> void:
	if stamp_visual == null:
		return

	if !is_instance_valid(stamp_visual):
		_active_affix_reveal_visuals.erase(stamp_visual)
		return

	if stamp_visual.has_meta("affix_intro_rect"):
		var intro_rect: Object = stamp_visual.get_meta("affix_intro_rect")
		if intro_rect is TextureRect and is_instance_valid(intro_rect):
			(intro_rect as TextureRect).queue_free()
		stamp_visual.remove_meta("affix_intro_rect")
	stamp_visual.visible = true

	stamp_visual.set_ambient_motion_enabled(false)
	var fade_tween: Tween = stamp_visual.create_tween()
	fade_tween.tween_property(stamp_visual, "modulate:a", 0.0, stamp_affix_reveal_fade_out_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	fade_tween.tween_callback(Callable(self, "_finish_stamp_affix_reveal_visual").bind(stamp_visual))

func _finish_stamp_affix_reveal_visual(stamp_visual: StampVisual) -> void:
	_active_affix_reveal_visuals.erase(stamp_visual)
	if is_instance_valid(stamp_visual):
		stamp_visual.queue_free()

func get_stamp_side_reveal_position(scale: float) -> Vector2:
	var viewport_size: Vector2 = get_viewport_size()
	var board_screen_size: float = get_board_screen_size()
	var offset_from_right_edge: float = maxf((viewport_size.x - board_screen_size) * 0.25, 0.0)
	var center: Vector2 = Vector2(
		viewport_size.x - offset_from_right_edge,
		viewport_size.y * 0.5 + STAMP_SIDE_REVEAL_VERTICAL_OFFSET)
	var visual_size: Vector2 = stamp_ui_size * scale
	return center - visual_size * 0.5

func get_board_screen_size() -> float:
	if board_screen_size_provider.is_valid():
		var value = board_screen_size_provider.call()
		if value is float or value is int:
			return float(value)
	return 0.0

func play_transfer_source_pulse(transfer: Dictionary) -> void:
	var source_zone: String = str(transfer.get("source_zone", ""))
	if source_zone != "deck" and source_zone != "enemy_deck":
		return

	var source_player_id: int = int(transfer.get("source_player_id", -1))
	if source_player_id < 0:
		return

	var deck_visual: StampVisual = get_deck_visual(get_color_for_player_id(source_player_id))
	if deck_visual != null and is_instance_valid(deck_visual):
		deck_visual.play_draw_pulse()

func get_stamp_transfer_source_position(transfer: Dictionary) -> Vector2:
	if transfer.has("source_global_position"):
		var provided_source_position: Vector2 = BoardConfig.value_to_vector2(transfer.get("source_global_position"), INVALID_BOARD_POS)
		if provided_source_position != INVALID_BOARD_POS:
			return provided_source_position

	var source_player_id: int = int(transfer.get("source_player_id", -1))
	var source_color: int = get_color_for_player_id(source_player_id) if source_player_id >= 0 else get_local_view_color()
	var source_zone: String = str(transfer.get("source_zone", ""))
	var source_pos: Vector2 = BoardConfig.value_to_vector2(transfer.get("source_pos", INVALID_BOARD_POS), INVALID_BOARD_POS)

	if source_zone == "piece":
		if MoveRules.is_valid_position(source_pos):
			return get_board_position_screen_position(source_pos)
		return get_stamp_hand_source_position(source_color)

	if source_zone == "deck" or source_zone == "enemy_deck":
		return get_stamp_draw_start_position(source_color)

	if source_zone == "hand" or source_zone == "enemy_hand":
		return get_stamp_hand_source_position(source_color)

	if source_zone == "effect" and MoveRules.is_valid_position(source_pos):
		return get_board_position_screen_position(source_pos)

	return get_viewport_size() * 0.5

func get_color_for_player_id(player_id: int) -> int:
	if color_for_player_provider.is_valid():
		return int(color_for_player_provider.call(player_id))
	return 1 if player_id == 0 else -1

func get_local_view_color() -> int:
	if local_view_color_provider.is_valid():
		return int(local_view_color_provider.call())
	return 1

func get_board_position_screen_position(board_pos: Vector2) -> Vector2:
	if board_screen_position_provider.is_valid():
		var value = board_screen_position_provider.call(board_pos)
		if value is Vector2:
			return value
	return Vector2.ZERO

func get_stamp_draw_start_position(owner_color: int) -> Vector2:
	if stamp_draw_start_position_provider.is_valid():
		var value = stamp_draw_start_position_provider.call(owner_color)
		if value is Vector2:
			return value
	return Vector2.ZERO

func get_stamp_return_to_deck_target_position(owner_color: int, target_scale: float) -> Vector2:
	if stamp_return_to_deck_target_position_provider.is_valid():
		var value = stamp_return_to_deck_target_position_provider.call(owner_color, target_scale)
		if value is Vector2:
			return value
	return get_stamp_draw_start_position(owner_color)

func get_stamp_codex_return_target_position(owner_color: int, target_scale: float) -> Vector2:
	if stamp_codex_return_target_position_provider.is_valid():
		var value = stamp_codex_return_target_position_provider.call(owner_color, target_scale)
		if value is Vector2:
			return value
	return get_stamp_return_to_deck_target_position(owner_color, target_scale)

func get_stamp_hand_source_position(owner_color: int) -> Vector2:
	if stamp_hand_source_position_provider.is_valid():
		var value = stamp_hand_source_position_provider.call(owner_color)
		if value is Vector2:
			return value
	return get_viewport_size() * 0.5

func get_deck_visual(owner_color: int) -> StampVisual:
	if deck_visual_provider.is_valid():
		var value = deck_visual_provider.call(owner_color)
		if value is StampVisual:
			return value
	return null

func get_stamp_visuals(owner_color: int) -> Array[StampVisual]:
	var typed_visuals: Array[StampVisual] = []
	if stamp_visuals_provider.is_valid():
		var value = stamp_visuals_provider.call(owner_color)
		if value is Array:
			for visual_value in value:
				if visual_value is StampVisual:
					typed_visuals.append(visual_value)
	return typed_visuals

func get_viewport_size() -> Vector2:
	if viewport_size_provider.is_valid():
		var value = viewport_size_provider.call()
		if value is Vector2:
			return value
	return Vector2.ZERO

