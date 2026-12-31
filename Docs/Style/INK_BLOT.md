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
  codex, the main menu's street and opponent, the top bar's logo.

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

- **A stamp with an effect always has a pale blotch in its top right corner.**
  The effect's postmark lies there and is dark, and so are many stamps'
  squares, so the icon needs paper showing through under it. It is one more
  blotch of the same kind, soft and cloudy, its border bent by the blot's own
  noise with the stamp's own seed: it differs from stamp to stamp and looks
  the same wherever a stamp shows. `stamp_blot_density()` in
  `Shaders/stamp_ink_blot.gdshaderinc` draws it on the layers that have
  `stamp_corner_blotch` on: the square and the art, which `StampVisual`'s
  `_apply_art_state()` switches. Its place, reach and strength
  (`STAMP_CORNER_BLOTCH_DENSITY`, where the other blotches have
  `stamps_density`) are constants at the top of that file. Mind the reach
  downwards: some patterns have a pale marker right under the icon (Cat),
  which needs the ink behind it.

**Adding it to something new:** a plain picture takes one of the two
materials. A shader of its own includes `ink_blot.gdshaderinc`, passes
`VERTEX` to the fragment in a varying, and multiplies its ink by
`ink_blot_density()`; for the edge, it samples its texture at
`UV + ink_blot_uv_shift(ink_blot_wander(...), UV, position)`.

**Cost:** two noise samples per pixel, and the shifted sample replaces the
texture's own. The match's room has several full-screen layers; the noise is
small and cached, so the fill rate is what counts.

## Halftone

The stamps' ink is printed through a screen, the way an offset print is: the
colour separated into cyan, magenta, yellow and black, and each ink laid down
whole or not at all where its own turned plate says so, over bare paper.

It is built on ["CMYK Halftone" by OskarGosbol][cmyk-halftone] on
godotshaders.com, which is MIT licensed - its four turned plates and threshold
screen are the method here. That shader is for Godot 3, screens a whole
texture or the screen at once, and samples the screen several times across a
pixel; this screens each stamp layer in the stamp's own units, draws the paper
as transparency so the stamp's real paper shows through, and solves each ink's
coverage rather than sampling for it. The licence notice travels in the
include's header, as MIT asks.

[cmyk-halftone]: https://godotshaders.com/shader/canvas-item-halftone-shader/

It sits under the blot: the screen is how the ink was put on the paper, the
blot is where it then soaked in unevenly. A halftone's dots average back to
the colour they screen, so a stamp keeps the hue its set gave it; what changes
is that the surface is made of ink and bare paper instead of a flat fill.

### Where it is

Every layer that already takes the stamps' blot but the effect's postmark, and
only those - they share one position space, so the plates run across the
stamp as one print:

| what | how |
| --- | --- |
| the coloured square | the bare paper is taken out of its alpha, so the stamp's own paper shows through the gaps (`stamp_square_gradient.gdshader`) |
| the art and the role frame | the bare paper is drawn towards the stamp's white instead, so the gaps do not show the square beneath (`stamp_art_mask.gdshader`) |
| the name, the duration, a separate role frame | the same, towards white (`stamp_layer.gdshader`) |

**Only the square may take the paper out of its alpha.** Everything else lies
over the square's ink, where letting the gaps through would show that ink, not
the paper - and pale lettering, which separates to almost no ink of its own,
would disappear altogether.

Left out, as with the blot: the stamp's paper face, the pattern's markers,
the foil's tint and shine.

Left out though it takes the blot: **the effect's postmark** in the top right
corner, which is the effect icon and the trigger's ring. A postmark is stamped
on by hand after the printing, and its thin dark lines did not read through
the dots. They share `stamp_layer.gdshader` with the lettering, so
`StampVisual._ready()` turns `printed_through_screen` off on those two.

**A foil on the white parts lifts the screen off itself.** A foil is stamped
over the print, not printed through the screen with it, so on a print whose
`FoilStyle.area` is `WHITE_PARTS` - the Courtyard foils - the white lines,
lettering and icons it takes over keep the hard edges they were drawn with,
while the printed square around them keeps its grain.
`foil_on_white_over_print()` in `Shaders/foil_on_white.gdshaderinc` does it,
and the two layers that are both screened and foiled call it
(`stamp_art_mask`, `stamp_layer`). Two things had to move:

- The white is looked for in the colour **as drawn**, before the screen.
  Read off the screened colour, the mask that finds the foil picks up the
  screen's dots as well, so the foil's own edge comes out ragged.
- The screen lifts **with how much of the pixel the foil covers**, on a ramp
  from black to `foil_white_full`, rather than on the narrow
  `white_start`..`white_full` ramp the tint uses. A hairline's drawn edge is
  half foil and half print; on the narrow ramp it counts as neither foil nor
  white, and every hairline keeps a fringe of dots. Measured on a magnified
  Courtyard foil, the screen moved a line's core by 4.6 of 255 on the narrow
  ramp and 1.9 on this one - the same as it moves the printed square, which
  is to say no more than the measurement's own floor.

A foil over the whole stamp is not touched: it is a film over the print, and
the print under it should show its screen.

### The board

The match board is printed through the same screen, at the same size on
screen, so a stamp set down on it reads as the same sheet. What takes the
print is **the board's top face**: its brown frame and every square, the
squares that come and go included. Not the pieces, not the near side, not the
room.

Three pieces make that up, and each is there for a reason:

| | |
| --- | --- |
| `BoardPrintBackBuffer`, z 221 | a copy of the board as the paint pass left it. The paint pass's own copy was taken *before* that pass drew, so the print needs a fresh one |
| `BoardPrintFace`, z 222 | one polygon the shape of the board's top face (`BoardVisualController.create_print_overlay`), `Shaders/board_halftone.gdshader`. It reads that copy and prints it. Being a polygon is what keeps the room and the near side out, with no mask to maintain |
| `PiecePrintKeep`, z 223 | a copy of each piece, a child of its holder, `Shaders/board_halftone_keep.gdshader`. It lays the unprinted picture back in the piece's own silhouette |

**The press has to come after the paint.** The print was first laid on the
board's own polygons, under the pass, which is where it belongs on paper and
is exactly wrong here: a Kuwahara filter flattens small detail into strokes,
and a 2.4 pixel dot is the smallest detail there is. Measured on a flat tile,
the dots' own contrast is 11.7 of 255 unpainted and the stamps' is 11.6 - the
same screen - but with the pass over it the surface came out at 6.0 against
6.2 with no print at all. The filter did not weaken the print; it left the
board *smoother* than no print would have, because a screened surface gives it
more to flatten. Anything printed, screened or grained under that pass will go
the same way.

**The pieces are kept out by the back buffer, not by a mask.** A print laid
over the board cannot tell a piece from the board it stands on, and a piece
stands taller than its square, so the board's own geometry cannot cut it out
either. What makes it simple is that the print does not go through the back
buffer: the copy taken at z 221 still holds the painted, unprinted board, so a
copy of the piece drawn above the print with its own texture's alpha puts the
painted piece back exactly as it was, antialiased edges and all. Nothing has
to be kept in step with where the pieces are, because each copy is a child of
its own holder. A piece's shadow is not in that silhouette and keeps the
print, which is right: a shadow lies on the board.

What it cannot follow is a piece being faded. `PiecePrintKeep` copies the
holder's `self_modulate`, so a respawn-locked piece keeps the print in the
same measure it is faded, and a tint on `modulate` reaches the copy through
the parent and fades it the same way - a dimmed piece holds a little of the
print.

Two things differ from a stamp:

- A stamp is backed by its own paper, so the screen's bare gaps are taken out
  of its alpha. The board is not, so the gaps are filled with a stock colour
  (`board_stock_color`) instead; letting them through would show the room
  under the board.
- **The board's screen is fixed to the screen alone.** A board is never
  magnified, so it has no pitch on paper to grow from:
  `stamp_halftone_ink_through()` is called with no paper pitch at all, and the
  floor is the whole of it. *Board screen cell* is that floor, and at its
  default of 0 the board borrows the stamps' - 2.4 pixels, the same size the
  print on a stamp in the hand is held to, which is the point: the two read as
  one press. A finer screen of the board's own was tried first (1.3 pixels)
  and read as no print at all.

The share is **1.0**: printed over the paint rather than under it, the board
wants exactly a stamp's amount and no more. Past about 2 the four plates stop
being a grain and turn into a woven diamond, and the brown darkens with it. It
is one large plain surface, read whole rather than looked at; the same lesson
the board's watercolour already records.

**Measuring any of this on the board needs a noise floor.** The board's paint
pass moves from frame to frame, so two captures of the same settings differ by
1.7 to 2.3 of 255 depending on the patch - as much as a faint print itself.
Take that pair first, and subtract it in quadrature from every reading, or the
numbers say nothing. For the print's *character* rather than its strength, the
correlation between neighbouring pixels is the measure that separates a screen
from a smear: a stamp's print sits at 0.37 after a high-pass, the board at the
shipped share at 0.36, and the same board under the paint pass at 0.67.

### Tuning

In `Shaders/ink_blot_settings.tres`, group *Stamp halftone*, live like the
rest:

| value | |
| --- | --- |
| amount | the volume. 0 = the colour as it is, 1 = fully printed. It changes how far the print swings without moving the colour it averages to, so it is the one to reach for first. It takes very little: at 0.2 the print is as strong as the first, sampled version was at 0.8 |
| pitch | the screen's pitch on the paper, in units; a stamp is 229 units tall, so a unit is about a pixel at full size. This is what the dots grow from when a stamp is magnified. On a stamp drawn smaller than full size the floor below takes over instead |
| finest on screen | the floor: however small the stamp, the screen is not drawn finer than this many pixels. Below about 2 the print turns to haze, above about 3.5 the four plates make a visible weave. 0 turns it off |
| angle | the screen's angle in degrees; the four plates are turned off it by 15, 75, 0 and 45 |
| black generation | how much of a colour's grey is printed as black ink instead of all three colours; high keeps the rosette calm |
| misregister | how far the four plates are out of register, as a share of a cell - a share, so the press reads the same however coarse the screen has had to go |
| ink strength | 1 = the process inks at full, 0 = no colour at all. It does not calm the print, it only fades the colour towards the paper - 0.7 already pulls a flat fill 13 of 255 towards white. Lower the amount instead |
| board | the match board's share of the amount, 0 to leave the board unprinted. 1 prints it exactly as strongly as a stamp; see *The board* |
| board screen cell | the floor for the board's screen, which is the whole of it there. 0 means the stamps' floor, so the two keep step |

### Seeing it

`Scenes/StampHalftonePreview.tscn`. Open it in the editor and real stamps
print there, at the sizes the game shows them at - close-up, full, in the
hand, in a codex row - with the current settings written beside them. Pick
`Shaders/ink_blot_settings.tres` in the FileSystem dock so the Inspector shows
the group, and drag: the `InkBlot` autoload is a tool script, so every slider
lands in the preview as it moves, and there is nothing to copy back.

**Judge it at 100% editor zoom.** The 2D view's zoom scales those stamps like
any other node, so at any other zoom the dots are not the size the player sees
- which is the whole thing being judged.

`Scripts/StampVisual.gd` and `Scripts/StampPatternView.gd` are `@tool` only so
that preview can draw them. No other scene instances a stamp at edit time, and
`StampVisual` keeps `_process` off in the editor.

### How it works

`Shaders/stamp_halftone.gdshaderinc` holds the two uniforms and one public
function, `stamp_halftone_ink(colour, position)`: `rgb` is the ink laid at
that point and `a` the share of it the ink covers, the rest being bare paper.
It works the screen's size out from screen-space derivatives, so call it
outside any branch.

The screen is a threshold, not a shape: at a point it is `PI * d * d`, where
`d` is the distance to the nearest cell's centre, so an ink laid down wherever
its share of the colour is over the threshold covers exactly that share of the
cell. Each ink reads the screen turned to its own angle and slipped a little
out of register.

**The coverage is solved, not sampled for.** The threshold climbs by
`2 * PI * d` across a cell, so across a pixel it climbs by that much again
times the cells a pixel spans; half of that is how far the pixel reaches past
the dot's edge, and the ramp across it is the share of the pixel the ink
covers. Where a pixel holds most of a cell the ramp is wide and the dots go
soft, which is what a screen too fine to draw really looks like.

Then the four plates are put back together as ink is, by multiplying - and
because they are turned off each other, where one lands says nothing about
where the next does, so the average over a pixel is the product of the
averages. Ideal inks therefore print back to the colour they screen.

**This is what keeps the surface still while a stamp moves.** A sampled
guess changes with where the pixel grid happens to fall, so on a small stamp,
where a pixel holds more than a cell, the guess wandered as the stamp slid and
the whole surface crawled. Measured by sliding a stamp across one pixel in
twelve steps and watching the print layer: at the size a stamp is drawn in the
hand it swung between 2.4 and 26.2 of 255 from step to step; solved, it holds
between 2.73 and 2.83.

**The screen has a floor in pixels, not just a pitch in units.** A press works
to the paper, so the dots should shrink with the stamp - but once they are
near the size of a pixel there is no drawing them, only averaging them away,
and the print turns to haze. So on a stamp drawn smaller than full size the
screen is coarsened in the stamp's units to hold its size on screen, and the
print reads the same at every size. Magnified - under the collection's
magnifier, a SubViewport that renders the room again at the magnified scale -
the stamp's own pitch is the coarser of the two and wins, so there the dots
grow with the stamp as a real print's would.

**Cost:** four reads of the screen per pixel, whatever the size - no loop, no
sampling, and no new material; the same three shaders carry it.

An earlier version of this sampled the screen up to thirty-six times a pixel
instead, and both of its faults came from that: the crawl above, and a print
that had to be pushed to four times this amount before the noise in it read as
texture.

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
| the story's title card, "Golem" before Boss 2 (`ch00_bridge_p01`) | one material per layer: `watercolour_title_brush.tres` (the brushed letters, in `mainmenu_line_reveal.gdshader`), `watercolour_title_wash.tres` (the grey wash under them) and `watercolour_title_star.tres`; see *The title card* | page units |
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

### The title card

The title's letters are line art: they write themselves through
`mainmenu_line_reveal.gdshader`. So that shader can paint its ink as
watercolour too, with the same values as the fills. It is off by default,
because every other line is black ink, which the watercolour leaves alone.

A comic panel takes materials of its own through `ComicPanelView.ink_material`
(its lines) and `fill_material` (its colour); the title's two panels are the
only ones that do. The panel draws its lines with a copy of the material, so
after changing `watercolour_title_brush.tres` reopen the page to see it.

- The letters are dark, and a dark colour takes about a quarter of the flow,
  so their `flow` is several times the pictures'.
- The star has no ink blot: its wandering edge pushed it out from under its own
  glow, and slivers of orange showed at the tips.
- The star's glow used to fill it with flat yellow. `glow_inside` on its panel
  keeps most of the glow around it once it has arrived, so its paint shows.

**The logo as a picture.** `Docs/Logo/golem_logo_watercolour.png` is the same
lettering on transparency, about 3840 pixels wide, drawn from the logo's SVG
with the page's own materials. The game does not use it. After changing the
look, write it again (it needs a window, so not `--headless`):

```
Godot --path . --script tools/export_title_logo.gd -- [out.png] [scale]
```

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
