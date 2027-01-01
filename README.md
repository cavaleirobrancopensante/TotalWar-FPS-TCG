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

## What is in version 0.2

- **The world:** the whole Earth on one map, sharp at every zoom, covered by the empire's old charts until you survey it. 1,028 places, and who lives in them changes with every world number. Twelve homelands.
- **The shipyard:** shape the hull and furnish three decks with twenty parts. Speed, turning, stability, depth and cargo are worked out from the plan: hull length, width, weight, sail area and where the masts stand. Four ready-made ships, saved plans, and a sea trial round four buoys.
- **Reasons to sail:** ten goods whose prices change across the map, work offered in every friendly harbour, and rumours that point to treasure or danger.
- **Sailing** with real wind belts, food, crew, hull, events, three difficulties and Ironman.
- **Music and sound** from Triumviwar and the owner's sound library.

Not yet: sea battles and cards, the full character, a world that changes by itself, first person, outposts, settlements, field battles.

## Where things are

| Folder | What |
| --- | --- |
| `scripts/campaign.gd` | The rules: world, time, wind, sailing, events, saving |
| `scripts/chart_map.gd`, `chart_tile.gd`, `shaders/` | The map |
| `scripts/ship_plan.gd`, `ship_art.gd`, `shipyard.gd`, `sea_trial.gd` | Ships: the parts and the physics, the drawing, the yard, the trial |
| `scripts/trade.gd` | Goods, prices and work |
| `scripts/sound.gd` | Which music plays when |
| `scripts/homelands.gd`, `happenings.gd` | Homelands, names and events: easy to edit and add to |
| `scripts/main_menu.gd`, `new_game.gd`, `sea_screen.gd`, `kit.gd` | Menus, interface and its look |
| `tools/map/` | How the map was made from free data |
| `test/` | `check.tscn` tests the rules, `shots.tscn` photographs every screen |

Licences are in [CREDITS.md](CREDITS.md).
