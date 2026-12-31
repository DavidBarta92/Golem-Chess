extends RefCounted
class_name RandomOpponentFactory

## Builds a throwaway opponent for the story's filler matches: a random name
## from the pools in Data/random_opponent_names.json, a generated face, and a
## random single-set deck from the Decks/ database.
##
## Everything comes back in the same shape GameConfig.set_ai_opponent_override
## takes, so a random opponent and a boss go into the match the same way.

const NAMES_PATH: String = "res://Data/random_opponent_names.json"
const FALLBACK_SURNAMES: Array[String] = ["Kovács", "Nagy", "Szabó"]
const FALLBACK_GIVEN_NAMES: Dictionary = {
	PortraitLibrary.GENDER_FEMALE: ["Anna", "Réka"],
	PortraitLibrary.GENDER_MALE: ["Péter"],
}

static var _surnames: Array[String] = []
# Gender -> its given names.
static var _given_names: Dictionary = {}
static var _names_loaded: bool = false
# The faces made last, the newest at the end, so they do not come right back.
static var _recent_faces: Array = []

## `seed` makes the whole opponent reproducible (name, face and deck together);
## pass 0 for a fresh one every call.
static func create(difficulty_level: int, seed: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed != 0:
		rng.seed = seed
	else:
		rng.randomize()

	var person: Dictionary = create_person(rng, seed == 0)
	var opponent_name: String = format_name(str(person["surname"]), str(person["given_name"]))

	var portrait: PortraitConfig = create_person_portrait(person)
	portrait.display_name = opponent_name

	var deck: DeckDefinition = DeckDefinitionLibrary.pick_random_deck(rng)
	var deck_stamp_names: Array[String] = deck.get_stamp_names() if deck != null else DeckManager.create_starting_deck()

	return {
		"name": opponent_name,
		"portrait_data": portrait.to_dict(),
		"deck_id": deck.deck_id if deck != null else "",
		"deck_stamp_names": deck_stamp_names,
		"difficulty_level": GameConfig.clamp_ai_difficulty_level(difficulty_level),
	}

## Somebody the game makes up - a filler opponent, a Bourse buyer or seller: a
## man or a woman first, then a name and a face to match. The face is kept by its
## parts, so it stays when new parts are drawn (create_person_portrait).
## Keep the parts of the name rather than the joined one, so it follows the
## language. With `avoid_recent` off only `rng` decides.
static func create_person(rng: RandomNumberGenerator, avoid_recent: bool = true) -> Dictionary:
	_ensure_names_loaded()
	var recent: Array = _recent_faces if avoid_recent else []
	var gender: String = PortraitLibrary.pick_gender(rng, recent)
	var face: Dictionary = PortraitLibrary.random_face(rng, gender, recent)
	if avoid_recent:
		_recent_faces.append(face)
		if _recent_faces.size() > PortraitLibrary.RECENT_FACES:
			_recent_faces.pop_front()
	return {
		"surname": _pick(rng, _surnames),
		"given_name": _pick(rng, _given_names[gender]),
		"gender": gender,
		"portrait": face,
		"portrait_seed": int(rng.randi()),
	}

## The face of someone create_person made. A person saved before people had a
## gender has only a seed; the given name tells the gender then.
static func create_person_portrait(person: Dictionary) -> PortraitConfig:
	var seed: int = int(person.get("portrait_seed", 1))
	var face = person.get("portrait", null)
	if face is Dictionary:
		return PortraitLibrary.create_portrait_from_face(face, seed)
	_ensure_names_loaded()
	var is_woman: bool = str(person.get("given_name", "")) in _given_names[PortraitLibrary.GENDER_FEMALE]
	return PortraitLibrary.create_random_portrait(seed, PortraitLibrary.GENDER_FEMALE if is_woman else PortraitLibrary.GENDER_MALE)

## In the order of the game's language: Hungarian puts the surname first
## ("KovĂˇcs Anna"), the others the given name ("Anna KovĂˇcs").
static func format_name(surname: String, given_name: String) -> String:
	if TranslationServer.get_locale().begins_with("hu"):
		return ("%s %s" % [surname, given_name]).strip_edges()
	return ("%s %s" % [given_name, surname]).strip_edges()

static func _ensure_names_loaded() -> void:

	if _names_loaded:
		return
	_names_loaded = true
	_surnames.assign(FALLBACK_SURNAMES)
	for gender in FALLBACK_GIVEN_NAMES:
		_given_names[gender] = _string_list(FALLBACK_GIVEN_NAMES[gender])

	if !FileAccess.file_exists(NAMES_PATH):
		push_warning("RandomOpponentFactory: %s is missing; using fallback names." % NAMES_PATH)
		return
	var file := FileAccess.open(NAMES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file = null
	if !(parsed is Dictionary):
		return

	var surnames: Array[String] = _string_list(parsed.get("surnames", []))
	if !surnames.is_empty():
		_surnames = surnames
	var given_names = parsed.get("given_names", {})
	if given_names is Dictionary:
		for gender in _given_names:
			var names: Array[String] = _string_list(given_names.get(gender, []))
			if !names.is_empty():
				_given_names[gender] = names

static func _string_list(raw_value) -> Array[String]:
	var output: Array[String] = []
	if !(raw_value is Array):
		return output
	for value in raw_value:
		var text: String = str(value).strip_edges()
		if !text.is_empty():
			output.append(text)
	return output

static func _pick(rng: RandomNumberGenerator, options: Array[String]) -> String:
	if options.is_empty():
		return ""
	return options[rng.randi_range(0, options.size() - 1)]
