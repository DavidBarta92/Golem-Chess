extends RewardPresenter
class_name CardFlipPresenter

## A whole hand of stamps the player turns over one by one, on the same dark
## table a pack is opened on (PackOpeningOverlay's handed stamps,
## Docs/PackOpening/PACK_OPENING.md). Used after Boss 1, where Grandpa's fifteen
## become the player's.
##
## In order:
##   1. the stamps are put down in a pile, face down, in the middle of this
##      control, beside whoever is talking
##   2. once the words have been read, they and the speaker fade, the dark comes
##      up and the pile is dealt onto the table
##   3. the player turns the stamps, and a last click sends them away. The
##      overlay fades and the presentation is over
##
## The stamps are whatever the reward scene says it presents
## (RewardSceneBase.get_presented_stamps()).

const COLLECTION_THEME = preload("res://ui/themes/collection_theme.tres")

## How long the dark takes to come up, while the pile moves to the middle.
@export_range(0.1, 3.0, 0.05) var gather_seconds: float = 0.7

var _overlay: PackOpeningOverlay
var _pile_is_down: bool = false
var _words_are_done: bool = false

func _start() -> void:
	var stamp_prints: Array[StampPrint] = _get_presented_prints()
	if stamp_prints.is_empty():
		push_warning("CardFlipPresenter: the reward scene has no stamps to present.")
		finish()
		return

	# The overlay hangs its own layer under this control and takes its theme.
	theme = COLLECTION_THEME
	_overlay = PackOpeningOverlay.new(self, null)
	_overlay.closed.connect(_on_overlay_closed, CONNECT_ONE_SHOT)
	await _overlay.prepare_handed_stamps(stamp_prints)
	# The overlay's layer is above the paper of the transition.
	if SceneTransition.is_transition_in_progress():
		await SceneTransition.transition_finished
	await _overlay.lay_handed_stamps(get_global_rect().get_center())
	_pile_is_down = true
	_deal_when_ready()

func on_dialogue_done() -> void:
	_words_are_done = true
	_deal_when_ready()

func _deal_when_ready() -> void:
	if !_pile_is_down or !_words_are_done or is_finished:
		return
	reward_scene.fade_out_dialogue(gather_seconds)
	_overlay.deal_handed_stamps(gather_seconds)

func _on_overlay_closed() -> void:
	await get_tree().create_timer(PackOpeningOverlay.HANDED_CLOSE_SECONDS).timeout
	finish()

func _get_presented_prints() -> Array[StampPrint]:
	var stamp_prints: Array[StampPrint] = []
	if reward_scene == null:
		return stamp_prints
	for stamp in reward_scene.get_presented_stamps():
		var stamp_print: StampPrint = StampPrintLibrary.get_print(StampPrintLibrary.get_default_print_id_for_stamp_code(stamp.stamp_code))
		if stamp_print != null:
			stamp_prints.append(stamp_print)
	return stamp_prints
