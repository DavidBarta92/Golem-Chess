# Portraits

A face is nine to eleven pictures on top of each other, one from each folder of
`Assets/Portraits/`, all from the same letter. Two may be missing: the beard, and
the `hair_back` that only long hair has. Bosses have a fixed face; the faces of
random opponents and of the Bourse's buyers and sellers are drawn by lot.

| What | Where |
|---|---|
| The parts | `Assets/Portraits/<category>/<letter><number>.png` |
| Letters: man or woman, how often, how many bearded, whose | `Assets/Portraits/portrait_generation.json` |
| Drawing lots for a face | `Scripts/PortraitLibrary.gd` (`pick_gender`, `random_face`) |
| A whole person: gender, name, face | `Scripts/Story/RandomOpponentFactory.gd` (`create_person`) |
| Names, women's and men's | `Data/random_opponent_names.json` |
| Showing and moving a face | `Scenes/PortraitView.gd` |
| The templates | `tools/build_portrait_templates.py` (which letter gets what), `tools/portrait_template_shapes.py` (the drawing) |

## From a template to a finished part

Files ending in `_temp` (`hair/M2_temp.png`) are templates: the right size, in
the right place, plainly drawn. The game does not see them.

1. Draw over the template.
2. Take `_temp` out of its name: `hair/M2_temp.png` -> `hair/M2.png`.
3. Restart the game if it was running. Nothing has to be listed anywhere.

A letter joins the lots once every category but `facial_hair` has something to
pick. For a boss letter that means a hair and clothes past number 1. Until then
none of its files show up on random people.

A template you have no use for can stay as it is, or be deleted (the script
would draw it again). Faces put together from them: [templates.png](templates.png).

Things to keep:

- The canvas is 249x316, and the picture shows only its rows 58 to 236.
- The eyes stay at height 125: the eyelid that covers them in a blink is there.
- No beard needs no picture. How many of a letter's men have one is its `beard`
  in `portrait_generation.json`, from 0 to 1 (0.5 when it is left out).
- A beard has a hole at the mouth, as the mouth's layer is under it. A big one
  has to cover the longest chin of its letter.
- Glasses are drawn on the `eyebrows` layer: it is over the eyes, and keeps still
  when they blink.
- The skull is the same on every head of a letter, so every hair fits every head.
  The neck is as wide as the letter's clothes are open.
- Long hair is two files with the same number: `hair` in front and `hair_back`
  behind the neck and shoulders. Rename both. A `hair_back` is never picked on
  its own; it comes with its hair.

## The letters

| Letter | Who | Letter | Who |
|---|---|---|---|
| A, B | men | I | Wei; Asian women |
| C | Grandpa; old men | J | Meera; girls |
| D | Gabi | K | Aleksej |
| E | Edmund; older men | L | boys |
| F | Jakub | M | women, slim |
| G | Arjun | N | women, medium |
| H | Darnell; Black men | O | women, full |
| | | P | old women |

In a boss's letter, number 1 of everything is the boss. The 1 of its hair, beard
and clothes is never given to a random person; the plainer parts are.

A new letter is an entry in `portrait_generation.json` and its files.

## How a random person is made

1. Man or woman, by the summed `weight` of the letters that are ready. The
   women's and the men's weights both add up to 100, so with every letter ready
   it is half and half. While few women are drawn, few come up.
2. A given name of that gender.
3. A letter of that gender, by weight, then a part from each category.

The last six people are remembered while the game runs (`RECENT_FACES`): their
hair, beard and clothes come up less, and a letter whose every hair was just
seen waits.

A Bourse seller is saved with the parts of the face, so it stays the same when
new parts arrive. The player's default face and the tutorial mentor's are fixed
in `PortraitLibrary` for the same reason.

## The template script

The templates are ready; it is only needed for more of them, or after a change in
how they are drawn.

    python tools/build_portrait_templates.py                  draw what is missing
    python tools/build_portrait_templates.py --redo M N/hair  draw these again
    python tools/build_portrait_templates.py --sheet out.png M N
                                                    faces of letters, templates too

It never draws over anybody's work. A part that has its final file gets no
template, and every template carries its own fingerprint: `--redo` only touches
the ones that are still exactly as the script left them, and lists the rest. To
add one, put it in `SPEC`; where a letter's eyes, jaw and neck are is in `LETTERS`.
