# The Lost Charts

*Working title. Repository: TotalWar-FPS-TCG.*

A game of exploration, shipbuilding and survival on the real Earth, about a century after *Triumviwar*. The empire has fractured, nobody knows what lies beyond the horizon, and you have one small ship.

Made by Salgarellius Catholic Games with the help of AI. The full plan is in [DESIGN.md](DESIGN.md).

## Playing it

**In the browser: https://cavaleirobrancopensante.github.io/TotalWar-FPS-TCG/** (about 125 MB the first time). Every update to `main` refreshes it.

Or open this folder in **Godot 4.7** and press F5. The first start takes a little longer while Godot reads the files.

| Key | What it does |
| --- | --- |
| Mouse wheel, drag | Zoom and move the map |
| Click | Look at a place or a piece of sea, then sail there |
| Space, 1, 2, 3 | Stop, or sail slow, normal, fast |
| F, M, V | Go to the ship, see the whole world, show the winds |
| Esc | Close, or open the menu |

In the shipyard: left button to build, right button to remove, 1 2 3 for the decks, Ctrl Z and Ctrl Y to undo and redo. In the sea trial: A and D steer, W and S set sail.

In a sea battle: A and D steer, W and S set sail, Q and E fire the left and right guns, 1 to 6 play cards, Space stops time. Everything also has a button on the screen.

## What is in version 0.4

- **Stories that branch.** What you choose leads to other scenes, and some choices come back weeks later. Sixteen stories so far, and a new one is a single file.
- **Built from modules.** Captain, stories, trade, shipyard and battles are separate folders, and the game runs with any of them taken out.

- **Sea battles,** in real time, with time stopped whenever you like. Wind, turning and speed come from the ship you built. Shot strikes the part of the ship it hits: guns, masts, rudder and rooms can all be lost.
- **Cards** come from the rooms and officers aboard. A magazine gives Double Shot, a chapel gives Prayer, a gunner gives Aimed Fire. If the room is destroyed, its cards are gone.
- **Enemies at sea:** pirates, heirs of the empire and clockwork hulks. Fight them yourself, let the officers do it, run, or pay. A beaten ship can be plundered, sent home as a prize or taken for your own.
- **Sea battle** in the main menu: any ship against any other, without a campaign.

- **The world:** the whole Earth on one map, sharp at every zoom, covered by the empire's old charts until you survey it. 1,028 places, and who lives in them changes with every world number. Twelve homelands.
- **The shipyard:** shape the hull and furnish three decks with twenty parts. Speed, turning, stability, depth and cargo are worked out from the plan: hull length, width, weight, sail area and where the masts stand. Four ready-made ships, saved plans, and a sea trial round four buoys.
- **Reasons to sail:** ten goods whose prices change across the map, work offered in every friendly harbour, and rumours that point to treasure or danger.
- **Sailing** with real wind belts, food, crew, hull, events, three difficulties and Ironman.
- **Music and sound** from Triumviwar and the owner's sound library.

Not yet: the full character, a world that changes by itself, first person, outposts, settlements, field battles.

## Where things are

| Folder | What |
| --- | --- |
| `core/` | The campaign that everything shares (world, clock, ship, saving), and what finds the modules |
| `map/`, `shaders/` | The map, the sea lanes and the marks on it |
| `ship/` | What a ship is: her parts, how she sails, how she is drawn |
| `ui/` | The menu, the sea screen and the look of everything |
| `modules/` | **The game itself, one folder for each part.** Start with [modules/README.md](modules/README.md) |
| `test/` | `check.tscn` tests the rules and every module, `shots.tscn` photographs the screens |
| `tools/` | `without.sh` takes each module out in turn and tests the rest; `map/` is how the map was made |

To write a story, read [modules/stories/STORIES.md](modules/stories/STORIES.md). No code is needed.

## Branches

- `main` is what everybody plays. Each change to it is published by itself.
- A branch called `try/something` gets **its own playable page**: `https://cavaleirobrancopensante.github.io/TotalWar-FPS-TCG/try/something/`. Delete the branch and the page goes away. Keep no more than five at once, because GitHub allows about 1 GB.
- Every branch is checked on its own: rules, stories, borders between modules, and the game without each module.

Licences are in [CREDITS.md](CREDITS.md).
