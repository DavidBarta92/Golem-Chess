extends Node
class_name FeatureHint

## Gates a button behind a story unlock and draws the eye to it with a soft
## yellow glow behind it (HintGlow) until the player has used it once.
##
## Drop one of these into whichever scene owns the button, set feature_id and
## target_path, and it takes care of the rest:
##
##   locked   -> the button is disabled (the story has not unlocked it yet)
##   unlocked -> the button works, and a glow pulses behind it
##   used     -> the hint is gone for good, on this and every later session
##
## Adding a hint to a button somewhere else later is one more node and one
## more constant in StoryFeatures - nothing here changes.
##
## The glow is a HintGlow behind the target - its child, so it moves, scales
## and hides with it, which works for buttons in an autoload scene like
## GlobalTopBar too - unless glow_behind_path puts it further back, where it is
## kept on the target every frame instead.

const RESOLVE_RETRY_FRAMES: int = 30

## Which unlock this hint is about. See StoryFeatures for the known ids.
@export var feature_id: String = ""

## The button (or any Control) the glow is behind. Leave empty and set
## top_bar_button_id instead when the button lives in GlobalTopBar.
@export var target_path: NodePath

## Resolves the target from GlobalTopBar by id ("buy_packs", "settings", ...)
## for buttons that are not part of this scene.
@export var top_bar_button_id: String = ""

## Disables the target while the feature is still locked. The hint only ever
## disables - it never force-enables a button that something else turned off
## for its own reasons.
@export var lock_target_until_unlocked: bool = true

@export_group("Glow")
## How far the glow spreads, as a multiple of the target's size. The default
## is the tutorial's End Turn tab glow.
@export var glow_spread: Vector2 = Vector2(2.2, 3.0)
## Puts the glow behind this node instead of right behind the target, still
## centred on the target. For a button you can see through: behind the street
## view, the Play window's glow lights only the street, and the opponent
## standing in it stays on top.
@export var glow_behind_path: NodePath

var _target: Control
var _glow: HintGlow
var _locked_by_hint: bool = false
var _hint_active: bool = false
var _resolve_frames_left: int = RESOLVE_RETRY_FRAMES

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	set_process(true)
	_resolve_frames_left = RESOLVE_RETRY_FRAMES
	# Unlocking usually happens in a reward scene, but a feature can also be
	# unlocked while the screen holding its button is already open.
	StoryProgressStore.feature_unlocked.connect(_on_progress_changed)
	StoryProgressStore.feature_hint_seen.connect(_on_progress_changed)
	call_deferred("_refresh")

func _on_progress_changed(changed_feature_id: String) -> void:
	if changed_feature_id == feature_id.strip_edges():
		_refresh()

func _exit_tree() -> void:
	_release_target_lock()
	# At once, not faded: a top bar button outlives this scene.
	if _glow != null and is_instance_valid(_glow):
		_glow.queue_free()
	_glow = null

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _target == null or !is_instance_valid(_target):
		# Targets in autoload scenes (GlobalTopBar) are wired up by whichever
		# screen is opening, which can land a frame or two after this node.
		if _resolve_frames_left > 0:
			_resolve_frames_left -= 1
			_refresh()
		return

	if _hint_active:
		_sync_glow()

## Re-evaluates lock and hint state. Call after unlocking a feature while the
## screen holding the button is already open.
func _refresh() -> void:
	_target = _resolve_target()
	if _target == null:
		return

	_resolve_frames_left = 0
	_apply_lock_state()
	_apply_hint_state()

func _resolve_target() -> Control:
	if !top_bar_button_id.strip_edges().is_empty():
		var top_bar := get_node_or_null("/root/GlobalTopBar")
		if top_bar != null and top_bar.has_method("get_button"):
			return top_bar.get_button(top_bar_button_id.strip_edges()) as Control
		return null

	if target_path.is_empty():
		return null
	return get_node_or_null(target_path) as Control

func _apply_lock_state() -> void:
	if !lock_target_until_unlocked:
		return

	var button := _target as BaseButton
	if button == null:
		return

	if StoryProgressStore.is_feature_unlocked(feature_id):
		_release_target_lock()
		return

	if !button.disabled:
		button.disabled = true
		_locked_by_hint = true

func _release_target_lock() -> void:
	if !_locked_by_hint:
		return
	_locked_by_hint = false
	var button := _target as BaseButton
	if button != null and is_instance_valid(button):
		button.disabled = false

func _apply_hint_state() -> void:
	var should_show: bool = StoryProgressStore.should_show_feature_hint(feature_id)
	if should_show == _hint_active:
		return

	_hint_active = should_show
	if should_show:
		_sync_glow()
		_connect_target()
	else:
		_dismiss_glow()

func _connect_target() -> void:
	var button := _target as BaseButton
	if button != null:
		if !button.pressed.is_connected(_on_target_used):
			button.pressed.connect(_on_target_used)
		return

	if !_target.gui_input.is_connected(_on_target_gui_input):
		_target.gui_input.connect(_on_target_gui_input)

func _on_target_gui_input(event: InputEvent) -> void:
	var mouse_event := event as InputEventMouseButton
	if mouse_event != null and mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
		_on_target_used()

func _on_target_used() -> void:
	StoryProgressStore.mark_feature_hint_seen(feature_id)
	_hint_active = false
	_dismiss_glow()

## The glow says "press this now", so it stays away while the target is
## disabled - the Play button is, until the opponent has walked up to the
## window.
func _sync_glow() -> void:
	if _glow != null and !is_instance_valid(_glow):
		_glow = null
	var button := _target as BaseButton
	var pressable: bool = button == null or !button.disabled
	if pressable and _glow == null:
		var host: Control = _resolve_glow_host()
		_glow = HintGlow.attach(host, _glow_centre_on(host), _target.size * glow_spread)
	elif !pressable and _glow != null:
		_dismiss_glow()
	elif _glow != null:
		# Buttons in a container, or laid over the artwork, get their size a
		# frame late and again on every window resize.
		var host := _glow.get_parent() as Control
		_glow.place(_glow_centre_on(host), _target.size * glow_spread)
		_glow.visible = _target.is_visible_in_tree()

func _resolve_glow_host() -> Control:
	if glow_behind_path.is_empty():
		return _target
	var host := get_node_or_null(glow_behind_path) as Control
	return host if host != null else _target

## The target's middle, in the host's own pixels.
func _glow_centre_on(host: Control) -> Vector2:
	var centre: Vector2 = _target.size * 0.5
	if host == _target:
		return centre
	return host.get_global_transform().affine_inverse() * (_target.get_global_transform() * centre)

func _dismiss_glow() -> void:
	if _glow != null and is_instance_valid(_glow):
		_glow.dismiss()
	_glow = null
