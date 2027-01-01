class_name QuickBattle
extends Frame
## From the main menu: pick two ships and fight, with no campaign at stake.

var _mine := 1
var _theirs := 1
var _level := 1

func _init() -> void:
	super()
	custom_minimum_size.x = 640

func _ready() -> void:
	var v := Kit.col(12)
	add_child(v)
	Kit.put(v, [Kit.label("Sea battle", 34, Kit.caps), Kit.label("A and D steer, W and S set sail, Q and E fire the left and right guns, 1 to 6 play cards, and space stops time.", 19, null, Kit.INK, true)])
	var names := ["Cutter", "Brig", "Merchantman", "Frigate"]
	_row(v, "Your ship", names, 1, func(i): _mine = i)
	_row(v, "The enemy", names + ["Clockwork"], 1, func(i): _theirs = i)
	_row(v, "Their crew", ["Green", "Steady", "Veteran"], 1, func(i): _level = i)
	var go := Kit.button("Beat to quarters", _go, true)
	go.add_theme_font_override("font", Kit.caps)
	go.add_theme_font_size_override("font_size", 28)
	v.add_child(go)

func _row(v: Node, t: String, names: Array, at: int, set_: Callable) -> void:
	v.add_child(Kit.label(t, 19, null, Kit.FADED))
	var r := Kit.row(6)
	var g := ButtonGroup.new()
	for i in names.size():
		var b := Kit.button(names[i], func(): set_.call(i))
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = i == at
		r.add_child(Kit.grow(b))
	v.add_child(r)

func _go() -> void:
	var crew := [14, 26, 24, 54]
	var me := BattleShip.new()
	var plan: ShipPlan = ShipPlan.presets()[_mine]
	me.setup(plan, crew[_mine], 1.0, [{"name": "Mary Keane", "skill": 3}, {"name": "Ulf Strand", "skill": 3}, {"name": "Gaspar", "skill": 3}])
	me.name = "Your %s" % plan.name.to_lower()
	Mods.of("battles").fight(me, Foes.ship({"ship": _theirs, "crew": roundi(crew[mini(_theirs, 3)] * [0.75, 1.0, 1.25][_level]), "skill": [1, 3, 5][_level], "name": "The enemy", "hull": [0.8, 1.0, 1.1][_level]}), randi(), func(_r): Mods.main.show_menu())
