class_name NewGame
extends Control
## Choosing where you come from, who you are and which world you will find.

var main: Control
var _pick := 0
var _info: VBoxContainer
var _name: LineEdit
var _ship: LineEdit
var _seed: LineEdit
var _diff := 1
var _iron := false
var _list: Array[Button] = []

func _ready() -> void:
	randomize()
	var m := MarginContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	for k in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + k, 28)
	add_child(m)
	var row := Kit.row(20)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(row)
	# left: the homelands
	var left := Frame.new(Vector2(30, 28))
	left.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(left)
	var lv := Kit.col(4)
	left.add_child(lv)
	lv.add_child(Kit.label("Your homeland", 34, Kit.caps))
	var g := ButtonGroup.new()
	for i in Homelands.LIST.size():
		var b := Kit.button(Homelands.LIST[i].name, func(): _choose(i))
		b.toggle_mode = true
		b.button_group = g
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.x = 222
		lv.add_child(b)
		_list.append(b)
	lv.add_child(Kit.button("Choose for me", func(): _choose(randi() % Homelands.LIST.size())))
	var space := Control.new()
	space.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(Kit.grow(space))
	# right: the place, and you
	var right := Frame.new(Vector2(30, 26))
	right.custom_minimum_size.x = 500
	right.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(right)
	var rv := Kit.col(10)
	right.add_child(rv)
	_info = Kit.col(8)
	rv.add_child(_info)
	rv.add_child(HSeparator.new())
	_name = _field(rv, "Captain", func(): return Homelands.CAPTAINS.pick_random())
	_ship = _field(rv, "Ship", func(): return Homelands.SHIPS.pick_random())
	_seed = _field(rv, "World", func(): return str(randi_range(100000, 999999)), "The same number always makes the same world. Share it with a friend.")
	var d := Kit.row(6)
	d.add_child(_tag("Difficulty"))
	var dg := ButtonGroup.new()
	for i in 3:
		var b := Kit.button(["Easy", "Normal", "Hard"][i], func(): _diff = i)
		b.toggle_mode = true
		b.button_group = dg
		b.button_pressed = i == 1
		d.add_child(Kit.grow(b))
	rv.add_child(d)
	var ir := Kit.row(6)
	ir.add_child(_tag("Ironman"))
	var ib := Kit.button("Off", func(): pass)
	ib.toggle_mode = true
	ib.custom_minimum_size.x = 70
	var what := Kit.label("If you are lost, you wash up at home.", 18, null, Kit.FADED, true)
	ib.toggled.connect(func(on):
		_iron = on
		ib.text = "On" if on else "Off"
		what.text = "One save. If you are lost, the campaign is over." if on else "If you are lost, you wash up at home."
		what.add_theme_color_override("font_color", Kit.WAX if on else Kit.FADED))
	Kit.put(ir, [ib, Kit.grow(what)])
	rv.add_child(ir)
	rv.add_child(HSeparator.new())
	var go := Kit.row(10)
	var start := Kit.button("Set sail", _start, true)
	start.add_theme_font_override("font", Kit.caps)
	start.add_theme_font_size_override("font_size", 30)
	Kit.put(go, [Kit.button("Back", main.show_menu), Kit.button("Surprise me", _all), Kit.grow(start)])
	rv.add_child(go)
	main.map.tapped.connect(_tap)
	_all()

func _exit_tree() -> void:
	main.map.tapped.disconnect(_tap)

func _tap(_w: Vector2, s: Vector2) -> void:
	var i: int = main.marks.site_at(s)
	if i >= 0: _choose(i)

func _tag(t: String) -> Label:
	var l := Kit.label(t, 19, null, Kit.FADED)
	l.custom_minimum_size.x = 92
	return l

func _field(v: Node, tag: String, roll: Callable, tip := "") -> LineEdit:
	var r := Kit.row(6)
	var e := LineEdit.new()
	e.max_length = 28
	e.tooltip_text = tip
	e.set_meta("roll", roll)
	e.text_submitted.connect(func(_t): e.release_focus())
	Kit.put(r, [_tag(tag), Kit.grow(e), Kit.button("Roll", func(): e.text = roll.call(), false, "Pick another at random")])
	v.add_child(r)
	return e

func _all() -> void:
	for e in [_name, _ship, _seed]: e.text = e.get_meta("roll").call()
	_choose(randi() % Homelands.LIST.size())

func _choose(i: int) -> void:
	_pick = i
	_list[i].button_pressed = true
	main.marks.picked_home = i
	main.marks.selected = 0
	main.marks.queue_redraw()
	var h: Dictionary = Homelands.LIST[i]
	Kit.clear(_info)
	var title := Kit.row(8)
	Kit.put(title, [Kit.grow(Kit.label(h.name, 40, Kit.caps)), Kit.label(h.port, 20, Kit.ital, Kit.FADED)])
	Kit.put(_info, [title, Kit.label(h.line, 23, Kit.ital, Kit.WAX, true), Kit.label(h.text, 19, null, Kit.INK, true)])
	var ok := Kit.label("+  " + h.good, 19, Kit.bold, Kit.SEA)
	var no := Kit.label("−  " + h.bad, 19, Kit.bold, Kit.WAX)
	Kit.put(_info, [ok, no, Kit.label("%d crew     %d days of food     %d crowns     hull %d%%" % [h.crew, h.food, h.gold, h.hull], 18, null, Kit.FADED)])
	var p := Campaign.site_pos(Campaign.site_index(h.port))
	main.map.clear_survey()
	main.map.survey(p, 420.0)
	main.map.fly_to(p + Vector2(0.028, 0), 5600.0, 1.5)

func _start() -> void:
	var s := _seed.text.strip_edges()
	main.start({"homeland": _pick, "captain": _name.text.strip_edges() if _name.text.strip_edges() else "Nameless", "ship": _ship.text.strip_edges() if _ship.text.strip_edges() else "Nameless",
		"seed": int(s) if s.is_valid_int() else absi(hash(s)) % 1000000, "difficulty": _diff, "ironman": _iron})
