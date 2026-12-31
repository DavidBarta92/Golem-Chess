extends SceneTree

## Writes the title card's "Golem" lettering, painted as watercolour, as a
## picture on transparency: Docs/Logo/golem_logo_watercolour.png.
##
##     Godot --path . --script tools/export_title_logo.gd -- [out.png] [scale]
##
## Run it with a window (not --headless): it renders on the graphics card. Run
## it again after changing the look (Shaders/watercolour_title_*.tres), or the
## logo itself.
##
## It draws the comic page's own two title panels, with their own materials and
## in the page's own units, so the picture is painted exactly as the game
## paints it - only larger, from the logo's SVG instead of the page's pixels.
## Left out is what belongs to the scene and not to the logo: the paper, the
## lamp and the star's glow.

const PAGE_PATH: String = "res://Story/Comic/ch00_bridge_p01.tscn"
const SVG_PATH: String = "res://Assets/golem_painted_vector_transparent_2.svg"
const DEFAULT_OUT: String = "res://Docs/Logo/golem_logo_watercolour.png"
## Pixels of the picture for each pixel of the page's art (which is 1919 wide).
const DEFAULT_SCALE: float = 4.0
const DESIGN_SIZE: Vector2 = Vector2(1280.0, 720.0)
## Empty space kept around the lettering, in page units.
const MARGIN: float = 12.0
## The class of the SVG's paths that hold each layer, and the same layer in the
## page's art. The page's layers are not laid out quite as the SVG's - its star
## is larger - so each is fitted to its own place in the page.
const BRUSH: Array[String] = ["st0", "res://Assets/Comic/3_5A.png"]
const WASH: Array[String] = ["st3", "res://Assets/Comic/3_5B.png"]
const STAR: Array[String] = ["st2", "res://Assets/Comic/3_5C.png"]
## Where each layer's drawing is in the page's art, in its pixels.
const ART_RECTS_PATH: String = "res://Assets/Comic/comic_art_rects.json"

var _frame: int = 0
var _viewport: SubViewport
var _out_path: String = DEFAULT_OUT
var _scale: float = DEFAULT_SCALE
## Everything drawn so far, in the picture's pixels on the page's whole canvas.
var _drawn: Rect2i


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_path = args[0]
	if args.size() > 1:
		_scale = float(args[1])


func _process(_delta: float) -> bool:
	_frame += 1
	# The InkBlot autoload hands the shaders their values in its first frame.
	if _frame == 3:
		_build()
	elif _frame == 8:
		_save()
		return true
	return false


func _build() -> void:
	var page: Control = (load(PAGE_PATH) as PackedScene).instantiate()
	var title: Control = page.get_node("Panels/Panel5")
	var star: Control = page.get_node("Panels/Panel6")
	var art_size: Vector2 = (title.get("fill_texture") as Texture2D).get_size()

	var canvas_size := Vector2i((art_size * _scale).round())

	# The line shader takes the ink from the mask's alpha, as 1 - the art's
	# grey, and how it draws itself from the colours: black is "drawn at once".
	var mask: Image = _draw_layer(BRUSH, canvas_size)
	var line_color: Color = title.get("line_color")
	_to_mask(mask, 1.0 - (line_color.r + line_color.g + line_color.b) / 3.0)
	title.set("reveal_mask", ImageTexture.create_from_image(mask))
	title.set("fill_texture", ImageTexture.create_from_image(_draw_layer(WASH, canvas_size)))
	star.set("fill_texture", ImageTexture.create_from_image(_draw_layer(STAR, canvas_size)))

	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)

	# The panels alone, without the page: it would start its story beat. Both
	# keep the page's units, which the paint is measured in.
	for panel in [title, star]:
		panel.get_parent().remove_child(panel)
		panel.owner = null
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		panel.position = Vector2.ZERO
		panel.size = DESIGN_SIZE
		_viewport.add_child(panel)
		panel.call("_show_fully_drawn")
	page.free()

	var shown: Rect2 = (title.call("get_art_rect") as Rect2)
	var units_per_pixel: float = shown.size.x / float(canvas_size.x)
	var logo := Rect2(shown.position + Vector2(_drawn.position) * units_per_pixel,
		Vector2(_drawn.size) * units_per_pixel).grow(MARGIN)
	_viewport.size = Vector2i((logo.size / units_per_pixel).ceil())
	_viewport.canvas_transform = Transform2D(0.0, Vector2.ONE / units_per_pixel, 0.0,
		-logo.position / units_per_pixel)


## One layer of the logo at the picture's size, where the page's art has it.
func _draw_layer(layer: Array[String], canvas_size: Vector2i) -> Image:
	var art_rects: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ART_RECTS_PATH))
	var place: Array = art_rects[layer[1]]
	var target := Rect2(place[0] * _scale, place[1] * _scale, place[2] * _scale, place[3] * _scale)

	# Drawn once small to see how large it comes out, then at the right size.
	var measured: Rect2i = _rasterize(layer[0], 1.0).get_used_rect()
	var image: Image = _rasterize(layer[0], target.size.x / float(measured.size.x))
	var used: Rect2i = image.get_used_rect()
	print("%s: wanted %s, drawn %s" % [layer[1].get_file(), target.size, used.size])

	var placed := Rect2i(Vector2i((target.get_center() - Vector2(used.size) * 0.5).round()), used.size)
	_drawn = placed if !_drawn.has_area() else _drawn.merge(placed)
	var canvas: Image = Image.create_empty(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8)
	canvas.blit_rect(image, used, placed.position)
	return canvas


## Only the paths of this class, the SVG's units drawn this many pixels large.
func _rasterize(layer_class: String, svg_scale: float) -> Image:
	var other_paths := RegEx.create_from_string("(?s)<path class=\"(?!%s\")[^>]*/>" % layer_class)
	var svg: String = other_paths.sub(FileAccess.get_file_as_string(SVG_PATH), "", true)
	var image := Image.new()
	if image.load_svg_from_string(svg, svg_scale) != OK:
		push_error("The logo's SVG could not be drawn.")
	image.convert(Image.FORMAT_RGBA8)
	return image


func _to_mask(image: Image, ink: float) -> void:
	var data: PackedByteArray = image.get_data()
	for i in range(3, data.size(), 4):
		if data[i] == 0:
			continue
		data[i - 3] = 0
		data[i - 2] = 0
		data[i - 1] = 0
		data[i] = roundi(data[i] * ink)
	image.set_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)


func _save() -> void:
	var image: Image = _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	# A viewport on transparency holds its colours already multiplied by their
	# opacity; a PNG wants them whole.
	var data: PackedByteArray = image.get_data()
	for i in range(3, data.size(), 4):
		var alpha: int = data[i]
		if alpha == 0 or alpha == 255:
			continue
		for channel in range(i - 3, i):
			data[channel] = mini(255, roundi(data[channel] * 255.0 / alpha))
	image.set_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)
	var absolute: String = ProjectSettings.globalize_path(_out_path)
	DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
	var error: Error = image.save_png(absolute)
	print("saved %s %s (error %d)" % [absolute, image.get_size(), error])
