# The Lost Charts

*Working title. Repository: TotalWar-FPS-TCG.*

A game of exploration, shipbuilding and survival on the real Earth, about a century after *Triumviwar*. The empire has fractured, nobody knows what lies beyond the horizon, and you have one small ship.

Made by Salgarellius Catholic Games with the help of AI. The full plan is in [DESIGN.md](DESIGN.md).

## Playing it

**In the browser: https://cavaleirobrancopensante.github.io/TotalWar-FPS-TCG/** (about 110 MB the first time). Every update to `main` refreshes it.

Or open this folder in **Godot 4.7** and press F5. The first start takes a little longer while Godot reads the files.

| Key | What it does |
| --- | --- |
| Mouse wheel, drag | Zoom and move the map |
| Click | Look at a place or a piece of sea, then sail there |
| Space, 1, 2, 3 | Stop, or sail slow, normal, fast |
| F, M, V | Go to the ship, see the whole world, show the winds |
| Esc | Close, or open the menu |

## What is in version 0.1

- The whole Earth on one map, from the globe down to a single bay. Lines stay sharp at every zoom.
- Unexplored land is shown as the empire's old chart. Sailing near it charts it properly.
- 1,028 places. Who lives in them changes with every world number.
- Twelve homelands, a captain, a ship, three difficulties and Ironman.
- Sailing with real wind belts, routes that go round capes and through straits, food, crew, hull and money.
- A rolling clock at sea, and "Pass the week" in harbour.
- Ten events, settled by sending an officer. Playing them yourself comes later.

Not yet: building the ship, cards, first person, outposts, battles, settlements, sound.

## Where things are

| Folder | What |
| --- | --- |
| `scripts/campaign.gd` | The rules: world, time, wind, sailing, events, saving |
| `scripts/chart_map.gd`, `chart_tile.gd`, `shaders/` | The map |
| `scripts/homelands.gd`, `happenings.gd` | Homelands, names and events: easy to edit and add to |
| `scripts/main_menu.gd`, `new_game.gd`, `sea_screen.gd`, `kit.gd` | Menus, interface and its look |
| `tools/map/` | How the map was made from free data |
| `test/` | `check.tscn` tests the rules, `shots.tscn` photographs every screen |

Licences are in [CREDITS.md](CREDITS.md).
