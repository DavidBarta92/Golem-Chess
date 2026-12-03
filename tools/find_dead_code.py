#!/usr/bin/env python3
"""Finds leftovers in the project's GDScript: code nothing uses any more.

Run from the project root (it takes about a minute):

    python tools/find_dead_code.py                  # summary and lists on screen
    python tools/find_dead_code.py --out report.txt # the lists into a file

What it lists, each a candidate to look at, not to delete blindly:
- functions nothing calls, and functions only such dead functions call
  (repeated until nothing changes);
- stubs: a function defined once whose whole body is `return <constant>` or
  `pass` - often a switch left off, so whatever its callers do on its other
  side never runs (follow it by hand);
- constants nothing uses, and signals nothing emits;
- class variables that are only ever set to null;
- scripts and scenes nothing loads (by res:// path, uid or class_name);
- RPCs no live code here sends: kept apart and alive, as another peer may
  still call one, and taking one out changes the RPC numbering, which needs a
  new version (Docs/Networking/NETWORKING.md).

How: a whole-word search over every .gd, .tscn, .tres, .cfg, .json and
project.godot, comments left out. A name in a string counts as a use, so a
signal connected in a scene or call("name") is seen.

Limits - so the lists are a floor, not the whole:
- a name shared by two classes counts as used if either is used;
- names put together at run time ("res://Scripts/" + x + ".gd",
  call(name_var)) are not seen;
- code that is called but can never do anything (behind a switch that is
  always off, or on a value that is always null) shows only through the
  stub and always-null lists.
Engine callbacks (_ready, _draw, _get_drag_data, ...) are never listed;
add any missing one to VIRTUALS. Scripts run by hand with --script
(`extends SceneTree`) and editor plugins named in a plugin.cfg are not
listed as unused.
"""

import argparse
import os
import re
from collections import defaultdict

SKIP_DIRS = {".godot", ".git", "__pycache__", "godotsteam", "analysis_outputs"}
CORPUS_EXT = {".gd", ".tscn", ".tres", ".cfg", ".json", ".godot"}

# Engine callbacks: Godot calls these by name.
VIRTUALS = set("""
_init _ready _process _physics_process _input _unhandled_input _unhandled_key_input _shortcut_input
_gui_input _draw _notification _enter_tree _exit_tree _get_minimum_size _has_point _get_drag_data
_can_drop_data _drop_data _make_custom_tooltip _get_tooltip _to_string _get _set _get_property_list
_validate_property _property_can_revert _property_get_revert _initialize _finalize _run _iter_init
_iter_next _iter_get _get_configuration_warnings _enable_plugin _disable_plugin _handles _edit
_make_visible _forward_canvas_gui_input _forward_canvas_draw_over_viewport _get_plugin_name
_get_plugin_icon _has_main_screen _build _apply_changes _save_external_data _can_handle _parse_begin
_parse_end _parse_category _parse_group _parse_property _update_property _clear _integrate_forces
_structured_text_parser _get_allowed_size_flags_horizontal _get_allowed_size_flags_vertical
_get_draw_rect _test_mask _update_layout _save_layout_to_config _load_layout_from_config
_setup_local_to_scene _get_import_options _get_import_order _get_importer_name _get_option_visibility
_get_preset_count _get_preset_name _get_priority _get_recognized_extensions _get_resource_type
_get_save_extension _get_visible_name _import _post_import _pre_import _mix _instantiate_playback
_get_stream_name _get_length _is_monophonic _start _stop _is_playing _get_loop_count _seek
_get_playback_position _tag_used_streams _gui_input _input_event _mouse_enter _mouse_exit
""".split())

WORD = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
FUNC = re.compile(r"^(\s*)(?:static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(")
CONST = re.compile(r"^\s*const\s+([A-Za-z_][A-Za-z0-9_]*)")
SIGNAL = re.compile(r"^\s*signal\s+([A-Za-z_][A-Za-z0-9_]*)")
VAR = re.compile(r"^(?:static\s+)?var\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?::\s*[^=]*)?(?:=\s*(.*))?$")
STUB = re.compile(r"^(return(\s+(false|true|null|0|-1|\"\"|\[\]|\{\}|0\.0|INVALID_[A-Z_]+|Vector2\([^)]*\)))?|pass)$")


def load_project(root):
    text = {}
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for name in filenames:
            if os.path.splitext(name)[1] in CORPUS_EXT:
                path = os.path.join(dirpath, name)
                with open(path, encoding="utf-8", errors="replace") as f:
                    text[path] = f.read()
    return text


def scan(root):
    text = load_project(root)
    lines = {p: t.splitlines() for p, t in text.items()}
    gd_files = sorted(p for p in text if p.endswith(".gd"))
    rel = lambda p: os.path.relpath(p, root).replace("\\", "/")

    # Every word and where it stands, comments left out.
    occurrences = defaultdict(list)
    for path, file_lines in lines.items():
        is_gd = path.endswith(".gd")
        for line_no, line in enumerate(file_lines, 1):
            if is_gd:
                if line.lstrip().startswith("#"):
                    continue
                line = re.sub(r"\s#\s.*$", "", line)
            for m in WORD.finditer(line):
                occurrences[m.group(0)].append((path, line_no))

    funcs, consts, signals, class_vars = [], [], [], []
    func_def_lines = set()
    rpc_funcs = set()
    for path in gd_files:
        file_lines = lines[path]
        for i, line in enumerate(file_lines):
            m = FUNC.match(line)
            if m:
                indent = len(m.group(1).expandtabs(4))
                # A signature may run over several lines, its closing
                # ") -> T:" back at the margin: the body starts after it.
                header, balance = i, 0
                while header < len(file_lines):
                    balance += file_lines[header].count("(") - file_lines[header].count(")")
                    if balance <= 0 and file_lines[header].rstrip().endswith(":"):
                        break
                    header += 1
                end, body = header, []
                for j in range(header + 1, len(file_lines)):
                    l = file_lines[j]
                    if not l.strip():
                        continue
                    if len(l.expandtabs(4)) - len(l.expandtabs(4).lstrip()) <= indent and not l.lstrip().startswith("#"):
                        break
                    end = j
                    if not l.lstrip().startswith("#"):
                        body.append(l.strip())
                funcs.append((m.group(2), path, i + 1, end + 1, body))
                func_def_lines.add((path, i + 1, m.group(2)))
                if i > 0 and file_lines[i - 1].lstrip().startswith("@rpc") or line.lstrip().startswith("@rpc"):
                    rpc_funcs.add((path, i + 1))
                continue
            m = CONST.match(line)
            if m:
                consts.append((m.group(1), path, i + 1))
            m = SIGNAL.match(line)
            if m:
                signals.append((m.group(1), path, i + 1))
            if not line.startswith((" ", "\t")):
                m = VAR.match(line.split("#")[0].rstrip())
                if m:
                    class_vars.append((m.group(1), path, i + 1, (m.group(2) or "").strip()))

    definitions = defaultdict(int)
    for name, *_ in funcs:
        definitions[name] += 1

    # Dead functions, then those only dead functions use, until it settles.
    # An RPC is an entry point - another peer may call it - so it and what it
    # calls stay alive; it is listed apart when no live code here sends it.
    dead = set()
    dead_ranges = defaultdict(list)

    def is_used(name, path, start):
        for p, l in occurrences.get(name, []):
            if (p, l, name) in func_def_lines:
                continue
            if any(a <= l <= b for a, b in dead_ranges[p]):
                continue
            return True
        return False

    changed = True
    while changed:
        changed = False
        for name, path, start, end, _ in funcs:
            if (path, start) in dead or name in VIRTUALS or (path, start) in rpc_funcs:
                continue
            if not is_used(name, path, start):
                dead.add((path, start))
                dead_ranges[path].append((start, end))
                changed = True
    unsent_rpcs = sorted((rel(p), s, n) for n, p, s, e, b in funcs if (p, s) in rpc_funcs and not is_used(n, p, s))

    stubs = [(n, p, s, b[0]) for n, p, s, e, b in funcs
             if (p, s) not in dead and n not in VIRTUALS and definitions[n] == 1 and len(b) == 1 and STUB.match(b[0])]

    def unused(items):
        return [(n, p, l) for n, p, l in items if not any((q, k) != (p, l) for q, k in occurrences.get(n, []))]

    unused_consts = unused(consts)
    all_gd = "\n".join(text[p] for p in gd_files)
    never_emitted = [(n, p, l) for n, p, l in signals
                     if not re.search(r"\b%s\.emit\b|emit_signal[^\n]*\"%s\"" % (n, n), all_gd)]

    always_null = []
    for name, path, line, init in class_vars:
        if init not in ("", "null"):
            continue
        assign = re.compile(r"(?<![A-Za-z0-9_])%s\s*=(?!=)\s*(.*)" % re.escape(name))
        values = []
        for p in gd_files:
            if name not in text[p]:
                continue
            for l_no, l in enumerate(lines[p], 1):
                if (p, l_no) == (path, line):
                    continue
                for m in assign.finditer(l.split("#")[0]):
                    values.append(m.group(1).strip())
        if (values and all(v.startswith("null") for v in values)) or (not values and init == "null" and len(occurrences.get(name, [])) > 1):
            always_null.append((name, path, line, len(values)))

    plugin_scripts = set()
    for p, t in text.items():
        if os.path.basename(p) == "plugin.cfg":
            for m in re.finditer(r'script="([^"]+)"', t):
                plugin_scripts.add(os.path.normpath(os.path.join(os.path.dirname(p), m.group(1))))

    def loaded(path, uid):
        res = "res://" + rel(path)
        return any(p != path and (res in t or (uid and uid in t)) for p, t in text.items())

    unused_scripts, by_hand = [], []
    for path in gd_files:
        uid_file = path + ".uid"
        uid = open(uid_file).read().strip() if os.path.exists(uid_file) else ""
        if os.path.normpath(path) in plugin_scripts or loaded(path, uid):
            continue
        cls = re.search(r"^class_name\s+([A-Za-z_][A-Za-z0-9_]*)", text[path], re.M)
        if cls and any(p != path for p, _ in occurrences.get(cls.group(1), [])):
            continue
        if re.search(r"^extends\s+SceneTree\b", text[path], re.M):
            by_hand.append(path)
        else:
            unused_scripts.append(path)

    unused_scenes = []
    for path in sorted(p for p in text if p.endswith(".tscn")):
        uid = re.search(r'uid="(uid://[a-z0-9]+)"', text[path][:300])
        if loaded(path, uid.group(1) if uid else ""):
            continue
        # A scene its @tool script runs in the editor (a live preview) is
        # opened by hand.
        scripts = [os.path.join(root, s[len("res://"):]) for s in re.findall(r'path="(res://[^"]+\.gd)"', text[path])]
        if any(text.get(os.path.normpath(s), "").lstrip().startswith("@tool") for s in scripts):
            by_hand.append(path)
        else:
            unused_scenes.append(path)

    dead_funcs = sorted((rel(p), s, e, n) for n, p, s, e, b in funcs if (p, s) in dead)
    sections = [
        ("Functions nothing calls (or only dead code)", [f"{p}:{s}  {n}  ({e - s + 1} lines)" for p, s, e, n in dead_funcs]),
        ("RPCs no live code here sends (removing one needs a new version)", [f"{p}:{s}  {n}" for p, s, n in unsent_rpcs]),
        ("Stubs: the whole body is a constant return or pass", [f"{rel(p)}:{l}  {n}  -> {b}" for n, p, l, b in stubs]),
        ("Constants nothing uses", [f"{rel(p)}:{l}  {n}" for n, p, l in unused_consts]),
        ("Signals nothing emits", [f"{rel(p)}:{l}  {n}" for n, p, l in never_emitted]),
        ("Class variables only ever set to null", [f"{rel(p)}:{l}  {n}  ({c} assignments)" for n, p, l, c in always_null]),
        ("Scripts nothing loads", [rel(p) for p in unused_scripts]),
        ("Scenes nothing loads", [rel(p) for p in unused_scenes]),
        ("Run by hand: --script runs and editor previews (for reference, not leftovers)", [rel(p) for p in by_hand]),
    ]
    total_lines = sum(len(lines[p]) for p in gd_files)
    dead_lines = sum(e - s + 1 for _, s, e, _ in dead_funcs)
    summary = (f"{len(gd_files)} scripts, {total_lines} lines, {len(funcs)} functions\n"
               f"dead functions {len(dead_funcs)} ({dead_lines} lines), stubs {len(stubs)}, "
               f"unused constants {len(unused_consts)}, signals never emitted {len(never_emitted)}, "
               f"always-null variables {len(always_null)}, unloaded scripts {len(unused_scripts)}, "
               f"unloaded scenes {len(unused_scenes)}")
    return summary, sections


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--root", default=".", help="project root (default: the current folder)")
    parser.add_argument("--out", help="write the lists to this file instead of the screen")
    args = parser.parse_args()
    summary, sections = scan(os.path.abspath(args.root))
    report = summary + "\n"
    for title, rows in sections:
        report += f"\n== {title}: {len(rows)}\n" + "".join(f"  {row}\n" for row in rows)
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            f.write(report)
        print(summary)
        print(f"lists written to {args.out}")
    else:
        print(report)


if __name__ == "__main__":
    main()
