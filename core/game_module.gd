class_name GameModule
extends Node
## One part of the game: a folder in modules/ with a module.gd that extends this. The folder is found by itself; there is
## no list to add it to. Write only the functions you need. See modules/README.md.

var id := ""                     # the name of the folder

# ---- what it is ------------------------------------------------------------------------------------------------------

## Folder names of the modules this one cannot work without. Only those may be mentioned in its code.
func needs() -> Array: return []
## Once, when the game starts: add to the shared lists here (ShipPlan.PARTS, Goods.ALL, Sound.MOODS, Campaign.discoveries).
func setup() -> void: pass

# ---- the campaign ----------------------------------------------------------------------------------------------------

func begin(_opts: Dictionary) -> void: pass               # a new campaign; Campaign already has its world, ship and crew
func save() -> Dictionary: return {}                      # whatever must be there next time
func restore(_d: Dictionary) -> void: pass                # the same back, or {} from a save made before this module existed
func hours(_h: float, _in_port: bool) -> void: pass       # time goes by
func day(_in_port: bool) -> void: pass                    # every midnight
func arrive(_port: int) -> void: pass                     # the anchor drops; -1 if it is no harbour
func lost() -> void: pass                                 # washed ashore, and starting again with little
func week_over() -> String: return ""                     # a stay in harbour ends: what to write in the log, if it was ours
func tons() -> int: return 0                              # weight it has put in the hold

## How likely it is to be the one when something happens, and then doing it. See Campaign._day.
func weight(_in_port: bool) -> float: return 0.0
func happen(_in_port: bool) -> void: pass
## Ask again what was left unanswered when the game was saved. True if it was this module's question.
func reopen(_pending: Dictionary) -> bool: return false
## Change a number on its way: "eat", "sight", "speed", "odds" (about: the option, its officer and its style).
func modify(_what: String, x: float, _about := {}) -> float: return x

# ---- the screens -----------------------------------------------------------------------------------------------------

func menu(_main_menu: MainMenu) -> Array: return []       # lines in the main menu: [text, what it does]
func enter(_screen: SeaScreen) -> void: pass              # the sea screen has just opened
func books(_screen: SeaScreen) -> Array: return []        # books along the bottom: [order, title, func(box)]
func harbour(_screen: SeaScreen, _site: int) -> Array: return []            # buttons in a friendly harbour
func place(_screen: SeaScreen, _site: int, _box: VBoxContainer) -> void: pass      # anything else about the place you are at
func pages(_screen: SeaScreen, _book: String, _box: VBoxContainer) -> void: pass  # more lines for a book that is not ours
func rumour(_site: int) -> String: return ""              # what people say is there: a key of Campaign.KINDS
func pins() -> Array: return []                           # marks on the map: {"site": i, "look": "cross" or "ring"}
