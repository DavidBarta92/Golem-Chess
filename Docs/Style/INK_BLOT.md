# Ink blot

Ink soaked unevenly into the paper. Inside the ink, its density drifts in
blotches; along its edge, the ink is pushed in and out by a noise field, the
way ink bleeds into paper. It is the look of the Rorschach ink test shader on
godotshaders.com, written anew for this game: that shader is CC BY-NC-SA,
which a paid game cannot ship, so none of its code is used.

It sits on top of the ink stamp ([OVERRIDES.md](OVERRIDES.md), "Ink stamp"):
the stamp's specks stay, the blot adds the uneven density and the wandering
edge.

## Tuning

Everything is in `Shaders/ink_blot_settings.tres`. Open it in the inspector:
the `InkBlot` autoload (a tool script) passes every change to the shaders at
once, in the editor's view and, with Debug > Synchronize Scene Changes on, in
the running game.

Each group has four values:

| value | |
| --- | --- |
| density | 0 = even ink; 1 = the palest blotches lose all their ink |
| edge | how far an edge is pushed in or out at most, in units |
| blotch size | how big the blotches are, in units |
| wander size | how big the edge's bends are, in units |

`contrast` (one for all groups) sets how crisp a blotch's border is.

- **Most of the UI's frames are baked.** After changing a UI value, run
  `python tools/generate_ink_stamps.py`; the editor imports the prints when it
  next gets focus. The buttons' frames, the titles, the hover's ink and the
  top bar's drawn items follow the settings live.
- **A button's print is baked without the density.** A print's centre and
  edges tile with the period of its centre tile (256 x 128), so on a control
  whose middle is not a whole number of tiles the pattern jumps where the
  right and bottom edges join it. Small specks hide the jump; the blot's
  blotches do not - a filled button showed a straight seam near its right
  and bottom edges until its styles drew the density live as well. A new
  stamped button style wants `live_blot` on: `InkHoverFill` then gives the
  button `ink_frame.gdshader`, in the button's own units, so nothing tiles.
- `project.godot` (`[shader_globals]`) only declares the uniforms, with the
  starting values. The `.tres` wins, so tune there, not in Project Settings >
  Shader Globals.

## Where it is

| group | what | how |
| --- | --- | --- |
| UI | the frames of the buttons that flood (Button, MenuButton, OptionButton, the match's tabs), of the stamped buttons with a hover of their own (QuestClaimButton, CodexIconButton, PackCardButton) and of the spin boxes' arrows: density live, edge baked | `ink_frame.gdshader`, given by `InkHoverFill`; their styles have `live_blot` on |
| | every other framed control's print: sliders' grabbers, fields, tabs, panels, windows, popups, progress bars | baked into the prints, density and edge |
| | the hover's ink, Display and Title text, the top bar's drawn items | `ink_flood.gdshader`, `ink_stamp.gdshader`, density only |
| Scene lines | all line art drawn by `mainmenu_line_reveal.gdshader`: the main menu, the match's room, the board's grid, the portrait frame, the comics, the tutorial, the collection's opening | in that shader |
| Scene washes | the grey washes under the line art: the match room's table and the memory room, every comic and tutorial panel's fill (`ComicPanelView`), the collection's background | `ink_blot_washes.tres` |
| | the collection's book and magnifier case, pictures on their own paper: ink is taken away towards that paper's white | `ink_blot_pictures.tres` |
| Stamps | the coloured square: density, and an edge that only bites in, so the ink never spreads past the square | `stamp_square_gradient.gdshader` |
| | the art and the role frame: lightened towards the stamp's white paper, not let through to the square beneath | `stamp_art_mask.gdshader` |
| | the name, the duration, the effect and trigger icons, a separate role frame: density only | `stamp_layer.gdshader` |

Left out on purpose:

- The stamp pattern's markers. They show what the stamp does, so they must be
  easy to read.
- In the match's room, the opponent's body and the two window frames, line
  and wash alike. Their colour still gets the watercolour (*Watercolour*,
  below), without the blot.
- In the tutorial's intro, the figure's colour and the hand's fill: pictures
  of things, which the blot thinned out and bent at the edge
  (`ComicPanelView.plain_fill` turns it off for a panel's fill).
- Paper: the stamp's face, the match room's sheet and table base, the scenes'
  paper overlay.
- Text with no stamp of its own (Body, Button labels and so on), as with the
  ink stamp.
- Things with a shader of their own, for now: the collection's set tabs, the
  codex, the main menu's street and opponent, the logo.

## How it works

`Shaders/ink_blot.gdshaderinc` holds the uniforms and three functions:

- `ink_blot_density(group, position, seed)` - the share of the ink kept.
- `ink_blot_wander(group, position, seed)` - how far the edge is pushed, in
  units.
- `ink_blot_uv_shift(shift, uv, position)` - that push as a UV offset, worked
  out from screen-space derivatives, so a shader samples its own texture where
  the wandering edge puts it. Call it outside any branch.

The noise is `ui/themes/stamp/ink_blot_noise.png`, baked by the same tool as
the prints: blotches in red (spread evenly over 0..1, so density means the
same at any setting), the edge's wander in green and blue. It tiles and has
mipmaps.

Positions are the item's own units (`VERTEX` from `vertex()`), so the
blotches stay put on an item as it moves or scales. A seed per item keeps
neighbours from sharing a pattern.

- **A stamp's seed comes from its print** (`print_id`, else the stamp's code),
  never from the node. A stamp keeps the same worn look in the hand, on the
  collection's pages and in a codex, however often its node is made anew. Its
  layers share one position space and the seed
  (`Shaders/stamp_ink_blot.gdshaderinc`; `StampVisual` sets
  `stamp_blot_frame` on each layer), so the blotches run across the stamp as
  one print.
- **A flooded button's frame and its hover ink share a seed** (the button's),
  and both work in the button's own units. The hover's state (`flood_*`) is
  copied onto the button too, so where the hover's ink already lies, the
  frame adds only what that ink lacks: one layer of ink, not two. Otherwise a
  pale blotch lets paper through the hover's ink but not through the outline
  on top of it, and the outline shows as a dark frame. The frame shader tells
  the print from the label by the texture's shape: a print is never square, a
  font atlas always is.

The edge is never moved on text: lettering samples a font atlas, and a pushed
sample would pick up the next glyph.

**Adding it to something new:** a plain picture takes one of the two
materials. A shader of its own includes `ink_blot.gdshaderinc`, passes
`VERTEX` to the fragment in a varying, and multiplies its ink by
`ink_blot_density()`; for the edge, it samples its texture at
`UV + ink_blot_uv_shift(ink_blot_wander(...), UV, position)`.

**Cost:** two noise samples per pixel, and the shifted sample replaces the
texture's own. The match's room has several full-screen layers; the noise is
small and cached, so the fill rate is what counts.

## Watercolour

The game's colour is painted as watercolour on top of the blot. Watercolour
rather than oil: the art is ink line and wash on paper, and an oil's brush
relief and sheen would fight both the line and the paper finish. The rules
are in `Shaders/watercolour.gdshaderinc`, shared by every shader that paints,
so one rule paints the whole game:

- **The rim.** Pigment pools along a wash's edge and dries darker. The
  pigment around a point is sampled on two rings (`edge_width` and half of
  it). Where there is less around than at the point, the point is near the
  edge of its wash. Only the side with more pigment gets a rim, so a blue
  stripe against a pale wash has one and the wash does not.
- **The flow.** A wash is never even: in places the pigment gathered and in
  others it thinned out. The patches are fairly even inside, with soft edges,
  like a puddle that dried. Their outlines are bent a little; bent much more,
  they turn into veins of marble. Dark colours take only a quarter of the
  flow: on a large dark patch (the opponent in the match room) the full amount
  reads as tie-dye. Where one flat colour covers a large surface - the board,
  a portrait's background, a pack's face - the patches are larger, rounder and
  softer-edged (`flow_detail` low, `flow_softness` high); the pictures' finer
  patches read as noise there, and on a pack as camouflage.
- **The grains.** Some pigments settle into the paper in fine grains. Blues
  and earth browns granulate and yellows hardly do, as with real paint: a
  grainy yellow reads as dirt. A large patch of one colour (wider than
  `interior_width`) keeps only a quarter of its grains, because a broad wash
  speckled all over looks like sandpaper. Large patches show the flow instead.

How much a point changes follows how much pigment it carries (its opacity
times its darkness). A pale grey wash barely changes, while the stripes and
the board gain the most. Black ink and near-white are left alone, so line
work drawn into a colour picture keeps its look. Deepening raises the colour
to a power, so it grows richer rather than greyer; thinning (negative flow)
lightens it towards the paper.

### Where it is

| | material or shader | units |
| --- | --- | --- |
| the comic and tutorial panels' fills, the main menu's room, the match room's table and memory room, the collection's background | `ink_blot_washes.tres` (with the blot) | page units |
| the collection's book and magnifier case | `ink_blot_pictures.tres` (with the blot) | page units |
| the main menu's buttons, covers and extras, the match room's opponent and window frames, the collection's packs | `watercolour_only.tres` (`ink_blot` 0: their lines are in the same pictures, and the blot would make them swim) | page units |
| Anna on the main menu | `watercolour_canvas_art.tres` (no blot; `MainMenuAnna.gd` puts it on her parts, since `tools/build_anna_rig.py` writes the rig anew) | the menu art's canvas pixels: every size half as large again |
| the board: tiles, frame, pieces, their shadows, the board's shadow on the table, the crown squares | `board_kuwahara.gdshader`, the board's paint pass, after its Kuwahara filter | board units: a page's sizes divided by 3.2 |
| every portrait (match, dialogue, Bourse, settings) | `portrait_watercolour.tres` on the portrait's CanvasGroup (`PortraitView.update_picture_group`): the finished picture, so the rims fall where hair meets skin | the portrait's own units (449 x 178 picture) |
| the pack opening: the pack's printed face and the torn strip | `pack_front_surface.gdshaderinc`, on the albedo before the foil | the pack art's texels (1062 wide) |
| the main menu's opponent walking up to the window | `mainmenu_opponent_arrival.gdshader`, after its arrival blur and paint | page units |
| the large piece beside the board when a piece or stamp is hovered | `watercolour_piece.tres` (no blot, the board's calm patches, so it matches the pieces on the board), set in `StampHoverPreviewController.create_piece_preview` | page units |

The board is painted on the screen, in one pass over the board and a margin
around it, rather than piece by piece. So its flow and grains are fixed to
the board, the way paper texture is fixed to the paper, and a moving piece
crosses them. Its rim is worked out from the picture, so the rim moves with
the piece. The pass fades in from its rect's sides (`edge_fade`), because the
rect reaches onto the room, whose washes are painted already.

The pack and the portraits are drawn small as well as large, so their grains
fade out where a grain would be smaller than about a pixel and a half
(`wc_grain_visible`): finer grains shimmer as the picture moves.

The pack is a 3D picture, and under the Compatibility renderer its albedo
reaches the shader as the picture's own colours, so it is painted like every
other picture. Converting it to linear and back first made the pigment read
too light, and the patches came out twice as strong.

Not painted: the interface (clock, counters, the codex, icons) and the stamps
(they are printed, not painted). The main menu's street is bare paper.

### Tuning

On each material (the watercolour group, `flow_detail` and `flow_softness`
included); for the board, the pack and the menu's opponent, at the top of
their shaders (the pack's are prefixed
`watercolour_`). 0 in `watercolour` draws the colour flat, as before. The
table gives the pictures' values, and the board's in brackets.

| | page units (board units) | |
| --- | --- | --- |
| `edge_darkening` | 0.5 (0.45) | how much darker the rim dries |
| `edge_width` | 2 (0.7) | how far in the rim reaches. Keep it under half a stripe's width: a thin stroke that is all rim darkens as a whole, and the stripes turn navy |
| `flow`, `flow_size` | 0.25, 26 (0.24, 30) | how much the pigment gathers and thins, and how large its patches are |
| `flow_detail`, `flow_softness` | 0.3, 0.2 (0.08, 0.34) | how much finer noise is in the patches, and how soft their edges are. The board, the portraits and the pack use the calm values |
| `granulation`, `grain_size` | 0.35, 1.2 (0.15, 0.38) | how strongly the pigment gathers into grains, and their size |
| `interior_width` | 14 (4.5) | how wide a patch has to be to count as large |

**Cost:** twelve more texture samples per pixel, only where there is colour
to paint; transparent pixels and black ink skip them. The board's pass runs
over its rect every frame, as its Kuwahara filter already did.
