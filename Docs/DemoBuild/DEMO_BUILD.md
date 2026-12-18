# The demo build

A build without anything the story only reaches from its lock on
(`locked_from_node_id` in `Story/story_definition.tres`, see "How far a
version's story goes" in [Story/README.md](../../Story/README.md)). The normal
build only locks that part; the demo does not have it, so it cannot be dug out.

## Making one

Project > Export, then one of:

| Preset | |
| --- | --- |
| Windows Demo | with Steam |
| Windows Demo (itch.io) | without Steam |
| Linux Demo | with Steam |
| Linux Demo (itch.io) | without Steam |
| macOS Demo (itch.io) | without Steam; a zipped `Golem.app` |

The macOS preset needs Godot's macOS export template (Editor > Manage Export
Templates). From Windows it can only make a `.zip`, signed ad hoc and not
notarized: macOS asks before the first start (System Settings > Privacy &
Security > Open Anyway), so say so on the itch.io page. It is a universal
build, which Godot exports only with Project Settings > Rendering > Textures >
VRAM Compression > Import ETC2 ASTC on (a one-time reimport; the Windows and
Linux presets leave those textures out). Without it, set
`binary_format/architecture` to `x86_64`, which Apple Silicon runs through
Rosetta. The demo check reads the pack inside the zip.

Nothing else to do. The Output panel ends with how many files were left out, and
the export reports an error if one of them is in the finished build after all:
do not publish that one. The same from the command line:

    godot --headless --path . --export-release "Windows Demo" ../Golem_demo.exe

## How far the demo goes

As far as the lock: move `locked_from_node_id` on, and the next demo has more.
With no lock the export fails, rather than make a demo of the whole game.

## What is left out

`addons/demo_export` works it out from the project's files at every export
(`demo_content.gd`), for any preset with the custom feature `demo`:

- The story nodes from the lock on, and the unlock code. The demo's story simply
  ends where the lock was, and the Play window says it goes on in a later version.
- In the content folders (`CONTENT_DIRS`: stamps, prints, piece visuals, codexes,
  packs, puzzles, bosses, comic pages, rewards, portraits) every file the demo
  does not use. New files there are left out until something in the demo uses
  them, so nothing has to be listed anywhere.
- Pictures, sounds and other files that only left-out files use.
- Translations only left-out files and story nodes use, bosses' lines and
  stamps' descriptions.

What counts as used:

- **Bosses, comic pages, reward scenes:** a node before the lock names them.
- **Packs:** a node before the lock unlocks them; and `basic_pack`, which the
  game falls back on.
- **Stamps:** by whole sets. A set is in when a boss, a pack or anything else in
  the demo has a stamp of it.
- **Codexes (`Decks/`):** all of their stamps are in. The random opponents play
  these, so the demo's play fewer.
- **Puzzles:** all or none, by whether the demo unlocks the letters.

## What is still in it

- Everything the demo plays: art, music, texts. Anybody can extract these.
- All of the code, the Bourse's, the puzzles' and the stamp painter's included,
  with their screens. They are too tied into the rest to take out.
- Files nothing in the project uses at all, outside the content folders: an
  unfinished picture in `Assets/` goes in like in any build. Keep those out of
  the project, or in a folder with a `.gdignore`.
- The names of left-out files, in Godot's own list of them
  (`.godot/uid_cache.bin`).

## The save

The demo saves where the full game does, so a player keeps their progress. Stamps
it does not know stay in the collection and the codexes, as they are.
