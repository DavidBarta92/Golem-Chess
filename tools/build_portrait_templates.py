"""Draws the portrait templates: the missing parts of every portrait letter, as
Assets/Portraits/<category>/<letter><number>_temp.png (Docs/Portraits/PORTRAITS.md).

They are there to be drawn over: right size, right place, plain drawing. The game
does not use a file until "_temp" is taken out of its name.

    python tools/build_portrait_templates.py                  draw what is missing
    python tools/build_portrait_templates.py --redo [M N/hair]
                                         draw all (or these) again after a change
                                         here or in portrait_template_shapes.py
    python tools/build_portrait_templates.py --sheet out.png [letters]
                                         faces, templates too

Nobody's drawing is ever lost: a template is only drawn again while it is still
exactly as this script left it, and a part that has its final file (M2.png) gets
no template.
"""
import argparse
import hashlib
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw
from PIL.PngImagePlugin import PngInfo

sys.dont_write_bytecode = True  # no __pycache__ in the project for this one

import portrait_template_shapes as shapes
from portrait_template_shapes import DARK, GINGER, GREY as G, INK as K, SIZE, WHITE as W, Layer

ROOT = Path(__file__).resolve().parent.parent / "Assets" / "Portraits"
LAYERS = ["hair_back", "neck", "body", "head", "mouth", "nose", "eyelash", "pupils",
          "eyebrows", "facial_hair", "hair"]
# The picture's own fingerprint, in the file: tells whether somebody drew into it.
STAMP = "golem-template"

# --- Where a letter's face is -----------------------------------------------------------------

# fit: how much wider than the shapes the letter's drawn heads are, and how far to the
# right. eyes, face: the middle of the drawn eyes, noses and mouths (dy: lower).
# neck: half its width; body: half the shoulders' and how low they are. beard: the
# longest and the shortest chin of the letter's heads, and half the widest jaw.
LETTERS = {
    "A": dict(fit=(1.06, 1.0), eyes=dict(cx=126.2, dx=22.8), face=dict(cx=126.0), neck=43, body=dict(sw=122)),
    # B's neck is short and round at the bottom: its collars have to stand.
    "B": dict(fit=(1.12, 1.0), eyes=dict(cx=130.2, dx=21.8), face=dict(cx=130.5, dy=3), neck=43, body=dict(sw=126, deep=24), beard=dict(chin=217, low=213, jaw=44)),
    "C": dict(fit=(1.11, 2.0), eyes=dict(cx=130.2, dx=21.8), face=dict(cx=131.0, dy=2), neck=43, body=dict(sw=126), beard=dict(chin=216, low=211, jaw=44)),
    "D": dict(fit=(1.05, 2.0), eyes=dict(cx=129.2, dx=21.8), face=dict(cx=129.5), neck=43, body=dict(sw=124), beard=dict(chin=209, low=205, jaw=45)),
    "E": dict(fit=(1.04, 1.0), eyes=dict(cx=130.0, dx=20.0), face=dict(cx=130.0), neck=40, body=dict(sw=122, cx=130.0), beard=dict(chin=209, low=204, jaw=44)),
    "F": dict(neck=42, body=dict(sw=126), beard=dict(chin=210, low=206, jaw=45)),
    "G": dict(neck=41, body=dict(sw=126), beard=dict(chin=211, low=206, jaw=45)),
    "H": dict(neck=44, body=dict(sw=126), beard=dict(chin=210, low=206, jaw=45)),
    "I": dict(neck=31, body=dict(sw=88, drop=5)),
    "J": dict(neck=27, body=dict(sw=74, drop=15), shine=True),
    "K": dict(neck=46, body=dict(sw=126), beard=dict(chin=212, low=208, jaw=45)),
    "L": dict(neck=28, body=dict(sw=78, drop=14), shine=True),
    "M": dict(neck=29, body=dict(sw=84, drop=5)),
    "N": dict(neck=33, body=dict(sw=97, drop=5)),
    "O": dict(neck=40, body=dict(sw=121, drop=2)),
    "P": dict(neck=33, body=dict(sw=100, drop=8)),
}
CHILDREN_AND_WOMEN = "IJLMNOP"


# --- What each letter gets --------------------------------------------------------------------


def head(face, chin, ears="leaf", blush="dots", *marks, w=1.0):
    return dict(face=face, chin=chin, ears=ears, blush=blush, marks=marks, w=w)


def brow(kind="ink", thick=4.0, arch=3.0, tilt=0.0, y=113.0, glasses=None):
    return dict(kind=kind, thick=thick, arch=arch, tilt=tilt, y=109.0 if glasses and y == 113.0 else y, glasses=glasses)


def kinds(*names):
    return [dict(kind=name) for name in names]


def more(first, entries):
    """Numbers from `first` on: the ones below it are drawn already."""
    return {first + i: e for i, e in enumerate(entries)}


# category -> the parameters of 1, 2, 3...; or number -> parameters. They go to
# draw_<category> in portrait_template_shapes.py. A hair is draw_hair's, and may have
# a "back" (its hair_back), "braids", "ropes" and a "hat"; or it is only "bald" or
# "scarf". The hair's color is the back's too.
SPEC = {
    "A": {
        "hair": more(4, [
            dict(crown="close", line="back", edging="plain", texture="dots", color=G),
            dict(crown="quiff", line="back", under=G, burn=(122, 122)),
            dict(crown="full", line="middle", locks=(176, 176), wide=14, tip="point", back=dict(kind="nape", length=192, width=60)),
            dict(crown="full", line="low_round", edging="curls", fringe="curls", texture="curls", color=K),
            dict(crown="close", hat=dict(kind="beanie"))]),
        "eyebrows": more(4, [brow(thick=4.5, glasses="square"), brow("angled", 5, 3.5, 1)]),
        "mouth": more(3, kinds("smirk", "grin", "frown")),
        "body": more(2, [dict(style="shirt"), dict(style="hoodie", color=G), dict(style="denim", color=G, inside="white"),
                         dict(style="blazer", color=DARK, inside="tie", trim=G), dict(style="plaid")]),
    },
    "B": {
        "hair": more(2, [
            dict(crown="right", line="part_left", color=K),
            dict(crown="full", line="back", edging="waves"),
            dict(crown="normal", line="spiky", color=G),
            dict(crown="quiff", line="part_right", under=G, color=K, burn=(122, 122)),
            dict(crown="mop", line="ragged")]),
        "facial_hair": {1: dict(kind="stubble"), 3: dict(kind="trim"), 4: dict(kind="handlebar"), 5: dict(kind="goatee", color=K)},
        "eyebrows": {1: brow("white", 4.6, tilt=1, y=115), 2: brow("angled", 5, 3, 1.5, y=115), 4: brow(thick=4, glasses="thick")},
        "eyelash": more(2, kinds("sleepy", "crease")),
        "nose": more(3, kinds("round", "hook", "side")),
        "mouth": more(2, kinds("smirk", "full", "stern", "dimple")),
        "head": more(2, [
            head("square", 213, "round", "dots", "smile"), head("long", 217, "box", "hatch", "cheekbones"),
            head("round", 214, "small", "big", "dimples"), head("lantern", 216, "low", "none", "stubble", "cleft"),
            head("knob", 215, "big", "smear", "freckles")]),
        "body": more(2, [dict(style="turtle"), dict(style="tie", trim=K), dict(style="puffer", color=G),
                         dict(style="mock", over=("scarf",))]),
    },
    "C": {
        "hair": more(2, [
            dict(bald="combover"), dict(crown="close", hat=dict(kind="flat_cap")), dict(bald="wild"),
            dict(crown="close", hat=dict(kind="beret", color=K)), dict(crown="close", line="high", clusters=5)]),
        "facial_hair": more(2, [dict(kind="walrus"), dict(kind="full"), dict(kind="mutton"), dict(kind="imperial")]),
        "eyebrows": more(2, [brow("white", 6, tilt=-1, y=109), brow("bushy", 5.5, glasses="half", y=108), brow("grey", 4, 4, y=110)]),
        "eyelash": more(2, kinds("hooded", "sleepy")),
        "nose": more(2, kinds("round", "hawk", "bulb", "potato")),
        "mouth": more(2, kinds("line", "old", "dimple", "frown")),
        "head": more(2, [
            head("square", 212, "big", "none", "forehead", "crow"), head("long", 216, "low", "smear", "forehead", "bags", "smile_long"),
            head("round", 212, "leaf", "dots", "forehead1", "jowls", "double"), head("hollow", 214, "big", "hatch", "crow", "cheekbones", "frown"),
            head("oval", 211, "box", "none", "forehead", "smile", "mole")]),
        "body": more(2, [dict(style="cardigan", color=G), dict(style="vest", color=G), dict(style="suspenders", trim=K),
                         dict(style="trench", over=("scarf",))]),
    },
    "D": {
        "hair": more(2, [
            dict(crown="full", line="low_round", edging="curls", texture="curls"),
            dict(crown="full", line="back", edging="waves", color=G),
            dict(crown="full", line="middle", locks=(224, 224), tip="point", back=dict(length=230, width=66, edging="tufts")),
            dict(crown="quiff", line="part_left", color=K),
            dict(crown="mop", line="arched", edging="plain")]),
        "facial_hair": more(2, [dict(kind="goatee", color=K), dict(kind="horseshoe"), dict(kind="trim"), dict(kind="soul", color=K)]),
        "eyebrows": more(2, [brow(thick=5, arch=2, y=114), brow("uni", 5, 2.5), brow(thick=3.6, glasses="wire")]),
        "eyelash": more(2, kinds("heavy", "flat")),
        "nose": more(2, kinds("arrow", "crooked", "wide", "wing")),
        "mouth": more(2, kinds("smile", "grin", "line", "crooked")),
        "head": more(2, [
            head("trapezoid", 207, "round"), head("square", 209, "box", "none", "stubble"), head("knob", 206, "big", "smear", "dimples"),
            head("hollow", 208, "leaf", "none", "cheekbones", "bags"), head("round", 206, "small", "big", "smile")]),
        "body": more(2, [dict(style="hoodie"), dict(style="biker", color=DARK), dict(style="raglan", trim=G), dict(style="denim")]),
    },
    "E": {
        "hair": more(2, [
            dict(crown="normal", line="receding", edging="waves"),
            dict(crown="normal", line="part_left", color=G),
            dict(crown="close", hat=dict(kind="fedora", trim=K)),
            dict(bald="horseshoe", color=G),
            dict(crown="close", line="receding", edging="plain", clusters=9)]),
        "facial_hair": more(2, [dict(kind="moustache"), dict(kind="trim", color=G), dict(kind="pencil"), dict(kind="van_dyke")]),
        "eyebrows": more(2, [brow("white", 5, y=112), brow("angled", 4, 3, 2, y=111), brow("grey", 4, glasses="round")]),
        "eyelash": more(2, kinds("crease", "hooded")),
        "nose": more(2, kinds("long", "roman", "narrow", "drop")),
        "mouth": more(2, kinds("line", "tight", "thin", "smirk")),
        "head": more(2, [
            head("long", 209, "box", "none", "forehead", "smile"), head("oval", 206, "leaf", "smear", "crow", "bags"),
            head("square", 206, "low", "none", "forehead1", "smile_long", "cleft"), head("point", 208, "big", "hatch", "frown", "cheekbones", "crow"),
            head("round", 205, "round", "dots", "double", "forehead")]),
        "body": more(2, [dict(style="cardigan"), dict(style="blazer", color=G, inside="tie", trim=DARK), dict(style="bow_tie", trim=K),
                         dict(style="blazer", color=DARK, inside="grey")]),
    },
    "F": {
        "hair": [
            dict(crown="left", line="swept_left"),
            dict(crown="normal", line="part_right", color=G),
            dict(crown="normal", line="spiky"),
            dict(crown="close", hat=dict(kind="cap", color=W, trim=G)),
            dict(crown="full", line="curtain", locks=(200, 200), tip="point", back=dict(length=206, width=63, edging="tufts")),
            dict(crown="close", line="short_bangs")],
        "facial_hair": [dict(kind="pencil"), dict(kind="trim"), dict(kind="stubble"), dict(kind="chevron", color=K), dict(kind="burns", color=G)],
        "eyebrows": [brow(), brow("white", 5), brow("slit", 4.6, 3, 1), brow(thick=3.8, glasses="round")],
        "eyelash": kinds("plain", "hooded", "flat"),
        "nose": kinds("side", "arrow", "bulb", "snub", "crooked"),
        "mouth": kinds("line", "smirk", "smile", "grin", "frown"),
        "head": [
            head("oval", 209), head("square", 207, "round", "none", "stubble"), head("trapezoid", 210, "box", "smear"),
            head("round", 206, "small", "big", "dimples"), head("lantern", 210, "low", "none", "cleft", "shade"), head("diamond", 208, "big", "dots", "freckles")],
        "body": [dict(style="tee"), dict(style="jacket"), dict(style="plaid"), dict(style="knit"), dict(style="track")],
    },
    "G": {
        "hair": [
            dict(crown="normal", line="part_left", edging="waves", color=K),
            dict(crown="full", line="back", edging="waves", color=K),
            dict(crown="right", line="swept", color=K),
            dict(crown="full", line="swept_low", edging="waves", color=K, burn=(142, 142)),
            dict(crown="full", line="low_round", edging="curls", texture="curls", color=K),
            dict(crown="close", line="peak", color=K)],
        "facial_hair": [dict(kind="chevron", color=K), dict(kind="trim", dense=True), dict(kind="handlebar", color=K), dict(kind="stubble"), dict(kind="full", color=G)],
        "eyebrows": [brow(thick=5.5), brow(thick=4.5, arch=4, tilt=1), brow("uni", 5.5, 2.5), brow(thick=5, glasses="thick")],
        "eyelash": kinds("heavy", "crease", "round"),
        "nose": kinds("long", "round", "roman", "triangle", "hook"),
        "mouth": kinds("smile", "line", "full", "wavy", "open"),
        "head": [
            head("diamond", 209), head("square", 207, "round", "dots", "smile"), head("long", 211, "box", "none", "bags", "cheekbones"),
            head("oval", 206, "small", "smear", "mole"), head("round", 207, "low", "big", "double"), head("knob", 209, "big", "none", "stubble")],
        "body": [dict(style="shirt"), dict(style="vee", color=G), dict(style="uniform"), dict(style="blazer", color=DARK), dict(style="yoke")],
    },
    "H": {
        "hair": [
            dict(crown="close", line="back", edging="curls", texture="coils", color=K, size=0.5),
            dict(crown="big", line="round", edging="curls", texture="coils", color=K),
            dict(crown="full", line="low_round", edging="curls", texture="curls", color=G),
            dict(crown="flat_top", line="round", edging="plain", texture="coils", color=K),
            dict(crown="full", line="round", edging="curls", color=K, size=0.8, ropes=[(-52, 80, -63, 170), (-47, 86, -54, 186), (47, 86, 54, 184), (52, 80, 63, 172)]),
            dict(crown="close", line="back", edging="plain", texture="rows", color=G)],
        "facial_hair": [dict(kind="goatee", color=K), dict(kind="trim", dense=True), dict(kind="stubble"), dict(kind="moustache", color=K), dict(kind="full", color=G)],
        "eyebrows": [brow(thick=5), brow(thick=4, arch=4), brow("slit", 4.6), brow(thick=4, glasses="square")],
        "eyelash": kinds("plain", "heavy", "sleepy"),
        "nose": kinds("wide", "round", "flat", "bracket", "nostrils"),
        "mouth": kinds("full", "smile", "grin", "shade", "line"),
        "head": [
            head("oval", 209, "round"), head("square", 208, "low", "none", "smile"), head("trapezoid", 210, "small", "none", "cheekbones"),
            head("round", 206, "leaf", "big", "dimples"), head("blunt", 209, "big", "hatch", "bags"), head("lantern", 208, "box", "none", "stubble", "forehead1")],
        "body": [dict(style="jacket", color=G), dict(style="crew"), dict(style="hoodie", color=DARK), dict(style="blazer", color=G, inside="dark"), dict(style="stripes_wide", trim=G)],
    },
    "I": {
        "hair": [
            dict(line="bangs", locks=(184, 184), tip="in", color=K, edging="plain", back=dict(length=188, width=61)),
            dict(line="middle", locks=(236, 236), color=K, edging="plain", back=dict(length=238)),
            dict(line="part_left", locks=(138, 138), wide=12, tip="point", color=K, edging="plain", back=dict(kind="bun")),
            dict(line="bangs", locks=(148, 148), wide=13, tip="point", color=G, edging="plain", back=dict(kind="ponytail", length=216, side=-1)),
            dict(line="bangs", locks=(172, 172), wide=13, color=K, edging="plain", back=dict(length=236)),
            dict(line="part_right", locks=(228, 150), color=K, edging="plain", extras=("clip",), back=dict(length=230))],
        "eyebrows": [brow(thick=2.8), brow(thick=3.4, arch=1.5), brow("short", 3.8, 2), brow(thick=2.8, glasses="round")],
        "eyelash": kinds("slant", "slant_soft", "flat", "flick"),
        "nose": kinds("small", "soft", "petite", "dots", "vee"),
        "mouth": kinds("small", "lips", "lips_smile", "line", "dark"),
        "head": [
            head("oval", 204, "small", w=0.95), head("round", 201, "small", "big", w=0.96), head("heart", 203, "leaf", "smear", w=0.96),
            head("long", 206, "small", "hatch", "cheekbones", w=0.96), head("diamond", 203, "round", "none", "beauty", w=0.95), head("square", 202, "small", "dots", "smile", w=0.92)],
        "body": [dict(style="blazer", color=DARK), dict(style="turtle"), dict(style="pan", color=G), dict(style="bow_blouse"),
                 dict(style="vee", color=G, over=("pendant",))],
    },
    "J": {
        "hair": [
            dict(braids={}, line="part_left", locks=(150, 150), wide=14, edging="plain"),
            dict(line="bangs", locks=(136, 136), wide=12, color=K, edging="plain", back=dict(kind="pigtails", length=206)),
            dict(line="middle", locks=(222, 222), edging="plain", extras=("band",), back=dict(length=226)),
            dict(line="short_bangs", locks=(172, 172), tip="in", edging="plain", extras=("bow",), back=dict(length=176, width=60)),
            dict(line="bangs", locks=(140, 140), wide=12, edging="plain", extras=("buns",)),
            dict(crown="full", line="round", locks=(166, 166), edging="curls", texture="curls", color=GINGER, extras=("clip",), back=dict(length=172, width=64, edging="curls")),
            dict(braids=dict(start=176, end=236, x=54), hat=dict(kind="flaps"))],
        "eyebrows": [brow(thick=3, arch=3.5, y=111), brow(thick=2.4, y=110), brow("short", 3.4, 2, y=110), brow(thick=2.6, glasses="round", y=107)],
        "eyelash": kinds("child", "child_soft", "doll", "three"),
        "nose": kinds("button", "small", "child", "child_side", "child_round"),
        "mouth": kinds("child_smile", "small", "gap", "tongue", "pout_line"),
        "head": [
            head("child", 198, "small"), head("cheeky", 197, "round", "big"), head("heart", 198, "small", "smear", "freckles"),
            head("round", 196, "big", "dots", "dimples"), head("oval", 200, "leaf", "hatch"), head("child", 199, "small", "big", "plaster", w=0.94)],
        "body": [dict(style="pan", color=G), dict(style="overalls"), dict(style="stripes"), dict(style="sailor"),
                 dict(style="dots", over=("backpack",)), dict(style="yoke")],
    },
    "K": {
        "hair": [
            dict(crown="normal", line="back"),
            dict(crown="normal", line="receding", color=G),
            dict(crown="close", line="short_bangs", clusters=9),
            dict(crown="close", hat=dict(kind="fur")),
            dict(bald="shine"),
            dict(crown="full", line="high", edging="waves", color=G, burn=(134, 134), back=dict(kind="nape", length=200, width=60))],
        "facial_hair": [dict(kind="full"), dict(kind="handlebar"), dict(kind="walrus", color=G), dict(kind="lincoln"), dict(kind="long")],
        "eyebrows": [brow("white", 6, tilt=2), brow(thick=5.5, arch=2, tilt=2), brow("bushy", 6, tilt=3), brow("grey", 5, glasses="small")],
        "eyelash": kinds("flat", "hooded", "heavy"),
        "nose": kinds("long", "wide", "potato", "big_arrow", "crooked"),
        "mouth": kinds("stern", "line", "frown", "tight", "open"),
        "head": [
            head("square", 211, "box", "none", "frown"), head("long", 212, "low", "smear", "cheekbones"), head("lantern", 210, "round", "none", "scar", "cleft"),
            head("round", 208, "big", "big", "double", "bags"), head("blunt", 210, "leaf", "none", "stubble", "smile_long"), head("hollow", 211, "box", "hatch", "forehead", "crow")],
        "body": [dict(style="blazer", color=DARK), dict(style="turtle", color=G), dict(style="fur", color=DARK, trim=W), dict(style="stripes", trim=K), dict(style="ribbed", color=G)],
    },
    "L": {
        "hair": [
            dict(crown="normal", line="spiky"),
            dict(crown="mop", line="bangs", edging="plain", color=K, burn=(122, 122)),
            dict(crown="full", line="low_round", edging="curls", texture="curls"),
            dict(crown="right", line="swept", color=G),
            dict(crown="normal", hat=dict(kind="cap_back")),
            dict(crown="mop", line="ragged", locks=(158, 158), wide=13, tip="point", back=dict(kind="nape", length=178, width=58)),
            dict(crown="close", line="back", edging="plain", texture="dots", color=G)],
        "eyebrows": [brow(thick=3.8, arch=2, y=111), brow("white", 4, y=110), brow("short", 4.2, 2, y=110), brow(thick=3.2, glasses="big", y=107)],
        "eyelash": kinds("small", "child_soft", "round"),
        "nose": kinds("button", "soft", "child_side", "child_round", "snub"),
        "mouth": kinds("child_smile", "line", "gap", "child_smirk", "gum"),
        "head": [
            head("child", 199, "round"), head("cheeky", 198, "big", "big"), head("oval", 202, "pointed", "smear", "freckles"),
            head("round", 198, "leaf", "dots", "plaster"), head("trapezoid", 201, "box", "none", "mole"), head("square", 199, "low", "hatch", "dimples", w=0.97)],
        "body": [dict(style="stripes"), dict(style="hoodie", color=G), dict(style="raglan"), dict(style="tee", over=("headphones",)), dict(style="track"), dict(style="bow_tie", trim=K)],
    },
    "M": {
        "hair": [
            dict(line="middle", locks=(236, 236), edging="plain", back=dict(length=238)),
            dict(line="part_left", locks=(182, 182), tip="in", color=K, edging="plain", back=dict(length=186, width=61)),
            dict(crown="normal", line="swept", color=G, burn=(134, 134)),
            dict(line="bangs", locks=(148, 148), wide=13, tip="point", edging="plain", back=dict(kind="ponytail", length=220, edging="tufts")),
            dict(line="round", locks=(138, 138), wide=12, tip="point", color=K, edging="plain", back=dict(kind="bun")),
            dict(crown="full", line="curtain", locks=(214, 214), tip="point", edging="waves", back=dict(length=220, width=67, edging="waves")),
            dict(crown="normal", line="back", locks=(134, 134), wide=11, tip="point", color=K, edging="plain", back=dict(kind="ponytail", length=226, side=-1)),
            dict(crown="full", line="ragged", locks=(188, 188), tip="point", back=dict(length=192, width=62, edging="tufts"))],
        "eyebrows": [brow(thick=2.6, arch=4), brow(thick=3.4), brow("pencil", 2.3, 5), brow(thick=2.8, glasses="cat")],
        "eyelash": kinds("long", "flick", "cat", "ticks"),
        "nose": kinds("arrow", "soft", "narrow", "petite", "vee"),
        "mouth": kinds("lips", "smirk", "dark", "pout", "smile"),
        "head": [
            head("oval", 206, "small", w=0.93), head("diamond", 207, "leaf", "smear", "cheekbones", w=0.93), head("heart", 205, "small", "big", w=0.95),
            head("long", 209, "round", "hatch", "beauty", w=0.93), head("hollow", 207, "small", "none", "bags", w=0.93), head("point", 205, "round", "dots", "freckles", w=0.93)],
        "body": [dict(style="vee"), dict(style="turtle", color=DARK), dict(style="blazer", color=G), dict(style="tank", trim=DARK, over=("pendant",)),
                 dict(style="bow_blouse"), dict(style="biker", color=DARK)],
    },
    "N": {
        "hair": [
            dict(crown="full", line="part_right", locks=(226, 226), tip="point", edging="waves", back=dict(length=230, width=67, edging="waves")),
            dict(line="bangs", locks=(180, 180), tip="out", color=G, edging="plain", back=dict(length=184, width=61)),
            dict(crown="full", line="round", locks=(188, 188), wide=18, edging="curls", texture="curls", color=K, back=dict(length=194, width=68, edging="curls")),
            dict(braids={}, line="middle", locks=(152, 152), wide=14, edging="plain"),
            dict(line="swept_left", locks=(158, 158), edging="plain", extras=("band",), back=dict(length=168, width=60)),
            dict(line="bangs", locks=(178, 178), tip="in", color=K, edging="plain", back=dict(length=182, width=60), hat=dict(kind="beret")),
            dict(braids=dict(sides=(1,)), line="part_left", locks=(140, 154), wide=14, color=GINGER, edging="plain"),
            dict(crown="full", line="swept", locks=(150, 150), tip="point", color=G, back=dict(kind="nape", length=172, width=58))],
        "eyebrows": [brow(thick=3), brow("white", 3.6), brow("thin", 3, 4), brow(thick=3, glasses="big", y=108)],
        "eyelash": kinds("long", "plain", "doll", "crease"),
        "nose": kinds("small", "side", "cup", "wing", "snub"),
        "mouth": kinds("lips_smile", "line", "dimple", "full", "dark_smile"),
        "head": [
            head("oval", 205, "small", w=0.98), head("round", 206, "leaf", "big", w=0.97), head("heart", 206, "round", "smear", "dimples"),
            head("square", 204, "small", "none", "smile", w=0.95), head("blunt", 207, "box", "hatch", "mole_left", w=0.97), head("diamond", 205, "low", "dots", "crow")],
        "body": [dict(style="crew"), dict(style="shirt", color=G), dict(style="cardigan", over=("beads",)), dict(style="stripes", trim=K),
                 dict(style="mock", over=("scarf",)), dict(style="wrap", color=G)],
    },
    "O": {
        "hair": [
            dict(crown="full", line="part_left", locks=(192, 192), edging="waves", back=dict(length=198, width=68, edging="waves")),
            dict(crown="full", line="round", locks=(158, 158), wide=17, edging="curls", texture="curls", color=G, back=dict(length=168, width=66, edging="curls")),
            dict(line="middle", locks=(232, 232), wide=17, color=K, edging="plain", back=dict(length=236, width=67)),
            dict(line="swept", locks=(140, 140), wide=12, tip="point", edging="plain", back=dict(kind="bun", side=-1)),
            dict(line="bangs", locks=(186, 186), wide=17, edging="plain", extras=("band",), back=dict(length=190, width=64)),
            dict(crown="big", line="round", locks=(196, 196), out=72, wide=24, edging="curls", texture="curls", color=K, back=dict(length=204, width=75, edging="curls")),
            dict(crown="full", line="round", locks=(180, 180), edging="curls", texture="curls", extras=("bandana",), back=dict(length=186, edging="curls")),
            dict(crown="full", line="swept", edging="waves", extras=("wisps",))],
        "eyebrows": [brow(thick=3, arch=4), brow(thick=3.8), brow("pencil", 2.4, 5, -1), brow(thick=3, glasses="cat")],
        "eyelash": kinds("long", "flick", "cat", "three"),
        "nose": kinds("button", "round", "bulb", "small", "soft"),
        "mouth": kinds("lips_smile", "lips", "open", "heart", "smile"),
        "head": [
            head("pear", 207, "small", "dots", "double"), head("round", 205, "small", "big", w=1.06), head("cheeky", 206, "leaf", "dots", "dimples", w=1.02),
            head("square", 206, "round", "smear", "double", "smile", w=1.05), head("pear", 204, "low", "hatch", "beauty", w=1.02), head("child", 207, "small", "none", "double", "freckles", w=1.06)],
        "body": [dict(style="vee", color=DARK, over=("pendant",)), dict(style="crew", over=("beads",)), dict(style="pan", color=G), dict(style="dots"),
                 dict(style="cardigan", color=G, over=("brooch",)), dict(style="ruffle")],
    },
    "P": {
        "hair": [
            dict(crown="full", line="round", locks=(146, 146), wide=15, edging="curls", texture="curls"),
            dict(line="back", locks=(134, 134), wide=11, tip="point", edging="plain", back=dict(kind="bun", color=W)),
            dict(crown="full", line="part_left", locks=(176, 176), edging="waves", back=dict(length=180, width=62, edging="waves")),
            dict(crown="normal", line="swept_left", edging="waves", color=G, burn=(134, 134)),
            dict(scarf={}),
            dict(line="round", locks=(140, 140), edging="curls", hat=dict(kind="knit")),
            dict(line="round", locks=(134, 134), wide=11, edging="plain", extras=("plait",))],
        "eyebrows": [brow("white", 3.4), brow("thin", 2.4, 4), brow("grey", 3.4, glasses="half"), brow("pencil", 2.2, 4, glasses="round")],
        "eyelash": kinds("sleepy", "plain", "hooded", "crease"),
        "nose": kinds("hook", "round", "drop", "long", "potato"),
        "mouth": kinds("small", "smile", "old", "thin", "frown"),
        "head": [
            head("oval", 206, "low", "dots", "forehead", "smile"), head("pear", 205, "leaf", "smear", "double", "bags", w=0.98),
            head("hollow", 207, "big", "none", "crow", "cheekbones", "forehead1", w=0.96), head("round", 204, "round", "big", "crow", "smile", w=0.98),
            head("square", 205, "low", "hatch", "forehead", "jowls", "mole", w=0.95), head("heart", 207, "leaf", "dots", "bags", "smile_long", w=0.98)],
        "body": [dict(style="cardigan", color=G, over=("beads",)), dict(style="pan"), dict(style="ribbed", over=("kerchief",)), dict(style="lace", color=DARK, trim=W),
                 dict(style="mock", color=G, over=("shawl",), trim=W), dict(style="apron")],
    },
}
# One of each is enough: hardly seen, and everything else has to fit it.
for _letter, _categories in SPEC.items():
    if _letter not in "ABCDE":
        _categories["pupils"] = [dict(rx=3.8, ry=6.9) if _letter in CHILDREN_AND_WOMEN else {}]
        _categories["neck"] = [{}]


# --- Files ------------------------------------------------------------------------------------


def draw_part(letter, category, number, params):
    """category -> picture: a hair may bring its hair_back."""
    place = LETTERS[letter]
    fit, params, seed = place.get("fit", (1.0, 0.0)), dict(params), f"{category}/{letter}{number}"
    layer = Layer(seed)
    if category == "hair":
        color, back = params.get("color", W), params.pop("back", None)
        braids, ropes, hat = params.pop("braids", None), params.pop("ropes", None), params.pop("hat", None)
        if braids is not None:
            shapes.draw_braids(layer, **{"color": color, **braids})
        if "scarf" in params:
            shapes.draw_scarf(layer, **params["scarf"])
        elif "bald" in params:
            shapes.draw_bald(layer, params["bald"], color)
        elif params:
            shapes.draw_hair(layer, **params)
        if ropes:
            shapes.draw_ropes(layer, ropes, color)
        if hat:
            shapes.draw_hat(layer, **hat)
        out = {"hair": layer.finish(*fit)}
        if back:
            behind = Layer(f"hair_back/{letter}{number}")
            shapes.draw_hair_back(behind, **{"color": G if color == W else color, **back})
            out["hair_back"] = behind.finish(*fit)
        return out
    if category == "head":
        shapes.draw_head(layer, **params)
    elif category == "facial_hair":
        shapes.draw_facial_hair(layer, **place["beard"], **params)
        if params["kind"] not in shapes.WHOLE_BEARDS:
            fit = (1.0, place.get("face", {}).get("cx", shapes.CX) - shapes.CX, place.get("face", {}).get("dy", 0))
    elif category in ("nose", "mouth"):
        getattr(shapes, f"draw_{category}")(layer, **place.get("face", {}), **params)
    elif category in ("eyebrows", "eyelash", "pupils"):
        if category == "pupils":
            params["shine"] = place.get("shine", False)
        getattr(shapes, f"draw_{category}")(layer, **place.get("eyes", {}), **params)
    elif category == "neck":
        shapes.draw_neck(layer, place["neck"])
    else:
        shapes.draw_body(layer, nw=place["neck"], **place["body"], **params)
    return {category: layer.finish(*fit) if category in ("head", "facial_hair") else layer.finish()}


def fingerprint(picture):
    return hashlib.md5(picture.convert("RGBA").tobytes()).hexdigest()


def is_untouched(file):
    """Still exactly what this script drew."""
    with Image.open(file) as picture:
        return getattr(picture, "text", {}).get(STAMP) == fingerprint(picture)


def _build_part(job):
    """What was drawn, and what was left alone although it was asked for."""
    root, letter, category, number, params, again = job
    part_id, made, kept = f"{letter}{number}", [], []

    def wanted(name):
        final, temp = root / name / f"{part_id}.png", root / name / f"{part_id}_temp.png"
        if final.exists() or (temp.exists() and not again):
            return False
        if temp.exists() and not is_untouched(temp):
            kept.append(f"{name}/{temp.name}")
            return False
        return True

    names = [category] + (["hair_back"] if params.get("back") else [])
    names = [name for name in names if wanted(name)]
    if names:
        for name, picture in draw_part(letter, category, number, params).items():
            if name in names:
                (root / name).mkdir(parents=True, exist_ok=True)
                stamp = PngInfo()
                stamp.add_text(STAMP, fingerprint(picture))
                picture.save(root / name / f"{part_id}_temp.png", optimize=True, pnginfo=stamp)
                made.append(name)
    return made, kept


def jobs(root, redo=None):
    """redo: None: only what is missing; []: all; or letters and letter/category."""
    for letter, categories in SPEC.items():
        for category, entries in categories.items():
            again = redo is not None and (not redo or letter in redo or f"{letter}/{category}" in redo)
            for number, params in (more(1, entries) if isinstance(entries, list) else entries).items():
                yield root, letter, category, number, params, again


def build(root, redo=None):
    made, kept = {}, []
    with ProcessPoolExecutor(6) as pool:
        for names, left in pool.map(_build_part, jobs(root, redo), chunksize=4):
            kept += left
            for name in names:
                made[name] = made.get(name, 0) + 1
    print(f"{sum(made.values())} templates drawn: {made}")
    if kept:
        print(f"{len(kept)} left as they are, somebody has drawn into them: {', '.join(kept)}")


def sheet(root, path, letters, per_letter=8):
    """Faces of each letter: its hairs in turn, and the other parts along with them."""
    parts = {}
    for category in LAYERS:
        for file in (root / category).glob("*.png"):
            match = re.fullmatch(r"([A-Z])(\d+)(_temp)?", file.stem)
            if match:
                parts.setdefault((match[1], category), {})[int(match[2])] = file
    out = Image.new("RGB", (per_letter * SIZE[0], len(letters) * 262), (225, 215, 195))
    draw = ImageDraw.Draw(out)
    for row, letter in enumerate(letters):
        for column in range(per_letter):
            face = Image.new("RGBA", SIZE, (225, 215, 195, 255))
            hairs = sorted(parts[(letter, "hair")])
            hair = hairs[column % len(hairs)]
            for category in LAYERS:
                files = parts.get((letter, category), {})
                if category == "facial_hair":
                    # Every third one shaved.
                    number = sorted(files)[column % len(files)] if files and column % 3 != 2 else None
                elif category == "hair_back":
                    number = hair
                else:
                    number = sorted(files)[column % len(files)]
                if number in files:
                    face.alpha_composite(Image.open(files[number]).convert("RGBA"))
            out.paste(face.crop((0, 0, SIZE[0], 260)).convert("RGB"), (column * SIZE[0], row * 262))
            draw.text((column * SIZE[0] + 4, row * 262 + 4), f"{letter} hair {hair}", fill=(120, 0, 0))
    out.save(path)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--redo", nargs="*")
    parser.add_argument("--sheet", nargs="+")
    parser.add_argument("--root", type=Path, default=ROOT, help="another folder than Assets/Portraits")
    options = parser.parse_args()
    if options.sheet:
        sheet(options.root, options.sheet[0], options.sheet[1:] or sorted(SPEC))
    else:
        build(options.root, options.redo)
