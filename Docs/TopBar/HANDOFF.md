# Top bar redesign — handoff

Notes for whoever implements the new top bar in `Scenes/GlobalTopBar.tscn`.
The design is settled; nothing of it is in the game yet.

## What is where

| | |
| --- | --- |
| `design/README.md` | the design rules (Hungarian): colours, type, layout, ribbons, panel, menu, motion |
| `design/tokens.json` | every colour, size and spacing value, each with a usage note |
| `design/components/*.md` | one page per piece: TopBar, StatBlock, MenuButton, QuestRibbon, QuestPanel, QuestQueue, Icons, Button |
| `design/previews/*.html` | live sketches — open in a browser; ribbons, panel, menu and ordering are clickable |
| `design/reference/bundle.js`, `bundle.css` | how the sketches behave (ribbon drawing, panel open, FLIP slide). Reference only, not for the game |

The same system is published at <https://claude.ai/artifact/Br1X8STGmVHsgLeVpeKviv>.
`design/` has a `.gdignore`, so Godot does not import it.

## The design in short

**The paper** is a strip torn off a sheet (not in the design; added
2026-11-29). Its top runs off the screen; its bottom edge is torn - a slow
wander, mid-sized jags and fine fibrous roughness - with a lighter band of
lifted fibres along it, a few faint stray fibres sticking out at a slant, and a
soft shadow beneath, since the strip lies on the scene. In some stretches the
paper has split in two as it tore: a wider, whiter band of the core shows
below the top layer's own ragged edge (`TORN_PEEL_*`). The colour is the old
paper gradient. `Scripts/TopBar/TornPaperStrip.gd`, on the `TopBackground`
node (which keeps its 60-unit rect: the main menu reads it as the bar's
height); every number is `TORN_*` / `TEAR_*` in `TopBarStyle.gd`, and
`TORN_SEED` gives another tear. The edge is the same on every run and does not
shift on resizing.

- **Arriving** where there was no bar (the first screen, back from a match, a
  reward screen's counters): nothing shows until frames come quick again
  (`TEAR_WAIT_*`: the game's first frames, and a screen's, can take half a
  second each and would skip most of the tear), then the strip tears on from
  left to right in 0.6 s - the front runs across, the strip narrows to a
  tongue just behind it, the freshly torn part settles - with the pack's tear
  sound three times, quietly. The left zone's items stamp in as the tear
  starts and fade in as it reaches them, and the right group fades in too
  (`GlobalTopBar._arrive_bar`). From one bar screen to another the paper stays
  and only the items change, as before.
- **Leaving** for a screen without the bar: once the items have dissolved, the
  strip lifts off the top of the screen and fades (`_leave_bar`).

The bar has two zones.

- **Left zone** — the logo on the main menu; on sub-screens **Back**, then that
  screen's own buttons right after it (Buy Packs lives here). It may shrink.
  Its items are stamped in and dissolve out on a scene change, and the logo
  writes itself (see Docs/Style/OVERRIDES.md, "The top bar's scene items").
- **Right group**, anchored to the right edge, right to left:
  **menu button → counters → quest ribbons**. Nothing screen-specific goes in
  here; the current overlap (Buy Packs under the rating) came from that.

**Menu button**: an icon-only square in the existing button style, on the main
menu only - elsewhere it stays in place, out of use. It opens a
dropdown, aligned to its right edge, with three groups:
Alpha Multiplayer (tagged temporary, in its own group so it can be removed in
one piece) · Settings, Tutorial · Exit. Settings, Exit and Alpha Multiplayer
leave the bar itself.

**Counters**: one block of 1–3, revealed by the story in this order:
**rank → coin → draw points**. Rank sits next to the menu; each new counter
appears at the left end of the block, the existing ones do not move.
Draw points are a circle with a pencil.

**Quest ribbons** hang from the top edge of the screen, past the bar's bottom
edge, like bookmarks.

- **Cut = quest type**: slanted cut = story, V-notch = reward, square
  crenellations = daily (24 hours).
- **Colour = reward**: story is always burgundy; reward and daily are gold
  (coins) or ink-blue (draw points) — the colour of the counter they fill.
- The cloth runs on above the top of the screen (`RIBBON_OVERHANG`), so no top edge
  shows when a ribbon moves down: its arrival's overshoot, a claim's tug, the sway.
- Every quest gives exactly one kind of reward, so a ribbon is always one colour.
- The reward's icon sits at the bottom of the ribbon; colour is never the only signal.
- **Order**: the oldest is on the right, next to the counters; each new one
  arrives on its left, dropping in from the top. When one goes (claimed or
  expired), the ribbons to its left slide one place right. The ribbons always
  stay right next to the counters, however many counters show.
- **At most 6** quests are active at once — the quest assignment guarantees
  it; the bar has no overflow state.
- States: rest, hover (drops a little), in progress (a stitch down the middle:
  solid = done, dashed = left), done (a seal with a tick, hangs lower and sways
  until claimed; each time the main menu comes on screen while one waits,
  `quest_done` plays, `MainMenu._announce_quest_to_claim`), expiring (daily
  under 1 hour: an hourglass badge),
  retracted (while another ribbon is open).

**Quest panel**: clicking a ribbon slides it down, and the description appears
on its right over a horizontal paper gradient, the same device as the card
descriptions; the ribbon becomes the panel's left edge. Content: type kicker →
title → italic text with the condition in bold → progress (dots up to 10
steps, a bar above) → reward, plus a **Claim** button when done. One panel at a
time; clicking the ribbon again, clicking elsewhere or Esc closes it. If it
does not fit on the right, it opens to the left. Claim on a quest plays
`reward_obtained_quest` (Audio/Jingles); on a sale notice, the coins' `buy`
(`QuestPanel.QUEST_CLAIM_SOUND`, `SALE_CLAIM_SOUND`).

**Sale notices** (added after the design, by its rules; also in the design's
tables): when a buyer picks from one of the player's lots on the Bourse
([BOURSE.md](../Bourse/BOURSE.md)), a notice hangs among the quest ribbons
until the price is collected — one per sold lot, so at most 4
(`BourseStore.LOT_SLOTS`), on top of the 6 quests.

- **A ribbon of its own type**: the cut tells the type, so only the cut is
  new — a **rounded foot**, the lower half of an ellipse
  (`TAIL_DEPTH["sale"]` in `TopBarStyle.gd`). Everything else is a quest
  ribbon's: width, length, outline, gold for coins, the coin icon at the
  bottom in ink, and the stitching, solid all the way down (all of it done).
- **Behaves like a done quest**: sways, arrives and is pulled up the same way,
  and takes its place in the same order (a new one on the left). It does not
  hang lower as a done quest does, so its foot stays level with the others'.
- **Its panel** is a done quest's: kicker SOLD (ELADVA) → the buyer's name as
  the title → "*Picked from your lot:* **Lance***. The other 4 stamps go back
  to your album.*" → "Reward +20" and **Claim**, which runs
  `BourseStore.collect_lot` (the price comes in, the stamp leaves the
  collection, the other four are free again) and bumps the coin counter.
- Collected on the Bourse's own screen instead, the notice is pulled up too:
  the bar follows `BourseStore.changed`.
- Only while the story has the Bourse open (`StoryFeatures.TRADE`), like the
  main menu's text notice (`BourseSaleNotice`).
- To try them: the developer window's Bourse section (BOURSE.md, Testing).
- Code: `Scripts/TopBar/SaleRibbon.gd` (a `QuestRibbon.gd` of kind `sale`,
  which draws the rounded cut), `QuestPanel.show_sale` (builds a done quest
  for `show_quest`), and `GlobalTopBar`'s "Sale notices" section. Its id among
  the ribbons is `sale:` + the lot's id.

**Match rewards** (2026-11-29): what a match paid and changed is shown on
the result screen (`Scripts/MatchView/MatchRewardPresenter.gd`, started by
`GameResultController.present_match_reward`; not in an AI batch, the
tutorial or a puzzle).

1. Once the result's words are written, a line is stamped in under them, an
   item at a time: "+50 ●" for a win's coins, "+1 ✎" for its draw point,
   "⌃ +12" / "⌃ −8" for the rating in a rated match. The rating is no longer a
   text line under the result (it is, still, when the presenter is skipped).
2. A torn **scrap** of the bar tears on in the top-right corner, from the
   right, with those counters at their old values
   (`GlobalTopBar.show_match_reward`: `show_points_only` on a corner piece,
   `TornPaperStrip.scrap_left`). Its bottom edge is the bar's own; its left
   side is torn too, slanting (`SCRAP_*`). The ribbons of the quests the
   match moved on hang from it, as they were before the match and out of use
   (the bar notes every quest's progress when it leaves for a match,
   `remember_quest_progress` / `get_progressed_quests`).
3. The coins (one per 10, 3 to 8 of them) pop out of the line's coin, hop and
   fly in arcs into the coin counter, which climbs as each lands; when the last
   is in, the counter hops with "+50".
4. The draw counter's old number fades and the new one is written in with the
   result's ink front, the pencil wiggling (`TopBarCounter.write_in`).
5. The rating rolls over like a mechanical counter - each digit turns as the
   one to its right passes nine, down for a fall, in a muted ink - and the
   counter steps up or down (`TopBarCounter.roll_to`, `nudge`).
6. The quests' stitching grows to the new share, one ribbon after another; a
   quest done gets its seal and drops (`QuestRibbon.play_progress`).
7. Each item of the line fades once paid in. A click skips to the end.

With nothing to show (an unrated loss that moved no quest) nothing comes.
A win pays `DRAW_POINTS_PER_WIN` (1) draw point once the story has revealed
their counter (`PlayerProgressStore`). The scrap stays until the match is left,
then lifts off like the bar; if the next screen shows the bar, the whole strip
tears on rather than the scrap growing into it.

## Sizes: design px → Godot units

The design was measured on a ~1900 px wide screenshot; the project's base
viewport is 1280×720. **Multiply design px by 0.75.** The current bar is 60
units tall, which is exactly the design's 80 px.

| token | design px | Godot |
| --- | --- | --- |
| `bar-height` | 80 | 60 |
| `button-size` (menu button square) | 52 | 39 (the current buttons are 40 — keep 40) |
| `ribbon-width` | 28 | 42 (twice the design's; the tail cuts and the icon grew with it) |
| ribbons <-> counters | `space-6` | 18 + 42 (a ribbon's width of air, `RIBBON_CLEARANCE`) |
| `ribbon-rest` (from the top of the screen) | 96 | 76 (a little lower than the design's 72) |
| `ribbon-lift` / `ribbon-done-drop` | 6 / 12 | 4.5 / 9 |
| `tail-story` / `tail-reward` / `tail-daily` | 10 / 9 / 6 | 7.5 / 6.75 / 4.5 |
| `panel-width` / `panel-text` | 360 / 272 | 270 / 204 |
| `menu-width` / `menu-row` | 240 / 44 | 180 / 33 |
| gaps: ribbons `space-2`, groups and counters `space-6`, bar margin `space-8` | 8 / 24 / 32 | 6 / 18 / 24 |

Motion timings in `design/README.md` (Mozgás) are in milliseconds and carry over as they are.

## Use what the game already has

The sketches used stand-ins; the game's own versions win:

- **Ink**: `UiPalette.INK` (`#172c43`), not the sketch's `ink` (`#1f2733`).
- **Font**: Elms Sans from `Fonts/` via `ui/themes/global_theme.tres`, not Lexend.
- **Coin**: `Assets/coin.svg`. **Rank**: the existing `Scripts/Rating/RatingBadgeIcon.gd`.
- **Logo**: `Assets/golem_painted_vector_transparent_2.svg` as now.
- **Bar background**: keep `Shaders/top_bar_gradient.gdshader`.
- **Labels** go through `Localization/translations.csv` like the existing ones.
- New colours with no game equivalent: `story` `#7a2230`, `coin` `#e3b02a`,
  `coin-deep` `#8a5d00`, `draw` `#2c6e9e`, `urgent` `#b44a12`, and the panel
  gradient `#f2f1ea` at 96 % → 0 %. Their usage notes are in `design/tokens.json`.

## The current code

- `Scenes/GlobalTopBar.tscn` / `.gd` — a `CanvasLayer` autoload (layer 1200).
  It sits above the scene transition fade (1000) and the popup windows (1024).
  The scenes' paper texture (`PaperTextureLayer`, 1210) is printed over it,
  and the CRT pass (`Scenes/CrtOverlay.tscn`, `CANVAS_LAYER_MAX`) over
  everything.
  `SceneItemsClip` holds `MainMenuItems` and `CollectionItems` (the left zone
  plus, today, Settings/Exit/Alpha Multiplayer); `PointsHud` is the coin; the
  rating HUD is built in code (`_build_rating_hud`, fixed offsets
  `RATING_HUD_OFFSET_*`). The fixed offsets are what let things overlap — the
  right group should become one right-anchored `HBoxContainer`.
- Callers that rely on its API — keep these working or update them together:
  - `MainMenu.gd` → `show_main_menu(settings, exit, singleplayer, multiplayer)`,
    `points_label`, `refresh_points()`, and `top_background.size.y` for the
    settings dialog;
  - `Collection.gd` → `show_collection(back, buy_packs)`, `get_button("buy_packs")`;
  - `GameResultController.gd` → `refresh_rating()`;
  - `Scripts/Story/Rewards/CoinDropPresenter.gd` → `get_coin_global_center()`,
    `pulse_points_hud()`;
  - `Scripts/Story/FeatureHint.gd` → `top_bar_button_id`;
  - `Scripts/SceneTransition.gd`.
- The main menu's former Quests screen is the puzzles' letters now
  (`Scenes/Puzzles.tscn`, [Docs/Puzzles/PUZZLES.md](../Puzzles/PUZZLES.md));
  the ribbons' quests live in `QuestStore`, which has nothing to do with it.

## Godot notes

- **Newest on the left**: insert ribbons and counters at index 0 of their
  `HBoxContainer` (`add_child` then `move_child(node, 0)`); the oldest stays last.
- **Ribbon**: a custom `Control` whose `_draw()` fills the body and draws the
  tail polygon plus a 1.5-unit ink outline on the sides and the cut (no top
  edge). The three tail outlines are in `tail()` in `design/reference/bundle.js`.
  Tween its height for hover, done, retract and open.
- **Sliding**: a container snaps children to their new place. Remember each
  ribbon's x before the change, wait one frame for the container to sort, then
  tween from the old x to the new one (what the sketches call FLIP).
- **Panel**: a `Control` with a `GradientTexture2D` or a small shader for the
  paper fade, positioned from the open ribbon's right edge, below the bar.
- **Menu**: a `PanelContainer` with a `StyleBoxFlat` (ink border, radius ≈ 7.5,
  paper fill) that closes on outside click and `ui_cancel`.

Where the quests come from - story nodes, the daily, the regular ones -
and what moves them on: [Docs/Quests/QUESTS.md](../Quests/QUESTS.md). A
regular quest's panel has a **Swap** button (outline, next to where Claim goes)
once a day. An open panel slides along with its ribbon when the ribbons change
places (`QuestPanel.follow_to`), as when a claimed ribbon leaves and the next
story quest drops in.

## Not decided yet

- Which story beat reveals each counter.
- The design files still show the stand-ins (Lexend, sketch coin, plain-text
  logo); in the game, use the real ones listed above.
