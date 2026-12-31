# Mouse hints

With the cursor on something that can be clicked or dragged, a line in the
bottom left corner says what the mouse buttons do there: a small mouse with
its left or right button struck, and what a press does. With both, the right
button's line is under the left one's.

`Scripts/MouseHints/MouseHints.gd` (autoload `MouseHints`) finds the hint and
shows it; `MouseHintItem.gd` is one line of it.

## Where a hint comes from

A hint is a pair, `[left, right]`: translation keys, or text already
translated. Empty means not shown. In order:

1. **On the control.** `MouseHints.set_hint(control, "KEY")`, or, for one that
   changes, `MouseHints.set_hint_source(control, func)`, asked every frame
   while the cursor is there. The search follows a click's own way: from the
   hovered control up through its parents, until one that keeps the click
   (`MOUSE_FILTER_STOP`).
2. **From its kind.** A button shows its own text, or its tooltip if that is
   one short line; lists, check boxes, fields and sliders have words of their
   own. A disabled control shows nothing. So an ordinary button needs no code;
   one with neither text nor tooltip shows "Press", which means it wants a
   `set_hint`.
3. **From the screen.** A node in the group `MouseHints.SOURCE_GROUP` has the
   last word, through `get_mouse_hint(hovered, control_hint)`. For screens
   where a click means more than the control knows:
   - the match board, where a click is read off the cursor's square
     (`MatchInputController.get_mouse_hint()`). It has to follow the rules of
     `handle_input()` next to it: change the two together. A piece hidden from
     the player must read as an empty square there.
   - the Collection: stamps, the magnifier, the close-up.

   The same node can lift the lines with `get_mouse_hint_lift()` when something
   of its own lies in the corner: a match puts them above the codex, the stamp
   painter above its status line.

The texts are the `MOUSE_HINT_*` rows of `Localization/translations.csv`.

## Look

- The mice are `mouse_left` and `mouse_right` in `TopBarIcons`, after the
  comics' click icon (`Assets/left-click.png`), redrawn so its lines show at
  the style plan's stroke at this size. They are printed with the ink stamp
  (`InkStampMaterial`), like the top bar's icons.
- Paper lies under the mouse and around the letters, on a layer of its own, so
  the specks are holes in the ink only and the line reads on any picture.
- The text is `MouseHintLabel` in the global theme, the Caption role.
- Sizes, margins and fades are constants at the top of the two scripts.

## Left out

The comic pages: a click anywhere turns them, so the line would stand on the
picture all along. They keep their own click icon, which comes after 15
seconds of waiting. Buttons on them do get a hint.
