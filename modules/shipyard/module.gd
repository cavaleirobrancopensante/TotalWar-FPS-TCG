class_name ShipyardModule
extends GameModule
## Rebuilding the ship. The drawing board is shipyard.gd; the parts and the sums are in ship/, which every module may use.

var _yard := ""                  # what to say when the work is done; "" when there is none

func begin(_opts: Dictionary) -> void: _yard = ""
func save() -> Dictionary: return {"yard": _yard}
func restore(d: Dictionary) -> void: _yard = d.get("yard", "")
func lost() -> void: _yard = ""

func week_over() -> String:
	var say := _yard
	_yard = ""
	if say != "": Sound.play("bell")
	return say

func has_yard(i: int) -> bool: return Campaign.friendly(i) and (Campaign.kinds[i] == "home" or Campaign.sites[i][3] <= 6)

## The yard rebuilds her to this Campaign.plan. The days pass in Campaign.harbour, and she comes out sound.
func refit(p: ShipPlan, price: int, days: int) -> void:
	Campaign.gold -= price
	Campaign.plan = p.copy()
	Campaign.hull_max = Campaign.plan.stats().strength
	Campaign.hull = Campaign.hull_max
	Campaign.food = minf(Campaign.food, Campaign.plan.stats().food)
	if Campaign.crew > Campaign.plan.stats().bunks: Campaign.crew = Campaign.plan.stats().bunks
	_yard = "The yard is finished with the %s." % Campaign.ship_name
	Campaign.note("The %s goes into the yard for %d days." % [Campaign.ship_name, days], "plain")
	Campaign.week_left = days * 24.0
	Campaign.speed = 0
	Campaign.changed.emit()

func harbour(s: SeaScreen, i: int) -> Array:
	var b := Kit.button("Shipyard", _open.bind(s), true)
	if not has_yard(i): b.disabled = true; b.tooltip_text = "There is no shipyard here. Larger towns have one."
	return [b]

func _open(s: SeaScreen) -> void:
	Sound.set_mood("yard")
	var y := Shipyard.new()
	y.at_site = Campaign.in_port()
	y.closed.connect(s.leave_room)
	s.enter_room(y)

func pages(_s: SeaScreen, book: String, v: VBoxContainer) -> void:
	if book == "Ship": v.add_child(Kit.label("Rebuild her in the shipyard of any large friendly town.", 18, null, Kit.FADED, true))
