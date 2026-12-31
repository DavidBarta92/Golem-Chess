# The ready-made codexes

The random opponents play from `Decks/`: sixty codexes, ten for each set. The
boss codexes are among them, and the other fifty-one are grown from those: the
same codex with a few stamps changed and its pages in another order, each around
a plan of its own.

| | |
| --- | --- |
| `Decks/<set>_01.tres` … `_10.tres` | the codexes, `DeckDefinition` resources |
| `Scripts/DeckDefinitionLibrary.gd` | autoload: loads the folder, picks one at random |
| `Scripts/Story/RandomOpponentFactory.gd` | the random opponent: a name, a face, one of these codexes |

Every codex has the same chance. To add one, drop a `.tres` in the folder; to
take one out, delete it. Nothing else lists them.

## Rules they keep

- One set only, 15 stamps, no more than two copies of a stamp.
- No two copies on one page. The AI follows only its two best affixes at a time
  (`AITurnPlanner`), and two copies on the open page can take up both with the
  same move.
- Every page has a stamp that captures and one that walks forward.
- The new codexes of a set differ from each other in at least four stamps. From
  the boss codex they come from they differ in two to seven.
- The boss codexes are copies of the lists in `Story/Bosses/`. When a boss's
  codex changes, change its copy here too.

## What the order of the pages does

Only the open page can be played, so the order decides what an opponent has in
its hands and when. The numbers are black's, from the sixty playing each other
(how: under [How strong they are](#how-strong-they-are)).

- **The first two turns are two pages.** When a page runs out, the codex opens
  the next one by itself, and the player can still turn a page that turn. So a
  side that puts on all of page 1 has page 2 or 3 on its second turn, and one
  that begins by turning the page has page 3 or 4. Black opened with pages 1 and
  3 in 35% of the games, 2 and 4 in 31%, 2 and 3 in 23% and 1 and 2 in 8%.
- **In Courtyard and Animals the two are nearly always two apart,** 1 and 3 or 2
  and 4. The stamps that belong together are on such a pair, and the pages left
  out are the reserve. Courtyard needs all six of those stamps: with fewer on by
  its second turn it won 24% of the games, with six 49%.
- **The other sets often play a page a turn, in order.** Overseals go over
  stamps that are still there, granted and stolen stamps fill the pages again,
  and most Celestials run out early. There the next page matters as much, and
  six stamps by the second turn make little difference.
- **The carrier of the crown is there by the fifth turn.** That is when black
  can crown, and Bicycle and Sun, a crown point each, bring it forward. By then
  a golem that covers two rows a step (Gold General, Cat, Bicycle, Saturn)
  stands two rows from the throne: 57% of the winning steps start there.
- **A stamp that lengthens others comes after them.** War Drummer belongs on the
  second of the two pages, not on the first.
- **Stamps that cannot walk never come two to a page, and at most two to a
  codex.** Cactus, Trebuchet and North Star only capture, and a side with
  nothing to move loses. Celestials are the most exposed to it: their stamps run
  out early, and 11% of the games of the new ones were lost that way.
- **A match is a race.** In 53 logged matches against a person, the sides still
  had 5.2 to 5.8 of their six golems at the end on average. Stamps that walk far
  are worth more than stamps that only threaten.

## How strong they are

The number after each name is measured: the share of games the codex won as
black, the side a random opponent plays, against the other codexes of the sixty
as white. About 710 games each, a quarter at every pairing of AI levels: 3
against 3, 6 against 6, 8 against 8, and white's 8 against black's 3, which
stands for a player who is better than the opponent. Chance alone moves a number
by about 2 points.

| set | boss codexes | grown from them | from – to |
| --- | --- | --- | --- |
| Courtyard | 29, 36% | 51% | 46% – 58% |
| Animals | 41, 38% | 48% | 44% – 53% |
| Flora | 37, 46% | 54% | 47% – 60% |
| Structures | 30% | 60% | 44% – 74% |
| Celestials | 30% | 37% | 32% – 40% |
| Archetypes | 37% | 47% | 42% – 53% |

Black wins 48% of all these games, so a codex above that is stronger than the
average of the sixty. It is the AI against itself: a guide to which codex is
harder, not a forecast of how often one beats a person.

The sum of the stamps' values ([STAMP_VALUE.md](STAMP_VALUE.md)) is a fair first
guide to a codex, except in Celestials. Over 260 random codexes a set, with the
noise of single games taken out, it correlates with the win rate at 0.76 in
Courtyard, 0.60 in Animals, 0.58 in Flora, 0.54 in Structures, 0.50 in
Archetypes and 0.19 in Celestials. The rest is how the stamps work together, the
order of the pages, and stamps the estimate misjudges. One more copy of these
moved a random codex the most, in points of black's win rate (± 1):

| up | down |
| --- | --- |
| Bicycle 10, Bombard 7.5, Gold General 5.6, Cat 5.3, Oak 4.5 | Citadel 5, Ballista 3.6, Fly agaric 3.5 |

The games were played outside Godot, in a C# copy of the rules and the AI that
plays over a hundred games a second. It was checked against the real engine: in
all 108 games played in both, every step, every score and the winner came out
the same. The copy is not in the repo, and it goes stale with the next change to
the rules, the stamps or the AI, and so do the numbers here.

## The codexes

Pages are separated by a slash. "In" and "out" are the stamps that differ from
the boss codex it grew from.

### Courtyard

**`courtyard_01` Grandpa** — 29%. Grandpa's own (`boss_01` and `boss_11`).  
Lance, Archer, Monk / Silver General, War Drummer, Berserk / Gold General,
Warlord, Knight / The Golem, Lance, Berserk / Silver General, Archer, Monk

**`courtyard_02` Gabi** — 36%. Gabi's own (`boss_02`).  
Knight, Warlord, Assassin / Berserk, War Drummer, Duke / Prince, Archer,
Skirmisher / Gold General, Warlord, Berserk / Monk, Bishop, Gold General

**`courtyard_03` Four generals** — 50%, from Grandpa's. A second Gold General
for Grandpa's codex. Page 1 goes on, then page 3, where War Drummer gives every
stamped golem one more move and Gold General takes the crown on the fifth turn.
The other generals wait on pages 4 and 5.  
Monk, Lance, Silver General / Archer, Knight, Warlord / Gold General, Archer,
War Drummer / Gold General, Lance, Monk / Silver General, Warlord, Berserk  
In: Warlord, Gold General. Out: Berserk, The Golem.

**`courtyard_04` Drummer double step** — 46%, from Grandpa's. Six walkers first,
from pages 1 and 3. Whichever page comes next, 2 or 4, has a War Drummer on it:
one more move for all of them in the middle of the game.  
Silver General, Lance, Knight / The Golem, War Drummer, Berserk / Berserk,
Warlord, Gold General / Monk, The Golem, War Drummer / Lance, Archer, Monk  
In: The Golem, War Drummer. Out: Archer, Silver General.

**`courtyard_05` Generals and Knights** — 46%, from Grandpa's. Lance, Assassin
and The Golem go ahead from page 1, then Gold General, Silver General and Knight
come down together on page 3. A Knight or Gold General takes the crown on the
sixth turn, with War Drummer or a second Knight to follow.  
Lance, Assassin, The Golem / The Golem, Assassin, Archer / Gold General, Silver
General, Knight / War Drummer, Lance, Duke / Monk, Archer, Knight  
In: Assassin ×2, The Golem, Knight, Duke. Out: Monk, Silver General, Berserk ×2,
Warlord.

**`courtyard_06` Two Warlords** — 56%, from Grandpa's. Warlord on both opening
pages, 1 and 3, with Silver General, Assassin and Knight, and then a page every
turn. The crown goes on about the seventh turn, and a Knight or Gold General
from page 5 carries it.  
Lance, Silver General, Warlord / Monk, Assassin, The Golem / Assassin, Knight,
Warlord / The Golem, Lance, Skirmisher / Knight, Gold General, Monk  
In: Warlord, Assassin ×2, The Golem, Knight, Skirmisher. Out: Archer ×2, Silver
General, War Drummer, Berserk ×2.

**`courtyard_07` Cavalry charge** — 54%, from Gabi's. A fast one. Knight,
Warlord and Duke, then War Drummer with the second Knight on page 3: a Knight
with three moves takes the crown on the fifth turn. Gold General on the last
page is the second try.  
Knight, Warlord, Duke / Lance, Assassin, Berserk / War Drummer, Knight, Assassin
/ Warlord, Archer, Duke / Archer, Bishop, Gold General  
In: Knight, Duke, Lance, Assassin, Archer. Out: Berserk, Prince, Skirmisher,
Gold General, Monk.

**`courtyard_08` Golden relay** — 58%, from Gabi's. Gold General on both opening
pages, 2 and 4, with a War Drummer beside the second one. It returns to the
codex when it runs out and is put on two or three times a game, so there is
always one to carry the crown.  
Bishop, Monk, Assassin / Knight, Gold General, Duke / Knight, Warlord, Berserk /
Monk, War Drummer, Gold General / Assassin, Archer, Bishop  
In: Bishop, Monk, Assassin, Knight. Out: Warlord, Berserk, Prince, Skirmisher.

**`courtyard_09` Drums of war** — 51%, from Gabi's. Knight, Berserk and Duke
from page 2, two of them good for a single move, then a War Drummer with a
second Duke and Gold General on page 4. A second War Drummer on page 5 is there
for a long game. Knight or Gold General carries.  
Gold General, Berserk, Skirmisher / Berserk, Knight, Duke / Archer, Assassin,
Warlord / War Drummer, Duke, Gold General / War Drummer, Warlord, Archer  
In: Duke, Archer, War Drummer. Out: Prince, Monk, Bishop.

**`courtyard_10` Bishops diagonals** — 48%, from Gabi's. Duke, Knight and Bishop
go ahead from page 1, then page 3 brings Gold General and a War Drummer that
gives all of them one more move. The crown goes on a Knight on the fifth turn.
Prince and Assassin, which hide from the opponent, wait in reserve.  
Duke, Knight, Bishop / War Drummer, Assassin, Knight / Gold General, War
Drummer, Archer / Prince, Assassin, Gold General / Bishop, Prince, Archer  
In: Knight, Bishop, War Drummer, Assassin, Archer, Prince. Out: Warlord ×2,
Berserk ×2, Skirmisher, Monk.

### Animals

**`animals_01` Jakub** — 41%. Jakub's own (`boss_04`).  
Heron, Rhinoceros, Crocodile / Turtle, Horse, Dog / Goat, Dragonhorse, Elephant
/ Cat, Horse, Duck / Rhinoceros, Fox, Dog

**`animals_02` Aleksej** — 38%. Aleksej's own (`boss_12`).  
Crocodile, Blackbird, Bear / Dragonhorse, Cat, Dragon / Fox, Blackbird, Duck /
Cat, Bear, Dragonhorse / Fox, Crocodile, Dragon

**`animals_03` Cats relay** — 51%, from Jakub's. Rhinoceros on both opening
pages, 2 and 4, holds the middle. The crown usually goes onto a golem without a
stamp, and then a Cat from page 1 or 5 is put on it: two rows a step, and it
comes back to the codex for another go.  
Dog, Cat, Turtle / Rhinoceros, Horse, Dog / Goat, Dragonhorse, Fox / Elephant,
Duck, Rhinoceros / Crocodile, Bear, Cat  
In: Cat, Bear. Out: Heron, Horse.

**`animals_04` Rhino front** — 48%, from Jakub's. Two Horses with their shields,
Fox, Dragonhorse and Rhinoceros are out by the second turn (pages 2 and 4), and
the crown is on by the sixth. Heron from page 1 or Cat from page 5 carries it.  
Heron, Rhinoceros, Turtle / Fox, Horse, Dragonhorse / Turtle, Dragonhorse,
Elephant / Rhinoceros, Horse, Duck / Dog, Cat, Crocodile  
In: Turtle, Dragonhorse. Out: Dog, Goat.

**`animals_05` Long-distance herd** — 51%, from Jakub's. Page 1 and then page 3:
Bear, Elephant, Dragonhorse and Cat all jump two squares. Elephant has moves
left when the crown is ready, takes it on the fifth turn and needs only a few of
them to get home.  
Bear, Elephant, Rhinoceros / Turtle, Goat, Dog / Dragonhorse, Bear, Cat /
Elephant, Fox, Heron / Rhinoceros, Fox, Dog  
In: Bear ×2, Elephant, Fox. Out: Crocodile, Horse ×2, Duck.

**`animals_06` Foxes and Horses** — 44%, from Jakub's. Golems that are hard to
take. A Fox is invisible to the opponent once it has moved, and a Horse comes
with a shield, two of each. Fox, Elephant or Cat carries the crown.  
Turtle, Crocodile, Dragon / Fox, Rhinoceros, Horse / Fox, Horse, Cat / Goat,
Heron, Rhinoceros / Goat, Dragonhorse, Elephant  
In: Dragon, Fox, Goat. Out: Dog ×2, Duck.

**`animals_07` Dragons guard** — 53%, from Aleksej's. Rhinoceros, Horse, Dragon
and Bear take the middle from pages 2 and 4. The crown comes about the sixth
turn, and both Cats are still in the codex for it, on pages 1 and 5, with a Fox
next to one of them.  
Cat, Dragon, Crocodile / Rhinoceros, Horse, Blackbird / Fox, Blackbird,
Crocodile / Duck, Dragon, Bear / Fox, Cat, Heron  
In: Rhinoceros, Horse, Heron. Out: Bear, Dragonhorse ×2.

**`animals_08` Unseen pack** — 48%, from Aleksej's. A Fox walks unseen from the
first turn, a second one follows on page 4, and the two Horses come with their
shields on pages 4 and 5, about when the crown is ready. Bear, Horse or Cat
brings it home.  
Fox, Dragonhorse, Duck / Crocodile, Cat, Dragon / Heron, Dragonhorse, Dragon /
Horse, Bear, Fox / Crocodile, Horse, Bear  
In: Heron, Horse ×2. Out: Blackbird ×2, Cat.

**`animals_09` Blackbird scouts** — 45%, from Aleksej's. Rhinoceros, Blackbird
and Dragonhorse first, then Bear with Crocodile and Fox, which the opponent
cannot see. The crown comes late, and a Cat from page 1 or 3 is there for it.  
Cat, Dragon, Dragonhorse / Rhinoceros, Blackbird, Dragonhorse / Cat, Blackbird,
Bear / Crocodile, Bear, Fox / Fox, Goat, Dragon  
In: Rhinoceros, Goat. Out: Crocodile, Duck.

**`animals_10` Riders finish** — 44%, from Aleksej's. Opens with pages 2 and 4:
Horse, Fox and Duck, then Dragonhorse, Crocodile and Cat. The second Horse and
the second Cat follow from pages 1 and 3. A Cat carries the crown in nearly half
of its wins.  
Duck, Horse, Blackbird / Horse, Fox, Duck / Dragonhorse, Cat, Dragon /
Dragonhorse, Crocodile, Cat / Fox, Crocodile, Rhinoceros  
In: Duck, Horse ×2, Rhinoceros. Out: Blackbird, Bear ×2, Dragon.

### Flora

**`flora_01` Arjun** — 37%. Arjun's own (`boss_05`).  
Orchid, Olive tree, Cactus / Larch, Magnolia, Lotus / Oak, Orchid, Rose /
Chanterelle, Shaggy mane, Yellow coral / Shaggy mane, Yellow coral, Chanterelle

**`flora_02` Meera** — 46%. Meera's own (`boss_09`).  
Cactus, Baobab, Magnolia / Larch, Fly agaric, Cherry tree / Oak, Lotus, Baobab /
Yellow coral, Fly agaric, Olive tree / Oak, Cherry tree, Olive tree

**`flora_03` Rose bearer** — 60%, from Arjun's. Orchid on both opening pages, 1
and 3: each of their steps takes a crown point from the opponent, about five a
game, so its crown comes late. Overseals go over the stamps that run low, and a
Rose from page 2 or 4, shielded after its first step, carries the crown.  
Shaggy mane, Olive tree, Orchid / Chanterelle, Magnolia, Rose / Oak, Orchid,
Shaggy mane / Yellow coral, Magnolia, Rose / Larch, Yellow coral, Lotus  
In: Magnolia, Rose. Out: Cactus, Chanterelle.

**`flora_04` Wandering throne** — 60%, from Arjun's. Oak on both opening pages,
2 and 4: their steps move the throne nearly four times a game, and the
opponent's bearer has to go after it. Orchid takes crown points meanwhile.
Magnolia or Orchid carries the crown, late in the game.  
Larch, Magnolia, Orchid / Orchid, Rose, Oak / Chanterelle, Yellow coral,
Magnolia / Oak, Lotus, Larch / Olive tree, Cactus, Chanterelle  
In: Larch, Magnolia, Oak. Out: Shaggy mane ×2, Yellow coral.

**`flora_05` Reef** — 48%, from Arjun's. Six Overseals: golems get a new stamp
before the old one runs out, and a fresh page opens almost every turn. Two
Orchids take about three crown points from the opponent. An Orchid carries the
crown, or the Cherry tree from page 1, whose plain steps cost it nothing.  
Shaggy mane, Cherry tree, Cactus / Chanterelle, Olive tree, Oak / Orchid, Oak,
Yellow coral / Larch, Shaggy mane, Chanterelle / Lotus, Yellow coral, Orchid  
In: Cherry tree, Oak. Out: Magnolia, Rose.

**`flora_06` Crown blight** — 47%, from Arjun's. Orchid on both opening pages, 1
and 3, takes about five crown points from the opponent. Page 5 comes next with
Magnolia, which reaches two squares ahead and carries the crown. Lotus keeps
coming back to the codex in between.  
Lotus, Chanterelle, Orchid / Cactus, Olive tree, Yellow coral / Oak, Yellow
coral, Orchid / Chanterelle, Magnolia, Lotus / Magnolia, Olive tree, Fly agaric  
In: Lotus, Olive tree, Magnolia, Fly agaric. Out: Larch, Rose, Shaggy mane ×2.

**`flora_07` Twin cherries** — 58%, from Meera's. Rose and Baobab on page 2,
then Oak and Cherry tree on page 3. Cherry tree does not run out while it walks,
so it takes the crown and goes all the way home, and the Oaks keep moving the
throne meanwhile. It wins slowly, in about twenty turns.  
Baobab, Fly agaric, Olive tree / Fly agaric, Rose, Baobab / Olive tree, Oak,
Cherry tree / Cherry tree, Chanterelle, Larch / Oak, Yellow coral, Magnolia  
In: Rose, Chanterelle. Out: Cactus, Lotus.

**`flora_08` Thorn hedge** — 55%, from Meera's. Oak on both opening pages, 1 and
3, moves the throne about four times a game, and a Cactus next to it takes
whoever comes close. Magnolia or Orchid carries the crown, late in the game.  
Oak, Cactus, Olive tree / Fly agaric, Magnolia, Yellow coral / Oak, Baobab,
Lotus / Cherry tree, Orchid, Larch / Cactus, Baobab, Magnolia  
In: Cactus, Magnolia, Orchid. Out: Fly agaric, Cherry tree, Olive tree.

**`flora_09` Olive harvest** — 53%, from Meera's. Olive tree and Oak on both
opening pages, 2 and 4. An Olive tree steals a stamp when it runs out, the Oaks
move the throne meanwhile, and Cherry tree and Rose are kept to carry the crown
late in the game.  
Lotus, Cherry tree, Puffball / Larch, Olive tree, Oak / Cactus, Baobab, Yellow
coral / Oak, Yellow coral, Olive tree / Cherry tree, Fly agaric, Rose  
In: Puffball, Yellow coral, Rose. Out: Baobab, Magnolia, Fly agaric.

**`flora_10` Cherry and orchid** — 49%, from Meera's. Orchid on both opening
pages, 2 and 4, takes nearly five crown points a game from the opponent. Cherry
tree next to it walks without running out and carries the crown, with Magnolia
from page 1 as the second try.  
Olive tree, Magnolia, Yellow coral / Larch, Orchid, Cherry tree / Cherry tree,
Shaggy mane, Baobab / Orchid, Puffball, Olive tree / Oak, Yellow coral, Baobab  
In: Yellow coral, Orchid ×2, Shaggy mane, Puffball. Out: Cactus, Fly agaric ×2,
Oak, Lotus.

### Structures

**`structures_01` Edmund** — 30%. Edmund's own (`boss_03` and `boss_08`).  
Gate, Tortoise, Fortress / Mantlet, Bastion, Bicycle / Citadel, Tower, Bombard /
Fortress, Tortoise, Temple / Temple, Gate, Bastion

**`structures_02` Couriers under fire** — 74%, from Edmund's. Two Bombards and
two Bicycles. A Bombard on each of the opening pages, 2 and 4, fires ahead
nearly four times a game and clears the road for a Bicycle, which takes the
crown on the fifth turn.  
Trebuchet, Temple, Gate / War Chariot, Trebuchet, Bombard / Temple, War Chariot,
Bastion / Bastion, Bombard, Bicycle / Bicycle, Tower, Castle  
In: Trebuchet ×2, War Chariot ×2, Bombard, Bicycle, Castle. Out: Gate, Tortoise
×2, Fortress ×2, Mantlet, Citadel.

**`structures_03` Two couriers** — 67%, from Edmund's. One of the fastest of the
sixty. A Bicycle on each of the opening pages, 2 and 4, adds a crown point, so
the crown is on by the third turn, on a Bicycle that jumps two squares a step.  
War Chariot, Mantlet, Bastion / Bombard, Bicycle, Tower / Trebuchet, Temple,
Castle / Bicycle, Trebuchet, Fortress / Castle, Gate, Tower  
In: War Chariot, Bicycle, Tower, Trebuchet ×2, Castle ×2. Out: Gate, Tortoise
×2, Fortress, Bastion, Citadel, Temple.

**`structures_04` Bombard battery** — 70%, from Edmund's. A page a turn from
page 2 on: Bombard with Tower and Castle, then Bicycle, then the second Bombard.
A walking Bombard fires about three times a game at whatever stands ahead of it,
and Bicycle takes the crown on the fourth turn.  
Tortoise, War Chariot, Bastion / Bombard, Tower, Castle / Castle, Bicycle,
Mantlet / Shrine, Bombard, Tortoise / Trebuchet, Tower, Bastion  
In: War Chariot, Bombard, Tower, Castle ×2, Shrine, Trebuchet. Out: Gate ×2,
Fortress ×2, Citadel, Temple ×2.

**`structures_05` Siege towers** — 59%, from Edmund's. A slow front: Temple with
Bombard and Mantlet on page 1, then Tower, Temple and Bastion on page 3, with
the Bombard firing ahead of them. Tower takes the crown about the seventh turn;
if it fails, Bicycle from page 4 is the next.  
Temple, Bombard, Mantlet / War Chariot, Ballista, Castle / Tower, Temple,
Bastion / Bicycle, Castle, Shrine / Bastion, Tower, Shrine  
In: War Chariot, Ballista, Castle ×2, Tower, Shrine ×2. Out: Gate ×2, Tortoise
×2, Fortress ×2, Citadel.

**`structures_06` War chariots** — 53%, from Edmund's. War Chariot and Tower on
page 1, Tower and Bicycle on page 3, each time with a Trebuchet that covers them
from two squares away. Bicycle takes the crown on the sixth turn, and Bastion on
page 4 or 5 grants a Lance for the finish.  
Trebuchet, War Chariot, Tower / Mantlet, Citadel, Castle / Trebuchet, Tower,
Bicycle / Temple, Bastion, Shrine / War Chariot, Bombard, Bastion  
In: Trebuchet ×2, War Chariot ×2, Tower, Castle, Shrine. Out: Gate ×2, Tortoise
×2, Fortress ×2, Temple.

**`structures_07` Closed road** — 61%, from Edmund's. Mantlet and Tortoise seal
off squares in the opponent's way about three times a game, while Bombard fires
ahead and two Trebuchets cover the rest. Bicycle from page 3 takes the crown on
the fifth turn.  
Tortoise, Gate, War Chariot / Mantlet, Trebuchet, Bombard / Bicycle, Trebuchet,
Tortoise / Tower, Castle, War Chariot / Mantlet, Bastion, Tower  
In: War Chariot ×2, Mantlet, Trebuchet ×2, Tower, Castle. Out: Gate, Fortress
×2, Bastion, Citadel, Temple ×2.

**`structures_08` Castle garrison** — 58%, from Edmund's. Bombard, War Chariot
and Trebuchet on page 1, then Castle and a shielded Fortress around Bicycle on
page 3. Bicycle takes the crown on the fifth turn, and a War Chariot finishes if
it falls.  
Trebuchet, Bombard, War Chariot / Tortoise, Mantlet, Fortress / Castle,
Fortress, Bicycle / Bastion, Temple, Tower / Bastion, Castle, War Chariot  
In: Trebuchet, War Chariot ×2, Castle ×2. Out: Gate ×2, Tortoise, Citadel,
Temple.

**`structures_09` Trebuchets** — 44%, from Edmund's. Edmund's codex with two
Trebuchets in the place of Mantlet and Citadel, and with Bicycle on page 3,
which comes on the second turn. The Trebuchets guard the front from two squares
away, Bicycle takes the crown on the sixth turn, and Tower from page 5 is the
second try.  
Gate, Trebuchet, Fortress / Gate, Bastion, Tortoise / Trebuchet, Temple, Bicycle
/ Fortress, Bastion, Temple / Tortoise, Tower, Bombard  
In: Trebuchet ×2. Out: Mantlet, Citadel.

**`structures_10` Pilgrims road** — 59%, from Edmund's. Shrine with a shielded
Fortress and a Bombard on page 1, then Bicycle, Gate and Tower on page 3.
Bicycle takes the crown on the fourth turn behind the Bombard's fire, and Tower
is the second try.  
Fortress, Shrine, Bombard / War Chariot, Gate, Castle / Bicycle, Gate, Tower /
Shrine, Tortoise, Trebuchet / Tower, Castle, Bastion  
In: Shrine ×2, War Chariot, Castle ×2, Tower, Trebuchet. Out: Tortoise,
Fortress, Mantlet, Bastion, Citadel, Temple ×2.

### Celestials

**`celestials_01` Wei** — 30%. Wei's own (`boss_07` and `boss_10`).  
Sun, Moon, Earth / Neptune, Venus, Mercury / Saturn, Moon, Neptune / Venus,
Earth, Mercury / Saturn, Sun, Comet

**`celestials_02` Mercury courier** — 38%, from Wei's. Neptune, Saturn and Black
Hole from page 1: Neptune freezes the squares ahead of it for three turns,
Saturn takes moves from the opponent's stamps, and Black Hole is the first to
carry the crown. A page comes every turn after that, and Mercury from page 4 or
5 is the second try.  
Neptune, Saturn, Black Hole / North Star, Nova, Neptune / Venus, Moon, Nova /
Moon, Mars, Mercury / Mercury, Black Hole, Saturn  
In: Black Hole ×2, North Star, Nova ×2, Mars. Out: Sun ×2, Earth ×2, Venus,
Comet.

**`celestials_03` Early sunrise** — 32%, from Wei's. A page every turn from page
2 on, with a Sun on pages 2 and 4: the crown is on by the fourth turn, mostly on
a Neptune or a Venus. Saturn and Comet take moves from the opponent's stamps,
and Black Hole or Mercury from the last pages brings the crown home.  
Neptune, Venus, Saturn / Mercury, Sun, Neptune / Venus, Saturn, Comet / Sun,
Mercury, Black Hole / Mars, Black Hole, Comet  
In: Comet, Black Hole ×2, Mars. Out: Moon ×2, Earth ×2.

**`celestials_04` Red planet** — 40%, from Wei's. Mars on both opening pages, 2
and 4, takes whatever comes next to it, with a Neptune beside the first one
freezing the squares ahead. A Black Hole from page 1 or 3 carries the crown in
half of its wins.  
Black Hole, Mercury, Neptune / Neptune, Venus, Mars / Nebula, Black Hole, Venus
/ North Star, Comet, Mars / Nova, Saturn, Mercury  
In: Black Hole ×2, Mars ×2, Nebula, North Star, Nova. Out: Sun ×2, Moon ×2,
Earth ×2, Saturn.

**`celestials_05` Black hole** — 39%, from Wei's. Black Hole with a Saturn on
each of the pages 2 and 3. Saturn takes moves from the opponent's stamps and
then the crown, about the sixth turn. The Black Holes stay put for the most
part, since each of their steps costs every stamp on the side a move. Mercury or
Venus brings the crown home.  
Venus, Uranus, Nebula / Saturn, Nova, Black Hole / Saturn, Black Hole, Venus /
Neptune, Mercury, Mars / Mercury, Nebula, Sun  
In: Uranus, Nebula ×2, Nova, Black Hole ×2, Mars. Out: Sun, Moon ×2, Earth ×2,
Neptune, Comet.

**`celestials_06` North star watch** — 39%, from Wei's. Black Hole, Comet and
Saturn come first, from page 2, then Mercury and Mars with a North Star on page
4. North Star cannot walk: it waits for whoever comes within its reach, and
takes a crown point from the opponent with each capture. Black Hole or Venus
brings the crown home.  
North Star, Earth, Nova / Black Hole, Comet, Saturn / Venus, Sun, Black Hole /
Mercury, Mars, North Star / Saturn, Venus, Mercury  
In: North Star ×2, Nova, Black Hole ×2, Mars. Out: Sun, Moon ×2, Earth, Neptune
×2.

**`celestials_07` Comet rain** — 36%, from Wei's. A Comet on each of the first
two pages it plays, 2 and 3. Both players can move it, and when it expires, it
takes a move from the stamps near it of whoever did not move it last. Saturn
from page 5 takes moves as well and is the most frequent carrier of the crown,
with Venus and Mercury behind it.  
Mercury, Nova, Neptune / North Star, Mars, Comet / Venus, Comet, Moon / Saturn,
Mercury, Venus / Moon, Saturn, Nebula  
In: Nova, North Star, Mars, Comet, Nebula. Out: Sun ×2, Earth ×2, Neptune.

**`celestials_08` Venus transit** — 37%, from Wei's. Saturn, Venus and Neptune
on page 1, then Earth with Sun on page 3 and the second Earth on page 4: three
Se-tenant stamps, so the crown is on by the third turn, on Neptune or Saturn.
Black Hole from page 5 or Mercury brings it home.  
Saturn, Venus, Neptune / Mercury, Jupiter, Saturn / Jupiter, Earth, Sun / Mars,
Uranus, Earth / Mercury, Venus, Black Hole  
In: Jupiter ×2, Mars, Uranus, Black Hole. Out: Sun, Moon ×2, Neptune, Comet.

**`celestials_09` Great conjunction** — 35%, from Wei's. Two Suns, on pages 2
and 3, add two crown points, so the crown is on by the third turn, on a Neptune
that has just frozen the squares ahead of it. Mars takes whatever comes close,
and Venus or Saturn from the last pages brings the crown home.  
Neptune, Nova, Earth / North Star, Sun, Mars / Saturn, Sun, Neptune / Saturn,
Venus, Moon / Venus, Mars, Nebula  
In: Nova, North Star, Mars ×2, Nebula. Out: Moon, Earth, Mercury ×2, Comet.

**`celestials_10` Outer planets** — 38%, from Wei's. Neptune on pages 2 and 5
freezes the squares ahead of it, and Saturn on pages 1 and 2 takes moves from
the opponent's stamps. The crown goes on about the fifth turn, mostly on a
Neptune or a Black Hole. Black Hole and Saturn bring it home most often.  
Uranus, Saturn, Mercury / Venus, Neptune, Saturn / Mars, Nova, Venus / Nova,
North Star, Nebula / Black Hole, Neptune, Earth  
In: Uranus, Mars, Nova ×2, North Star, Nebula, Black Hole. Out: Sun ×2, Moon ×2,
Earth, Mercury, Comet.

### Archetypes

**`archetypes_01` Darnell** — 37%. Darnell's own (`boss_06`).  
Advocate, Logician, Consul / Executive, Protagonist, Mediator / Protagonist,
Defender, Entrepreneur / Defender, Entrepreneur, Advocate / Executive, Mediator,
Consul

**`archetypes_02` Stamp thieves** — 53%, from Darnell's. A long game. Two
Protagonists steal six or seven stamps from the opponent's open page, and
Virtuoso and Entertainer add to it when they capture. About a third of its wins
come because the opponent has nothing left to move.  
Logistician, Mediator, Advocate / Commander, Defender, Virtuoso / Protagonist,
Mediator, Entrepreneur / Entrepreneur, Protagonist, Entertainer / Executive,
Defender, Virtuoso  
In: Logistician, Commander, Virtuoso ×2, Entertainer. Out: Advocate, Logician,
Consul ×2, Executive.

**`archetypes_03` Campaign** — 43%, from Darnell's. Protagonist and Defender go
first, then page 3 with Campaigner, Advocate and Logician. In a game they steal
about four stamps, take a crown point or two from the opponent and put a couple
of Bicycles into the codex, one of which mostly carries the crown.  
Protagonist, Entrepreneur, Defender / Virtuoso, Campaigner, Logistician /
Campaigner, Advocate, Logician / Advocate, Adventurer, Executive / Adventurer,
Commander, Protagonist  
In: Virtuoso, Campaigner ×2, Logistician, Adventurer ×2, Commander. Out: Consul
×2, Executive, Mediator ×2, Defender, Entrepreneur.

**`archetypes_04` Whole office** — 44%, from Darnell's. Logician on pages 2 and
3, with Protagonist and Campaigner on 3 and 4: three times a game a Bicycle
comes into the codex, and stamps and crown points are taken from the opponent
meanwhile. A Bicycle carries the crown in four wins out of five.  
Virtuoso, Executive, Entrepreneur / Commander, Logician, Mediator / Protagonist,
Logician, Campaigner / Campaigner, Defender, Protagonist / Virtuoso,
Entrepreneur, Entertainer  
In: Virtuoso ×2, Commander, Logician, Campaigner ×2, Entertainer. Out: Advocate
×2, Consul ×2, Executive, Mediator, Defender.

**`archetypes_05` Board of executives** — 52%, from Darnell's. Protagonist
steals stamps, Executive clears the squares around it when it captures, and
Logician on page 3 puts Bicycles into the codex. A Bicycle carries the crown in
most of its wins.  
Campaigner, Virtuoso, Logistician / Adventurer, Defender, Executive / Logician,
Protagonist, Mediator / Defender, Executive, Mediator / Protagonist, Virtuoso,
Advocate  
In: Campaigner, Virtuoso ×2, Logistician, Adventurer. Out: Advocate, Consul ×2,
Entrepreneur ×2.

**`archetypes_06` Overtime** — 47%, from Darnell's. A long game. Protagonist on
pages 1 and 4 steals six or seven stamps, and Mediator and Entrepreneur give
every stamped golem one more move when they expire. About a quarter of its wins
come because the opponent has nothing left to move.  
Campaigner, Protagonist, Virtuoso / Mediator, Logistician, Entrepreneur /
Entrepreneur, Adventurer, Entertainer / Protagonist, Logician, Logistician /
Mediator, Entertainer, Defender  
In: Campaigner, Virtuoso, Logistician ×2, Adventurer, Entertainer ×2. Out:
Advocate ×2, Consul ×2, Executive ×2, Defender.

**`archetypes_07` Series from grants** — 42%, from Darnell's. A Se-tenant series
made of gifts: Logician puts Bicycles into the codex and Consul a Moon, and
three of those on golems at once keep the crown meter full. A Bicycle carries
the crown in three wins out of four.  
Advocate, Defender, Entertainer / Consul, Defender, Logician / Protagonist,
Campaigner, Entertainer / Logician, Adventurer, Virtuoso / Consul, Entrepreneur,
Protagonist  
In: Entertainer ×2, Logician, Campaigner, Adventurer, Virtuoso. Out: Advocate,
Executive ×2, Mediator ×2, Entrepreneur.

**`archetypes_08` Shield bearer** — 45%, from Darnell's. Defender comes first
with its shield, then page 3 with Protagonist, Campaigner and Logician together:
they steal stamps, take crown points and put Bicycles into the codex. A Bicycle
carries the crown in seven wins out of ten.  
Entrepreneur, Adventurer, Defender / Entertainer, Defender, Logistician /
Protagonist, Campaigner, Logician / Entrepreneur, Consul, Architect /
Adventurer, Advocate, Virtuoso  
In: Adventurer ×2, Entertainer, Logistician, Campaigner, Architect, Virtuoso.
Out: Advocate, Consul, Executive ×2, Protagonist, Mediator ×2.

**`archetypes_09` Bicycle workshop** — 47%, from Darnell's. Logician on pages 2
and 5: each of their steps puts a Bicycle into the codex. A Bicycle adds a crown
point when it is put on and jumps two squares, and it carries the crown in seven
wins out of ten. The Protagonists on pages 1 and 4 steal about four stamps
meanwhile.  
Executive, Virtuoso, Protagonist / Logician, Campaigner, Mediator / Adventurer,
Architect, Defender / Protagonist, Entertainer, Mediator / Advocate, Consul,
Logician  
In: Virtuoso, Logician, Campaigner, Adventurer, Architect, Entertainer. Out:
Advocate, Consul, Executive, Defender, Entrepreneur ×2.

**`archetypes_10` Quartermasters** — 51%, from Darnell's. Six walkers in two
turns, then Protagonist on pages 3 and 5 steals about six stamps a game.
Mediator, when it expires, gives every stamped golem one more move, and the two
Logisticians, which strike ahead and to the right, guard the rest. About one win
in five comes because the opponent has nothing left to move.  
Advocate, Logistician, Mediator / Adventurer, Virtuoso, Defender / Mediator,
Protagonist, Logistician / Adventurer, Architect, Entrepreneur / Protagonist,
Virtuoso, Consul  
In: Logistician ×2, Adventurer ×2, Virtuoso ×2, Architect. Out: Advocate,
Logician, Consul, Executive ×2, Defender, Entrepreneur.
