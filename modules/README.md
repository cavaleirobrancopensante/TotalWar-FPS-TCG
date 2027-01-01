# Modules

Every part of the game is a folder here. The game finds the folders by itself, so adding a part never means editing a list
that somebody else is editing in another branch.

| Module | What it does | Cannot do without |
| --- | --- | --- |
| `captain` | The captain and the officers | |
| `stories` | Stories that branch | `captain` |
| `trade` | Markets, work, taverns | `stories` |
| `shipyard` | The drawing board and the sea trial | |
| `battles` | Enemies, battles, cards | `captain` |

## A new one

1. Make a folder, for example `modules/weather/`, and in it a `module.gd`:

```gdscript
class_name WeatherModule
extends GameModule

var storms := 0

func begin(_opts: Dictionary) -> void: storms = 0
func save() -> Dictionary: return {"storms": storms}
func restore(d: Dictionary) -> void: storms = int(d.get("storms", 0))
func modify(what: String, x: float, _about := {}) -> float: return x * 0.7 if what == "speed" and storms > 0 else x
```

2. That is all. Everything else it could do is listed in `core/game_module.gd`: a book along the bottom of the screen, buttons in
   harbour, lines in the main menu, marks on the map, things that happen at sea.

To take a part out, delete its folder. Saves keep what it had stored, in case it comes back.

## Two rules

- **Never mention what is inside another module,** unless `needs()` names that module. If it would only be nice to have, ask
  `Mods.has("battles")` first.
- **What everyone needs** (gold, crew, hull, cargo, the place, the date) is in `Campaign`. What only you need stays with you.

`test/check.tscn` checks the first rule, and runs the `check.gd` of each module that has one.

## Adding to what is already there

In `setup()`, without touching the other module's files:

| To add | Write |
| --- | --- |
| A part for ships | `ShipPlan.PARTS.sail_loft = {...}` |
| A kind of goods | `Goods.ALL["Tea"] = 31` |
| A card | `Cards.ALL.fog = {"name": ..., "cost": 1, "text": ..., "play": func(ship): ...}` and `Cards.FROM_PART.sail_loft = ["fog"]` |
| A discovery | `Campaign.discoveries.telegraph = ["The telegraph", "..."]` |
| Music for a mood | `Sound.MOODS.fog = ["file_name"]` |
| A word for stories | `Mods.of("stories").effects.fog = func(x): ...` |
| A story | A file in `stories/` in your own folder |
