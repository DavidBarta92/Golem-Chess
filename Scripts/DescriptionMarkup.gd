extends RefCounted
class_name DescriptionMarkup

## The marks of a stamp's movement as <tags>, for a line of the tutorial about
## them. White pictures that the stamp colours; in a text they take its ink.
const MARK_ICONS: Dictionary = {
	"mark_move": StampPatternView.DEFAULT_MOVE_ONLY_TEXTURE,
	"mark_capture": StampPatternView.DEFAULT_CAPTURE_ONLY_TEXTURE,
	"mark_both": StampPatternView.DEFAULT_ACTIVE_TEXTURE,
}

## `explains_terms`: marks the words Glossary knows, for a GlossaryLabel.
static func to_bbcode(raw_text: String, icon_size: int = 16, explains_terms: bool = false) -> String:
	var bbcode_text: String = raw_text
	bbcode_text = bbcode_text.replace("<b>", "[b]").replace("</b>", "[/b]")
	bbcode_text = bbcode_text.replace("<i>", "[i]").replace("</i>", "[/i]")
	if explains_terms:
		bbcode_text = Glossary.mark_terms(bbcode_text)
	return _replace_icon_tags(bbcode_text, icon_size)

## <mark_move>, <mark_capture> and <mark_both> as little pictures on the line.
static func replace_mark_tags(text: String, icon_size: int) -> String:
	var result: String = text
	for mark: String in MARK_ICONS:
		result = result.replace("<%s>" % mark, "[img width=%d height=%d color=#%s]%s[/img]" % [icon_size, icon_size, UiPalette.INK.to_html(false), (MARK_ICONS[mark] as Texture2D).resource_path])
	return result

static func _replace_icon_tags(text: String, icon_size: int) -> String:
	var result: String = text
	var icon_height: int = maxi(icon_size, 1)
	for effect_type: String in StampEffect.EFFECT_ICON_STANDALONE_TEXTURES.keys():
		var open_tag: String = "<%s>" % effect_type
		if !result.contains(open_tag):
			continue
		var icon_texture: Texture2D = StampEffect.EFFECT_ICON_STANDALONE_TEXTURES[effect_type]
		var icon_path: String = icon_texture.resource_path
		if icon_path.is_empty():
			continue
		var icon_texture_size: Vector2 = icon_texture.get_size()
		var aspect_ratio: float = icon_texture_size.x / icon_texture_size.y if icon_texture_size.y > 0.0 else 1.0
		var icon_width: int = maxi(int(round(icon_height * aspect_ratio)), 1)
		result = result.replace(open_tag, "[img=%dx%d]%s[/img]" % [icon_width, icon_height, icon_path])
	return result
