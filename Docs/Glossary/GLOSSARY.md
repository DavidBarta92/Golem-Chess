# Glossary

The game's own words (Returner, crown point, frozen …) are underlined in a
description, and hovering one opens a small box that explains it: in a match,
in the info on the right side and in the one below a mark of the move strip
(`MatchLogInfo`), and in Grandpa's lines in the tutorial.

| | |
| --- | --- |
| `Scripts/Glossary.gd` | the list of terms, and `mark_terms()`, which finds them in a text |
| `Localization/translations.csv` | `GLOSSARY_<TERM>_WORDS`: the word stems to look for, split by `\|`; `GLOSSARY_<TERM>`: the explanation |
| `Scripts/GlossaryLabel.gd` | the label that opens the box by the cursor |
| `Scripts/ExplainBox.gd` | the box itself |
| `DescriptionMarkup.to_bbcode(…, true)` | marks the terms on the way to BBCode |

Nothing is marked in the descriptions themselves, so a new stamp's text gets
its underlines by itself:

- a stem matches from the start of a word and takes its ending along
  (`kódex` → *kódexedbe*); the longest stem wins;
- a stem ending in `=` matches only the whole word (`jelek=` finds *jelek*,
  not *jelekre*; `number=` not *numbered*);
- only the first place a term is in gets the underline, and one in bold comes
  before an earlier plain one.

**A new term:** its id into `Glossary.TERMS`, and its two rows into the CSV.
Keep the explanation to what the description does not say already, two
sentences at most, and check it against the rules in the code.

**In another scene:** use a `GlossaryLabel` and pass `true` to
`to_bbcode()`. Only where the description stays up while the cursor goes over
to it: elsewhere the underline promises something out of reach.

**In the tutorial** the dialogue marks the words itself
(`DialoguePanel.enable_glossary()`), with some terms more that only the tutorial
uses (`Glossary.TUTORIAL_TERMS`: sigillum, marks, ability, base line, and "your
throne" and the like, which mean one player's only), and the
cursor on a word also lights up what it means, with a pulsing yellow glow.
Three more, the kinds of marks, are linked by the lines themselves
(`Glossary.LINKED_TERMS`). See
[Docs/Tutorial/TUTORIAL.md](../Tutorial/TUTORIAL.md). A change to a stem
reaches the stamp descriptions too: `tools/tutorial_check/lines.gd --stamps`
shows what is underlined where.

## Getting to the words in a match

`StampHoverPreviewController` keeps the info up after the cursor has left the
piece or the stamp (`release()`): for `HOLD_SECONDS`, while the cursor keeps
coming closer, and while it is on the info. Whatever it passes over on the way
does not take the info's place (`is_reached_for()`); stopping on it does. A
state arriving in the meantime leaves the info alone while it is being read
(`MatchInputController.put_hover_info_away()`).

## What is drawn on the board

The codex's pages and the crown meters on the board's rim, and an empty throne,
explain themselves in the same box once the cursor has rested on them for half
a second (`Scripts/MatchView/BoardExplainer.gd`). Its first line names the
thing, as no word under the cursor does, and the rest tells how it stands now:
how many stamps the open page holds, how many crown points there are. The texts are the
`EXPLAIN_…` rows of the CSV; the codex's and the crowns' come from their
controllers' `get_explanation()`.

No box while a mouse button is held, over a dialog, or before the intro has
brought the thing in. A throne also keeps quiet with a golem on it, while a
golem is picked to move, and while a right-click pattern is up.

**Another thing on the board:** if it is a `Control`, add it to
`_find_subject()` and have `_explain()` ask its controller.

## Words that mean one thing

- **lépés / move**: what the number on a stamp counts, spent by that golem's
  own moves. **kör / turn**: a player's turn. "+1 lépés", but "3 körre".
- **trón / throne**: the square to reach. It was called the base until
  December 2026: the match logs' columns (`MatchCsvLogger`) and the
  `base_reached` win in them keep that name, so old and new logs read as one
  (only `effect_type` reads `move_base` before and `move_throne` after), and a
  quest saved with the `move_base` effect turns into `move_throne`
  (`QuestCondition.EFFECT_RENAMES`). The throne's stems are "trónod", "trónj",
  "trónom", "trónra" and "trónon": "trón" would underline Prince's
  "trónörökös" too. The **base line** (alapvonal) is the home row.
- **korona / crown**: the English stems are "is crowned", "crowned golem" and
  the whole word "crown"; a bare "crown" would underline Saturn's "Crowned
  with rings".
- **leütik / captured**, never "elesik / falls".
- **pajzs / shield**: the uncapturable effect since December 2026 - one blow
  or one blast breaks it, a stamp gives it once. The code, the `effect_type`
  and the icons keep the name `uncapturable`, and so does the term
  (`GLOSSARY_UNCAPTURABLE`); the texts no longer say "nem üthető / cannot be
  captured".
- **lefagyaszt / freezes** is only the frozen squares' effect; a golem that has
  just been stamped or crowned "cannot move this turn".
