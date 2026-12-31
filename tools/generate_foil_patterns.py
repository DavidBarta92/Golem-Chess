#!/usr/bin/env python3
"""Generate the grayscale height maps behind the foil styles (FoilStyles/*.tres).

Light is high, dark is low; Shaders/foil.gdshaderinc shifts the foil's colour bands
by the height, so the pattern shows up as the bands bend around it. Writes 512x512
grayscale PNGs into Assets/FoilPatterns/:

    cracked_ice.png  shards with their own tilt and dark cracks between them (tiles)
    starlight.png    scattered four-pointed stars over a faint grain (tiles)
    waves.png        rings rippling out from the middle (centred, one tile per stamp)
    sunburst.png     rays fanning out from the middle (centred, one tile per stamp)
    ashlar.png       dressed stone blocks in courses, each its own tilt (tiles)
    rose_window.png  a rose window filling the art's round window (centred, one tile per stamp)

Any of them can be swapped for a hand-drawn grayscale image of any size.

Usage:
    python tools/generate_foil_patterns.py            # all of them
    python tools/generate_foil_patterns.py ashlar     # only the ones named
"""
import os
import sys
import numpy as np
from PIL import Image

SIZE = 512
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "Assets", "FoilPatterns")


def grid():
    coords = (np.arange(SIZE) + 0.5) / SIZE
    return np.meshgrid(coords, coords)  # x, y in 0..1


def wrapped_delta(a, b):
    """Shortest offset from b to a on a torus of size 1, so tiling patterns join up."""
    d = a - b
    return d - np.round(d)


def cracked_ice(rng):
    x, y = grid()
    count = 34
    seeds = rng.random((count, 2))
    base = rng.uniform(0.15, 0.85, count)
    tilt = rng.normal(0.0, 1.0, (count, 2))
    tilt /= np.linalg.norm(tilt, axis=1, keepdims=True)
    slope = rng.uniform(0.8, 2.0, count)

    dists = np.empty((count, SIZE, SIZE))
    deltas = np.empty((count, 2, SIZE, SIZE))
    for i, (sx, sy) in enumerate(seeds):
        dx, dy = wrapped_delta(x, sx), wrapped_delta(y, sy)
        deltas[i] = (dx, dy)
        dists[i] = np.hypot(dx, dy)
    order = np.argsort(dists, axis=0)
    nearest, second = order[0], order[1]
    d1 = np.take_along_axis(dists, nearest[None], 0)[0]
    d2 = np.take_along_axis(dists, second[None], 0)[0]

    # Each shard is a tilted plane, so the bands run across it at its own angle.
    dx = np.take_along_axis(deltas[:, 0], nearest[None], 0)[0]
    dy = np.take_along_axis(deltas[:, 1], nearest[None], 0)[0]
    height = base[nearest] + (dx * tilt[nearest, 0] + dy * tilt[nearest, 1]) * slope[nearest]
    height = np.clip(height, 0.0, 1.0)
    crack = np.clip((d2 - d1) / 0.006, 0.0, 1.0)
    return height * (0.25 + 0.75 * crack)


def starlight(rng):
    x, y = grid()
    height = rng.random((SIZE, SIZE)) * 0.06
    for _ in range(170):
        sx, sy = rng.random(2)
        radius = rng.uniform(0.0025, 0.009)
        brightness = rng.uniform(0.45, 1.0)
        dx, dy = wrapped_delta(x, sx), wrapped_delta(y, sy)
        core = np.exp(-(dx * dx + dy * dy) / (2.0 * radius * radius))
        ray_len = radius * rng.uniform(3.0, 6.0)
        rays = (np.exp(-(dy / (radius * 0.25)) ** 2) * np.exp(-(dx / ray_len) ** 2)
                + np.exp(-(dx / (radius * 0.25)) ** 2) * np.exp(-(dy / ray_len) ** 2))
        height = np.maximum(height, brightness * np.clip(core + rays * 0.55, 0.0, 1.0))
    return height


def waves(rng):
    x, y = grid()
    dx, dy = x - 0.5, y - 0.5
    radius = np.hypot(dx, dy)
    angle = np.arctan2(dy, dx)
    # The wobble fades in away from the middle, where it would pinch the rings into a star.
    wobble = (0.012 * np.sin(angle * 5.0 + 0.7) + 0.008 * np.sin(angle * 9.0 + 2.1)) * np.clip(radius / 0.2, 0.0, 1.0)
    rings = 0.5 + 0.5 * np.sin((radius + wobble) * 2.0 * np.pi * 9.0)
    return rings ** 1.4


def sunburst(rng):
    x, y = grid()
    dx, dy = x - 0.5, y - 0.5
    radius = np.hypot(dx, dy)
    angle = np.arctan2(dy, dx)
    rays = 28
    turn = (angle / (2.0 * np.pi) + 0.5) * rays
    triangle = np.abs((turn % 1.0) * 2.0 - 1.0)
    height = triangle ** 0.8
    centre = np.clip(1.0 - radius / 0.05, 0.0, 1.0)
    return np.maximum(height, centre)


def ramp(edge0, edge1, value):
    t = np.clip((value - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def ashlar(rng):
    """Dressed stone in courses, every other course shifted by half a stone. Each
    block is a slightly domed face with its own tilt, so the bands step and turn
    from stone to stone; the joints are low and the arrises bevelled into them.
    Eight courses of four stones: at pattern_scale 1 about three stones span the
    stamp and eight courses its height."""
    x, y = grid()
    courses, stones = 8, 4
    stone_w, stone_h = SIZE / stones, SIZE / courses
    row = np.floor(y * courses).astype(int)
    xs = (x + (row % 2) * 0.5 / stones) % 1.0
    col = np.floor(xs * stones).astype(int)
    lx, ly = xs * stones - col, y * courses - row
    ids = row * stones + col
    count = courses * stones
    # Neighbours never share a level: a golden-ratio walk spread over the blocks.
    level = 0.32 + 0.5 * ((np.arange(count) * 0.618034 + rng.random()) % 1.0)
    rng.shuffle(level)
    tilt = rng.normal(0.0, 1.0, (count, 2))
    tilt /= np.linalg.norm(tilt, axis=1, keepdims=True)
    slope = rng.uniform(0.06, 0.16, count)
    face = (level[ids]
            + ((lx - 0.5) * tilt[ids, 0] * 2.0 + (ly - 0.5) * tilt[ids, 1]) * slope[ids]
            + 0.1 * (1.0 - (2.0 * lx - 1.0) ** 2) * (1.0 - (2.0 * ly - 1.0) ** 2))
    edge = np.minimum(np.minimum(lx, 1.0 - lx) * stone_w, np.minimum(ly, 1.0 - ly) * stone_h)
    joint = 0.06
    return joint + (face - joint) * ramp(2.5, 9.0, edge)


def rose_window(rng):
    """A rose window centred on the art's round window (Assets/basic_mask.svg: the
    circle at 0.5, 0.414 of the stamp, radius 0.327 of its height), for
    pattern_scale 1. Every pane of glass is flat at its own level, so each takes
    its own colour of the gradient, with thin leading between them: a hub, twelve
    pointed lights, twelve roundels and a rim. Outside the window the field is
    level, so the bands run plain over the margin and the name."""
    x, y = grid()
    cx, cy, radius = 0.5, 0.4145, 0.3265
    dx, dy = x - cx, y - cy
    r = np.hypot(dx, dy) / radius
    angle = np.arctan2(dy, dx) / (2.0 * np.pi) + 0.25  # 0 at the top
    lights = 12
    sector_pos = (angle % 1.0) * lights
    sector = np.floor(sector_pos).astype(int) % lights
    across = sector_pos - np.floor(sector_pos)  # 0..1 within a light
    lead_px = 2.2 / (radius * SIZE)  # the leading's half width, in window radii

    def level(i):
        return 0.3 + 0.62 * ((np.asarray(i) * 0.618034 + 0.137) % 1.0)

    height = np.full((SIZE, SIZE), 0.5)
    lead = np.zeros((SIZE, SIZE))

    hub = r < 0.2
    height[hub] = 0.95
    lead = np.maximum(lead, 1.0 - ramp(0.0, lead_px * 1.5, np.abs(r - 0.2)))

    # The lights: radial mullions between them, a pointed head at their top.
    head = 0.56 - 0.1 * np.abs(across - 0.5) * 2.0
    in_light = (r >= 0.2) & (r < head)
    height[in_light] = level(sector[in_light] * 2)
    mullion = np.minimum(across, 1.0 - across) * (2.0 * np.pi * r / lights)
    lead = np.maximum(lead, np.where((r > 0.2) & (r < head + 0.02),
                                     1.0 - ramp(0.0, lead_px * 1.5, mullion), 0.0))
    lead = np.maximum(lead, np.where((r > 0.25) & (r < 0.62),
                                     1.0 - ramp(0.0, lead_px * 1.5, np.abs(r - head)), 0.0))

    # The roundels, one over each light's head, half a light round from it.
    ring_band = (r >= head) & (r < 0.9)
    height[ring_band] = 0.42
    offset_pos = ((angle % 1.0) * lights + 0.5)
    roundel_sector = np.floor(offset_pos).astype(int) % lights
    roundel_angle = (np.floor(offset_pos) - 0.5 + 0.5) / lights
    rx = cx + np.cos((roundel_angle - 0.25) * 2.0 * np.pi) * radius * 0.74
    ry = cy + np.sin((roundel_angle - 0.25) * 2.0 * np.pi) * radius * 0.74
    roundel_r = np.hypot(x - rx, y - ry) / radius
    in_roundel = ring_band & (roundel_r < 0.14)
    height[in_roundel] = level(roundel_sector[in_roundel] * 2 + 1)
    lead = np.maximum(lead, np.where(ring_band, 1.0 - ramp(0.0, lead_px * 1.5, np.abs(roundel_r - 0.14)), 0.0))

    rim = (r >= 0.9) & (r < 1.0)
    height[rim] = 0.85
    for edge in (0.9, 1.0):
        lead = np.maximum(lead, 1.0 - ramp(0.0, lead_px * 1.5, np.abs(r - edge)))

    # A light dome on each pane, so the glass catches a sheen as the bands pass.
    inside = r < 1.0
    height[inside] += 0.05 * (1.0 - r[inside] ** 2)
    return height * (1.0 - lead) + 0.05 * lead


PATTERNS = (("cracked_ice", cracked_ice), ("starlight", starlight),
            ("waves", waves), ("sunburst", sunburst),
            ("ashlar", ashlar), ("rose_window", rose_window))


def save(name, height):
    image = Image.fromarray((np.clip(height, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "L")
    path = os.path.join(OUT_DIR, name + ".png")
    image.save(path, optimize=True)
    print("wrote", os.path.normpath(path))


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    wanted = set(sys.argv[1:])
    # One generator walked through every pattern in order, so each comes out the
    # same whichever are written.
    rng = np.random.default_rng(1977)
    for name, make in PATTERNS:
        height = make(rng)
        if not wanted or name in wanted:
            save(name, height)


if __name__ == "__main__":
    main()
