"""Builds the lit back views: a warm, light copy of every piece's back view, for
the light that flashes behind the pieces.

    python tools/build_lit_backs.py                 every back view the game uses
    python tools/build_lit_backs.py --preview DIR   write the copies into DIR instead

Writes <name>_back_lit.svg next to each <name>_back.svg, and
Assets/golem_back_lit.png from Assets/golem_back.png (the bare golem on the
board is that picture, not the SVG). Run it again after a back view is redrawn,
recoloured or resized: a lit copy has to match its back view shape for shape and
canvas for canvas, or the light lands beside the figure. Afterwards let Godot
import the new files (the editor, or a headless --import).

Only colours change. A back view is blue: navy lines and creases, blue surfaces,
a few light warm rims. Blues, violets and the dark muddy warm tones are mapped
by their lightness onto RAMP, which is taken from the front views (navy -> rose,
blue -> the yellowish peach #fcddb8, light blue -> cream). Colours that are
already light and warm are lifted WARM_LIFT of the way towards WARM_WHITE, so the
old highlights stay the brightest part of the lit copy. In an SVG only the fills
in its <style> are rewritten; the PNG is mapped pixel by pixel the same way.
"""

import argparse
import os
import re
import sys

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "Assets")
OLD = ["assassin", "bishop", "duke", "golem", "king", "knight", "lance", "soldier"]
NEW = ["archer", "berserk", "golden_general", "monk", "prince", "silver_general",
       "skirmisher", "the_golem", "wardrummer", "warlord"]
SVGS = ([os.path.join(ASSETS, n + "_back.svg") for n in OLD]
        + [os.path.join(ASSETS, "pieces", "SVG", n + "_back.svg") for n in NEW])
GOLEM_PNG = os.path.join(ASSETS, "golem_back.png")

# lightness (0-1) -> colour, for the cool tones and the dark warm ones
RAMP = [
    (0.05, "#b45f79"),
    (0.21, "#e48f9c"),   # navy lines and creases
    (0.29, "#f4a8a8"),   # mid blue
    (0.37, "#fcddb8"),   # the main blue surfaces
    (0.45, "#fde9cf"),   # light blue
    (0.62, "#fdf0e2"),   # pale violet
]
WARM_LIFT = 0.30
WARM_WHITE = np.array([255, 249, 240], float)
WARM_LIGHT_MIN = 0.62    # warm colours at least this light are highlights, lifted rather than mapped

STYLE_FILL = re.compile(r"(\.cls-\d+\s*\{\s*fill:\s*)(#[0-9a-fA-F]{6})")


def to_rgb(hex_colour):
    return np.array([int(hex_colour[i:i + 2], 16) for i in (1, 3, 5)], float)


RAMP_L = np.array([stop[0] for stop in RAMP])
RAMP_RGB = np.array([to_rgb(stop[1]) for stop in RAMP])


def lightness(rgb):
    return (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]) / 255.0


def map_rgb(rgb):
    """(..., 3) colours 0-255 -> their lit colours."""
    light = lightness(rgb)
    out = np.empty_like(rgb)
    for k in range(3):
        out[..., k] = np.interp(light, RAMP_L, RAMP_RGB[:, k])
    warm_light = (rgb[..., 0] >= rgb[..., 2]) & (light >= WARM_LIGHT_MIN)
    lifted = rgb + (WARM_WHITE - rgb) * WARM_LIFT
    out[warm_light] = lifted[warm_light]
    return np.clip(np.round(out), 0, 255)


def map_hex(hex_colour):
    r, g, b = map_rgb(to_rgb(hex_colour)[None])[0].astype(int)
    return f"#{r:02x}{g:02x}{b:02x}"


def lit_path(path, preview_dir):
    stem, ext = os.path.splitext(path)
    out = stem + "_lit" + ext
    return os.path.join(preview_dir, os.path.basename(out)) if preview_dir else out


def build_svg(path, preview_dir):
    with open(path, encoding="utf-8", newline="") as f:
        text = f.read()
    if not STYLE_FILL.search(text):
        raise SystemExit(f"{path}: no class fills in its <style>")
    out = lit_path(path, preview_dir)
    with open(out, "w", encoding="utf-8", newline="") as f:
        f.write(STYLE_FILL.sub(lambda m: m.group(1) + map_hex(m.group(2)), text))
    return out


def build_png(path, preview_dir):
    pixels = np.asarray(Image.open(path).convert("RGBA")).astype(float)
    lit = np.concatenate([map_rgb(pixels[..., :3]), pixels[..., 3:]], axis=2).astype(np.uint8)
    out = lit_path(path, preview_dir)
    Image.fromarray(lit, "RGBA").save(out, optimize=True)
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--preview", metavar="DIR", help="write the lit copies into DIR")
    args = parser.parse_args()
    if args.preview:
        os.makedirs(args.preview, exist_ok=True)
    for path in SVGS:
        print("wrote", os.path.relpath(build_svg(path, args.preview), ROOT))
    print("wrote", os.path.relpath(build_png(GOLEM_PNG, args.preview), ROOT))


if __name__ == "__main__":
    main()
