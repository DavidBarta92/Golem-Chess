# Foil prints

A foil print is a `StampPrint` with `variant_id = "foil"` and a `foil_style`
(`Scripts/FoilStyle.gd`). Prints live in `StampPrints/<Set>/`, one
`<stamp_code>_foil.tres` per stamp, and the styles in `FoilStyles/`. A print
drops from a pack only if that pack lists it in `possible_stamp_prints` (see
[PACK_OPENING.md](../PackOpening/PACK_OPENING.md), *Rarity*), so a new foil
goes into every pack that holds its stamp.

**One look for a whole set.** All the foils of a set point to the same
`FoilStyle`, so it is changed for the whole set in one file, and a foil that
looks like another set's never shows which set it is.

| set | style | area | what it does to the print |
| --- | --- | --- | --- |
| Courtyard | `rainbow_white` | white parts | its own art, white lines on black (`<name>_1_foil.png`), black squares, white name and markers; the rainbow runs on the white |
| Structures | `art_rainbow` | printed square | nothing else: the stamp's own art, square and lettering under a pale rainbow film whose pattern is the stamp's own art |
| Animals | `animals_glitter` | printed square | nothing else: glitter dust on the square's colour round the art's window, and on the scribbled lines of the print's `foil_mask` (`<code>_foil.png`) |

**Only on the print.** A foil over the stamp (`FoilStyle.Area.PRINTED_SQUARE`)
covers the printed square, the art and the lettering on it, and the art's round
window where it reaches past the square at the sides; the white perforated
paper round them stays bare. The overlays (`Shaders/stamp_foil_tint.gdshader`,
`stamp_foil_shine.gdshader`) read the square layer's own shape
(`Assets/stamp_square_mask.svg`) through the ink blot's wandering edge, which
only bites into the shape, as the square does; reading only the wandered shape
let the foil reach a few pixels past the square, since the overlays have no
texture of their own to hold it in. The art's window is the role's mask, the
same one the art layer cuts the art with.

## Structures

The new Structures stamps are pixel pictures (dither, checkerboards, mazes, flat
blocks), and each foil takes its pattern from its own picture: `art_rainbow`
has `pattern_from_art` on, so the stamp's art is the height map, laid over the
stamp exactly where the art layer lays it (the same cover fit), and its pattern
runs on over the square beyond the round window. A picture's colours become
heights along the direction its own colours differ most in
(`StampVisual._get_art_height_axis`, worked out once per art from a 48 × 60
nearest-neighbour copy, spread from its 2nd to its 98th percentile, lighter
higher), so a cyan and green picture gets two heights as surely as a yellow and
purple one, and every block of colour catches the rainbow at its own phase as
the stamp tilts. A redrawn art changes its foil by itself. A stamp with no art
yet has no pattern (the style has no fallback `height_map`), only the plain
bands; any style with `pattern_from_art` uses its `height_map` there.

`art_rainbow` is the pale rainbow (rose, amber, green, blue, violet) of the
earlier rounds, at tint 0.45, shine 0.12 and bend 0.6. Gold is left out on
purpose: the pack opening's gold belongs to full art.

Earlier rounds, unused now: `jewel_rose_window` (a rose window over the art's
circle, one pattern for all), `silver_rose_window` and `silver_ashlar`, with
their height maps `Assets/FoilPatterns/rose_window.png` and `ashlar.png`.

## Animals

Glitter dust, after the user's brief, in two places: the scribbled lines of each
stamp's art, and the square's own colour round the art's window. The flakes
flash in the colour beneath them at full brightness, whitened a little
(`glitter_white`), so a dark blue glints bright blue and orange glints gold;
adding plain white light made the lines read as white pencil. Nothing else
changes: `animals_glitter` has no tint, no shine and no bands of colour.

- **Lines.** A print's `foil_mask` is a picture the size of the art, the art's
  loose lines on their own (`Assets/Stamps/Animals/<code>_foil.png`, drawn by
  the user), laid exactly where the art lies and cut to the art's window. Its
  lines keep their colour between flashes. `line_glitter`: flakes every
  `line_glitter_size` stamp pixels (2), each flashing as the tilt passes the way
  it faces, and every seventh cell or so a four-pointed star whose centre sits
  on a line. `line_gloss`: a narrow highlight, twice as dense as the bands and
  quicker, caught grain by grain, so it glitters instead of sliding like enamel.
- **The square.** `square_glitter` (0.7): flakes every `square_glitter_size`
  stamp pixels (2.5) over the printed square, kept off the art's window, in the
  square's two colours spread as `stamp_square_gradient.gdshader` spreads them.
  They fall over the name and the number too.
- All of it is `Shaders/foil.gdshaderinc` (`foil_line_light`,
  `foil_square_light`), drawn on the shine overlay.
- **A new `_foil.png`.** Save it next to the art as `<code>_foil.png`, the same
  size as the art, lines on transparency; then set it as the Foil Mask of
  `StampPrints/Animals/<code>_foil.tres`. A foil print without one has glitter
  on its square only. Bear and fox have theirs.
- Tried and dropped: a restrained varnish gloss with brush marks in it (a
  height map of brush strokes bending a soft highlight); the user did not want
  it.

## Moving with the tilt

A foil's colours, its glitter and the stamps' shimmers (the markers' and a full
art's) follow how the stamp faces the light, never how long it has moved.
Tilted one way the colours move, tilted back they come back, and a stamp tilted
the same way always shows the same colours.

- **The view.** `StampVisual._get_sheen_view` makes it every frame and passes it
  on only when it changes, as `foil_view` to the foil and `sheen_view` to the
  shimmers (`Shaders/sheen_view.gdshaderinc`). It is the stamp's tilt (the face
  shader's `x_rot`/`y_rot`, set by the hover, the drag and the sway), with a
  hover's full tilt to one side counted as 1 and right and down positive. On top
  of that comes a little of the stamp's place on the screen (`SHEEN_SCREEN_SHIFT`),
  as if under one lamp, so a stamp flying across the board changes colour on the
  way and two stamps side by side differ slightly.
- **A tilt any way shows.** Tilted across its bands, a stamp slides them; tilted
  along them, it turns them about its middle (`FOIL_TURN`). A slide alone would
  leave one tilt still, and for a style whose bands run across the stamp that
  would be the common sideways one.
- **Glitter.** Each glitter point is a flake facing its own way, and it flashes as
  the tilt passes that way, so tilting back lights the same flakes again.
- **Strength.** `FoilStyle.speed` is how many gradient runs the colours move from
  a flat stamp to one fully tilted to one side. A quick drag tilts a stamp up to
  46°; past a hover's tilt such steeper tilts count less and less
  (`SHEEN_TILT_SOFT_LIMIT`), so a fast drag does not race through the rainbow.
- **Snapshots.** A snapshot of a stamp (the burn) keeps the view the stamp had
  (`hold_sheen_view`), so its foil does not jump.
- The pack's own foil (`Scenes/Pack3DView.gd`, `foil_tilt_offset`) already
  followed the pack's tilt the same way.

## Tuning

- Keep `tint_strength` under about 0.5 and `pattern_bend` under about 0.6. Above
  that the pattern's hard edges (joints, leading, a pixel picture's blocks) stop
  reading as light on the foil and read as a picture over the stamp, and the
  markers lose their contrast.
- The height maps are made by `tools/generate_foil_patterns.py`
  (`python tools/generate_foil_patterns.py rose_window` writes only that one; one
  generator walks every pattern in order, so the others come out the same).
  A hand-drawn grayscale image can replace any of them.
- A resting stamp's foil stands still, so judge a style by moving the cursor over
  a stamp and back, and by dragging one, not on a resting stamp.
