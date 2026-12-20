"""Builds the lit back views: a warm, light copy of every piece's back view, and
the shape map that says which part of it a light reaches (PieceBacklight).

    python tools/build_lit_backs.py                 every back view the game uses
    python tools/build_lit_backs.py --preview DIR   write the files into DIR instead

Writes <name>_back_lit.svg and <name>_back_svg_shape.png next to each
<name>_back.svg, and Assets/golem_back_lit.png and golem_back_png_shape.png
from Assets/golem_back.png (the bare golem on the board is that picture; the
SVG of the same name is the placeholder for stamps without art, on another
canvas, so a shape map's name keeps its back view's extension). Run it again after a back view is redrawn, recoloured or resized: both
have to match their back view canvas for canvas, or the light lands beside the
figure. Afterwards let Godot import the new files (the editor, or a headless
--import). The shape maps need Godot to draw the SVGs: GODOT names the console
executable if it is not where GODOT_DEFAULT says.

Only colours change. A back view is blue: navy lines and creases, blue surfaces,
a few light warm rims. Blues, violets and the dark muddy warm tones are mapped
by their lightness onto RAMP, which is taken from the front views (navy -> rose,
blue -> the yellowish peach #fcddb8, light blue -> cream). Colours that are
already light and warm are lifted WARM_LIFT of the way towards WARM_WHITE, so the
old highlights stay the brightest part of the lit copy. In an SVG only the fills
in its <style> are rewritten; the PNG is mapped pixel by pixel the same way.

The shape map treats the figure as a pillow blown up from its outline: rounded
near the edges (PILLOW_RADIUS of its width deep), flat inside. Red and green are
the surface's slope (x right, y down, 0.5 = facing the viewer), blue a soft
noise that makes the edge of the lit part ragged, like a wash. Outside the
figure the slope of the nearest edge carries on, so filtering at the outline
never finds a flat, lit-looking normal there. The noise is seeded by the file
name: a rerun writes the same files.
"""

import argparse
import os
import re
import subprocess
import sys
import tempfile
import zlib

import numpy as np
from PIL import Image
from scipy import ndimage

sys.dont_write_bytecode = True

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "Assets")
# OLD are in Assets/, NEW in Assets/pieces/SVG/
OLD = ["assassin", "bicycle", "bishop", "bombard", "castle", "duke", "fortress", "gate",
       "golem", "king", "knight", "lance", "mantlet", "shrine", "soldier", "temple",
       "tortoise", "trebuchet", "war_chariot"]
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

# the shape map: its height in pixels (its width keeps the canvas's shape), the
# pillow's depth as a share of the figure's width, how much it is smoothed (a
# share of that depth), and how coarse the noise is (a share of the height)
SHAPE_HEIGHT = 320
PILLOW_RADIUS = 0.30
PILLOW_SMOOTH = 0.05
NOISE_SIGMA = 1.0 / 30.0
NOISE_SCALE = 8.0        # blue = 0.5 + noise / NOISE_SCALE (noise has a deviation of 1); PieceBacklight.NOISE_SCALE
SOLID_ALPHA = 0.3        # thinner than this is a hairline seam between two shapes, not a gap in the figure

GODOT_DEFAULT = "C:/Program Files/Godot/Godot_v4.7.2-stable_win64_console.exe"
RENDER_SCRIPT = """extends SceneTree
func _initialize():
	var args := OS.get_cmdline_user_args()
	for i in range(1, args.size()):
		var image := Image.new()
		if image.load_svg_from_string(FileAccess.get_file_as_string(args[i]), 1.0) != OK:
			printerr("cannot draw ", args[i])
			continue
		image.save_png(args[0] + "/%d.png" % i)
	quit()
"""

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


def shape_path(path, preview_dir):
    stem, ext = os.path.splitext(path)
    out = stem + "_" + ext[1:] + "_shape.png"
    return os.path.join(preview_dir, os.path.basename(out)) if preview_dir else out


def draw_alphas(svg_paths):
    """Each SVG's alpha (0-1), drawn by Godot the way the game imports it."""
    godot = os.environ.get("GODOT", GODOT_DEFAULT)
    with tempfile.TemporaryDirectory() as tmp:
        with open(os.path.join(tmp, "project.godot"), "w", encoding="utf-8") as f:
            f.write('config_version=5\n[application]\nconfig/name="draw"\n')
        with open(os.path.join(tmp, "draw.gd"), "w", encoding="utf-8") as f:
            f.write(RENDER_SCRIPT)
        fwd = lambda p: p.replace("\\", "/")
        subprocess.run([godot, "--headless", "--path", fwd(tmp), "--script", fwd(os.path.join(tmp, "draw.gd")),
                        "--", fwd(tmp)] + [fwd(p) for p in svg_paths], check=True, capture_output=True)
        alphas = []
        for i, path in enumerate(svg_paths, start=1):
            drawn = os.path.join(tmp, f"{i}.png")
            if not os.path.exists(drawn):
                raise SystemExit(f"{path}: Godot could not draw it")
            alphas.append(np.asarray(Image.open(drawn).convert("RGBA"))[..., 3].astype(float) / 255.0)
        return alphas


def build_shape(alpha, path, preview_dir):
    height, width = alpha.shape
    size = (max(1, round(width * SHAPE_HEIGHT / height)), SHAPE_HEIGHT)
    alpha = np.asarray(Image.fromarray(np.round(alpha * 255).astype(np.uint8)).resize(size, Image.LANCZOS)) / 255.0
    solid = ndimage.binary_fill_holes(alpha > SOLID_ALPHA)
    if not solid.any():
        raise SystemExit(f"{path}: nothing drawn")
    columns = np.nonzero(solid.any(axis=0))[0]
    radius = PILLOW_RADIUS * (columns[-1] - columns[0] + 1)
    depth = np.clip(ndimage.distance_transform_edt(solid) / radius, 0.0, 1.0)
    pillow = np.sqrt(np.clip(1.0 - (1.0 - depth) ** 2, 0.0, 1.0)) * radius
    pillow = ndimage.gaussian_filter(pillow, radius * PILLOW_SMOOTH)
    slope_y, slope_x = np.gradient(pillow)
    normal = np.dstack([-slope_x, -slope_y, np.ones_like(pillow)])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    _, (near_y, near_x) = ndimage.distance_transform_edt(~solid, return_indices=True)
    normal = normal[near_y, near_x]
    rng = np.random.default_rng(zlib.crc32(os.path.basename(path).encode()))
    noise = ndimage.gaussian_filter(rng.standard_normal(alpha.shape), NOISE_SIGMA * SHAPE_HEIGHT)
    noise /= noise.std()
    rgb = np.dstack([0.5 + 0.5 * normal[..., 0], 0.5 + 0.5 * normal[..., 1], 0.5 + noise / NOISE_SCALE])
    out = shape_path(path, preview_dir)
    Image.fromarray(np.round(np.clip(rgb, 0.0, 1.0) * 255).astype(np.uint8), "RGB").save(out, optimize=True)
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--preview", metavar="DIR", help="write the files into DIR")
    args = parser.parse_args()
    if args.preview:
        os.makedirs(args.preview, exist_ok=True)
    for path in SVGS:
        print("wrote", os.path.relpath(build_svg(path, args.preview), ROOT))
    print("wrote", os.path.relpath(build_png(GOLEM_PNG, args.preview), ROOT))
    for path, alpha in zip(SVGS, draw_alphas(SVGS)):
        print("wrote", os.path.relpath(build_shape(alpha, path, args.preview), ROOT))
    golem_alpha = np.asarray(Image.open(GOLEM_PNG).convert("RGBA"))[..., 3].astype(float) / 255.0
    print("wrote", os.path.relpath(build_shape(golem_alpha, GOLEM_PNG, args.preview), ROOT))


if __name__ == "__main__":
    main()
