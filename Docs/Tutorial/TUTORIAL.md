# Tutorial

Played right after the first comic, before the first match against Grandpa:
a short intro with Grandpa's pictures, then **one whole game against him that
the girl wins**. Every turn of hers has a task, but nothing is held back: she
may do anything the rules allow. When the rules say no, Grandpa says why. When
a turn misses its task or leads nowhere, he says so and sets the board back to
how it was when the turn began.

| | |
| --- | --- |
| `Scenes/Tutorial.tscn` | the scene: the match board, the dialogue panel, the intro and the outro |
| `Scenes/TutorialIntro.gd` | the intro's pictures and its six lines |
| `Scenes/TutorialController.gd` | carries the game out on the board: snapshots, lines, marks, Grandpa's turn played stamp by stamp, putting back |
| `Scripts/Tutorial/TutorialDirector.gd` | the logic, with no scene in it: the codexes, each turn's task, the verdict on a turn, Grandpa's plan, why a refusal happened |
| `Scripts/MatchState/TutorialMatchAdapter.gd` | the local host the game runs on, `restore_snapshot()`, Grandpa's scripted page turn, crown and move |
| `Scripts/MatchView/HintGlow.gd`, `PieceHintGlow.gd` | the pulsing yellow light on what a word means, the same as the turn reminder's and the new menu buttons' |
| `Localization/translations.csv` | the `TUT_…` lines; `TUTORIAL_OUTRO_…` for the question at the end |
| `tools/tutorial_check/` | the checks, see below |

## The intro

Six lines (`TUT_INTRO_1` … `6`), one picture beat each: stamp and golem;
the circle sigillum; the pentagon, the Returner; the marks and the number, on
the three stamps of the first page; the codex; the board and the goal, with the
crown meters on its rim. The beats themselves are described at the top of
`TutorialIntro.gd`.

A figure is a golem from the start, asleep until a stamp goes on it, as in
Grandpa's comic. It does not *become* a golem.

In the second line the word "sigillum" glows until the cursor has been on it
(`DialoguePanel.invite_to_term()`). That is how the player finds out that
underlined words answer. Nothing else lights up on its own: the marks, the
number, the codex and the crown meters glow only while the cursor is on their
word. What is still the intro's own picture then (the drawn sigilla, its
notebook) it hands over itself, in `TutorialIntro.get_term_targets()`.

The End turn tab and the clock stay back (`HUD_HELD_BACK`). The tab comes in
with the first task, and the rules keep it disabled until a stamp is on. The
clock never comes in.

## A turn of hers

1. `TutorialDirector.begin_player_turn()` picks the task, its line and its
   marks. The controller keeps a snapshot of the game.
2. She plays. What she does is noted: the affixes, the crown, the move. Some
   steps get a word **the moment they are made**, with what is left to do as
   its last paragraph, which becomes the turn's task line:

   | Step | Line | Then |
   | --- | --- | --- |
   | the first stamp of the game | | `TUT_TASK_END_TURN`, and the tab glows |
   | the page turned to the War Drummer he asked for | | `TUT_TASK_ABILITY` |
   | the War Drummer goes on, the first time | `TUT_EVENT_ABILITY` (`…_UNASKED` before its task) | `TUT_STEP_MOVE`, or the task still ahead (`TUT_STEP_CAPTURE` …) |
   | the crown on a bare golem | | `TUT_CROWN_NEEDS_STAMP` |
   | the crown on a golem with a good stamp, or that stamp on the crowned one | `TUT_CROWN_READY` | `TUT_STEP_MOVE` |
   | turned past the War Drummer; a stamp on the crowned golem that does not reach his throne | the reason | the board goes back at once: the turn could not have counted any more |

   These are `react_to_affix()`, `react_to_page_turn()` and `review_crown()` in
   the director, and `react()` in the controller. A word that waits for the end
   of the turn is easily missed, because Grandpa's turn follows it.
3. When the turn ends, `review_turn()` gives one of three verdicts:
   - **accept**: anything worth a word is said (each only once, the first time
     it happens), and Grandpa plays;
   - **retry**: Grandpa says why, the yellow light shows where it would have
     worked, and after `put_back_delay_seconds` the board goes back to the
     snapshot;
   - **punish**: she left a golem where he can capture it. He captures it, says
     so, and the board goes back. This only starts once the danger has been
     taught, with the approach task.
4. A crown put on a golem that cannot get to his throne goes back at once
   (`review_crown()`), without undoing the rest of the turn.

The task is the first of these that applies (`choose_task()`):

| Task | When | Done when |
| --- | --- | --- |
| affix | first turn | a stamp is on, and End turn is pressed |
| first move | she has not moved yet | any move |
| defend | his crowned golem stands where she can capture it | it is captured |
| win | her crowned golem can step onto his throne | it does |
| capture / close in | no capture yet; close in when there is nothing to capture | a capture |
| ability | the War Drummer has not been affixed yet and can be | it is affixed |
| bring | her crown is on the board | the crowned golem gets closer to standing ready by his throne |
| crown | the meter is full and a golem stands ready | a crowned golem that reaches his throne |
| approach | no golem of hers stands ready by his throne | one gets closer |
| wait | nothing else | anything that keeps the ready golem ready |

A golem **stands ready** (`ready_golems()`) when he cannot capture it, it is
not locked, and either its stamp takes it onto his throne or it has no stamp
and stands on a square from which a stamp could. "Closer" is counted in turns,
not squares (`turns_to_ready()`). A turn is only put back for not getting
closer if some single move or affix would have (`approach_options()`,
`bring_options()`), and those are the squares that then glow.

Every lesson happens once, whenever it happens. A player who finds something
early (the War Drummer, for one, can come up on the second turn) gets a line
about it then, and its task is left out later.

**A refusal.** `MatchBoard.player_action_refused` comes from the input
controllers, in the tutorial and in a match alike. It fires for a golem that
has no move, a square the picked golem cannot go to, or a stamp let go on a
golem it cannot go on. `explain_refusal()` turns it into a line (a star on an
empty square, a filled circle on an enemy, out of reach, locked, bare, just
stamped …). The task line comes back after `refusal_line_seconds`. An
out-of-reach click on an empty square gets no word: it is as often a way of
letting go of the golem. The End turn tab, the page turn and the crown need
none either: they cannot be pressed or picked up while the rules say no.

## Grandpa

His codex is `GRANDPA_PAGES`, hers is `PLAYER_PAGES`. The War Drummer sits on
the third and fourth pages, so the first turn cannot reach it.

On his first turn the Monk goes on the golem nearest her stamped ones, so it
can come into her reach, and its one move runs out there: that shows expiry.
The Knight goes on the farthest golem. After that `plan_grandpa_turn()` tries
every turn worth weighing and scores it:

- **before her first capture**: leave her a target, best of all on a star of
  hers and where he cannot take back;
- **after it**: keep out of her reach and walk towards her throne. On the turn
  before his meter fills, he moves a golem near her throne that she can
  capture;
- **his crown**: once, after her first capture, and only on a golem she can
  capture next turn and stand on safely. That makes the defend lesson;
- **always** (`_score_courtesy()`): leave her a safe square by his throne, leave
  her golems alone (above all the ready one and the crowned one), and keep his
  own throne free.

He never captures except to punish, never stands on a throne, and his crowned
golem never moves. So the game cannot be lost: the girl wins it, by any route
she finds to the throne.

The result goes up without the win's tune and its lead-in
(`MatchBoard.plays_result_sound` off): the scene's own music plays on under the
end, and the two do not go together.

## Words and the yellow light

Grandpa's lines underline the game's words as the match info does
(`DialoguePanel.enable_glossary()`). The tutorial adds terms of its own,
`Glossary.TUTORIAL_TERMS`: sigillum, marks, ability, base line, and the ones
said of one player (below). The cursor on an underlined word opens its explanation, and what the word means glows
meanwhile (`TutorialController.term_targets()`) with the pulsing yellow light
the turn reminder and the new menu buttons use:

| Term | What glows |
| --- | --- |
| throne, base line | their squares |
| crown | the crowned golem, hers first; with nobody crowned, the crown's place at the end of her meter |
| crown point | both meters |
| stamped golem, Returner | those golems, those stamps' sigilla |
| marks | every mark on the stamps of the open page, each with its own light |
| `mark_move`, `mark_capture`, `mark_both` | only that kind of mark; if the open page has none, her golems whose stamp has it |
| number, ability, sigillum | that part of the stamps; the ability only on those that have one |
| codex, affix | the codex |

**Whose it is.** A word said of one player lights up only that player's: "your
throne" hers, "my throne" Grandpa's. These are terms of their own with
`own_` or `opponent_` in front (`own_throne`, `opponent_base_line` …), always
from the girl's side. They have their own words (`GLOSSARY_OWN_THRONE_WORDS`)
and share the explanation of the term they belong to. A line that names one
player's thing in a way the words do not cover yet lights up both players', so
add its stem there.

The light always goes behind what is meant: behind a golem, behind the codex,
under the crown meter's pits, and on a stamp between its paper and its number
or marks (`HintGlow.attach_under()`). On a square of the board it lies on a
layer at z 9 (`GLOW_LAYER_Z`), above the thrones' tiles, which reach 8, and
below the pieces. The squares and golems of a hint after a put-back turn glow
the same way.

**The marks in a line.** `<mark_move>`, `<mark_capture>` and `<mark_both>` put
the stamp's own mark into the text (`DescriptionMarkup.replace_mark_tags()`).
Their words mean other things in other lines, so they have no word list: the
line links them itself, picture included, as in
`[url=mark_capture]<mark_capture> capture only[/url]`
(`Glossary.LINKED_TERMS`).

**A new line:** write it short, and keep the stamp names in English in the
Hungarian too. Then run `lines.gd` (below) to see what it underlines. A stem
ending in `=` in `GLOSSARY_…_WORDS` matches only the whole word ("jelek=", not
"jelekre"). A wrong underline is fixed in the line's wording, or by narrowing
a stem. Remember that a stem change reaches the stamp descriptions too, so
check those with `--stamps`.

## Tuning

On the `TutorialController` node: Grandpa's thinking and the pauses between
his stamps, reading speed (`reading_chars_per_second`, which sets how long he
waits after a line has been written out), `put_back_delay_seconds` and
`refusal_line_seconds`. How far the light spreads on each kind of thing is at
the top of `TutorialController.gd` (`…_SPREAD`, `…_STRENGTH`), its colour and
pulse in `HintGlow.gd`.

## Checking it

There are four checks. Run them with `APPDATA` pointed at a scratch folder:
the tutorial is a story node of the save.

- **`check.gd`**, headless. It plays the director's game many times through the
  real host, with simulated players of five styles: follower, sensible, random,
  greedy and timid. Every game must end in her win; the exit code is 1 if one
  does not. It prints the turn counts, where the first capture and the ability
  came, and where a game got stuck. Run it after any change to the director:

  `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/tutorial_check/check.gd -- --runs=80 --seed=1`

  In December 2026, all 120 games of two runs ended in her win: sensible in
  7–10 turns (median 8), the others at a median of 10–13. Grandpa's crown,
  and with it the defend lesson, came in about half of the sensible player's
  games and in nearly all of the slower styles'.
- **`scene_run.gd`**, windowed. A stamp's burn never ends headless. It plays the
  real scene through with a sensible player after a few planned mistakes: a
  missed capture, a refused click, a golem left in reach, and the cursor on
  some words. It also checks that Grandpa reacts to a step while the turn is
  still on, and that the end plays no win tune. It saves screenshots, prints PASS or FAIL, and quits before the
  outro. It runs at 2.5 times the speed and takes one to two minutes; different
  seeds can run side by side, each with its own `APPDATA`:

  `Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/tutorial_check/scene_run.gd -- --out=<folder> --seed=7`
- **`intro_run.gd`**, windowed. It plays the intro in the real scene, with the
  cursor on the words of every line, and fails if a word lights nothing. About
  half a minute:

  `Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/tutorial_check/intro_run.gd -- --out=<folder> --locale=hu`
- **`lines.gd`**, headless. It prints every `TUT_` line in every language with
  what it underlines, straight from the CSV, with no reimport needed.

A `--script` file cannot name the project's classes or autoloads while it
compiles. So these files load the director and the runner by path, at run
time. New CSV rows reach the game itself only once the editor has reimported
the translations.
