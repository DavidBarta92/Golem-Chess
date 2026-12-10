# The light on the pieces' backs

When a light flashes on the board (a stamp is affixed, a crown lands, the
winning step), the player's own pieces around it catch it. Their backs turn
from blue to the warm, light colours of the front views, on the side that
faces the light:

| Where the light is, seen from the piece | What turns light |
| --- | --- |
| on the square behind it (nearer the viewer) | the whole back, but its edges |
| beside it | that side, about a third of the figure |
| diagonally behind | most of the back, the far edge stays blue |
| beyond it (further from the viewer) | only the top of the head and shoulders |
| two squares away | less of the figure; three, a little; four, nothing |

A piece standing between a figure and the light, of either side, shades it:
its shadow climbs the figure's back from the foot. A piece as tall as the
figure, right on the line between them, leaves only the head lit; a shorter
one leaves more; one the line only grazes (a knight's move away) shades the
foot. A light on a neighbouring square has nothing between, so it is never
shaded. The user asked for this on 2026-12-08: "at least not the middle".

A weaker or farther light lights *less* of the figure, never a paler copy of
it: blue and peach half mixed is grey. So as a flash rises and dies down the
light part spreads out of the side facing it and draws back into it, ragged at
the edge like a wash. The user approved the look on mock-ups on 2026-12-08.

Only back views have a lit copy, so the opponent's pieces (front views) stay as
they are, and so do drawings and mod art.

## Files

| | |
| --- | --- |
| `<name>_back_lit.svg`, `golem_back_lit.png` | the lit copy of each back view: colours only |
| `<name>_back_svg_shape.png`, `golem_back_png_shape.png` | which way each part of the figure faces, plus noise |
| `tools/build_lit_backs.py` | builds both from the back views |
| `Shaders/piece_backlight.gdshader` | shows the lit copy where the surface faces the light |
| `Scripts/MatchView/PieceBacklight.gd` | follows the lights, lays the copies on the pieces, all the numbers |

They sit next to the back view they belong to (`Assets/`,
`Assets/pieces/SVG/`). A shape map's name keeps its back view's extension
because `golem_back.png` (the bare golem on the board) and `golem_back.svg`
(the placeholder for stamps without art) share a name but not a canvas.

**After a back view is redrawn, recoloured or resized**, run
`python tools/build_lit_backs.py` and let Godot import the new files. The
lit copy and the shape map have to match their back view canvas for canvas, or
the light lands beside the figure. The tool needs Godot to draw the SVGs
(`GODOT` names the console executable if it is elsewhere). A new back view gets
its light only once it is in the tool's lists (`OLD`, `NEW`) and built.

`golem_back_lit.png` and the shape maps have mipmaps on in their `.import`,
like `golem_back.png`, so they do not shimmer at the size a piece is drawn. A
new file imports without them: turn them on.

## How it works

`PieceEffectAnimator.create_attach_point_light` hands every flash light to the
`PieceBacklight` node (made on the first one, under the board, kept for the
match). Each frame while a light lives, it takes the light's energy against
`ATTACH_POINT_LIGHT_ENERGY` as its strength, scales it by the distance in
squares, and for every own piece picks the strongest light. The direction
comes from the squares, as the player sees the board, black's view turned
round. The piece on the light's own square is left alone: it has its own
glow.

The lit copy is a child sprite of the piece, first among its layers, so the
crown, the ice and the shield stay on top of it. It goes over the shade that a
piece in front of a flash gets, because against the light the dark figure's
rim should shine. The flash's own warm light on the pieces does not reach the
copy (`light_mask` 0): added to the peach it washed it out to white.

The shape map treats the figure as a pillow blown up from its outline: rounded
for 0.3 of its width in from the edge, flat inside. Red and green are the
slope, blue a soft noise. The shader lights a pixel where
`dot(normal, light) + noise` passes `EDGE_LOW`–`EDGE_HIGH`. A weaker light
raises that threshold (`WEAK_SHIFT`), and a light beyond the figure lowers it
(`BEYOND_DROP`).

For the shadow, every piece on the board this frame is a possible shade (the
board keeps a holder on every square; an empty one has no picture). A piece
counts as far as its middle stands near the straight line from the figure's
square to the light's, between them: fully within `SHADOW_ASIDE_FULL` squares
of it, not at all past `SHADOW_ASIDE_NONE`. Its shadow is `SHADOW_REACH` of its
own figure's height, times how much it counts; the highest of several wins.
The pictures are all fitted to one height but leave different room above the
figure (the bare golem a third of it), so the figure's top and bottom are read
off the picture's alpha the first time a piece casts or catches a shadow in a
match. The shader takes the shadow's top as a line across the picture and
hides the lit copy below it, the edge ragged with the same noise.

A rim lit all round a shaded middle was tried first on mock-ups: it read as a
line drawn inside the figure, not as light, so the shadow rises from the foot.

## Tuning

All in `PieceBacklight.gd`:

- **`EDGE_LOW` and `EDGE_HIGH`** set how sharp the edge is: 0.42–0.52 as in
  the approved mock-up. Keep the band no wider than the noise. The flat middle
  of a figure faces every way alike, and a wide band would pass all of it
  through a grey half mix at once as a flash rises and falls.
- **`WEAK_SHIFT`** sets how much less a weak light lights.
- **`BEYOND_DROP`** sets how wide the rim of a light beyond is.
- **`NOISE_AMOUNT`** sets how ragged the edge is.
- **`NEAR_DISTANCE`, `FALLOFF` and `MIN_STRENGTH`** set how far a light
  reaches.
- **`LIGHT_RISE`, `BEYOND_RISE`, `BEYOND_DEPTH` and `SIDE_LEAN`** set where the
  light comes from.
- **`SHADOW_REACH`** sets how high a shadow climbs: at 0.75 a figure as tall
  as the shading piece keeps its head lit, at 1 it would be all dark.
- **`SHADOW_ASIDE_FULL` and `SHADOW_ASIDE_NONE`** set how far beside the line a
  piece still shades. A knight's move away the line passes 0.45 squares beside
  the pieces it crosses between; a diagonal neighbour stands 0.7 beside it.
- **`SHADOW_BAND` and `SHADOW_NOISE`** set how soft and how ragged the shadow's
  edge is.

A new kind of flash joins by calling `watch()` on the node with its light,
square and full energy (see `PieceEffectAnimator.watch_backlight`).
