extends RefCounted
class_name ComicArtRects

## Where each comic drawing sits on its canvas.
##
## Every comic layer is a full canvas with the drawing already in place, so its
## rectangle is only known from the pixels. tools/build_comic_art_rects.py reads
## them once and writes RECTS_PATH; the lamp asks here. A layer missing from the
## file is measured from the texture instead (about 55 ms each), with a warning,
## and remembered for the rest of the session.

const RECTS_PATH: String = "res://Assets/Comic/comic_art_rects.json"

static var _rects: Dictionary = {}
static var _loaded: bool = false

## The drawing's rectangle in the texture's own pixels, or an empty Rect2 for a
## blank or missing texture.
static func get_used_rect(texture: Texture2D) -> Rect2:
	if texture == null:
		return Rect2()
	_load()
	var key: String = texture.resource_path
	if _rects.has(key):
		return _rects[key]

	var measured := Rect2()
	var image: Image = texture.get_image()
	if image != null:
		measured = Rect2(image.get_used_rect())
	if !key.is_empty():
		push_warning("ComicArtRects: %s is not in %s; run python tools/build_comic_art_rects.py." % [key, RECTS_PATH])
		_rects[key] = measured
	return measured

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if !FileAccess.file_exists(RECTS_PATH):
		push_warning("ComicArtRects: %s is missing; run python tools/build_comic_art_rects.py." % RECTS_PATH)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(RECTS_PATH))
	if !(parsed is Dictionary):
		push_warning("ComicArtRects: %s could not be read." % RECTS_PATH)
		return
	for key in parsed:
		var values = parsed[key]
		if values is Array and values.size() == 4:
			_rects[str(key)] = Rect2(float(values[0]), float(values[1]), float(values[2]), float(values[3]))
