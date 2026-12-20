extends RefCounted
class_name Glossary

## The game's own words, and what each one means. A description marks them
## (mark_terms, through DescriptionMarkup) and a GlossaryLabel explains the one
## under the cursor.
##
## Both the words and the explanations are in Localization/translations.csv:
## GLOSSARY_<TERM>_WORDS lists the word stems to look for, split by |, and
## GLOSSARY_<TERM> is the explanation. A stem matches from the start of a word
## and takes its ending along (kódex -> kódexedbe). See Docs/Glossary/GLOSSARY.md.
const TERMS: PackedStringArray = [
	"returner", "overseal", "shared", "se_tenant",
	"crown", "crown_point", "throne",
	"invisible", "uncapturable", "frozen", "sealed", "explosion", "marked_squares",
	"affix", "stamped_golem", "moves", "expire", "turns", "codex",
]

## The text between two tags, or a tag: [b], or an icon's <bomb>.
const _PIECES_PATTERN: String = "\\[[^\\]]*\\]|<[^>]*>|[^\\[<]+"

static var _matcher: RegEx
static var _pieces: RegEx
static var _matcher_locale: String = ""
static var _term_by_stem: Dictionary = {}

static func explain(term: String) -> String:
	return TranslationServer.translate("GLOSSARY_" + term.to_upper())

## `bbcode` with each term's first word in a [url=term]. A word in bold comes
## before an earlier plain one: the rules are in bold, the plain text around
## them is mostly colour.
static func mark_terms(bbcode: String) -> String:
	_read_words()
	var found: Dictionary = {}
	var is_bold: bool = false
	for piece: RegExMatch in _pieces.search_all(bbcode):
		var text: String = piece.get_string()
		if text.begins_with("[") or text.begins_with("<"):
			if text == "[b]":
				is_bold = true
			elif text == "[/b]":
				is_bold = false
			continue
		for word: RegExMatch in _matcher.search_all(text):
			var term: String = _term_by_stem[word.get_string(1).to_lower()]
			if !found.has(term) or (is_bold and !found[term]["bold"]):
				found[term] = {
					"term": term,
					"start": piece.get_start() + word.get_start(),
					"end": piece.get_start() + word.get_end(),
					"bold": is_bold,
				}

	var marks: Array = found.values()
	marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["start"] > b["start"])
	var result: String = bbcode
	for mark: Dictionary in marks:
		var word: String = result.substr(mark["start"], mark["end"] - mark["start"])
		result = result.substr(0, mark["start"]) + "[url=%s]%s[/url]" % [mark["term"], word] + result.substr(mark["end"])
	return result

static func _read_words() -> void:
	var locale: String = TranslationServer.get_locale()
	if _matcher != null and _matcher_locale == locale:
		return
	_matcher_locale = locale
	_term_by_stem = {}
	for term: String in TERMS:
		for stem: String in str(TranslationServer.translate("GLOSSARY_%s_WORDS" % term.to_upper())).split("|", false):
			_term_by_stem[stem.to_lower()] = term

	# The longest first, so that "koronapont" is not taken for "korona".
	var stems: Array = _term_by_stem.keys()
	stems.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	_matcher = RegEx.create_from_string("(?i)(?<!\\p{L})(%s)\\p{L}*" % "|".join(stems.map(_escape)))
	_pieces = RegEx.create_from_string(_PIECES_PATTERN)

static func _escape(stem: String) -> String:
	for sign: String in ["\\", "+", ".", "?", "*", "(", ")", "[", "]"]:
		stem = stem.replace(sign, "\\" + sign)
	return stem
