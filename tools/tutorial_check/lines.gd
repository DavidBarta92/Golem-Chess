extends SceneTree

# The tutorial's lines with the words the glossary underlines in them, in every
# language of the CSV, read from Localization/translations.csv as it is now (no
# reimport needed). Run it after changing a TUT_ line or a GLOSSARY_*_WORDS
# stem: a word underlined as the wrong term, or a game word left plain, shows.
#   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/tutorial_check/lines.gd
# Optional: --stamps (also the stamp descriptions, marked as the match info
# marks them, to see what a changed stem does there), --key=TUT_TASK (only
# keys starting with it).
# Also compiles the tutorial's scripts first. A --script file must not name
# project classes or autoloads itself, so Glossary is loaded by path.

const SCRIPTS: Array[String] = [
	"res://Scripts/Tutorial/TutorialDirector.gd",
	"res://Scenes/TutorialController.gd",
	"res://Scenes/TutorialIntro.gd",
	"res://Scenes/DialoguePanel.gd",
	"res://Scripts/MatchView/HintGlow.gd",
	"res://Scripts/DescriptionMarkup.gd",
	"res://Scripts/MatchState/TutorialMatchAdapter.gd",
	"res://Scripts/Glossary.gd",
]
const CSV_PATH: String = "res://Localization/translations.csv"

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	var failures: int = 0
	for path: String in SCRIPTS:
		var script: Script = load(path)
		if script == null or !script.can_instantiate():
			print("DOES NOT COMPILE: ", path)
			failures += 1
	var with_stamps: bool = false
	var key_prefix: String = "TUT_"
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--stamps":
			with_stamps = true
		elif argument.begins_with("--key="):
			key_prefix = argument.get_slice("=", 1)

	var glossary: Script = load("res://Scripts/Glossary.gd")
	var locales: PackedStringArray = _load_csv_translations()
	var keys: PackedStringArray = _keys(key_prefix, with_stamps)
	var link := RegEx.create_from_string("\\[url=([a-z_]+)\\]([^\\[]*)\\[/url\\]")
	for locale: String in locales:
		TranslationServer.set_locale(locale)
		for key: String in keys:
			var is_stamp: bool = key.begins_with("STAMP_DESC")
			var extra: PackedStringArray = PackedStringArray() if is_stamp else glossary.TUTORIAL_TERMS
			var marked: String = glossary.mark_terms(TranslationServer.translate(key), extra)
			var found: PackedStringArray = []
			for hit: RegExMatch in link.search_all(marked):
				found.append("\"%s\" %s" % [hit.get_string(2), hit.get_string(1)])
			print("%s %s: %s" % [locale, key, ", ".join(found) if !found.is_empty() else "-"])
	quit(1 if failures > 0 else 0)

## Every column of the CSV as a Translation, in place of the imported ones.
func _load_csv_translations() -> PackedStringArray:
	var csv := FileAccess.open(CSV_PATH, FileAccess.READ)
	var header: PackedStringArray = csv.get_csv_line()
	var translations: Array[Translation] = []
	var locales: PackedStringArray = []
	for column: int in range(1, header.size()):
		var translation := Translation.new()
		translation.locale = header[column]
		translations.append(translation)
		locales.append(header[column])
	while !csv.eof_reached():
		var row: PackedStringArray = csv.get_csv_line()
		for column: int in range(1, mini(row.size(), header.size())):
			translations[column - 1].add_message(row[0], row[column])
	TranslationServer.clear()
	for translation: Translation in translations:
		TranslationServer.add_translation(translation)
	return locales

func _keys(prefix: String, with_stamps: bool) -> PackedStringArray:
	var keys: PackedStringArray = []
	var csv := FileAccess.open(CSV_PATH, FileAccess.READ)
	csv.get_csv_line()
	while !csv.eof_reached():
		var row: PackedStringArray = csv.get_csv_line()
		if row.is_empty() or row[0].is_empty():
			continue
		if row[0].begins_with(prefix) or (with_stamps and row[0].begins_with("STAMP_DESC")):
			keys.append(row[0])
	return keys
