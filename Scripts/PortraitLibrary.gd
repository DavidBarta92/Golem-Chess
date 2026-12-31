extends RefCounted
class_name PortraitLibrary

const PORTRAIT_ASSET_DIR: String = "res://Assets/Portraits"
const GENERATION_CONFIG_PATH: String = "res://Assets/Portraits/portrait_generation.json"

const PNG_LAYER_ORDER: Array[String] = [
	"hair",
	"facial_hair",
	"eyebrows",
	"pupils",
	"eyelash",
	"nose",
	"mouth",
	"head",
	"body",
	"neck",
]

## What every face has. A beard is the one layer to do without: a face with none
## in its parts is clean-shaven.
const REQUIRED_PNG_CATEGORIES: Array[String] = [
	"hair",
	"eyebrows",
	"pupils",
	"eyelash",
	"nose",
	"mouth",
	"head",
	"body",
	"neck",
]

const BEARD_CATEGORY: String = "facial_hair"

## Long hair hanging behind the neck. Only for the hairs that need it, under the
## same id: hair_back/M2 goes with hair/M2 and is never picked on its own.
const HAIR_BACK_CATEGORY: String = "hair_back"

## What a face is recognised by. A boss letter's number 1 of these is the
## boss's own, and these are what random people should not repeat.
const SIGNATURE_CATEGORIES: Array[String] = ["hair", "facial_hair", "body"]

const GENDER_MALE: String = "male"
const GENDER_FEMALE: String = "female"

## How many of the last people random_face looks back at.
const RECENT_FACES: int = 6

## The faces that must not move when letters or parts are added.
const DEFAULT_PLAYER_PARTS: Dictionary = {
	"hair": "B1", "facial_hair": "B2", "eyebrows": "B3", "pupils": "B1", "eyelash": "B1",
	"nose": "B2", "mouth": "B1", "head": "B1", "body": "B1", "neck": "B1",
}
const TUTORIAL_MENTOR_PARTS: Dictionary = {
	"hair": "B1", "facial_hair": "B2", "eyebrows": "B3", "pupils": "B1", "eyelash": "B1",
	"nose": "B1", "mouth": "B1", "head": "B1", "body": "B1", "neck": "B1",
}

const CATEGORY_ALIASES: Dictionary = {
	"hai": "hair",
	"brows": "eyebrows",
	"eyebrow": "eyebrows",
	"mustache": "facial_hair",
	"pupil": "pupils",
	"torso": "body",
}

static var texture_cache: Dictionary = {}
static var part_paths_cache: Dictionary = {}
static var part_ids_cache: Dictionary = {}
static var portrait_sets_cache: Dictionary = {}
static var _part_id_regex: RegEx = null

static func get_part_texture(category: String, part_id: String) -> Texture2D:
	var resolved_path: String = get_part_path(category, part_id)
	if resolved_path.is_empty():
		return null
	if texture_cache.has(resolved_path):
		return texture_cache[resolved_path]

	var texture: Texture2D = load(resolved_path) as Texture2D
	if texture != null:
		texture_cache[resolved_path] = texture
	return texture

static func get_part_path(category: String, part_id: String) -> String:
	var normalized_category: String = normalize_category(category)
	var part_paths: Dictionary = get_part_paths()
	if !part_paths.has(normalized_category):
		return ""

	var category_paths: Dictionary = part_paths[normalized_category]
	var resolved_id: String = str(part_id).strip_edges()
	if category_paths.has(resolved_id):
		return str(category_paths[resolved_id])

	var fallback_id: String = get_default_part_id(normalized_category)
	if category_paths.has(fallback_id):
		return str(category_paths[fallback_id])
	return ""

static func get_part_paths() -> Dictionary:
	if !part_paths_cache.is_empty():
		return part_paths_cache

	var paths: Dictionary = {}
	for category in PNG_LAYER_ORDER:
		paths[category] = collect_category_part_paths(category)
	paths[HAIR_BACK_CATEGORY] = collect_category_part_paths(HAIR_BACK_CATEGORY)

	part_paths_cache = paths
	return part_paths_cache

## The finished parts of a category: files named by a letter and a number, like
## B2.png. Anything else is left alone, above all the templates (B2_temp.png),
## which wait to be redrawn and renamed. ResourceLoader lists the folder the same
## way in an exported game, where only the imported copies are there.
static func collect_category_part_paths(category: String) -> Dictionary:
	var output: Dictionary = {}
	var category_dir_path: String = "%s/%s" % [PORTRAIT_ASSET_DIR, category]
	for file_name in ResourceLoader.list_directory(category_dir_path):
		if file_name.get_extension().to_lower() != "png":
			continue
		var part_id: String = file_name.get_basename()
		if !get_part_set_id(part_id).is_empty():
			output[part_id] = "%s/%s" % [category_dir_path, file_name]
	return output

static func has_part(category: String, part_id: String) -> bool:
	return get_part_paths()[category].has(part_id)

static func has_hair_back(hair_id: String) -> bool:
	return has_part(HAIR_BACK_CATEGORY, hair_id)

static func normalize_category(category: String) -> String:
	var normalized: String = str(category).strip_edges().to_lower()
	return str(CATEGORY_ALIASES.get(normalized, normalized))

static func get_default_part_id(category: String) -> String:
	var ids: Array[String] = get_part_ids_for_set(category, PortraitConfig.DEFAULT_PORTRAIT_SET_ID)
	if ids.is_empty():
		return ""
	return ids[0]

static func get_default_player_portrait() -> PortraitConfig:
	var config: PortraitConfig = create_portrait_from_face({"set": "B", "parts": DEFAULT_PLAYER_PARTS}, 17)
	config.portrait_id = "default_player"
	config.display_name = "Player"
	return config

static func get_default_portrait_for_player_id(player_id: int) -> PortraitConfig:
	if player_id == 0:
		return get_default_player_portrait()
	return create_ai_portrait(player_id, 1)

static func get_tutorial_portrait() -> PortraitConfig:
	var config: PortraitConfig = create_portrait_from_face({"set": "B", "parts": TUTORIAL_MENTOR_PARTS}, 42)
	config.portrait_id = "tutorial_mentor"
	config.display_name = "Mentor"
	return config

static func get_story_portrait(index: int) -> PortraitConfig:
	var safe_index: int = wrapi(index - 1, 0, 12) + 1
	var config: PortraitConfig = create_random_portrait(1000 + safe_index)
	config.portrait_id = "story_opponent_%02d" % safe_index
	config.display_name = "Opponent %02d" % safe_index
	return config

static func create_ai_portrait(player_id: int, difficulty_level: int) -> PortraitConfig:
	var seed: int = 3000 + player_id * 173 + difficulty_level * 31
	var config: PortraitConfig = create_random_portrait(seed)
	config.portrait_id = "ai_%d_%d" % [player_id, difficulty_level]
	config.display_name = "AI %s" % ("White" if player_id == 0 else "Black")
	return config

## The same seed and gender give the same face, as long as no letters or parts
## are added. A face to keep is kept by its parts (random_face).
static func create_random_portrait(seed: int = 0, gender: String = GENDER_MALE) -> PortraitConfig:
	var rng := RandomNumberGenerator.new()
	rng.seed = maxi(1, seed if seed != 0 else int(Time.get_unix_time_from_system()))
	return create_portrait_from_face(random_face(rng, gender), int(rng.seed))

## A face as random_face gives it. The seed only drives how it moves.
static func create_portrait_from_face(face: Dictionary, seed: int) -> PortraitConfig:
	var config: PortraitConfig = create_base_portrait_config(seed)
	config.portrait_id = "generated_%d" % config.seed
	config.portrait_set_id = normalize_set_id(str(face.get("set", "")))
	var parts = face.get("parts", {})
	config.png_part_ids = normalize_png_part_ids(config.portrait_set_id, parts if parts is Dictionary else {})
	apply_legacy_part_aliases(config)
	return config

## A letter of the gender, then a part of each kind within it: {"set": "A",
## "parts": {"hair": "A2", ...}}. `recent` holds the faces given out last, the
## newest at the end: the hair, beard and clothes seen lately come up less.
static func random_face(rng: RandomNumberGenerator, gender: String, recent: Array = []) -> Dictionary:
	var set_ids: Array[String] = get_drawable_sets(gender)
	if set_ids.is_empty():
		set_ids = get_drawable_sets()
	if set_ids.is_empty():
		var fallback_set: String = normalize_set_id("")
		return {"set": fallback_set, "parts": get_default_png_parts_for_set(fallback_set)}

	var set_weights: Array[float] = []
	for set_id in set_ids:
		set_weights.append(_get_fresh_set_weight(set_id, recent))
	var picked_set: String = set_ids[_pick_weighted_index(rng, set_weights)]

	var parts: Dictionary = {}
	for category in PNG_LAYER_ORDER:
		var ids: Array[String] = get_drawable_part_ids(category, picked_set)
		if ids.is_empty():
			continue
		var weights: Array[float] = []
		for part_id in ids:
			weights.append(_freshness(category, part_id, recent) if category in SIGNATURE_CATEGORIES else 1.0)
		parts[category] = ids[_pick_weighted_index(rng, weights)]
	# Shaved last: a face kept only by its seed stays the same but for the beard.
	if parts.has(BEARD_CATEGORY) and rng.randf() >= _get_beard_share(picked_set):
		parts.erase(BEARD_CATEGORY)
	return {"set": picked_set, "parts": parts}

## Man or woman, by the weights of the letters that are ready: with few women
## drawn yet, few come up, rather than the same few faces over and over.
static func pick_gender(rng: RandomNumberGenerator, recent: Array = []) -> String:
	var weights: Array[float] = [0.0, 0.0]
	for set_id in get_drawable_sets():
		weights[1 if get_set_gender(set_id) == GENDER_FEMALE else 0] += _get_fresh_set_weight(set_id, recent)
	return GENDER_FEMALE if _pick_weighted_index(rng, weights) == 1 else GENDER_MALE

## A letter's weight, less when its every hair was seen lately: it should wait.
static func _get_fresh_set_weight(set_id: String, recent: Array) -> float:
	var freshest_hair: float = 0.0
	for hair_id in get_drawable_part_ids("hair", set_id):
		freshest_hair = maxf(freshest_hair, _freshness("hair", hair_id, recent))
	return _get_set_weight(set_id) * freshest_hair

## 1 for a part not seen lately, near 0 for one just seen.
static func _freshness(category: String, part_id: String, recent: Array) -> float:
	for age in range(1, mini(recent.size(), RECENT_FACES) + 1):
		var parts: Dictionary = recent[recent.size() - age].get("parts", {})
		if str(parts.get(category, "")) == part_id:
			return pow(float(age) / float(RECENT_FACES + 1), 2.0)
	return 1.0

static func _pick_weighted_index(rng: RandomNumberGenerator, weights: Array[float]) -> int:
	var total: float = 0.0
	for weight in weights:
		total += weight
	var roll: float = rng.randf() * total
	for index in range(weights.size()):
		roll -= weights[index]
		if roll < 0.0:
			return index
	return weights.size() - 1

static func create_base_portrait_config(seed: int) -> PortraitConfig:
	var config := PortraitConfig.new()
	config.seed = maxi(1, seed)
	config.use_asset_colors = true
	config.portrait_set_id = PortraitConfig.DEFAULT_PORTRAIT_SET_ID
	config.canvas_size = Vector2(249.0, 316.0)
	config.head_origin = Vector2.ZERO
	config.head_pivot = Vector2(124.5, 170.0)
	config.torso_layer_offset = Vector2.ZERO
	config.layer_offsets = get_zero_layer_offsets()
	config.look_down_pupil_offset = Vector2(0.0, 4.0)
	config.look_down_eyelid_drop_pixels = 4.0
	config.look_down_head_offset = Vector2(0.0, 2.2)
	config.look_down_head_scale = Vector2(1.012, 0.985)
	config.look_down_layer_offsets = {
		"hair": Vector2(0.0, -0.8),
		"facial_hair": Vector2(0.0, 1.0),
		"eyebrows": Vector2(0.0, 2.0),
		"eyelash": Vector2(0.0, 2.8),
		"pupils": Vector2(0.0, 1.8),
		"nose": Vector2(0.0, 1.3),
		"mouth": Vector2(0.0, 0.8),
	}
	config.png_part_ids = get_default_png_parts_for_set(config.portrait_set_id)
	apply_legacy_part_aliases(config)
	config.expression = "neutral"
	config.blink_style = "move_eyes"
	config.torso_breath_enabled = true
	config.occasional_head_motion_enabled = true
	return config

static func get_zero_layer_offsets() -> Dictionary:
	var output: Dictionary = {}
	for category in PNG_LAYER_ORDER:
		output[category] = Vector2.ZERO
	return output

## The letters of portrait_generation.json: letter -> its gender, weight and
## whether a boss has it.
static func get_portrait_sets() -> Dictionary:
	if !portrait_sets_cache.is_empty():
		return portrait_sets_cache
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(GENERATION_CONFIG_PATH))
	var raw_sets = (parsed as Dictionary).get("portrait_sets", {}) if parsed is Dictionary else {}
	if raw_sets is Dictionary:
		for raw_id in raw_sets:
			if raw_sets[raw_id] is Dictionary:
				portrait_sets_cache[str(raw_id).strip_edges().to_upper()] = raw_sets[raw_id]
	if portrait_sets_cache.is_empty():
		push_warning("PortraitLibrary: no portrait sets in %s." % GENERATION_CONFIG_PATH)
		portrait_sets_cache[PortraitConfig.DEFAULT_PORTRAIT_SET_ID] = {}
	return portrait_sets_cache

static func get_set_gender(set_id: String) -> String:
	return str(get_portrait_sets().get(set_id, {}).get("gender", GENDER_MALE))

static func _get_set_weight(set_id: String) -> float:
	return maxf(0.0, float(get_portrait_sets().get(set_id, {}).get("weight", 1.0)))

## How many of the letter's people have a beard or a moustache, once it has any
## to give.
static func _get_beard_share(set_id: String) -> float:
	return float(get_portrait_sets().get(set_id, {}).get("beard", 0.5))

## The letters a random person can be drawn from now: those with something to
## pick in every category but the beards. A boss letter with only the boss's
## parts is not one.
static func get_drawable_sets(gender: String = "") -> Array[String]:
	var set_ids: Array[String] = []
	for set_id in get_portrait_sets():
		if !gender.is_empty() and get_set_gender(set_id) != gender:
			continue
		if _get_set_weight(set_id) <= 0.0:
			continue
		if REQUIRED_PNG_CATEGORIES.all(func(category: String) -> bool: return !get_drawable_part_ids(category, set_id).is_empty()):
			set_ids.append(set_id)
	set_ids.sort()
	return set_ids

## The parts of a letter a random person can get: all but the boss's hair, beard
## and clothes.
static func get_drawable_part_ids(category: String, set_id: String) -> Array[String]:
	var ids: Array[String] = get_part_ids_for_set(category, set_id)
	var is_boss_set: bool = bool(get_portrait_sets().get(set_id, {}).get("boss", false))
	if is_boss_set and category in SIGNATURE_CATEGORIES:
		ids.erase("%s1" % set_id)
	return ids

## The letters with a file in every category they need.
static func get_available_complete_sets() -> Array[String]:
	var available_sets: Array[String] = []
	for set_id in _get_part_ids_by_set("head"):
		if REQUIRED_PNG_CATEGORIES.all(func(category: String) -> bool: return !get_part_ids_for_set(category, set_id).is_empty()):
			available_sets.append(set_id)
	available_sets.sort()
	return available_sets

static func get_default_png_parts_for_set(set_id: String) -> Dictionary:
	var parts: Dictionary = {}
	for category in PNG_LAYER_ORDER:
		var ids: Array[String] = get_part_ids_for_set(category, set_id)
		if !ids.is_empty():
			parts[category] = ids[0]
	return parts

## A copy, so the caller may change it.
static func get_part_ids_for_set(category: String, set_id: String) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(_get_part_ids_by_set(normalize_category(category)).get(str(set_id).strip_edges().to_upper(), []))
	return ids

## A category's ids by letter, sorted: {"A": ["A1", "A2"], ...}. Kept, as a single
## random face asks for it hundreds of times.
static func _get_part_ids_by_set(category: String) -> Dictionary:
	if !part_ids_cache.has(category):
		var ids_by_set: Dictionary = {}
		for part_id in get_part_paths().get(category, {}):
			var set_id: String = get_part_set_id(part_id)
			if !ids_by_set.has(set_id):
				ids_by_set[set_id] = []
			ids_by_set[set_id].append(part_id)
		for ids in ids_by_set.values():
			ids.sort()
		part_ids_cache[category] = ids_by_set
	return part_ids_cache[category]

## The letter of a part's id ("B" of "B2"), or "" for a name that is not one.
static func get_part_set_id(part_id: String) -> String:
	if _part_id_regex == null:
		_part_id_regex = RegEx.create_from_string("^([A-Za-z]+)[0-9]+$")
	var match_result := _part_id_regex.search(part_id)
	return match_result.get_string(1).to_upper() if match_result != null else ""

static func config_from_data_or_default(data, player_id: int = 0) -> PortraitConfig:
	var config: PortraitConfig
	if data is PortraitConfig:
		config = (data as PortraitConfig).duplicate_config()
	elif data is Dictionary and !(data as Dictionary).is_empty():
		config = PortraitConfig.from_dict(data)
	else:
		config = get_default_portrait_for_player_id(player_id)
	apply_base_portrait_rig(config)
	return config

static func apply_base_portrait_rig(config: PortraitConfig) -> void:
	if config == null:
		return

	var base: PortraitConfig = create_base_portrait_config(config.seed)
	config.use_asset_colors = true
	config.canvas_size = base.canvas_size
	config.head_origin = base.head_origin
	config.head_pivot = base.head_pivot
	config.torso_layer_offset = base.torso_layer_offset
	config.layer_offsets = base.layer_offsets.duplicate(true)
	config.look_down_pupil_offset = base.look_down_pupil_offset
	config.look_down_eyelid_drop_pixels = base.look_down_eyelid_drop_pixels
	config.look_down_head_offset = base.look_down_head_offset
	config.look_down_head_scale = base.look_down_head_scale
	config.look_down_layer_offsets = base.look_down_layer_offsets.duplicate(true)
	config.portrait_set_id = normalize_set_id(config.portrait_set_id)
	if config.png_part_ids.is_empty():
		config.png_part_ids = get_default_png_parts_for_set(config.portrait_set_id)
	config.png_part_ids = normalize_png_part_ids(config.portrait_set_id, config.png_part_ids)
	apply_legacy_part_aliases(config)
	config.expression = "neutral"
	config.blink_style = "move_eyes"
	config.torso_breath_enabled = true
	config.occasional_head_motion_enabled = true

## Any complete set is valid on an existing portrait. Unknown or incomplete ones
## (a letter still in templates) fall back to the default set.
static func normalize_set_id(set_id: String) -> String:
	var normalized: String = str(set_id).strip_edges().to_upper()
	return normalized if get_available_complete_sets().has(normalized) else PortraitConfig.DEFAULT_PORTRAIT_SET_ID

static func normalize_png_part_ids(set_id: String, raw_parts: Dictionary) -> Dictionary:
	var normalized_parts: Dictionary = {}
	for category in PNG_LAYER_ORDER:
		var part_id: String = str(raw_parts.get(category, "")).strip_edges()
		if part_id.is_empty() and raw_parts.has("pupil") and category == "pupils":
			part_id = str(raw_parts["pupil"]).strip_edges()
		if get_part_set_id(part_id) == set_id and has_part(category, part_id):
			normalized_parts[category] = part_id
			continue
		if category == BEARD_CATEGORY:
			continue

		var ids: Array[String] = get_part_ids_for_set(category, set_id)
		if !ids.is_empty():
			normalized_parts[category] = ids[0]
	return normalized_parts

static func apply_legacy_part_aliases(config: PortraitConfig) -> void:
	config.hair_id = str(config.png_part_ids.get("hair", ""))
	config.mustache_id = str(config.png_part_ids.get("facial_hair", ""))
	config.brows_id = str(config.png_part_ids.get("eyebrows", ""))
	config.pupils_id = str(config.png_part_ids.get("pupils", ""))
	config.eyes_id = ""
	config.closed_eyes_id = ""
	config.nose_id = str(config.png_part_ids.get("nose", ""))
	config.mouth_id = str(config.png_part_ids.get("mouth", ""))
	config.head_id = str(config.png_part_ids.get("head", ""))
	config.torso_id = str(config.png_part_ids.get("body", ""))

static func get_render_order_z_index(category: String) -> int:
	var normalized_category: String = normalize_category(category)
	var index: int = PNG_LAYER_ORDER.find(normalized_category)
	if index < 0:
		return 0
	return PNG_LAYER_ORDER.size() - index
