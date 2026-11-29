extends RefCounted

## Sizes, colours and timings of the global top bar, taken from the design in
## Docs/TopBar (design px x 0.75 = Godot units at the 1280x720 base), on the
## shared palette and type of Docs/Style/STYLE_PLAN.md. Its text styles are
## theme type variations in ui/themes/global_theme.tres, each a type role
## without the label padding (TopBarStatLabel is NumberLabel, QuestTitleLabel
## TitleLabel, ...), plus QuestText, QuestClaimButton, TopBarMenuRow and
## TopBarDropdown; the colours here are for what the bar draws itself.

const INK: Color = UiPalette.INK
const INK_SOFT: Color = UiPalette.INK_SOFT
const PAPER: Color = UiPalette.PAPER
const PAPER_SHADE: Color = UiPalette.PAPER_SHADE
const LINE_SOFT: Color = UiPalette.LINE_SOFT
const STORY: Color = UiPalette.STORY
const COIN: Color = UiPalette.COIN
const COIN_DEEP: Color = UiPalette.COIN_DEEP
const DRAW: Color = UiPalette.DRAW
const URGENT: Color = UiPalette.URGENT
const PANEL_FILL: Color = Color(PAPER, 0.96)

## The plan's stroke: every outline the bar draws - ribbons, seals, badges, pips.
const STROKE: float = 2.0

const BAR_HEIGHT: float = 60.0
## The bar's paper is a strip torn off a sheet (TornPaperStrip): its bottom
## edge wanders around BAR_HEIGHT + TORN_EDGE_OFFSET by a slow wander, mid-sized
## jags and a fine fibrous roughness (lengths and depths in units; the deepest
## dip and the highest point stay within about 5.5 of the average, clear of
## the buttons, which end at 50). Change TORN_SEED for another tear.
const TORN_SEED: int = 2611
const TORN_EDGE_OFFSET: float = 0.5
const TORN_WANDER_LENGTH: float = 170.0
const TORN_WANDER_DEPTH: float = 3.0
const TORN_JAG_LENGTH: float = 20.0
const TORN_JAG_DEPTH: float = 1.8
const TORN_FIBRE_LENGTH: float = 3.0
const TORN_FIBRE_DEPTH: float = 0.6
## A soft fringe below the edge, so it does not stair-step.
const TORN_SOFT_EDGE: float = 0.8
## The band of lifted, lighter fibres just inside the edge.
const TORN_BAND_MIN: float = 1.0
const TORN_BAND_MAX: float = 3.6
const TORN_BAND: Color = Color(1.0, 0.988, 0.955, 0.8)
## Stray fibres sticking out past the edge: about one every TORN_FIBRE_SPACING,
## slanting (never straight down, or they read as a comb) and faint.
const TORN_FIBRE_SPACING: float = 10.0
const TORN_FIBRE_MIN: float = 0.5
const TORN_FIBRE_MAX: float = 1.9
const TORN_FIBRE_WIDTH: float = 0.6
const TORN_FIBRE_ALPHA_MIN: float = 0.25
const TORN_FIBRE_ALPHA_MAX: float = 0.6
## Here and there the paper has split in two as it tore (a peel): the top
## layer gave way higher up, and a wider, whiter band of the sheet's core shows
## below the top layer's own ragged edge, which casts a faint line on it.
## TORN_PEEL_LENGTH is how long the stretches run; TORN_PEEL_START / FULL (on
## the noise's -1..1) how much of the edge they take: higher, fewer.
const TORN_PEEL_LENGTH: float = 95.0
const TORN_PEEL_START: float = 0.28
const TORN_PEEL_FULL: float = 0.55
const TORN_PEEL_WIDTH: float = 6.5
const TORN_PEEL_EDGE_LENGTH: float = 7.0
const TORN_PEEL_RAGGED: float = 1.6
const TORN_PEEL_CORE: Color = Color(1.0, 0.996, 0.98, 0.92)
const TORN_PEEL_LINE: Color = Color(0.36, 0.29, 0.2, 0.32)
const TORN_PEEL_LINE_WIDTH: float = 0.7
## The corner scrap the match's result shows the counters on
## (GlobalTopBar.show_match_reward): its torn left side, and the room between
## that side and the leftmost counter.
## The side runs SCRAP_SIDE_SLANT further right at the bottom than at the
## top, as a corner piece tears; SCRAP_SIDE_DEPTH must stay above slant plus
## wander, or the body would straighten the side.
const SCRAP_SIDE_SLANT: float = 10.0
const SCRAP_SIDE_DEPTH: float = 16.0
const SCRAP_SIDE_WANDER: float = 3.5
const SCRAP_SIDE_SHADOW: float = 3.0
const SCRAP_MARGIN: float = 26.0
## The strip lies on the scene: a soft shadow below the edge.
const TORN_SHADOW: Color = Color(0.22, 0.17, 0.1, 0.22)
const TORN_SHADOW_DEPTH: float = 5.0
## Arriving from nothing, the strip tears on from left to right: the front
## crosses in TEAR_SECONDS, the strip narrows to a TEAR_TIP_HEIGHT tongue over
## the TEAR_TAPER behind it, and what has just torn off sits TEAR_RISE high and
## settles over TEAR_SETTLE. The pack's tear sound plays TEAR_SOUNDS times.
const TEAR_SECONDS: float = 0.6
const TEAR_TAPER: float = 110.0
const TEAR_TIP_HEIGHT: float = 22.0
const TEAR_RISE: float = 3.0
const TEAR_SETTLE: float = 180.0
const TEAR_SOUNDS: int = 3
const TEAR_VOLUME_DB: float = -9.0
## The tear waits until frames come quick again - TEAR_WAIT_FRAMES in a row
## of at most TEAR_WAIT_FRAME_SECONDS, after at least TEAR_WAIT_MIN_SECONDS -
## since a screen's first frames, and the game's very first, can take half a
## second each and would skip most of the tear. Never longer than
## TEAR_WAIT_MAX_SECONDS.
const TEAR_WAIT_FRAMES: int = 4
const TEAR_WAIT_FRAME_SECONDS: float = 0.04
const TEAR_WAIT_MIN_SECONDS: float = 0.15
const TEAR_WAIT_MAX_SECONDS: float = 2.5
## The corner scrap is narrow: it tears on quicker.
const SCRAP_TEAR_SECONDS: float = 0.42
## The left zone's items and the right group fade in as the tear reaches
## them, so nothing shows before there is paper under it.
const TEAR_GROUP_FADE_SECONDS: float = 0.15
## Leaving, the strip lifts off the top of the screen and fades.
const LIFT_SECONDS: float = 0.28
const BAR_MARGIN: float = 24.0
## Ribbons <-> counters, counter <-> counter, counters <-> menu.
const GROUP_GAP: float = 18.0
const RIBBON_GAP: float = 6.0
const BUTTON_SIZE: float = 40.0

## Twice the design's 21.
const RIBBON_WIDTH: float = 42.0
## Between the ribbons and the counters, on top of GROUP_GAP: a ribbon's width
## of air, so the ribbons do not crowd the numbers.
const RIBBON_CLEARANCE: float = RIBBON_WIDTH
## How far the cloth goes on above the top of the screen, out of sight, so its
## top never shows when the ribbon moves down: the arrival overshoots by about
## 8, a claim tugs it down by 6, and the sway dips one corner.
const RIBBON_OVERHANG: float = 24.0
## Measured from the top of the screen, so a resting ribbon hangs 16 below the
## bar: a little lower than the design's 72.
const RIBBON_REST: float = 76.0
const RIBBON_LIFT: float = 4.5
const RIBBON_DONE_DROP: float = 9.0
const RIBBON_RETRACTED: float = 54.0
## "sale" is the Bourse's sale notice (SaleRibbon): its foot is rounded, the
## lower half of an ellipse this deep.
const TAIL_DEPTH: Dictionary = {
	"story": 15.0,
	"reward": 13.5,
	"daily": 9.0,
	"sale": 16.0,
}

## Wider than the design's 270 / 204, for the shared type sizes.
const PANEL_WIDTH: float = 340.0
const PANEL_TEXT_WIDTH: float = 256.0
const MENU_WIDTH: float = 180.0
const MENU_ROW: float = 33.0
const MENU_DROP_GAP: float = 7.5

## Bigger than the design's 18 / 15, so the plan's 2-unit icon stroke
## (TopBarIcons) leaves them open.
const ICON_STAT: float = 20.0
const ICON_MENU: float = 20.0
const ICON_RIBBON: float = 18.0

## Ribbon down / up: hover, open, retract.
const RIBBON_MOVE_SECONDS: float = 0.24
const PANEL_IN_SECONDS: float = 0.2
const PANEL_IN_DELAY_SECONDS: float = 0.09
const PANEL_OUT_SECONDS: float = 0.16
const PANEL_SLIDE: float = 6.0
const RIBBON_ARRIVE_SECONDS: float = 0.52
const RIBBON_CLAIM_SECONDS: float = 0.42
const RIBBON_EXPIRE_SECONDS: float = 0.62
## Ribbons and counters changing place.
const SLIDE_SECONDS: float = 0.28
const SWAY_DEGREES: float = 1.6
const SWAY_CYCLE_SECONDS: float = 3.0
const MENU_IN_SECONDS: float = 0.16
const MENU_OUT_SECONDS: float = 0.14

## The ribbon's fill for a reward: story is always burgundy.
static func reward_color(reward: String) -> Color:
	match reward:
		"coin":
			return COIN
		"draw":
			return DRAW
	return STORY

## Icon and stitching on a ribbon of that reward: paper on burgundy and blue,
## ink on gold.
static func on_reward_color(reward: String) -> Color:
	return INK if reward == "coin" else PAPER

## Text tied to a reward, readable on paper.
static func reward_text_color(reward: String) -> Color:
	match reward:
		"coin":
			return COIN_DEEP
		"draw":
			return DRAW
	return STORY

## Up to four digits in one piece (1000), from five on grouped by spaces (12 400).
static func format_number(value: int) -> String:
	var digits: String = str(absi(value))
	if absi(value) >= 10000:
		var grouped: String = ""
		while digits.length() > 3:
			grouped = " " + digits.substr(digits.length() - 3) + grouped
			digits = digits.substr(0, digits.length() - 3)
		digits += grouped
	return ("-" if value < 0 else "") + digits

## A label in one of the bar's text styles - a theme type variation: a type
## role without the theme's label padding.
static func make_label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme_type_variation = variation
	return label
