extends RefCounted

const INVALID_BOARD_POS = Vector2(-1, -1)

const MOVE_OPTION_DOT_TEXTURE: Texture2D = preload("res://Assets/dot.svg")
const MOVE_OPTION_DOT_SHADER: Shader = preload("res://Shaders/move_option_dot.gdshader")
const MOVE_OPTION_DOT_CELL_WIDTH_RATIO: float = 0.58
const MOVE_OPTION_DOT_SHADER_SPEED: float = 0.24
const MOVE_OPTION_DOT_SHADER_GLOW_STRENGTH: float = 2.0
const MOVE_OPTION_DOT_SHADER_EDGE_SOFTNESS: float = 0.85
const MOVE_OPTION_DOT_SHADER_PULSE_MIN_SCALE: float = 0.88
const MOVE_OPTION_DOT_SHADER_PULSE_MAX_SCALE: float = 1.18
const MOVE_OPTION_DOT_SHADER_COLOR: Color = Color(1.0, 0.94, 0.78, 1.0)
# The dots come up in a wave out from the piece, each popping up a moment
# after the one a square nearer.
const MOVE_OPTION_WAVE_SECONDS_PER_SQUARE: float = 0.035
const MOVE_OPTION_POP_SECONDS: float = 0.18
## What MOVE_OPTION_DOT_SHADER draws (its `mark`), by what can be done there,
## and how far its star reaches in its quad (MARK_RADIUS there).
const SOFT_MARKS: Dictionary = {
	StampEffect.MOVEMENT_MOVE_ONLY: 0,
	StampEffect.MOVEMENT_CAPTURE_ONLY: 1,
	StampEffect.MOVEMENT_MOVE_AND_CAPTURE: 2,
}
const SOFT_MARK_RADIUS: float = 0.37
# Where one of the player's own pieces could take: a warmer star, the stamps'
# capture mark, as big as in a piece's pattern (show_pattern), and the piece
# standing there trembles as the wave reaches it.
const CAPTURE_TARGET_STAR_SCALE: float = 1.3 / 1.2 * PATTERN_MARK_ART_RADIUS / SOFT_MARK_RADIUS
const CAPTURE_TARGET_STAR_COLOR: Color = Color(1.0, 0.8, 0.42, 1.0)
const CAPTURE_TARGET_TREMBLE_DISTANCE: float = 0.7
const CAPTURE_TARGET_TREMBLE_SECONDS: float = 0.26
const CAPTURE_TARGET_TREMBLE_SWINGS: float = 3.0
## A piece's whole pattern on the board (show_pattern): the stamp's own marks,
## lying on the tiles. The move-only circle is as wide as a move dot, the rest
## in proportion to it as on the stamp (StampPatternView's size scales).
## They come up in the dots' wave, only slower: at the dots' pace the nearest
## and the farthest were four frames apart, and it read as all at once.
const PATTERN_WAVE_SECONDS_PER_SQUARE: float = 0.1
const PATTERN_MARK_COLOR: Color = Color(0.1, 0.1, 0.11, 0.5)
## How far the star and the ring reach in their drawings; a lit one is drawn
## by the dots' shader instead, as big as its dark twin.
const PATTERN_MARK_ART_RADIUS: float = 30.0 / 64.0
const PATTERN_MOVEMENT_MARKS: Dictionary = {
	StampEffect.MOVEMENT_MOVE_ONLY: {"texture": StampPatternView.DEFAULT_MOVE_ONLY_TEXTURE, "size": 1.0},
	StampEffect.MOVEMENT_MOVE_AND_CAPTURE: {"texture": StampPatternView.DEFAULT_ACTIVE_TEXTURE, "size": 1.1 / 1.2},
	StampEffect.MOVEMENT_CAPTURE_ONLY: {"texture": StampPatternView.DEFAULT_CAPTURE_ONLY_TEXTURE, "size": 1.3 / 1.2},
}
const PATTERN_EFFECT_MARKS: Dictionary = {
	StampEffect.TYPE_INVALID_SQUARES: {"texture": StampPatternView.DEFAULT_INVALID_TEXTURE, "size": 1.0 / 1.2},
	StampEffect.TYPE_FROZEN_SQUARES: {"texture": StampPatternView.DEFAULT_FROZEN_TEXTURE, "size": 1.0 / 1.2},
	StampEffect.TYPE_MOVE_THRONE: {"texture": StampPatternView.DEFAULT_THRONE_TEXTURE, "size": 1.0 / 1.2},
	StampEffect.TYPE_BOMB: {"texture": StampPatternView.DEFAULT_BOMB_TEXTURE, "size": 1.0 / 1.2},
	StampEffect.TYPE_DECREASE_ENEMY_DURATIONS: {"texture": StampPatternView.DEFAULT_DURATION_DOWN_TEXTURE, "size": 1.0 / 1.2},
}
## The hint glow's yellow, a little see-through and soft at the edges like it,
## but still: it tells what happened, it does not ask for anything.
const LAST_MOVE_ARROW_COLOR: Color = Color(HintGlow.GLOW_COLOR, 0.75)
const LAST_MOVE_ARROW_EDGE_BLUR: float = 2.0
const LAST_MOVE_ARROW_WIDTH: float = 3.0
const LAST_MOVE_ARROW_ENDPOINT_INSET: float = 6.0
const LAST_MOVE_ARROW_HEAD_LENGTH: float = 9.0
const LAST_MOVE_ARROW_HEAD_HALF_WIDTH: float = 6.0
## The squares of a move shown again, under the arrow (show_told_move).
const TOLD_SQUARE_COLOR: Color = Color(1.0, 0.85, 0.35, 0.35)

var geometry
var visuals
var dots_node: Node
var board_markers_node: Node2D
## The last move's arrow, and what show_told_move() put on the board.
var _last_move_arrow: Node2D
var _told_move_node: Node2D
var texture_holder_scene: PackedScene
var cell_width: float = 36.0
var board_size: int = 9
var enemy_attack_marker_color: Color = Color(1.0, 0.05, 0.03, 0.105)

var piece_objects_provider: Callable
var board_effects_provider: Callable
var current_last_move_provider: Callable
var local_view_color_provider: Callable
var local_view_ready_provider: Callable
var own_player_id_provider: Callable
var can_move_action_now_provider: Callable
var can_player_control_piece_at_provider: Callable
var piece_holder_provider: Callable
var update_special_tiles_callback: Callable

var move_option_dot_pulse_material: ShaderMaterial
var move_option_dot_static_material: ShaderMaterial
var capture_target_star_material: ShaderMaterial

func configure(config: Dictionary) -> void:
	geometry = config.get("geometry", geometry)
	visuals = config.get("visuals", visuals)
	dots_node = config.get("dots_node", dots_node)
	board_markers_node = config.get("board_markers_node", board_markers_node)
	texture_holder_scene = config.get("texture_holder_scene", texture_holder_scene)
	cell_width = float(config.get("cell_width", cell_width))
	board_size = int(config.get("board_size", board_size))
	enemy_attack_marker_color = config.get("enemy_attack_marker_color", enemy_attack_marker_color)

	piece_objects_provider = config.get("piece_objects_provider", piece_objects_provider)
	board_effects_provider = config.get("board_effects_provider", board_effects_provider)
	current_last_move_provider = config.get("current_last_move_provider", current_last_move_provider)
	local_view_color_provider = config.get("local_view_color_provider", local_view_color_provider)
	local_view_ready_provider = config.get("local_view_ready_provider", local_view_ready_provider)
	own_player_id_provider = config.get("own_player_id_provider", own_player_id_provider)
	can_move_action_now_provider = config.get("can_move_action_now_provider", can_move_action_now_provider)
	can_player_control_piece_at_provider = config.get("can_player_control_piece_at_provider", can_player_control_piece_at_provider)
	piece_holder_provider = config.get("piece_holder_provider", piece_holder_provider)
	update_special_tiles_callback = config.get("update_special_tiles_callback", update_special_tiles_callback)

## `blocked` are the squares it would reach but for a golem the viewer cannot
## see (LocalGameplayController.get_hidden_blocked_moves): each gets a spent
## mark, dark as in a piece's pattern, so the gap in the dots has a reason.
func show_dots(moves: Array, source_pos: Vector2 = INVALID_BOARD_POS, blocked: Array[Vector2] = []) -> void:
	if dots_node == null or !is_instance_valid(dots_node):
		return
	if geometry != null:
		for blocked_pos: Vector2 in blocked:
			add_pattern_mark(source_pos, blocked_pos, PATTERN_MOVEMENT_MARKS[StampEffect.MOVEMENT_MOVE_ONLY])

	var own_move: bool = should_pulse_move_option_dots(source_pos)
	var dot_material: ShaderMaterial = get_move_option_dot_material(own_move)
	for move_value in moves:
		var board_pos: Vector2 = BoardConfig.value_to_vector2(move_value, INVALID_BOARD_POS)
		if !MoveRules.is_valid_position(board_pos):
			continue
		if texture_holder_scene == null or MOVE_OPTION_DOT_TEXTURE == null:
			continue

		var takes: bool = own_move and is_capture_target(source_pos, board_pos)
		var holder = texture_holder_scene.instantiate()
		dots_node.add_child(holder)
		holder.texture = MOVE_OPTION_DOT_TEXTURE
		holder.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		holder.material = get_capture_target_star_material() if takes else dot_material
		holder.position = geometry.get_position_local(board_pos) if geometry != null else Vector2.ZERO
		var dot_scale: Vector2 = get_move_option_dot_scale(board_pos) * (CAPTURE_TARGET_STAR_SCALE if takes else 1.0)
		pop_move_option_dot(holder, dot_scale, source_pos, board_pos, takes)

## Everything the stamp on `source_pos` does, open to it now or not: its marks
## on their squares, over the pieces. The `moves` it has now glow like the
## move dots, each as its own mark, and warmer where there is a piece to take.
## `direction_color` is the side it moves for.
func show_pattern(stamp: Stamp, source_pos: Vector2, direction_color: int, moves: Array) -> void:
	delete_dots()
	if stamp == null or dots_node == null or !is_instance_valid(dots_node) or geometry == null:
		return
	var own_move: bool = should_pulse_move_option_dots(source_pos)
	for option: Dictionary in stamp.get_movement_options():
		var target_pos: Vector2 = source_pos + option["offset"] * direction_color
		var movement_type: int = int(option["movement_type"])
		var takes: bool = own_move and is_capture_target(source_pos, target_pos)
		var lit: ShaderMaterial = null
		if moves.has(target_pos):
			lit = create_move_option_dot_material(1.0 if own_move else 0.0, int(SOFT_MARKS.get(movement_type, 0)))
			if takes:
				lit.set_shader_parameter("color", CAPTURE_TARGET_STAR_COLOR)
		add_pattern_mark(source_pos, target_pos, PATTERN_MOVEMENT_MARKS.get(movement_type, {}), lit, takes and lit != null)
	if StampPatternView.shows_effect_pattern(stamp):
		for square_pos: Vector2 in StampEffectResolver.get_effect_squares(stamp, source_pos, board_size, direction_color):
			add_pattern_mark(source_pos, square_pos, PATTERN_EFFECT_MARKS.get(stamp.effect_type, {}))

## One mark, lying on its tile: a square of the board seen through the board's
## perspective, dark unless `lit`.
func add_pattern_mark(source_pos: Vector2, board_pos: Vector2, mark: Dictionary, lit: ShaderMaterial = null, takes: bool = false) -> void:
	if mark.is_empty() or !MoveRules.is_valid_position(board_pos, board_size):
		return
	var texture: Texture2D = mark["texture"]
	var half_width: float = cell_width * MOVE_OPTION_DOT_CELL_WIDTH_RATIO * float(mark["size"]) * 0.5
	if lit != null and int(lit.get_shader_parameter("mark")) != 0:
		half_width *= PATTERN_MARK_ART_RADIUS / SOFT_MARK_RADIUS
	var tile_centre: Vector2 = BoardConfig.get_cell_center_local(board_pos)
	var centre: Vector2 = geometry.get_position_local(board_pos)
	var polygon := PackedVector2Array()
	var uv := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		# Not held to the board: the glow on an edge square reaches past it.
		polygon.append(geometry.project_point_local(tile_centre + corner * half_width, false) - centre)
		uv.append((corner + Vector2.ONE) * 0.5 * texture.get_size())

	var quad := Polygon2D.new()
	quad.polygon = polygon
	quad.uv = uv
	quad.texture = texture
	quad.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.color = PATTERN_MARK_COLOR
	quad.material = lit
	quad.position = centre
	dots_node.add_child(quad)
	pop_move_option_dot(quad, Vector2.ONE, source_pos, board_pos, takes, PATTERN_WAVE_SECONDS_PER_SQUARE)

## The dot pops up once the wave from `source_pos` has come this far, and a
## piece that could be taken here trembles as it does.
func pop_move_option_dot(holder: Node2D, dot_scale: Vector2, source_pos: Vector2, board_pos: Vector2, takes: bool, seconds_per_square: float = MOVE_OPTION_WAVE_SECONDS_PER_SQUARE) -> void:
	var delay: float = 0.0
	if MoveRules.is_valid_position(source_pos):
		delay = (board_pos - source_pos).length() * seconds_per_square
	holder.scale = dot_scale * 0.01
	var tween: Tween = holder.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_property(holder, "scale", dot_scale, MOVE_OPTION_POP_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if takes:
		tween.parallel().tween_callback(tremble_piece_at.bind(board_pos))

## Whether the piece at `target_pos` belongs to the other side from the piece
## at `source_pos`. One hidden from the viewer counts too: the dots tell there
## is something to strike there, though nothing shows - the rules give it
## away, and the player is to be able to read that, not be left to guess.
func is_capture_target(source_pos: Vector2, target_pos: Vector2) -> bool:
	var piece_objects: Dictionary = get_piece_objects()
	var source_piece: Piece = piece_objects.get(source_pos, null) as Piece
	var target_piece: Piece = piece_objects.get(target_pos, null) as Piece
	if source_piece == null or target_piece == null:
		return false
	return target_piece.color != source_piece.color

func tremble_piece_at(board_pos: Vector2) -> void:
	if !piece_holder_provider.is_valid() or geometry == null:
		return
	var holder: Sprite2D = piece_holder_provider.call(board_pos) as Sprite2D
	if holder == null or !is_instance_valid(holder) or holder.texture == null:
		return
	# From where it stands, not from where a tremble still running left it.
	var rest_position: Vector2 = geometry.get_position_local(board_pos)
	var tween: Tween = holder.create_tween()
	tween.tween_method(func(progress: float):
		holder.position = rest_position + Vector2(CAPTURE_TARGET_TREMBLE_DISTANCE * sin(progress * TAU * CAPTURE_TARGET_TREMBLE_SWINGS) * (1.0 - progress), 0.0)
	, 0.0, 1.0, CAPTURE_TARGET_TREMBLE_SECONDS)
	tween.tween_callback(func(): holder.position = rest_position)

func delete_dots() -> void:
	if dots_node == null or !is_instance_valid(dots_node):
		return
	for child in dots_node.get_children():
		child.queue_free()

func update_markers() -> void:
	if board_markers_node == null or !is_instance_valid(board_markers_node):
		return

	if update_special_tiles_callback.is_valid():
		update_special_tiles_callback.call()
	for child in board_markers_node.get_children():
		child.queue_free()

	if SettingsDataManager.is_enemy_attack_markers_enabled() and is_local_view_ready():
		add_enemy_attack_markers()
	if SettingsDataManager.is_last_move_arrow_enabled() and is_local_view_ready():
		add_last_move_arrow_marker()

func add_enemy_attack_markers() -> void:
	var enemy_color: int = -get_local_view_color()
	var attacked_squares: Array[Vector2] = MoveRules.get_attacked_squares_for_player(
		get_piece_objects(),
		enemy_color,
		board_size,
		get_board_effects()
	)
	for square_pos: Vector2 in attacked_squares:
		add_board_square_fill(square_pos, enemy_attack_marker_color)

func add_last_move_arrow_marker() -> void:
	var current_last_move: Dictionary = get_current_last_move()
	if current_last_move.is_empty() or !bool(current_last_move.get("visible_to_enemy", true)) or !bool(current_last_move.get("show_arrow", true)):
		return

	var mover_color: int = int(current_last_move.get("piece_color", 0))
	if mover_color == 0 or mover_color == get_local_view_color():
		return

	var from_pos: Vector2 = BoardConfig.value_to_vector2(current_last_move.get("from", INVALID_BOARD_POS), INVALID_BOARD_POS)
	var to_pos: Vector2 = BoardConfig.value_to_vector2(current_last_move.get("to", INVALID_BOARD_POS), INVALID_BOARD_POS)
	if !MoveRules.is_valid_position(from_pos) or !MoveRules.is_valid_position(to_pos) or from_pos == to_pos:
		return
	if !get_piece_objects().has(to_pos):
		return

	_last_move_arrow = add_board_arrow(board_markers_node, from_pos, to_pos)
	if _last_move_arrow != null:
		_last_move_arrow.visible = _told_move_node == null

## An earlier move pointed out on the board: its squares, and an arrow from the
## first to the second when `is_way`. The last move's arrow makes room for it.
func show_told_move(squares: Array[Vector2], is_way: bool) -> void:
	hide_told_move()
	if visuals == null or board_markers_node == null or !is_instance_valid(board_markers_node):
		return
	# Not among the markers, which every new state clears away.
	_told_move_node = Node2D.new()
	_told_move_node.name = "ToldMove"
	_told_move_node.z_index = board_markers_node.z_index
	board_markers_node.add_sibling(_told_move_node)
	for square: Vector2 in squares:
		visuals.create_square_fill(_told_move_node, square, TOLD_SQUARE_COLOR)
	if is_way and squares.size() > 1:
		add_board_arrow(_told_move_node, squares[0], squares[1])
	if is_instance_valid(_last_move_arrow):
		_last_move_arrow.visible = false

func hide_told_move() -> void:
	if _told_move_node == null:
		return
	if is_instance_valid(_told_move_node):
		_told_move_node.queue_free()
	_told_move_node = null
	if is_instance_valid(_last_move_arrow):
		_last_move_arrow.visible = true

func add_board_square_fill(board_pos: Vector2, marker_color: Color):
	if visuals == null:
		return null
	return visuals.create_square_fill(board_markers_node, board_pos, marker_color)

func add_board_arrow(parent: Node2D, from_pos: Vector2, to_pos: Vector2) -> Polygon2D:
	if visuals == null:
		return null
	return visuals.add_arrow(
		parent,
		from_pos,
		to_pos,
		LAST_MOVE_ARROW_COLOR,
		LAST_MOVE_ARROW_WIDTH,
		LAST_MOVE_ARROW_ENDPOINT_INSET,
		LAST_MOVE_ARROW_HEAD_LENGTH,
		LAST_MOVE_ARROW_HEAD_HALF_WIDTH,
		LAST_MOVE_ARROW_EDGE_BLUR
	)

func get_move_option_dot_material(should_pulse: bool) -> ShaderMaterial:
	if should_pulse:
		if move_option_dot_pulse_material == null:
			move_option_dot_pulse_material = create_move_option_dot_material(1.0)
		return move_option_dot_pulse_material

	if move_option_dot_static_material == null:
		move_option_dot_static_material = create_move_option_dot_material(0.0)
	return move_option_dot_static_material

func get_capture_target_star_material() -> ShaderMaterial:
	if capture_target_star_material == null:
		capture_target_star_material = create_move_option_dot_material(1.0, SOFT_MARKS[StampEffect.MOVEMENT_CAPTURE_ONLY])
		capture_target_star_material.set_shader_parameter("color", CAPTURE_TARGET_STAR_COLOR)
	return capture_target_star_material

func create_move_option_dot_material(pulse_strength: float, mark: int = 0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = MOVE_OPTION_DOT_SHADER
	material.set_shader_parameter("speed", MOVE_OPTION_DOT_SHADER_SPEED)
	material.set_shader_parameter("glow_strength", MOVE_OPTION_DOT_SHADER_GLOW_STRENGTH)
	material.set_shader_parameter("edge_softness", MOVE_OPTION_DOT_SHADER_EDGE_SOFTNESS)
	material.set_shader_parameter("pulse_min_scale", MOVE_OPTION_DOT_SHADER_PULSE_MIN_SCALE)
	material.set_shader_parameter("pulse_max_scale", MOVE_OPTION_DOT_SHADER_PULSE_MAX_SCALE)
	material.set_shader_parameter("color", MOVE_OPTION_DOT_SHADER_COLOR)
	material.set_shader_parameter("pulse_strength", pulse_strength)
	material.set_shader_parameter("mark", mark)
	return material

func get_move_option_dot_scale(board_pos: Vector2) -> Vector2:
	if MOVE_OPTION_DOT_TEXTURE == null:
		return Vector2.ONE
	var texture_size: Vector2 = MOVE_OPTION_DOT_TEXTURE.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return Vector2.ONE
	if geometry == null:
		var fallback_scale: float = (cell_width * MOVE_OPTION_DOT_CELL_WIDTH_RATIO) / texture_size.x
		return Vector2(fallback_scale, fallback_scale)

	var cell_bounds: Rect2 = geometry.get_points_bounds_local(geometry.get_cell_polygon_local(board_pos))
	var target_width: float = cell_width * MOVE_OPTION_DOT_CELL_WIDTH_RATIO
	if cell_bounds.size.x <= 0.0 or cell_bounds.size.y <= 0.0:
		var fallback_scale: float = target_width / texture_size.x
		return Vector2(fallback_scale, fallback_scale)
	var target_height: float = target_width * (cell_bounds.size.y / cell_bounds.size.x)
	return Vector2(target_width / texture_size.x, target_height / texture_size.y)

func should_pulse_move_option_dots(source_pos: Vector2) -> bool:
	if source_pos == INVALID_BOARD_POS:
		return false
	if can_move_action_now_provider.is_valid() and !bool(can_move_action_now_provider.call()):
		return false
	if can_player_control_piece_at_provider.is_valid() and !bool(can_player_control_piece_at_provider.call(source_pos, get_own_player_id())):
		return false
	var piece_objects: Dictionary = get_piece_objects()
	var piece: Piece = piece_objects[source_pos] as Piece if piece_objects.has(source_pos) else null
	return piece != null and piece.can_move()

func get_piece_objects() -> Dictionary:
	if piece_objects_provider.is_valid():
		var value = piece_objects_provider.call()
		if value is Dictionary:
			return value
	return {}

func get_board_effects() -> Array:
	if board_effects_provider.is_valid():
		var value = board_effects_provider.call()
		if value is Array:
			return value
	return []

func get_current_last_move() -> Dictionary:
	if current_last_move_provider.is_valid():
		var value = current_last_move_provider.call()
		if value is Dictionary:
			return value
	return {}

func get_local_view_color() -> int:
	if local_view_color_provider.is_valid():
		return int(local_view_color_provider.call())
	return 1

func is_local_view_ready() -> bool:
	if local_view_ready_provider.is_valid():
		return bool(local_view_ready_provider.call())
	return true

func get_own_player_id() -> int:
	if own_player_id_provider.is_valid():
		return int(own_player_id_provider.call())
	return 0
