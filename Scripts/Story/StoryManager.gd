extends Node

## Drives the story: decides what the player plays next, launches the scene
## that plays it, and records the result.
##
## The story is a flat, ordered run of nodes (comic pages, the tutorial, boss
## matches, warm-up matches, reward scenes). "Where the player is" is never
## stored as a number - it is derived every time as the first node whose id is
## not in the completed set, which is what makes inserting or reordering
## chapters safe for existing saves.

const STORY_DEFINITION_PATH: String = "res://Story/story_definition.tres"
const GAME_SCENE_PATH: String = "res://Scenes/main.tscn"
const COMIC_SCENE_PATH: String = "res://Scenes/Comic/StoryComicScene.tscn"
const HUB_SCENE_PATH: String = "res://Scenes/MainMenu.tscn"
## The custom feature of the Demo export presets.
const DEMO_FEATURE: String = "demo"

## What a run of comic pages does when its last panel has been revealed.
enum ComicEnd { COMPLETE_NODE, RETURN_TO_HUB, RESTART_NODE }

signal story_node_started(node_id: String)
signal story_node_finished(node_id: String)

var story_definition: StoryDefinition
var _flat_nodes: Array[StoryNode] = []
var _debug_completed_override_ids: Dictionary = {}
var _pending_comic_request: Dictionary = {}
var _pending_boss_line: Dictionary = {}
var _active_match_node_id: String = ""
## Index in _flat_nodes of this version's first locked node; -1 for none.
var _lock_index: int = -1

func _ready() -> void:
	reload_definition()

## Re-reads Story/story_definition.tres. Call this after editing the
## resource while the game is already running (e.g. from a debug menu).
func reload_definition() -> void:
	var loaded = load(STORY_DEFINITION_PATH)
	story_definition = loaded if loaded is StoryDefinition else StoryDefinition.new()
	_rebuild_flat_nodes()

## The node the player plays next, or null when there is none: the story is
## over, or it has reached this version's lock (StoryDefinition.
## locked_from_node_id). Every caller treats the lock as the end of the story
## for now, until the unlock code lifts it.
func get_current_node() -> StoryNode:
	var index: int = _get_next_index()
	if index < 0 or _is_locked_at(index):
		return null
	return _flat_nodes[index]

## Where the player is, the lock aside: the first node not completed - leaving
## out a story quest the player has already passed (a node after it is
## completed): a save from before the quest was added must not be sent back
## to it. -1 once everything is done.
func _get_next_index() -> int:
	for index in range(_flat_nodes.size()):
		var node: StoryNode = _flat_nodes[index]
		if is_node_completed(node.id):
			continue
		if node is QuestStoryNode and _is_passed(index):
			continue
		return index
	return -1

## Whether the story waits at this version's lock right now: the player has
## played up to it, and the unlock code has not been typed on this save. In a
## demo (Docs/DemoBuild/DEMO_BUILD.md) the lock is where its story ends.
func is_story_locked() -> bool:
	var index: int = _get_next_index()
	if index < 0:
		return OS.has_feature(DEMO_FEATURE)
	return _is_locked_at(index)

## The unlock code the main menu listens for, in lower case; empty when the
## lock cannot be lifted.
func get_unlock_code() -> String:
	return story_definition.unlock_code.strip_edges().to_lower()

## The unlock code was typed: this save plays past the lock, in this version
## and every later one.
func lift_story_lock() -> void:
	StoryProgressStore.set_story_lock_lifted(true)

func _is_locked_at(index: int) -> bool:
	return _lock_index >= 0 and index >= _lock_index and !StoryProgressStore.is_story_lock_lifted()

func _is_passed(index: int) -> bool:
	for later in range(index + 1, _flat_nodes.size()):
		if is_node_completed(_flat_nodes[later].id):
			return true
	return false

func get_node_by_id(node_id: String) -> StoryNode:
	var wanted_id: String = node_id.strip_edges()
	for node in _flat_nodes:
		if node.id == wanted_id:
			return node
	return null

func is_node_completed(node_id: String) -> bool:
	if _debug_completed_override_ids.has(node_id):
		return true
	return StoryProgressStore.is_node_completed(node_id)

## Marks the current node done and saves, without deciding where to go next.
## Prefer finish_current_node() from scenes; this is the lower-level primitive.
func complete_current_node() -> void:
	var node: StoryNode = get_current_node()
	if node == null:
		return
	_complete_node(node)

func _complete_node(node: StoryNode) -> void:
	_apply_node_unlocks(node)
	StoryProgressStore.mark_node_completed(node.id)

## The single call a scene makes when its story content is done. Marks the
## node complete, then either chains straight into the next node or leaves
## the story (to the hub, or to the node's own completion scene) - the scene
## itself never needs to know what comes next or where it lives.
func finish_current_node() -> void:
	var finished_node: StoryNode = get_current_node()
	if finished_node == null:
		return_to_hub()
		return

	var finished_node_id: String = finished_node.id
	clear_active_match()
	complete_current_node()
	story_node_finished.emit(finished_node_id)

	# A chain stops at the lock: the next node is not there to start.
	if finished_node.auto_continue_after_completion and has_pending_node():
		start_current_node()
	elif !finished_node.completion_scene_path.is_empty():
		SceneTransition.change_scene(_resolve_scene_path(finished_node.completion_scene_path))
	else:
		return_to_hub()

## For the Play window's story button: if a story node is waiting and
## unlocked, starts it and returns true. Otherwise returns false so the
## caller can fall back to its normal (non-story) flow.
func continue_story_if_ready() -> bool:
	if !can_continue_story():
		return false
	start_current_node()
	return true

## Whether the story has something Play can start: not once it is all done,
## nor at this version's lock, nor while it waits for a story quest to be
## claimed.
func can_continue_story() -> bool:
	return get_current_node() != null and is_current_node_unlocked()

## For the Play window's random opponent button: a match of its own, outside
## the story, against a generated opponent at the level of the last boss
## beaten. It runs alongside the story rather than through it - the story's
## own button only ever brings up the next authored beat.
func start_random_opponent_match() -> void:
	clear_active_match()
	_set_up_generated_opponent(_get_last_defeated_boss_level(null))
	SceneTransition.change_scene(GAME_SCENE_PATH)

func has_pending_node() -> bool:
	return get_current_node() != null

## For the hub's boot check: true when the current node must be played
## before the hub itself is shown (see StoryNode.blocks_hub_until_completed).
## Never for a story quest, which is done from the hub.
func should_block_hub() -> bool:
	var node: StoryNode = get_current_node()
	return node != null and node.blocks_hub_until_completed and !(node is QuestStoryNode)

## Whether Play may start the current node. A story quest is not started: the
## story waits until its quest is claimed (complete_quest_node), and Play
## starts an ordinary match meanwhile.
func is_current_node_unlocked() -> bool:
	return !(get_current_node() is QuestStoryNode)

## A story quest was claimed (QuestDirector): its node is done. The player is
## on the hub screens, so nothing changes scene unless the node chains into
## the next one.
##
## The lock aside: a quest posted before the lock was put in front of it
## still completes its node when claimed, or it would come again, reward and
## all, once the lock moves past it.
func complete_quest_node(node_id: String) -> void:
	var index: int = _get_next_index()
	if index < 0 or _flat_nodes[index].id != node_id:
		return
	var node: StoryNode = _flat_nodes[index]
	_complete_node(node)
	story_node_finished.emit(node_id)
	if node.auto_continue_after_completion and has_pending_node():
		start_current_node()

func return_to_hub() -> void:
	clear_active_match()
	SceneTransition.change_scene(HUB_SCENE_PATH)

## Restarts the current node from scratch - a retried boss fight.
func restart_current_node() -> void:
	clear_active_match()
	start_current_node()

## Loads/configures whatever scene the current node needs.
func start_current_node() -> void:
	var node: StoryNode = get_current_node()
	if node == null:
		return

	story_node_started.emit(node.id)

	if node is BossGameStoryNode:
		_start_boss_node(node)
	elif node is TutorialStoryNode:
		_start_tutorial_node(node)
	elif node is ComicStoryNode:
		_start_comic_node(node)
	elif node is RewardStoryNode:
		_start_reward_node(node)
	elif node is SceneStoryNode:
		_start_scene_node(node)
	elif node is QuestStoryNode:
		_start_quest_node()
	else:
		push_error("StoryManager: unknown story node type for id '%s'." % node.id)

# --- Matches ----------------------------------------------------------------

## True while a story match (boss or warm-up) is the thing currently being
## played, which is what tells the shared match-end code to report back here
## instead of running its normal post-match flow.
func is_story_match_active() -> bool:
	return !_active_match_node_id.is_empty()

func get_active_match_node() -> StoryNode:
	if _active_match_node_id.is_empty():
		return null
	return get_node_by_id(_active_match_node_id)

func get_active_boss_node() -> BossGameStoryNode:
	return get_active_match_node() as BossGameStoryNode

## The boss being fought, or null - including during a warm-up match, which
## has no authored opponent and therefore no dialogue.
func get_active_boss() -> BossDefinition:
	var boss_node: BossGameStoryNode = get_active_boss_node()
	return boss_node.boss if boss_node != null else null

## Whether the match being played keeps time. Only a story boss can turn the
## clock off; any other match - including one with no story behind it, since
## the hub clears the active match - has it.
func should_show_match_clock() -> bool:
	var boss: BossDefinition = get_active_boss()
	return boss == null or boss.show_clock

## Whether the match's own menu may take the player out of the match being
## played. Only a story boss can forbid it; anything else - a warm-up, a match
## with no story behind it, multiplayer - can always be left.
func can_leave_active_match() -> bool:
	var boss: BossDefinition = get_active_boss()
	return boss == null or boss.can_leave_match

## Whether the match being played can be started over from its menu: only a
## boss fight, which is set up from its story node and so can be set up again.
func can_restart_active_match() -> bool:
	return get_active_boss() != null

## Starts the boss fight being played over from the beginning, set up from its
## node exactly as it was the first time.
func restart_active_match() -> void:
	var boss_node: BossGameStoryNode = get_active_boss_node()
	if boss_node == null:
		return
	clear_active_match()
	story_node_started.emit(boss_node.id)
	_start_boss_node(boss_node)

func clear_active_match() -> void:
	_active_match_node_id = ""
	GameConfig.clear_ai_opponent_override()
	GameConfig.clear_player_deck_override()
	# A boss fight that ends with a result has already been rated by then
	# (GameResultController); one still pending here was started over, left,
	# or cut short by the game closing, and is rated as a loss.
	PlayerProgressStore.resolve_abandoned_rated_match()

## Called by the match when a story fight ends. Returns false when this was
## not a story match at all.
##
## Boss: winning completes the node; losing plays the defeat comic and
## retries (COMIC_THEN_RETRY). A PROMPT_RETRY boss is not reported on a loss:
## the match's result screen asks "play again right away?" itself
## (should_prompt_retry_after_loss) and answers with retry_lost_match or
## leave_lost_match.
## Warm-up: win or lose, the attempt counts; the node completes once enough
## matches have been started, and either way the player goes back to the hub.
func report_story_match_result(player_won: bool) -> bool:
	if !is_story_match_active():
		return false

	var match_node: StoryNode = get_active_match_node()
	clear_active_match()

	var boss_node: BossGameStoryNode = match_node as BossGameStoryNode
	if player_won:
		finish_current_node()
		return true

	if boss_node != null and boss_node.defeat_behavior == BossGameStoryNode.DefeatBehavior.COMIC_THEN_RETRY:
		if boss_node.defeat_page_paths.is_empty():
			restart_current_node()
		else:
			play_comic_pages(boss_node.defeat_page_paths, ComicEnd.RESTART_NODE)
		return true

	# Only reached when nobody asked the question: the node stays pending and
	# the Play window's story button brings the fight back.
	return_to_hub()
	return true

## Whether losing the story match being played asks "play again right away?":
## the boss node's PROMPT_RETRY. The question is put under the result on the
## finished board (GameResultController), not on a screen of its own.
func should_prompt_retry_after_loss() -> bool:
	var boss_node: BossGameStoryNode = get_active_boss_node()
	return boss_node != null and boss_node.defeat_behavior == BossGameStoryNode.DefeatBehavior.PROMPT_RETRY

## "Yes, again": the same fight starts over.
func retry_lost_match() -> void:
	restart_current_node()

## "Not now": back to the hub, the node still pending, so the Play window's
## story button brings the fight back later.
func leave_lost_match() -> void:
	return_to_hub()

func _start_boss_node(node: BossGameStoryNode) -> void:
	if node.boss == null:
		push_error("BossGameStoryNode '%s' has no BossDefinition assigned." % node.id)
		return_to_hub()
		return

	_configure_singleplayer_match(node.boss.ai_difficulty_level)
	if !node.force_player_deck_id.strip_edges().is_empty():
		GameConfig.set_selected_deck_id(node.force_player_deck_id)
	if node.lent_player_deck != null:
		GameConfig.set_player_deck_override(node.lent_player_deck.get_deck_stamp_names())
	else:
		GameConfig.clear_player_deck_override()

	# The boss brings their own name, face and stamps. Going through the
	# override rather than set_selected_ai_deck_id() matters: that path resolves
	# against the *player's* saved decks and their collection, so an authored
	# boss deck would silently fall back to whatever the player owns.
	GameConfig.set_ai_opponent_override(
		node.boss.get_localized_display_name(),
		node.boss.get_portrait_data(_get_boss_ordinal(node)),
		node.boss.get_deck_stamp_names()
	)
	GameConfig.set_match_room(int(node.boss.room_variant), node.boss.show_opponent_codex)

	_active_match_node_id = node.id
	_pending_boss_line = {}
	StoryProgressStore.register_node_attempt(node.id)
	PlayerProgressStore.begin_rated_match(node.boss.boss_id, float(node.boss.rating))
	SceneTransition.change_scene(GAME_SCENE_PATH)

## A generated opponent (RandomOpponentFactory) as the AI, in the default room.
func _set_up_generated_opponent(difficulty: int) -> void:
	var opponent: Dictionary = RandomOpponentFactory.create(difficulty)
	_configure_singleplayer_match(int(opponent.get("difficulty_level", difficulty)))
	GameConfig.clear_match_room()
	GameConfig.set_ai_opponent_override(
		str(opponent.get("name", "")),
		opponent.get("portrait_data", {}),
		opponent.get("deck_stamp_names", [])
	)

func _configure_singleplayer_match(ai_difficulty_level: int) -> void:
	GameConfig.stop_ai_vs_ai_batch()
	GameConfig.ai_mirrors_player_deck = false
	GameConfig.is_singleplayer = true
	GameConfig.is_hosting = true
	GameConfig.server_ip = ""
	GameConfig.set_singleplayer_controllers(GameConfig.CONTROLLER_HUMAN, GameConfig.CONTROLLER_AI)
	GameConfig.set_player_ai_difficulty_level(1, ai_difficulty_level)

## Difficulty a warm-up match inherits: the level of the nearest boss beaten
## before this node in story order (with no node, the last boss beaten at
## all). Falls back to the easiest level when no boss has been beaten yet.
func _get_last_defeated_boss_level(before_node: StoryNode) -> int:
	var level: int = GameConfig.MIN_AI_DIFFICULTY_LEVEL
	for candidate in _flat_nodes:
		if candidate == before_node:
			break
		if candidate is BossGameStoryNode and candidate.boss != null and is_node_completed(candidate.id):
			level = candidate.boss.ai_difficulty_level
	return level

## 1-based position of this boss among all boss nodes; only used to pick a
## deterministic fallback portrait for a boss that has none authored yet.
func _get_boss_ordinal(node: BossGameStoryNode) -> int:
	var ordinal: int = 0
	for candidate in _flat_nodes:
		if candidate is BossGameStoryNode:
			ordinal += 1
			if candidate == node:
				return ordinal
	return 1

## The boss's parting line, handed from the match to whatever scene comes
## next. Set when the player wins, since the reward scene is where the boss
## gets the last word; on a loss the line is spoken over the board instead.
func set_pending_boss_line(speaker_name: String, text: String, portrait_data: Dictionary, music_cue: MusicCue = null) -> void:
	if text.strip_edges().is_empty():
		_pending_boss_line = {}
		return
	_pending_boss_line = {
		"speaker_name": speaker_name,
		"text": text,
		"portrait_data": portrait_data.duplicate(true),
		"music_cue": music_cue,
	}

## Read once by the reward scene; empty when the boss had nothing to say.
func consume_pending_boss_line() -> Dictionary:
	var line: Dictionary = _pending_boss_line
	_pending_boss_line = {}
	return line

# --- Other node types -------------------------------------------------------

func _start_tutorial_node(node: TutorialStoryNode) -> void:
	if node.tutorial_scene_path.is_empty():
		push_error("TutorialStoryNode '%s' has no tutorial_scene_path assigned." % node.id)
		return_to_hub()
		return
	SceneTransition.change_scene(_resolve_scene_path(node.tutorial_scene_path))

func _start_comic_node(node: ComicStoryNode) -> void:
	if node.page_paths.is_empty():
		# Not authored yet: treat it as done so the story stays playable.
		finish_current_node()
		return
	play_comic_pages(node.page_paths, ComicEnd.COMPLETE_NODE)

func _start_scene_node(node: SceneStoryNode) -> void:
	if node.scene_path.is_empty():
		push_error("SceneStoryNode '%s' has no scene_path assigned." % node.id)
		finish_current_node()
		return
	SceneTransition.change_scene(_resolve_scene_path(node.scene_path))

## Reached by chaining from the node before it: the quest goes up in the top
## bar, and the player goes to the hub to do it.
func _start_quest_node() -> void:
	QuestStore.director.refresh()
	return_to_hub()

func _start_reward_node(node: RewardStoryNode) -> void:
	if node.reward_scene_path.is_empty():
		push_error("RewardStoryNode '%s' has no reward_scene_path assigned." % node.id)
		finish_current_node()
		return
	SceneTransition.change_scene(_resolve_scene_path(node.reward_scene_path))

## A story node's scene path as res://. The inspector stores @export_file
## picks as uid://, while the scene-change code compares res:// paths.
func _resolve_scene_path(path: String) -> String:
	return ResourceUID.ensure_path(path)

# --- Comic playback ---------------------------------------------------------

## Queues a run of comic pages and opens the player scene. `on_end` says what
## happens after the last panel: pages that *are* the current node complete
## it; a defeat comic restarts the fight; anything else just returns to the
## hub with progress untouched.
func play_comic_pages(page_paths: Array[String], on_end: ComicEnd) -> void:
	var resolved_paths: Array[String] = []
	for page_path in page_paths:
		if !page_path.is_empty():
			resolved_paths.append(_resolve_scene_path(page_path))

	if resolved_paths.is_empty():
		_apply_comic_end(on_end)
		return

	_pending_comic_request = {
		"pages": resolved_paths,
		"on_end": on_end,
	}
	SceneTransition.change_scene(COMIC_SCENE_PATH)

## Read once by StoryComicPlayer as it starts up.
func consume_comic_request() -> Dictionary:
	var request: Dictionary = _pending_comic_request
	_pending_comic_request = {}
	return request

## Called by StoryComicPlayer when its pages are done.
func on_comic_finished(on_end: int) -> void:
	_apply_comic_end(on_end as ComicEnd)

func _apply_comic_end(on_end: ComicEnd) -> void:
	match on_end:
		ComicEnd.COMPLETE_NODE:
			finish_current_node()
		ComicEnd.RESTART_NODE:
			restart_current_node()
		_:
			return_to_hub()

# --- Developer tools --------------------------------------------------------

## Every story node, in story order.
func get_story_nodes() -> Array[StoryNode]:
	return _flat_nodes.duplicate()

## The id of the node the save stands at, the version's lock aside (the
## lock's node or one past it when the story waits there); "" once every node
## is done.
func get_progress_node_id() -> String:
	var index: int = _get_next_index()
	return _flat_nodes[index].id if index >= 0 else ""

## The save as if the player had just reached this node: every node before it
## completed, none from it on. An empty id: every node completed. Returns false
## for an id that names no story node.
##
## - What the nodes before it unlock (menu buttons, packs) is unlocked, and
##   what the later ones unlock is locked again. A feature or pack no node
##   unlocks (the developer window's draw counter) stays as it is.
## - A payout guard is kept only when it is the id of a node before it (a
##   reward screen's id is its node's). The rest go, the pack handed over
##   after Boss 3 included, so those screens pay out again when played.
##   Nothing is paid for the nodes skipped over.
## - Attempts are kept for the nodes before it only.
## - A story quest of another node leaves the top bar.
##
## The story lock is left as it is: a node at the lock or past it waits there
## until the lock is lifted.
func set_progress_to_node(node_id: String) -> bool:
	var wanted_id: String = node_id.strip_edges()
	var target_index: int = _flat_nodes.size()
	if !wanted_id.is_empty():
		target_index = -1
		for index in range(_flat_nodes.size()):
			if _flat_nodes[index].id == wanted_id:
				target_index = index
				break
		if target_index < 0:
			return false

	var completed: Array[String] = []
	var story_features: Dictionary = {}
	var story_packs: Dictionary = {}
	var features_before: Array[String] = []
	var packs_before: Array[String] = []
	for index in range(_flat_nodes.size()):
		var node: StoryNode = _flat_nodes[index]
		var before: bool = index < target_index
		if before:
			completed.append(node.id)
		var feature_id: String = node.unlocks_feature.strip_edges()
		if !feature_id.is_empty():
			story_features[feature_id] = true
			if before:
				features_before.append(feature_id)
		for raw_pack_id in node.unlocks_packs:
			var pack_id: String = str(raw_pack_id).strip_edges()
			if pack_id.is_empty():
				continue
			story_packs[pack_id] = true
			if before:
				packs_before.append(pack_id)

	var features: Array[String] = []
	features.assign(StoryFeatures.DEFAULT_UNLOCKED_FEATURE_IDS)
	for feature_id in StoryProgressStore.get_unlocked_feature_ids():
		if !story_features.has(feature_id):
			features.append(feature_id)
	features.append_array(features_before)

	var packs: Array[String] = []
	for pack_id in StoryProgressStore.get_unlocked_pack_ids():
		if !story_packs.has(pack_id):
			packs.append(pack_id)
	packs.append_array(packs_before)

	var rewards: Array[String] = []
	for reward_id in StoryProgressStore.get_granted_reward_ids():
		if completed.has(reward_id):
			rewards.append(reward_id)

	StoryProgressStore.rewrite_story_position(completed, features, packs, rewards, completed)
	QuestStore.director.drop_other_story_quests(wanted_id)
	return true

# --- Internals --------------------------------------------------------------

func _apply_node_unlocks(node: StoryNode) -> void:
	var feature_id: String = node.unlocks_feature.strip_edges()
	if !feature_id.is_empty():
		StoryProgressStore.unlock_feature(feature_id)
	for pack_id in node.unlocks_packs:
		var cleaned_pack_id: String = str(pack_id).strip_edges()
		if !cleaned_pack_id.is_empty():
			StoryProgressStore.unlock_pack(cleaned_pack_id)

func _rebuild_flat_nodes() -> void:
	_flat_nodes.clear()
	_debug_completed_override_ids.clear()

	for chapter in story_definition.chapters:
		if chapter == null:
			continue
		for node in chapter.nodes:
			if node == null or node.id.strip_edges().is_empty():
				continue
			_flat_nodes.append(node)

	_lock_index = -1
	var locked_from_id: String = story_definition.locked_from_node_id.strip_edges()
	if !locked_from_id.is_empty():
		for index in range(_flat_nodes.size()):
			if _flat_nodes[index].id == locked_from_id:
				_lock_index = index
				break
		if _lock_index < 0:
			push_error("StoryManager: locked_from_node_id '%s' names no story node, so the story is not locked." % locked_from_id)

	if !OS.is_debug_build():
		return

	for node in _flat_nodes:
		if node.force_completed:
			_debug_completed_override_ids[node.id] = true

	var jump_to_id: String = story_definition.debug_jump_to_node_id.strip_edges()
	if jump_to_id.is_empty():
		return
	for node in _flat_nodes:
		if node.id == jump_to_id:
			break
		_debug_completed_override_ids[node.id] = true
