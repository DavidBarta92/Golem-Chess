"""Writes where each comic drawing sits on its canvas, for the lamp.

Every comic layer is a full 1919x1077 canvas with the drawing already in
place, so the drawing's own rectangle is not known until the pixels are read.
The story comic's lamp (Scripts/Story/ComicLamp.gd) lights the panel that is
drawing, and needs that rectangle at once. Reading it in the game costs about
55 ms a layer (a texture read back and scanned), which on a twelve-panel page
would hold the page back for over a second, so it is read here instead.

    python tools/build_comic_art_rects.py

writes Assets/Comic/comic_art_rects.json: every PNG in Assets/Comic (the
reveal debug images aside) mapped to [x, y, width, height] of its visible
pixels, in canvas pixels. generate_line_reveal_mask.py runs this by itself
after writing a mask into Assets/Comic; run it by hand after changing only a
colour layer. A layer missing from the file is measured in the game instead,
with a warning naming this script.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
COMIC_DIR = ROOT / "Assets" / "Comic"
OUT_PATH = COMIC_DIR / "comic_art_rects.json"
# Faint enough to be invisible on the page. Antialiased edges below it do not
# move the rectangle by more than a pixel or two.
ALPHA_THRESHOLD = 8


def used_rect(path: Path) -> list[int] | None:
    with Image.open(path) as image:
        if image.mode != "RGBA":
            image = image.convert("RGBA")
        alpha = image.getchannel("A")
        bbox = alpha.point(lambda value: 255 if value > ALPHA_THRESHOLD else 0).getbbox()
    if bbox is None:
        return None
    left, top, right, bottom = bbox
    return [left, top, right - left, bottom - top]


def build() -> int:
    rects: dict[str, list[int]] = {}
    for path in sorted(COMIC_DIR.glob("*.png")):
        if path.stem.endswith("_reveal_debug"):
            continue
        rect = used_rect(path)
        if rect is None:
            continue
        rects["res://" + path.relative_to(ROOT).as_posix()] = rect

    # One layer a line, so a redrawn panel shows up as one changed line in git.
    lines = [f"  {json.dumps(key)}: {json.dumps(rects[key])}" for key in sorted(rects)]
    text = "{\n" + ",\n".join(lines) + "\n}\n"
    OUT_PATH.write_bytes(text.encode("utf-8"))
    print(f"wrote {OUT_PATH.relative_to(ROOT).as_posix()} ({len(rects)} layers)")
    return 0


if __name__ == "__main__":
    sys.exit(build())
