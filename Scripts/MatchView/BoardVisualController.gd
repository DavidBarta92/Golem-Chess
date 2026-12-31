extends RefCounted

## The board's printed surface. The board's top face - its brown frame and
## every square - is printed through the stamps' halftone screen by a polygon
## the shape of that face, laid over the board's paint pass and reading back
## what the pass left. Docs/Style/INK_BLOT.md, "Halftone"; how much of it the
## board takes is the "board" value in Shaders/ink_blot_settings.tres, and at
## 0 the shader hands the colour straight back.
##
## It has to sit above the paint pass, not under it: the Kuwahara filter in
## that pass flattens a 2.4 pixel dot before anything else. The pieces are
## kept out of it by their own silhouettes - see
## Shaders/board_halftone_keep.gdshader and PieceDisplayController.
const BOARD_PRINT_SHADER: Shader = preload("res://Shaders/board_halftone.gdshader")
const ARROW_SHADER: Shader = preload("res://Shaders/soft_arrow.gdshader")
## Above BoardEnvironmentController.BOARD_SHADER_OVERLAY_Z_INDEX (220), which
## is the paint pass, and below the pieces' keep-out copies (223).
const BOARD_PRINT_BACK_BUFFER_Z_INDEX: int = 221
const BOARD_PRINT_Z_INDEX: int = 222

var geometry
var board_print_material: ShaderMaterial

func configure(board_geometry) -> void:
	geometry = board_geometry

func create_tile_polygon(board_pos: Vector2, tile_texture: Texture2D) -> Polygon2D:
	var tile := Polygon2D.new()
	tile.texture = tile_texture
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tile.color = Color.WHITE
	tile.set_meta("board_pos", board_pos)
	refresh_tile_polygon(tile, board_pos)
	enable_canvas_item_antialiasing(tile)
	return tile

func refresh_tile_polygon(tile: Polygon2D, board_pos: Vector2) -> void:
	if tile == null or !is_instance_valid(tile) or geometry == null:
		return

	var polygon: PackedVector2Array = geometry.get_cell_polygon_local(board_pos)
	tile.set_meta("board_pos", board_pos)
	tile.polygon = polygon
	tile.uv = get_tile_texture_uvs(tile.texture)

func get_tile_texture_uvs(tile_texture: Texture2D) -> PackedVector2Array:
	var texture_size := Vector2.ONE
	if tile_texture != null:
		texture_size = tile_texture.get_size()
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(texture_size.x, 0.0),
		Vector2(texture_size.x, texture_size.y),
		Vector2(0.0, texture_size.y),
	])

func create_frame_visuals(
	board_frame_node: Node2D,
	frame_width: float,
	vertical_extension: float,
	frame_color: Color,
	side_thickness: float,
	side_color: Color
) -> void:
	if board_frame_node == null or !is_instance_valid(board_frame_node) or geometry == null:
		return

	for child in board_frame_node.get_children():
		child.free()

	var inner_polygon: PackedVector2Array = geometry.get_projected_board_rect_polygon(0.0, 0.0, false)
	var outer_polygon: PackedVector2Array = geometry.get_projected_board_rect_polygon(frame_width, vertical_extension, false)
	if inner_polygon.size() < 4 or outer_polygon.size() < 4:
		return

	create_side_visual(board_frame_node, outer_polygon, side_thickness, side_color)
	create_print_overlay(board_frame_node, outer_polygon)
	for index in range(4):
		var next_index: int = (index + 1) % 4
		var frame_strip := Polygon2D.new()
		frame_strip.name = "BoardFrameStrip_%d" % index
		frame_strip.color = frame_color
		frame_strip.z_index = -1
		frame_strip.polygon = PackedVector2Array([
			outer_polygon[index],
			outer_polygon[next_index],
			inner_polygon[next_index],
			inner_polygon[index],
		])
		enable_canvas_item_antialiasing(frame_strip)
		board_frame_node.add_child(frame_strip)

# The print, as one polygon over the board's whole top face. Its own back
# buffer copy is what it reads: the paint pass's copy was taken before that
# pass drew, so this needs a fresh one. The copy is left in place afterwards,
# which is what lets the pieces lay their unprinted selves back on top.
func create_print_overlay(board_frame_node: Node2D, outer_polygon: PackedVector2Array) -> void:
	if board_frame_node == null or !is_instance_valid(board_frame_node) or outer_polygon.size() < 4:
		return

	var back_buffer := BackBufferCopy.new()
	back_buffer.name = "BoardPrintBackBuffer"
	back_buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	back_buffer.z_as_relative = false
	back_buffer.z_index = BOARD_PRINT_BACK_BUFFER_Z_INDEX
	board_frame_node.add_child(back_buffer)

	if board_print_material == null:
		board_print_material = ShaderMaterial.new()
		board_print_material.shader = BOARD_PRINT_SHADER

	var print_face := Polygon2D.new()
	print_face.name = "BoardPrintFace"
	print_face.color = Color.WHITE
	print_face.material = board_print_material
	print_face.light_mask = 0
	print_face.z_as_relative = false
	print_face.z_index = BOARD_PRINT_Z_INDEX
	print_face.polygon = outer_polygon
	enable_canvas_item_antialiasing(print_face)
	board_frame_node.add_child(print_face)

func create_side_visual(
	board_frame_node: Node2D,
	outer_polygon: PackedVector2Array,
	side_thickness: float,
	side_color: Color
) -> void:
	if board_frame_node == null or !is_instance_valid(board_frame_node) or geometry == null:
		return

	var edge_indices: Array = geometry.get_tile_near_edge_indices()
	if outer_polygon.size() < 4 or edge_indices.size() < 2:
		return

	var edge_a: Vector2 = outer_polygon[int(edge_indices[0])]
	var edge_b: Vector2 = outer_polygon[int(edge_indices[1])]
	var side_offset: Vector2 = geometry.get_near_direction_local() * side_thickness
	var side := Polygon2D.new()
	side.name = "BoardSideNear"
	side.color = side_color
	side.z_index = -2
	side.polygon = PackedVector2Array([
		edge_a,
		edge_b,
		edge_b + side_offset,
		edge_a + side_offset,
	])
	enable_canvas_item_antialiasing(side)
	board_frame_node.add_child(side)

func create_square_fill(board_markers_node: Node2D, board_pos: Vector2, marker_color: Color) -> Polygon2D:
	if board_markers_node == null or !is_instance_valid(board_markers_node) or geometry == null:
		return null

	var marker := Polygon2D.new()
	marker.color = marker_color
	marker.polygon = geometry.get_cell_polygon_local(board_pos)
	enable_canvas_item_antialiasing(marker)
	board_markers_node.add_child(marker)
	return marker

## A soft arrow of light from square to square (Shaders/soft_arrow.gdshader).
## `edge_blur` is how far its edges fade to either side.
func add_arrow(
	board_markers_node: Node2D,
	from_pos: Vector2,
	to_pos: Vector2,
	arrow_color: Color,
	line_width: float,
	endpoint_inset: float,
	head_length: float,
	head_half_width: float,
	edge_blur: float
) -> Polygon2D:
	if board_markers_node == null or !is_instance_valid(board_markers_node) or geometry == null:
		return null

	var start_point: Vector2 = geometry.get_position_local(from_pos)
	var direction: Vector2 = geometry.get_position_local(to_pos) - start_point
	if direction.length() <= 0.0:
		return null
	# A single step on the far ranks is shorter than the two insets and the
	# head: the arrow starts further back there and keeps its whole head.
	var tail_distance: float = minf(endpoint_inset, direction.length() - endpoint_inset - head_length)
	var arrow_length: float = direction.length() - endpoint_inset - tail_distance

	var arrow_material := ShaderMaterial.new()
	arrow_material.shader = ARROW_SHADER
	arrow_material.set_shader_parameter("color", arrow_color)
	arrow_material.set_shader_parameter("arrow_length", arrow_length)
	arrow_material.set_shader_parameter("shaft_half_width", line_width * 0.5)
	arrow_material.set_shader_parameter("head_length", head_length)
	arrow_material.set_shader_parameter("head_half_width", head_half_width)
	arrow_material.set_shader_parameter("edge_blur", edge_blur)

	var arrow := Polygon2D.new()
	arrow.name = "LastMoveArrow"
	arrow.material = arrow_material
	arrow.position = start_point + direction.normalized() * tail_distance
	arrow.rotation = direction.angle()
	var half_width: float = maxf(head_half_width, line_width * 0.5) + edge_blur
	var tail: float = -line_width * 0.5 - edge_blur
	var tip: float = arrow_length + edge_blur
	arrow.polygon = PackedVector2Array([
		Vector2(tail, -half_width),
		Vector2(tip, -half_width),
		Vector2(tip, half_width),
		Vector2(tail, half_width),
	])
	# The arrow points at a square, so it has to be read against the drawn grid
	# rather than under it - unlike the tints and fills its sibling markers put
	# on the board. One above the grid puts it back where it has always been:
	# over the lines, still behind every piece.
	arrow.z_as_relative = false
	arrow.z_index = BoardGridOverlay.Z_INDEX + 1
	board_markers_node.add_child(arrow)
	return arrow

func get_cell_polygon_uvs(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() == 4:
		return PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(1.0, 0.0),
			Vector2(1.0, 1.0),
			Vector2(0.0, 1.0),
		])

	if geometry == null:
		return PackedVector2Array()

	var bounds: Rect2 = geometry.get_points_bounds_local(points)
	var uv_points := PackedVector2Array()
	for point: Vector2 in points:
		var uv := Vector2.ZERO
		if bounds.size.x > 0.0001:
			uv.x = (point.x - bounds.position.x) / bounds.size.x
		if bounds.size.y > 0.0001:
			uv.y = (point.y - bounds.position.y) / bounds.size.y
		uv_points.append(uv)
	return uv_points

func enable_canvas_item_antialiasing(canvas_item: Object) -> void:
	if canvas_item == null:
		return
	for property: Dictionary in canvas_item.get_property_list():
		if str(property.get("name", "")) == "antialiased":
			canvas_item.set("antialiased", true)
			return
