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

## Words only the tutorial's lines mark (DialoguePanel.enable_glossary): they
## are about how a stamp is drawn and the board is laid out, which is what the
## tutorial points at, while elsewhere the same words mean other things - the
## Celestials' descriptions are full of stars.
##
## With OWN_ or OPPONENT_ in front it is a term said of one player ("your
## throne", "my base line" from Grandpa): it has its own words and the
## explanation of the term it belongs to, and only that player's lights up.
const TUTORIAL_TERMS: PackedStringArray = [
	"sigillum", "marks", "ability", "base_line",
	"own_throne", "opponent_throne", "own_crown_point", "opponent_crown",
	"opponent_base_line", "own_stamped_golem",
]
const OWN_PREFIX: String = "own_"
const OPPONENT_PREFIX: String = "opponent_"

## Terms a line links itself, [url=mark_move]...[/url] around the words, for
## words that mean something else in other lines: the three kinds of marks on a
## stamp. They have an explanation (GLOSSARY_MARK_MOVE) but no word list.
const LINKED_TERMS: PackedStringArray = ["mark_move", "mark_capture", "mark_both"]

## The text between two tags, or a tag: [b], or an icon's <bomb>.
const _PIECES_PATTERN: String = "\\[[^\\]]*\\]|<[^>]*>|[^\\[<]+"

## A word list read for one language and one set of terms: "matcher" finds the
## words, "stems" (longest first) and "term_by_stem" say which term one is.
static var _lists: Dictionary = {}
static var _pieces: RegEx

static func explain(term: String) -> String:
	return TranslationServer.translate("GLOSSARY_" + get_base_term(term).to_upper())

## The term itself, without whose it is: own_throne -> throne.
static func get_base_term(term: String) -> String:
	return term.trim_prefix(OWN_PREFIX).trim_prefix(OPPONENT_PREFIX)

## `bbcode` with each term's first word in a [url=term]. A word in bold comes
## before an earlier plain one: the rules are in bold, the plain text around
## them is mostly colour. `extra_terms` are marked too (TUTORIAL_TERMS). What is
## in a [url] already (LINKED_TERMS) stays as it is.
static func mark_terms(bbcode: String, extra_terms: PackedStringArray = PackedStringArray()) -> String:
	var list: Dictionary = _read_words(extra_terms)
	var matcher: RegEx = list["matcher"]
	var found: Dictionary = {}
	var is_bold: bool = false
	var is_linked: bool = false
	for piece: RegExMatch in _pieces.search_all(bbcode):
		var text: String = piece.get_string()
		if text.begins_with("[") or text.begins_with("<"):
			if text == "[b]":
				is_bold = true
			elif text == "[/b]":
				is_bold = false
			elif text.begins_with("[url"):
				is_linked = true
			elif text == "[/url]":
				is_linked = false
			continue
		if is_linked:
			continue
		for word: RegExMatch in matcher.search_all(text):
			var term: String = _term_of(list, word.get_string())
			if term.is_empty():
				continue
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

## The term a found word belongs to: that of the longest stem it starts with.
static func _term_of(list: Dictionary, word: String) -> String:
	var lowered: String = word.to_lower()
	for stem: String in list["stems"]:
		if lowered.begins_with(stem):
			return list["term_by_stem"][stem]
	return ""

## The words of TERMS and `extra_terms` in the current language, read once.
## A stem matches from the start of a word and takes the rest of the word
## along; one written with a trailing "=" (star=) is a whole word only, so
## "star" does not find "start".
static func _read_words(extra_terms: PackedStringArray) -> Dictionary:
	var locale: String = TranslationServer.get_locale()
	var key: String = locale + "|" + ",".join(extra_terms)
	if _lists.has(key):
		return _lists[key]
	if _pieces == null:
		_pieces = RegEx.create_from_string(_PIECES_PATTERN)
	var term_by_stem: Dictionary = {}
	var whole: Dictionary = {}
	var terms: PackedStringArray = TERMS.duplicate()
	terms.append_array(extra_terms)
	for term: String in terms:
		for stem: String in str(TranslationServer.translate("GLOSSARY_%s_WORDS" % term.to_upper())).split("|", false):
			var lowered: String = stem.to_lower()
			if lowered.ends_with("="):
				lowered = lowered.trim_suffix("=")
				whole[lowered] = true
			term_by_stem[lowered] = term

	# The longest first, so that "koronapont" is not taken for "korona".
	var stems: Array = term_by_stem.keys()
	stems.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	var alternatives: PackedStringArray = []
	for stem: String in stems:
		alternatives.append(_escape(stem) + ("(?!\\p{L})" if whole.has(stem) else "\\p{L}*"))
	var list: Dictionary = {
		"matcher": RegEx.create_from_string("(?i)(?<!\\p{L})(?:%s)" % "|".join(alternatives)),
		"stems": stems,
		"term_by_stem": term_by_stem,
	}
	_lists[key] = list
	return list

static func _escape(stem: String) -> String:
	for sign: String in ["\\", "+", ".", "?", "*", "(", ")", "[", "]"]:
		stem = stem.replace(sign, "\\" + sign)
	return stem
