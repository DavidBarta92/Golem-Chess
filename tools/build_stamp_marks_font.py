#!/usr/bin/env python3
"""Builds Fonts/StampMarks.ttf, the small font of signs printed on the stamps.

It holds one glyph for now: the hourglass raised after a stamp's duration, like
the currency after a stamp's price (StampVisual.gd, DurationLabel/UnitLabel). It
sits on U+29D7 (BLACK HOURGLASS), which reads in the editor; U+231B is left out,
as that one is drawn as a colour emoji wherever a font lacks it.

The hourglass is one filled outline: a plate on top and below, wider than the
glass, and between them the glass narrowing to a short neck. Its sides are bowed
outwards a little (BULGE), so it reads as a glass, not as two triangles.

Run from the project root (needs fontTools: python -m pip install fonttools):

    python tools/build_stamp_marks_font.py                 # into Fonts/
    python tools/build_stamp_marks_font.py --bulge 0.5 --out DIR

A new or changed file needs Godot to import it (open the editor, or run it
with --headless --import).
"""

import argparse
import os

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

UNITS_PER_EM = 1000
ASCENT = 800
DESCENT = 200

# The hourglass, in font units from its bottom left corner.
HEIGHT = 720
WIDTH = 470
PLATE = 72  # each plate's thickness
GLASS_INSET = 48  # how far in from the plates' ends the glass starts
NECK_WIDTH = 64
NECK_HEIGHT = 44
# How far the sides bow out, as a share of the way from the straight line between
# the glass's rim and its neck to the outer corner of that rim's height: 0 is two
# triangles, 1 a round bulb.
BULGE = 0.35
SIDE_BEARING = 40

HOURGLASS_CODEPOINT = 0x29D7


def _side_control(rim, neck, bulge):
    """The quadratic control point for a side from the rim to the neck."""
    middle = ((rim[0] + neck[0]) * 0.5, (rim[1] + neck[1]) * 0.5)
    # Bowing out: towards the rim's own side, at the neck's height.
    outer = (rim[0], neck[1])
    return (middle[0] + (outer[0] - middle[0]) * bulge, middle[1] + (outer[1] - middle[1]) * bulge)


def draw_hourglass(pen, bulge):
    x0 = SIDE_BEARING
    left, right = x0, x0 + WIDTH
    glass_left, glass_right = left + GLASS_INSET, right - GLASS_INSET
    centre = x0 + WIDTH * 0.5
    neck_left, neck_right = centre - NECK_WIDTH * 0.5, centre + NECK_WIDTH * 0.5
    middle = HEIGHT * 0.5
    neck_top, neck_bottom = middle + NECK_HEIGHT * 0.5, middle - NECK_HEIGHT * 0.5
    top_rim, bottom_rim = HEIGHT - PLATE, PLATE

    def q(rim, neck):
        return tuple(round(v) for v in _side_control(rim, neck, bulge))

    # Clockwise, as TrueType fills: across the top, down the right, back along the
    # bottom, up the left.
    pen.moveTo((left, HEIGHT))
    pen.lineTo((right, HEIGHT))
    pen.lineTo((right, top_rim))
    pen.lineTo((glass_right, top_rim))
    pen.qCurveTo(q((glass_right, top_rim), (neck_right, neck_top)), (round(neck_right), round(neck_top)))
    pen.lineTo((round(neck_right), round(neck_bottom)))
    pen.qCurveTo(q((glass_right, bottom_rim), (neck_right, neck_bottom)), (glass_right, bottom_rim))
    pen.lineTo((right, bottom_rim))
    pen.lineTo((right, 0))
    pen.lineTo((left, 0))
    pen.lineTo((left, bottom_rim))
    pen.lineTo((glass_left, bottom_rim))
    pen.qCurveTo(q((glass_left, bottom_rim), (neck_left, neck_bottom)), (round(neck_left), round(neck_bottom)))
    pen.lineTo((round(neck_left), round(neck_top)))
    pen.qCurveTo(q((glass_left, top_rim), (neck_left, neck_top)), (glass_left, top_rim))
    pen.lineTo((left, top_rim))
    pen.closePath()


def build(path, bulge):
    builder = FontBuilder(UNITS_PER_EM, isTTF=True)
    builder.setupGlyphOrder([".notdef", "hourglass"])
    builder.setupCharacterMap({HOURGLASS_CODEPOINT: "hourglass"})
    pen = TTGlyphPen(None)
    draw_hourglass(pen, bulge)
    builder.setupGlyf({".notdef": TTGlyphPen(None).glyph(), "hourglass": pen.glyph()})
    builder.setupHorizontalMetrics({
        ".notdef": (UNITS_PER_EM // 2, 0),
        "hourglass": (WIDTH + SIDE_BEARING * 2, SIDE_BEARING),
    })
    builder.setupHorizontalHeader(ascent=ASCENT, descent=-DESCENT)
    builder.setupNameTable({
        "familyName": "Stamp Marks",
        "styleName": "Regular",
        "copyright": "Drawn for Golem Chess",
    })
    builder.setupOS2(
        sTypoAscender=ASCENT, sTypoDescender=-DESCENT, sTypoLineGap=0,
        usWinAscent=ASCENT, usWinDescent=DESCENT,
    )
    builder.setupPost()
    builder.save(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--bulge", type=float, default=BULGE)
    parser.add_argument("--out", default="Fonts")
    parser.add_argument("--name", default="StampMarks.ttf")
    args = parser.parse_args()
    os.makedirs(args.out, exist_ok=True)
    path = os.path.join(args.out, args.name)
    build(path, args.bulge)
    print(path)


if __name__ == "__main__":
    main()
