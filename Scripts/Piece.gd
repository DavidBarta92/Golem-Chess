extends RefCounted
class_name Piece

var position: Vector2
var color: int  # 1 = white, -1 = black
var affixed_stamp: Stamp = null
var turns_remaining: int = 0
var exhausted_this_turn: bool = false
var respawn_cooldown_turns: int = 0
var hidden_from_viewer: bool = false
## The crown belongs to the golem, not to its stamp: it stays when the stamp
## runs out. A capture takes it off (back to its owner, whose meter starts
## again from 0), and so does crowning another golem with a full meter. Only a
## crowned golem wins by stepping onto the enemy throne.
var has_crown: bool = false
# Real turn-calendar window for invisible_to_enemy, whose protection is meant
# to be temporary and independent of the affixed stamp's own (move-based)
# duration. -1 means "no such window running" (either the piece doesn't carry
# that effect, or it hasn't been started). Ticks once per end_current_turn()
# regardless of whether this piece itself moves, mirroring how board_effects
# zones (frozen/invalid squares) already tick down independently of stamp
# duration -- see StampEffectResolver.tick_piece_protection_windows() and
# BOARD_ZONE_EFFECT_TURNS.
var protection_turns_remaining: int = -1
var protection_skip_next_tick: bool = false
## The shield of an uncapturable stamp: up from when its effect fires until
## the first blow - a capture or an explosion - breaks it, or the stamp goes.
## A stamp gives one shield in its life (shield_given), however often its
## trigger fires again.
var shield_up: bool = false
var shield_given: bool = false

func _init(pos: Vector2, col: int):
	position = pos
	color = col

func affix_stamp(stamp: Stamp, exhaust_for_turn: bool = true):
	affixed_stamp = stamp
	turns_remaining = stamp.duration
	exhausted_this_turn = exhaust_for_turn
	# A new stamp has its own shield to give.
	shield_up = false
	shield_given = false
	DebugLog.info("Stamp affixed: %s to %s piece (position: %s, turns: %d)" % [stamp.stamp_name, "white" if color > 0 else "black", position, turns_remaining])

func start_protection_window(turns: int) -> void:
	protection_turns_remaining = turns
	protection_skip_next_tick = true

func tick_protection_window() -> void:
	if protection_turns_remaining <= 0:
		return
	if protection_skip_next_tick:
		protection_skip_next_tick = false
		return
	protection_turns_remaining -= 1

func has_active_protection() -> bool:
	return protection_turns_remaining > 0

## Puts the stamp's shield up, unless this stamp has given its one already.
## Answers whether it went up.
func raise_shield() -> bool:
	if affixed_stamp == null or shield_given:
		return false
	shield_up = true
	shield_given = true
	return true

## A blow took the shield: the piece stays where it is, and can be captured now.
func break_shield() -> void:
	shield_up = false

func has_shield() -> bool:
	return shield_up and affixed_stamp != null

func detach_stamp() -> Stamp:
	var old_stamp = affixed_stamp
	affixed_stamp = null
	turns_remaining = 0
	exhausted_this_turn = false
	protection_turns_remaining = -1
	protection_skip_next_tick = false
	shield_up = false
	shield_given = false
	DebugLog.info("Stamp detached: %s" % old_stamp.stamp_name if old_stamp else "")
	return old_stamp

func can_move() -> bool:
	return !is_respawn_locked() && !exhausted_this_turn && affixed_stamp != null && (turns_remaining > 0 || turns_remaining == -1)

## A bare golem takes any stamp. One that already has a stamp takes only an
## Overseal, which covers it (StampEffectResolver.cover_piece_stamp); without a
## stamp to ask about, only bare golems count.
func can_receive_stamp(stamp: Stamp = null) -> bool:
	return !is_respawn_locked() && (affixed_stamp == null || MoveRules.is_overseal_stamp(stamp))

func is_respawn_locked() -> bool:
	return respawn_cooldown_turns > 0

func set_respawn_cooldown(turns: int) -> void:
	respawn_cooldown_turns = 1 if turns > 0 else 0
	if respawn_cooldown_turns > 0:
		exhausted_this_turn = true
	else:
		exhausted_this_turn = false

func use_turn() -> Stamp:
	if affixed_stamp == null:
		return null

	if turns_remaining == -1:
		DebugLog.info("Infinite stamp used: %s" % affixed_stamp.stamp_name)
		return null

	if turns_remaining > 0:
		turns_remaining -= 1
		DebugLog.info("Stamp used: %s - turns remaining: %d" % [affixed_stamp.stamp_name, turns_remaining])
		if turns_remaining == 0:
			return detach_stamp()

	return null

func get_info() -> String:
	if affixed_stamp:
		if turns_remaining == -1:
			return "%s (infinite)" % affixed_stamp.stamp_name
		return "%s (%d turns left)" % [affixed_stamp.stamp_name, turns_remaining]
	return "No stamp"
