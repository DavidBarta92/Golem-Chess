#!/usr/bin/env python3
"""Build the codex drawer's fill from its line art.

The Collection's codex drawer is drawn as lines only (Assets/drawer_line.png:
two walls on each side, open at the top, and the drawer's front along the
bottom). The game lays a paper fill under those lines, in the panel's colour,
and the fill has to reach the drawing's outer edge exactly, wobbles included.
This script writes that fill, Assets/drawer_fill.png: the same size as the
line art, white and opaque from the outermost line on the left to the
outermost line on the right, row by row, and nothing outside it.

  * A row's extent is its leftmost and rightmost line pixel. Each end is
    taken over the rows around it: the outermost of those that lie near the
    middle value there. A gap in a hand-drawn line (a row whose outer wall is
    missing, so its first line pixel is the inner wall's) is outvoted by its
    neighbours and does not cut a notch into the fill, while the drawer's
    front, wider than the walls, does not widen the walls' rows above it.
  * The rows above the first line (the walls start a little below the
    picture's top) take the first lined row's extent, so the fill runs up to
    the picture's top edge, under the top bar.

Re-run it after redrawing the drawer, then let the editor import the new file:

    python tools/build_drawer_fill.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
LINE_PATH = ROOT / "Assets" / "drawer_line.png"
FILL_PATH = ROOT / "Assets" / "drawer_fill.png"

# A pixel counts as line above this alpha.
LINE_ALPHA = 100
# Rows on each side whose ends are pooled: more than the longest gap in a
# hand-drawn wall.
POOL_ROWS = 10
# How far (px) a pooled row's end may lie from the pool's middle value.
SAME_SHAPE = 8


def pooled_end(ends: list[int | None], row: int, outermost) -> int | None:
    """One end of a row's fill: the outermost of the rows around it whose
    end lies near the middle value there."""
    pool = [ends[r] for r in range(row - POOL_ROWS, row + POOL_ROWS + 1)
            if 0 <= r < len(ends) and ends[r] is not None]
    if not pool:
        return None
    middle = sorted(pool)[len(pool) // 2]
    return outermost(end for end in pool if abs(end - middle) <= SAME_SHAPE)


def main() -> None:
    line = Image.open(LINE_PATH).convert("RGBA")
    width, height = line.size
    alpha = line.getchannel("A").load()

    extents: list[tuple[int, int] | None] = []
    for y in range(height):
        xs = [x for x in range(width) if alpha[x, y] > LINE_ALPHA]
        # A row with one stroke only (where a wall's top begins) is not an extent.
        if len(xs) < 2 or xs[-1] - xs[0] < width // 2:
            extents.append(None)
        else:
            extents.append((xs[0], xs[-1]))

    lined = [y for y, extent in enumerate(extents) if extent is not None]
    first, last = lined[0], lined[-1]

    fill = Image.new("RGBA", (width, height), (255, 255, 255, 0))
    pixels = fill.load()
    lefts = [extent[0] if extent is not None else None for extent in extents]
    rights = [extent[1] if extent is not None else None for extent in extents]
    for y in range(height):
        if y > last:
            break
        source = max(y, first)
        left = pooled_end(lefts, source, min)
        right = pooled_end(rights, source, max)
        if left is None or right is None:
            continue
        for x in range(left, right + 1):
            pixels[x, y] = (255, 255, 255, 255)

    fill.save(FILL_PATH)
    print(f"wrote {FILL_PATH.relative_to(ROOT)}: rows {0}..{last}, first lined row {first}")


if __name__ == "__main__":
    main()
