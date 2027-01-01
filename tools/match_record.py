#!/usr/bin/env python3
"""Reads match records (Scripts/MatchRecord.gd, Docs/MatchRecord/MATCH_RECORD.md).

    python tools/match_record.py                    # the last match played here, as text
    python tools/match_record.py FILE               # that match
    python tools/match_record.py --board FILE       # with the board after every half-turn
    python tools/match_record.py --check FILE|DIR   # do the events explain every position?

--check plays the events over the first position and compares what comes out
with the position written after each action. A difference means that something
changed on the board or in a codex without an event telling it - usually a new
effect that does not add one. Exit code 1 if there was any.

A networked match that broke off leaves a file with only what the player there
was told ("partial"). It is printed like the others, with what they did not see
left open; there is nothing to check in it.
"""

import argparse
import json
import os
import sys
from collections import Counter
from pathlib import Path

SIDES = ("white", "black")
# These start a new thought; what follows them came of them.
ACTIONS = {"affix", "page", "crown", "move", "turn"}
EFFECT_WORDS = {"frozen_squares": "frozen", "invalid_squares": "closed"}
REASONS = {
    "base_reached": "a crowned golem reached the enemy throne",
    "no_valid_move": "the other side had nothing left to do",
    "time_expired": "the other side ran out of time",
    "opponent_left": "the other side left",
}


def default_dir():
    if os.name == "nt":
        base = Path(os.environ["APPDATA"]) / "Godot"
    elif sys.platform == "darwin":
        base = Path.home() / "Library/Application Support/Godot"
    else:
        base = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "godot"
    return base / "app_userdata/Golem/ai_match_logs/match_records"


def read(path):
    """The match line, and [(events, position after them), ...]."""
    header, steps, events, due = {}, [], [], 1
    with open(path, encoding="utf-8") as file:
        for number, line in enumerate(file, 1):
            data = json.loads(line)
            if data["type"] == "match":
                header = data
            elif data["type"] == "position":
                if data["after"] != due - 1:
                    raise ValueError(f"line {number}: a position after event {data['after']}, but {due - 1} came last")
                steps.append((events, data))
                events = []
            else:
                if data["n"] != due:
                    raise ValueError(f"line {number}: event {data['n']} where {due} was due")
                due += 1
                events.append(data)
    return header, steps


# --- as text

def golem_name(golem):
    name = golem.get("stamp", "bare golem")
    return name + (" with the crown" if golem.get("crown") else "")


def describe(event):
    """The event in a few words, or "" for what goes without saying."""
    kind, side = event["type"], SIDES[event.get("player", 0)]
    square = event.get("square", "?")
    if kind == "affix":
        return f"{event['stamp']} on {square}" + (f" over {event['covers']}" if "covers" in event else "")
    if kind == "page":
        return f"codex opens on page {event['to'] + 1}" + (" by itself" if "by_itself" in event else "")
    if kind == "crown":
        crowned = f" ({event['stamp']})" if "stamp" in event else ""
        return (f"crown {event['from']}-{square}" if "from" in event else f"crown on {square}") + crowned
    if kind == "move":
        name = event.get("stamp", "a golem") + (" with the crown" if "crown" in event else "") + (" (shared)" if "shared" in event else "")
        if "unseen" in event:
            return f"{name} {event.get('from', '?')}-{event.get('to', '?')} out of sight"
        name = ("hidden " if "hidden" in event else "") + name
        if "struck" in event:
            return f"{name} {event['from']} strikes the shield of {golem_name(event['struck'])} on {event['to']}"
        if "captured" in event:
            return f"{name} {event['from']}x{event['to']} ({golem_name(event['captured'])})"
        return f"{name} {event['from']}-{event['to']}"
    if kind == "effect":
        return f"{event['stamp']} on {square} goes off: {event['effect']}"
    if kind == "points" and event["by"] not in ("turn", "crown"):
        return f"{side}'s crown points {event['from']}->{event['to']}"
    if kind == "steps" and event["by"] == "effect":
        return f"{event['square']} steps {event['from']}->{event['to']}"
    if kind == "expire":
        return f"{event['stamp']} on {square} runs out"
    if kind == "return":
        return f"{event['stamp']} back in {side}'s codex"
    if kind == "transfer":
        lost = ", no room for it" if event["into"] == "deleted" else ""
        source = f" from {SIDES[event['from']]}" if "from" in event else ""
        return f"{event['stamp']}{source} to {SIDES[event['to']]}{lost}"
    if kind == "throne":
        return f"{side}'s throne {event['from']}-{event['to']}"
    if kind == "zone":
        return f"{' '.join(event['squares'])} {EFFECT_WORDS.get(event['effect'], event['effect'])}"
    if kind == "zone_end":
        return f"{' '.join(event['squares'])} no longer {EFFECT_WORDS.get(event['effect'], event['effect'])}"
    if kind == "removed":
        return f"{golem_name(event['golem'])} on {event['golem']['at']} is taken"
    if kind == "shield":
        return f"shield up on {event['square']}"
    if kind == "shield_broken":
        return f"shield on {event['square']} breaks"
    if kind == "hide":
        return f"{event['square']} out of sight"
    if kind == "show":
        return f"{event['square']} in sight again"
    if kind == "respawn":
        return f"{side}'s golem back on {event['square']}"
    if kind == "wait":
        return f"{side}'s golem waits for room on the home row"
    if kind == "out":
        return f"{side}'s golem is out" + (f", the one on {event['freed']} is free" if "freed" in event else "")
    if kind == "turn" and event["ended_by"] in ("button", "forced"):
        return f"turn ended by {event['ended_by']}"
    return ""


def draw(position):
    golems = {golem["at"]: golem for golem in position["golems"] if "at" in golem}
    lines = []
    for row in range(7, 0, -1):
        cells = []
        for column in "abcdefg":
            golem = golems.get(f"{column}{row}")
            if golem is None:
                cells.append("--" if f"{column}{row}" in position["thrones"] else " .")
                continue
            letter = golem.get("stamp", "o")[0]
            letter = letter.upper() if golem["player"] == 0 else letter.lower()
            cells.append(("*" if golem.get("crown") else " ") + letter)
        lines.append(f"      {row} {' '.join(cells)}")
    lines.append("         a  b  c  d  e  f  g")
    return "\n".join(lines)


def print_match(path, with_board):
    header, steps = read(path)
    print(f"{header['started']}  {header['mode']}, version {header['game_version']}")
    if "partial" in header:
        print(f"Broke off: this is what {SIDES[header['own_player']]} was told.")
    for player_id, player in enumerate(header["players"]):
        level = f" (AI level {player['level']})" if "level" in player else ""
        print(f"{SIDES[player_id]}: {player.get('name', '?')}{level}")
    print()
    sentences, turn, side, events = [], 0, steps[0][1]["player"], []

    def close_turn():
        if sentences:
            print(f"{turn + 1:4} {SIDES[side]}  {'; '.join(sentences)}")

    for events, position in steps:
        for event in events:
            words = describe(event)
            if event["type"] == "turn":
                if words:
                    sentences.append(words)
                close_turn()
                sentences, turn, side = [], event["turn"], event["player"]
            elif event["type"] in ACTIONS:
                sentences.append(words)
            elif words:
                if sentences:
                    sentences[-1] += f" > {words}"
                else:
                    sentences.append(words)
        if with_board and any(event["type"] == "turn" for event in events):
            print(draw(position) + "\n")
    close_turn()
    last = events[-1] if events else {}
    minutes, seconds = divmod(last.get("ms", 0) // 1000, 60)
    if last.get("type") == "end":
        reason = REASONS.get(last["reason"], last["reason"])
        print(f"\n{SIDES[last['winner']]} wins: {reason}. {turn + bool(sentences)} half-turns, {minutes}:{seconds:02}.")
    else:
        print("\nLeft before it was over.")


# --- do the events explain the positions?

def board_of(position):
    """The parts of a position the events have to account for."""
    golems = {}
    for golem in position["golems"]:
        golems[golem["at"]] = {
            "player": golem["player"],
            "stamp": golem.get("stamp"),
            "print": golem.get("print"),
            "steps": golem.get("steps"),
            "crown": golem.get("crown", False),
            "locked": golem.get("locked", False),
            "shield": golem.get("shield") == "up",
            "hidden": golem.get("hidden", 0) > 0,
        }
    return {
        "golems": golems,
        "waiting": [list(waiting) for waiting in position["waiting"]],
        "thrones": list(position["thrones"]),
        "zones": Counter((zone["effect"], tuple(zone["squares"])) for zone in position["zones"]),
        "points": list(position["points"]),
        "codexes": [Counter(stamp for page in codex for stamp in page) for codex in position["codexes"]],
        "open_pages": list(position["open_pages"]),
        "player": position["player"],
    }


def bare_golem(player):
    return {"player": player, "stamp": None, "print": None, "steps": None, "crown": False,
            "locked": True, "shield": False, "hidden": False}


def expect(what, said, found):
    if said != found:
        raise ValueError(f"{what}: the event says {said}, the board has {found}")


def lose_stamp(golem):
    golem.update(stamp=None, print=None, steps=None, shield=False, hidden=False)


def take_from_codex(board, player, stamp):
    if board["codexes"][player][stamp] <= 0:
        raise ValueError(f"{stamp} is not in {SIDES[player]}'s codex")
    board["codexes"][player][stamp] -= 1


def take_golem(board, said):
    golem = board["golems"].pop(said["at"])
    for key in ("player", "stamp", "steps"):
        expect(f"golem on {said['at']}, {key}", said.get(key), golem[key])
    expect(f"golem on {said['at']}, crown", said.get("crown", False), golem["crown"])


def play(board, event):
    kind, player, golems = event["type"], event.get("player"), board["golems"]
    golem = golems.get(event.get("square"))
    if kind == "affix":
        expect("stamp under it", event.get("covers"), golem["stamp"])
        take_from_codex(board, player, event["stamp"])
        lose_stamp(golem)
        golem.update(stamp=event["stamp"], print=event.get("print"), steps=event["steps"])
    elif kind == "page":
        expect("open page", event["from"], board["open_pages"][player])
        board["open_pages"][player] = event["to"]
    elif kind == "crown":
        crowned = [square for square, other in golems.items() if other["crown"] and other["player"] == player]
        expect("crown before", [event["from"]] if "from" in event else [], crowned)
        for square in crowned:
            golems[square]["crown"] = False
        golem["crown"] = True
        if "stamp" in event:
            expect("crowned golem's stamp", event["stamp"], golem["stamp"])
    elif kind == "points":
        expect("crown points", event["from"], board["points"][player])
        board["points"][player] = event["to"]
    elif kind == "move":
        expect("moving stamp", event["stamp"], golems[event["from"]]["stamp"])
        expect("moving golem's crown", event.get("crown", False), golems[event["from"]]["crown"])
        if "struck" in event:
            expect("shield", True, golems[event["to"]]["shield"])
            return
        if "captured" in event:
            take_golem(board, event["captured"])
        if event["to"] in golems:
            raise ValueError(f"{event['to']} is not empty")
        golems[event["to"]] = golems.pop(event["from"])
    elif kind == "steps":
        expect(f"steps on {event['square']}", event["from"], golem["steps"])
        golem["steps"] = event["to"]
    elif kind == "expire":
        expect("stamp running out", event["stamp"], golem["stamp"])
        lose_stamp(golem)
    elif kind == "return":
        board["codexes"][player][event["stamp"]] += 1
    elif kind == "transfer":
        if "from" in event:
            take_from_codex(board, event["from"], event["stamp"])
        if event["into"] != "deleted":
            board["codexes"][event["to"]][event["stamp"]] += 1
    elif kind == "throne":
        expect("throne", event["from"], board["thrones"][player])
        board["thrones"][player] = event["to"]
    elif kind == "zone":
        board["zones"][event["effect"], tuple(event["squares"])] += 1
    elif kind == "zone_end":
        board["zones"][event["effect"], tuple(event["squares"])] -= 1
    elif kind == "removed":
        take_golem(board, event["golem"])
    elif kind == "shield":
        golem["shield"] = True
    elif kind == "shield_broken":
        golem["shield"] = False
    elif kind == "hide":
        golem["hidden"] = True
    elif kind == "show":
        golem["hidden"] = False
    elif kind == "respawn":
        if event["square"] in golems:
            raise ValueError(f"{event['square']} is not empty")
        golems[event["square"]] = bare_golem(player)
        if "waited" in event:
            state = board["waiting"][player].pop(0)
            expect("lock of the one who waited", "free" if "free" in event else "locked", state)
            golems[event["square"]]["locked"] = state == "locked"
    elif kind == "wait":
        board["waiting"][player].append("locked")
    elif kind == "out":
        if "freed" in event:
            expect("lock", True, golems[event["freed"]]["locked"])
            golems[event["freed"]]["locked"] = False
        else:
            waiting = board["waiting"][player]
            waiting[waiting.index("locked")] = "free"
    elif kind == "turn":
        board["player"] = player
    elif kind not in ("effect", "blast", "end", "left"):
        raise ValueError(f"unknown event type {kind}")


def compare(board, position):
    found = board_of(position)
    for zones in (board["zones"], found["zones"], *board["codexes"], *found["codexes"]):
        for key in [key for key, count in zones.items() if count == 0]:
            del zones[key]
    for key, value in found.items():
        if key == "golems":
            for square in sorted(set(value) | set(board["golems"])):
                expect(f"golem on {square}", board["golems"].get(square), value.get(square))
        else:
            expect(key, board[key], value)


def variant(event):
    """The event with whatever sets its kind apart, for the summary."""
    marks = [str(event[key]) for key in ("by", "how", "ended_by", "reason") if key in event]
    if event["type"] == "out" and "freed" not in event:
        marks.append("of a waiting one")
    for key in ("from", "covers", "struck", "captured", "shared", "hidden", "crown", "waited", "free", "by_itself"):
        if key in event and not (key == "from" and event["type"] != "crown"):
            marks.append(key)
    if event.get("into") == "deleted":
        marks.append("no room")
    return " ".join([event["type"], *marks])


def check(paths):
    seen, positions, failed, unfinished = Counter(), 0, 0, 0
    for path in paths:
        event = None
        try:
            header, steps = read(path)
            if "partial" in header:
                unfinished += 1
                continue
            board = board_of(steps[0][1])
            for events, position in steps:
                for event in events:
                    play(board, event)
                    seen[variant(event)] += 1
                compare(board, position)
                positions += 1
            unfinished += steps[-1][0][-1:] == [] or steps[-1][0][-1]["type"] != "end"
        except (ValueError, KeyError, AttributeError, TypeError, IndexError) as error:
            failed += 1
            print(f"{path}\n    at event {event['n'] if event else 0}: {error!r}\n    {event}")
    return seen, positions, failed, unfinished


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("path", nargs="?", type=Path, default=default_dir())
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--board", action="store_true")
    parser.add_argument("--kinds", action="store_true", help="with --check: how often each kind of event came up")
    options = parser.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    paths = sorted(options.path.glob("*.jsonl"), key=lambda path: path.stat().st_mtime) if options.path.is_dir() else [options.path]
    if not paths:
        sys.exit(f"No match records in {options.path}")
    if not options.check:
        print_match(paths[-1], options.board)
        return
    seen, positions, failed, unfinished = check(paths)
    print(f"{len(paths)} matches ({unfinished} unfinished), {sum(seen.values())} events, {positions} positions, {failed} matches with a difference")
    if options.kinds:
        for kind, count in sorted(seen.items()):
            print(f"{count:7}  {kind}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
