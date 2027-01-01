# Golem-Chess

- [MATCH_SCENE.md](MATCH_SCENE.md) — working on the match scene: how to add to
  it without it getting heavier, and what is worth untangling later.
- [Story/README.md](Story/README.md) — story mode: bosses, comic pages, rewards,
  and how a match comes on screen.
- [Docs/TopBar/HANDOFF.md](Docs/TopBar/HANDOFF.md) — the top bar redesign:
  quest ribbons, counters and the menu button, and how it maps onto
  `Scenes/GlobalTopBar`.
- [Docs/Style/STYLE_PLAN.md](Docs/Style/STYLE_PLAN.md) — UI style: palette,
  type roles, line weight, the ink-stamp texture, and the order to roll them out.
- [Docs/Style/INK_BLOT.md](Docs/Style/INK_BLOT.md) — the ink blot: uneven ink
  density and wandering edges on the UI, the scenes' line art and washes, and
  the stamps; the halftone screen the stamps and the match board are printed
  through; the watercolour on the game's colour (darker rims, uneven washes,
  granulating pigment), the board included; and where to tune them.
- [Docs/Style/FREEZE_ICE.md](Docs/Style/FREEZE_ICE.md) — the ice on frozen
  pieces: how it animates, reflects and bends, and where to tune it.
- [Docs/Style/PIECE_BACKLIGHT.md](Docs/Style/PIECE_BACKLIGHT.md) — the light a
  flash throws on the pieces' backs: the lit copies and shape maps, rebuilding
  them after a back view changes, and where to tune it.
- [Docs/Style/FOIL.md](Docs/Style/FOIL.md) — foil prints: one foil style per
  set, the foil kept to the printed square, the Structures foil that takes its
  pattern from each stamp's own art, the Animals glitter dust on lines and square,
  the height maps, how the colours and the shimmers follow the stamp's tilt
  there and back, and where to tune them.
- [Docs/PackOpening/PACK_OPENING.md](Docs/PackOpening/PACK_OPENING.md) — opening a
  pack: the steps, rarity and its odds, where to tune it, the sounds.
- [Docs/Cutting/CUTTING.md](Docs/Cutting/CUTTING.md) — mouse cuts against a line or
  a die: the logic behind tearing a pack, and how another scene can use it.
- [Docs/Balance/STAMP_VALUE.md](Docs/Balance/STAMP_VALUE.md) — the stamp value
  estimate: the formula, its weights, and the editor plugin that shows it and
  stores it on each stamp.
- [Docs/Balance/CODEXES.md](Docs/Balance/CODEXES.md) — the ready-made codexes in
  `Decks/` that the random opponents play: ten for each set, what each is after,
  how strong it measured, and what the order of the pages does.
- [Docs/Tutorial/TUTORIAL.md](Docs/Tutorial/TUTORIAL.md) — the tutorial: one
  whole game against Grandpa that the girl wins, each turn's task, putting a
  turn back, Grandpa's plan, the underlined words and the yellow light, and the
  headless and windowed checks.
- [Docs/Puzzles/PUZZLES.md](Docs/Puzzles/PUZZLES.md) — puzzles: the letters
  screen, opening an envelope, the puzzle resource and how to make one in the
  editor, and how the board plays it.
- [Docs/StampPainter/STAMP_PAINTER.md](Docs/StampPainter/STAMP_PAINTER.md) — the
  stamp painter trial: drawing a stamp's art in the game, the tools, the mask
  guide and the preview, and where drawings are saved.
- [Docs/Bourse/BOURSE.md](Docs/Bourse/BOURSE.md) — the Bourse (Börze): lots of
  five, made-up buyers and sellers, the free-copy rule for codexes, the coin
  scale, and where to tune them.
- [Docs/Quests/QUESTS.md](Docs/Quests/QUESTS.md) — quests: story, daily and
  regular ones, the conditions and the events behind them, the templates and
  their sizes, swapping, and story quest nodes.
- [Docs/Glossary/GLOSSARY.md](Docs/Glossary/GLOSSARY.md) — the explained words
  in the descriptions: the list of terms, adding one, how the info in a match
  waits for the cursor, how the pages, crown meters and thrones on the board
  explain themselves, and which word means what.
- [Docs/MouseHints/MOUSE_HINTS.md](Docs/MouseHints/MOUSE_HINTS.md) — the line in
  the bottom left corner that says what the mouse buttons do on the thing under
  the cursor: where its words come from, adding one, and how a screen moves it.
- [Docs/Networking/NETWORKING.md](Docs/Networking/NETWORKING.md) — networked
  matches: the player profile sent once and the state sent after every action,
  where new per-player or per-stamp data belongs, the RPC and version rules,
  and how to test with several instances.
- [Docs/MatchRecord/MATCH_RECORD.md](Docs/MatchRecord/MATCH_RECORD.md) — the match
  record: everything that happens in a match as one list and a file it can be
  looked back from, what each player is told of it, the move strip behind the
  top of the picture that shows it, what a new effect has to add to it, the tool
  that prints and checks records, and how it differs from the CSV logs.
- [Docs/SceneTransition/SCENE_TRANSITION.md](Docs/SceneTransition/SCENE_TRANSITION.md)
  — changing screens: the paper fade, waiting for the new screen to settle,
  warming the match and the Collection up at launch, and why scenes do not
  load on a thread.
- [Docs/MainMenu/MAIN_MENU.md](Docs/MainMenu/MAIN_MENU.md) — the main menu: its
  art layers and the build that trims them, how the room and its buttons
  arrive, which button the story unlocks when, and covers.
- [Docs/MainMenu/ANNA.md](Docs/MainMenu/ANNA.md) — Anna on the main menu: her
  drawn layers, rebuilding the rig after a redraw, the bones and what each
  moves, and where to tune her idle motion.
- [Docs/Portraits/PORTRAITS.md](Docs/Portraits/PORTRAITS.md) — portraits: the
  letters and who has which, turning a `_temp` template into a finished part, how
  a random person gets a gender, a name and a face, and the template script.
- [Docs/DemoBuild/DEMO_BUILD.md](Docs/DemoBuild/DEMO_BUILD.md) — the demo build:
  the Demo export presets, what they leave out past the story lock, and how far
  the demo goes.
