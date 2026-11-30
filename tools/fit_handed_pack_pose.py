#!/usr/bin/env python3
"""Fits a ComicPackHandover's start pose to a pack drawn in a comic panel.

Mark the drawn bag's four corners on the panel's art (1919x1077 canvas, in
pixels): top-left, top-right, bottom-right, bottom-left, as the pack's own
top is "top". The script finds the pose that puts the real pack's bag corners
on them, through a model of how Pack3DView draws the handed pack, and prints
the values to set on the handover node.

    python tools/fit_handed_pack_pose.py 785,578 927,483 1104,745 962,840

A corner hidden behind a hand, or off the panel, is still given where the
drawn edges would meet: find the edges that are visible and intersect them.
Edmund's pack (6_2) is the example above: its bottom-right corner is under the
fingers and its bottom-left one below the panel's frame. The drawing is easy to
misread - his pack's lower half is the pale part with the black figure, and the
grey strip under it is the pack's brown bottom band, not a finger. Check it
against the texture's bands: on the Citadel Guard pack the brown top ends at
about 63% of the bag's length, and the bottom band starts at 86%.

--weights trusts some corners less (1,1,1,1 by default). --squash-range lets
the pack be squashed or stretched along its length to meet a drawing of other
proportions (0.7,1.4 by default; 1,1 means none). Render the result and check
it: the model lands within a few pixels of the real thing, not exactly.

The model mirrors Scenes/Pack3DView.gd (camera, pack size, the picture fitted
into the control) and PackOpeningOverlay's single-pack selection size at a
1280x720 viewport. Change it with them.
"""

from __future__ import annotations

import argparse
import math

import numpy as np
from scipy.optimize import least_squares

PACK_HEIGHT = 2.62
PACK_WIDTH = PACK_HEIGHT * 0.75
CAMERA_DISTANCE = 6.35
CAMERA_FOV = 28.0
VIEW_W, VIEW_H = 768.0, 1024.0
FRONT_Z = 0.025
# The Citadel Guard front (1062x1471): the selection size follows its aspect,
# and the bag's corners on it.
TEX_W, TEX_H = 1062.0, 1471.0
BAG_UV = np.array([[0.0998, 0.0231], [0.8992, 0.0231], [0.8992, 0.9755], [0.0998, 0.9755]])
ART_W, ART_H = 1919.0, 1077.0
DESIGN_W, DESIGN_H = 1280.0, 720.0

_base_h = min(max(DESIGN_H * 0.24, 132.0), 190.0) * 1.15
CONTROL = np.array([_base_h * TEX_W / TEX_H, _base_h])
TEX_SCALE = min(CONTROL[0] / VIEW_W, CONTROL[1] / VIEW_H)
TEX_OFFSET = (CONTROL - np.array([VIEW_W, VIEW_H]) * TEX_SCALE) * 0.5
FRAME_HEIGHT = min(CONTROL[1], CONTROL[0] * VIEW_H / VIEW_W)
PACK_SHARE = PACK_HEIGHT / (2.0 * CAMERA_DISTANCE * math.tan(math.radians(CAMERA_FOV) * 0.5))
FACE_HEIGHT_AT_1 = FRAME_HEIGHT * PACK_SHARE
FOCAL = (VIEW_H * 0.5) / math.tan(math.radians(CAMERA_FOV) * 0.5)
# Art pixels to design units: the panel fits the art into the design frame.
ART_TO_DESIGN = min(DESIGN_W / ART_W, DESIGN_H / ART_H)
ART_OFFSET = (np.array([DESIGN_W, DESIGN_H]) - np.array([ART_W, ART_H]) * ART_TO_DESIGN) * 0.5


def _rot(axis: str, degrees: float) -> np.ndarray:
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    if axis == "x":
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == "y":
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def project(pose) -> np.ndarray:
    """The bag's corners in design units for a pose:
    centre x, centre y, face height, rotation, pitch, yaw, roll, squash."""
    cx, cy, face_h, rotation, pitch, yaw, roll, squash = pose
    # Node3D's default Euler order is YXZ.
    basis = _rot("y", yaw) @ _rot("x", pitch) @ _rot("z", roll)
    scale = face_h / FACE_HEIGHT_AT_1
    turn = math.radians(rotation)
    points = []
    for u, v in BAG_UV:
        p = basis @ np.array([(u - 0.5) * PACK_WIDTH, (0.5 - v) * PACK_HEIGHT, FRONT_Z])
        depth = CAMERA_DISTANCE - p[2]
        pixel = np.array([VIEW_W * 0.5 + FOCAL * p[0] / depth, VIEW_H * 0.5 - FOCAL * p[1] / depth])
        local = (TEX_OFFSET + pixel * TEX_SCALE - CONTROL * 0.5) * np.array([scale, scale * squash])
        rotated = np.array([
            local[0] * math.cos(turn) - local[1] * math.sin(turn),
            local[0] * math.sin(turn) + local[1] * math.cos(turn),
        ])
        points.append(np.array([cx, cy]) + rotated)
    return np.array(points)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("corners", nargs=4, help="x,y in art pixels: top-left top-right bottom-right bottom-left")
    parser.add_argument("--weights", default="1,1,1,1")
    parser.add_argument("--squash-range", default="0.7,1.4")
    args = parser.parse_args()

    art = np.array([[float(v) for v in corner.split(",")] for corner in args.corners])
    target = art * ART_TO_DESIGN + ART_OFFSET
    weights = np.array([float(w) for w in args.weights.split(",")])
    squash_min, squash_max = (float(v) for v in args.squash_range.split(","))
    centre = target.mean(axis=0)
    edge_angle = math.degrees(math.atan2(*(target[1] - target[0])[::-1]))
    height = float(np.linalg.norm(target[3] - target[0]))
    start = [centre[0], centre[1], height, edge_angle, 0.0, 0.0, 0.0, min(max(1.0, squash_min), squash_max)]
    lower = [0, 0, 20, -180, -70, -70, -45, squash_min]
    upper = [DESIGN_W, DESIGN_H, 600, 180, 70, 70, 45, squash_max + 1e-6]
    fit = least_squares(lambda x: ((project(x) - target) * weights[:, None]).ravel(), start, bounds=(lower, upper))
    cx, cy, face_h, rotation, pitch, yaw, roll, squash = fit.x
    errors = np.linalg.norm(project(fit.x) - target, axis=1) / ART_TO_DESIGN
    print("start_centre = Vector2(%.0f, %.0f)" % (cx, cy))
    print("start_face_height = %.2f" % face_h)
    print("start_rotation_degrees = %.2f" % rotation)
    print("start_tilt_degrees = Vector3(%.2f, %.2f, %.2f)" % (pitch, yaw, roll))
    print("start_squash = %.2f" % squash)
    print("corner errors in art pixels:", ", ".join("%.1f" % e for e in errors))


if __name__ == "__main__":
    main()
