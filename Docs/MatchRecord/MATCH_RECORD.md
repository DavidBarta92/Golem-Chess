# The match record

Every match is kept as one list of what happened, in order: which stamp went on
which square, which golem moved where, what was captured, what an effect did.
The move strip at the top of a match is drawn from it, and it is on disk, so a
match can be looked back later.

| | |
| --- | --- |
| `Scripts/MatchRecord.gd` | the record: `events` in memory, and their lines for the file |
| `GameStateData.match_record` | where the rules find it; null where there is none |
| `Scripts/NetworkGameHost.gd` | starts and closes it, adds what the players do |
| `Scripts/StampEffectResolver.gd`, `Scripts/GameState.gd` | add what comes of it |
| `Scripts/MatchRecordView.gd` | what one of the players may know of it |
| `Scripts/MatchRecordCopy.gd` | what a player's board has been told of it so far |
| `Scripts/MatchRecordFile.gd` | a record on disk |
| `Scripts/MatchView/MatchLog*.gd` | the move strip |
| `tools/match_record.py` | prints a match as text, and checks records |

## Which matches have one

Every match played through the Multiplayer scene: story, random opponent, AI
batches, and networked matches, those on the machines of both players and on the
dedicated server. The tutorial and the puzzles have none, and the AI's
simulations drop it from their copy of the match (`AIStateSimulator`).

The files are in `match_records/` in the folder of the CSV logs:
`user://ai_match_logs/` on a player's machine
(`%APPDATA%\Godot\app_userdata\Golem\ai_match_logs\` on Windows), the batch's
own folder for an AI batch, next to the executable on a dedicated server. The
name is the match's id, the same as in the CSV rows. A long match takes about
200 kB; nothing deletes old ones.

A line is in the file as soon as its action is over, so a match that crashes is
there up to that point.

**A networked match has a file on both players' machines**, `<id>_white.jsonl`
and `<id>_black.jsonl`. While the match is on, it holds only what that player
knows, the other codex and hidden golems left out: anybody could open it. When
the match is over, the host sends the whole record and the file becomes that,
the same on both sides. If the match breaks off - the host is gone, or the
player leaves - what is there stays, with `"partial": true` in its first line.
The dedicated server writes the whole record as it goes, as `<id>.jsonl`.

## The file

One JSON object a line (`.jsonl`):

1. the match: who plays, the version, the mode, what a crown costs, and whose
   machine it is (`own_player`: 0 or 1; none where nobody plays);
2. the position the match starts from;
3. then for every action its events, and the position they led to.

Because the whole position is there after every action, a playback shows any
point of the match without running the rules, and keeps working after the rules
or a stamp change. Stamps go by the name they had then.

Squares go by name: `a1` is the left end of white's home row, the letter is the
column and the number is the row. Player 0 is white. A field that would be empty
or false is left out; lists of two are white's and black's.

`FORMAT` in `MatchRecord.gd` goes up when a reader written for the older files
would misread the new ones. A new event type or field does not need that.

## Events

Each has `n` (1, 2, 3 …), `turn` (half-turns finished before it), `ms` (since
the deal) and `type`. What a player did comes first, what came of it follows.

**What a player did**

| type | fields |
| --- | --- |
| `affix` | `player`, `square`, `stamp`, `print`, `steps`, `covers` (the stamp under it) |
| `page` | `player`, `from`, `to` (pages from 0), `by_itself` (the open page had run out) |
| `crown` | `player`, `square`, `from` (when the crown moved), and the `stamp` and `print` of the golem that got it |
| `move` | `player`, `from`, `to`, `stamp`, `print`, `crown`, `shared` (the other side's golem), `hidden` (the opponent does not see who moved), and `captured` or `struck` (a shield took the blow, nobody moved): the golem that was hit |
| `turn` | `player` whose turn begins, `ended_by`: `move`, `button`, `third_stamp` (the first turn's three stamps), `forced` (an AI with no way to finish) |

**What came of it**

| type | fields |
| --- | --- |
| `points` | a crown meter: `player`, `from`, `to`, `by`: `turn`, `crown`, `crown_lost`, `se_tenant_whole`, `se_tenant_broken`, `effect` |
| `effect` | a stamp's effect goes off: `player`, `square`, `stamp`, `effect`, `trigger`. What it does follows as events of its own |
| `steps` | `player`, `square`, `from`, `to`, `by`: `move` or `effect` |
| `expire` | a stamp ran out: `player`, `square`, `stamp`, `print`, `by`: `move` or `effect` |
| `return` | a Returner goes back to the codex: `player`, `square`, `stamp`, `print`, `by`: `captured_returner`, `expired_returner`, `covered_returner`, `effect_capture` |
| `transfer` | `how`: `steal`, `give`, `grant`; `stamp`, `print`, `from`, `out_of`, `to`, `into`: `hand`, `codex`, `deleted` (no room for it) |
| `throne` | `player`, `from`, `to` |
| `zone`, `zone_end` | frozen or closed squares: `effect`, `player`, `squares`, `turns`, `fresh`, `from`, `target` |
| `blast` | a bomb: `player`, `stamp`, `square`, `squares`, `taken`, `shielded` |
| `removed` | a golem taken by an effect: `golem` |
| `shield`, `shield_broken` | `player`, `square` |
| `hide`, `show` | `player`, `square`, `turns` |
| `respawn` | a captured golem is back: `player`, `square`, `waited`, `free` (not locked) |
| `wait` | no free home square for it: `player`, `from` |
| `out` | a captured golem is gone for good: `player`, `freed` (the square of the locked golem that is free now; none when that one is still waiting) |
| `end` | `winner`, `reason`: `base_reached`, `no_valid_move`, `time_expired`, `opponent_left`, `debug_win` (the developer's shortcut) |
| `left` | the match was left with no result |

## What a player is told

The host tells each player's board what is new with the state after every action
(`match_news`, see [NETWORKING.md](../Networking/NETWORKING.md)), and the board
keeps it (`MatchRecordCopy`). `MatchRecordView` cuts it to what that player may
know: what they did themselves and whatever their board shows. Of a golem hidden
from them:

- `steps`, `hide`, `show` and the shield's two events are left out;
- `affix`, `effect`, `expire` and `return` come without `square`: the board tells
  which stamps are out of sight, only not where;
- `move` comes without the end they did not see, and without `stamp` and `print`
  if they saw neither. One that wears the crown keeps both squares, as the crown
  always shows. A move that captures or strikes is told in full.
- `crown` comes without `stamp` and `print`: it shows where the crown went, not
  what wears it.

A cut event has `"unseen": true`, and so does a golem in a cut position. Events
are numbered per copy, so nothing gives away that one is missing.

## The position

`player` to move, `golems` (`at`, `player`, `stamp`, `print`, `steps`, `crown`,
`locked`, `used` this turn, `shield`: `up` or `spent`, `hidden` for so many
turns), `waiting` golems, `thrones`, `zones`, crown `points`, `codexes` page by
page, `open_pages`, `turns_played`, `this_turn` (stamps put on, moved, page
turned, crowned), `clocks` in seconds, and `codex_prints` when anyone has a
print chosen.

## When a new effect comes

Whatever an effect changes on the board, in a codex or on a meter needs an
event, added where the change happens:

```gdscript
if game_state.match_record != null:
	record_golem_event(game_state, "steps", piece, piece_pos, {"from": before, "to": after, "by": "effect"})
```

- **Ask for the record first**, and only then put the data together: the AI runs
  the same code thousands of times a turn without one.
- **Use a type from the tables** if one says what happened. A new type goes into
  the tables here, and into `describe()` and `play()` in `tools/match_record.py`.
- **Something new to know about a position** - a mark on a golem, a new kind of
  square - goes into `describe_golem()` or `describe_position()`, and into
  `board_of()` in the tool.
- **May the opponent know it?** If the event can happen to a hidden golem, or
  tells something of a codex, `MatchRecordView` has to cut it.
- **Should it show on the move strip?** An `effect` event does by itself, as its
  icon. Anything else has to be put on a mark in `MatchLogTurns`.

Then play a match with the stamp and run the check:

	python tools/match_record.py --check "<the folder>/match_records"

It plays the events over the first position and compares the result with every
position in the file. If something changed that no event tells, it says where.

## The tool

	python tools/match_record.py                 # the last match on this machine, as text
	python tools/match_record.py --board FILE    # any match, with the board after each half-turn
	python tools/match_record.py --check DIR     # do the events explain every position?
	python tools/match_record.py --check --kinds DIR   # and how often each kind came up

A match that broke off is printed too, with what its player did not see left
open; `--check` counts it as unfinished.

## The move strip

At the top of a match the picture's left corner is torn and curls up. A click on
it tears the top of the picture off all along, and the moves are on the paper
behind it; the mark at the left end puts the picture back. The tutorial and the
puzzles have no record, so they have no strip either.

| | |
| --- | --- |
| `MatchLogController` | keeps the board's copy, passes on what the board has already played out, and says what a mark is about: its squares, and its stamp or golem |
| `MatchLogStrip` | the paper, the tear and the corner. It is the top bar's paper (`TornPaperStrip`) lying behind the picture (`lies_behind`) |
| `PaperCurl` | the curled-up part, at rest and running along with the tear |
| `MatchLogMoves` | the moves: scrolling, the cursor, the tints |
| `MatchLogTurns` | makes half-turns and marks of the events |
| `MatchLogPen` | draws a half-turn, or measures it |
| `Scripts/StampSigillum.gd` | the sigillum cut out of its stamp, as a small picture |
| `MatchLogInfo` | the paper below the mark under the cursor: the stamp or the golem with its description |
| `BoardSquareNames` | a-g and 1-7 painted on the board |

- **What is on it:** a half-turn after the other, the player's own tinted blue
  (both sides' golems are shown from the front, so they look alike). A stamp put
  on is its sigillum and its square; a crowning is a crown; a move is the golem,
  in the picture the info beside the board shows, and its two squares; what it
  took follows a cross. The last two half-turns have the names and the effects as
  well, a taken golem's new square, and an hourglass where a stamp ran out. What
  the player did not see is a pale golem with a question mark. Turned pages and
  crown points are left out.
- **With the cursor on a mark** the board shows its squares
  (`BoardMarkerController.show_told_move`), and a paper comes out below it: the
  whole stamp with its description for a sigillum, the golem with its name and
  its stamp's description for a golem or a crown. The cursor can go down to the
  paper, where the underlined words explain themselves
  ([Docs/Glossary/GLOSSARY.md](../Glossary/GLOSSARY.md)); the board does not
  react under it. A golem the player did not see says only that. The wheel or a
  drag goes back; the strip follows the match again once the cursor is off it.
- **An event is on the strip once the board has played it out**, not when it
  arrives, so the strip never gives away what is about to happen.
- **Where to tune it:** the height, the corner and the curl at the top of
  `MatchLogStrip`; what a mark looks like at the top of `MatchLogPen`; the tints,
  how many half-turns are written in full and the scrolling at the top of
  `MatchLogMoves`; the paper below a mark at the top of `MatchLogInfo` (its
  height is chosen to end above the board on a 16:9 screen); the squares' names
  at the top of `BoardSquareNames`. The clock
  hangs below the strip (`TurnHudController.TURN_TIMER_GAP`), so a taller strip
  needs that too.
- **The pictures are small copies** made at run time (`MatchLogPen._get_small`):
  the originals have no mipmaps and would be all jags at this size. A sigillum is
  painted once, about 2 ms, from what `StampVisual` and `StampPatternView` say of
  the stamp, so a change to a stamp's look shows in it by itself, except a new
  layer or shader: its halftone, washes and foil are left out, too fine for it.
  A new stamp type's shape goes into `StampSigillum.prepare_shapes()`.

## The CSV logs

`MatchCsvLogger` goes on as it was, for the balance: many matches in one table,
with values worked out for it (distances, legal moves, the AI's level). It is
kept for single-player matches, AI batches and the dedicated server. A single
match cannot be rebuilt from it: the crown, the squares golems come back to,
the shields and the clocks are only in the record. The two share the match's id.
