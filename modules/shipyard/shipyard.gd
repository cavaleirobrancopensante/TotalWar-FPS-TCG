class_name Shipyard
extends Control
## The shipwright's table. Draw the hull, furnish the decks, watch the numbers, try her at sea, then pay for her.

signal closed
var at_site := -1                # which harbour's yard this is
var plan: ShipPlan
var old: ShipPlan
var deck := 0
var tool := "hull"               # "hull", "erase" or a part
var mirror := true
var _undo: Array = []
var _redo: Array = []
var _canvas: Control
var _cell := 26.0
var _off := Vector2.ZERO
var _hover := Vector2i(-1, -1)
var _painting := 0               # 1 adding, 2 removing
var _before := {}
var _parts_box: VBoxContainer
var _stats_box: VBoxContainer
var _deck_btn: Array[Button] = []
var _hull_btn: Button
var _erase_btn: Button
var _hint: Label
var _build: Button
var _cost: Label
var _trial: Control
var _menu: PopupMenu
var _group := ButtonGroup.new()

func _ready() -> void:
	old = Campaign.plan
	plan = old.copy()
	var bg := ColorRect.new()
	bg.color = Color("dccfae")
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_STOP
	add_child(bg)
	var row := Kit.row(0)
	row.set_anchors_preset(PRESET_FULL_RECT)
	add_child(row)
	_left(row)
	_canvas = Control.new()
	_canvas.size_flags_horizontal = SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	_canvas.draw.connect(_draw_table)
	_canvas.gui_input.connect(_table_input)
	_canvas.mouse_exited.connect(func(): _hover = Vector2i(-1, -1); _canvas.queue_redraw())
	_canvas.resized.connect(_fit)
	row.add_child(_canvas)
	_right(row)
	_set_deck(0)
	_changed()
	_fit.call_deferred()

func _left(row: Node) -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 322
	row.add_child(p)
	var v := Kit.col(8)
	p.add_child(v)
	v.add_child(Kit.label("Shipyard", 36, Kit.caps))
	v.add_child(Kit.label(Campaign.sites[at_site][0], 20, Kit.ital, Kit.FADED))
	var d := Kit.row(4)
	var g := ButtonGroup.new()
	for i in 3:
		var b := Kit.button(ShipPlan.DECKS[i], func(): _set_deck(i))
		b.toggle_mode = true
		b.button_group = g
		b.add_theme_font_size_override("font_size", 18)
		_deck_btn.append(b)
		d.add_child(Kit.grow(b))
	v.add_child(d)
	var t := Kit.row(4)
	_hull_btn = Kit.button("Shape the hull", func(): _pick("hull"), false, "Left button widens the hull, right button narrows it. Both sides change together.")
	_erase_btn = Kit.button("Remove", func(): _pick("erase"), false, "Takes a part out. The right button does this at any time.")
	for b in [_hull_btn, _erase_btn]:
		b.toggle_mode = true
		b.button_group = _group
		t.add_child(Kit.grow(b))
	v.add_child(t)
	var s := ScrollContainer.new()
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(s)
	_parts_box = Kit.col(4)
	Kit.grow(_parts_box)
	s.add_child(_parts_box)
	var m := Kit.row(4)
	var mb := Kit.button("Both sides at once: on", func(): pass, false, "Parts are placed on both sides of the ship together")
	mb.toggle_mode = true
	mb.button_pressed = true
	mb.toggled.connect(func(on): mirror = on; mb.text = "Both sides at once: " + ("on" if on else "off"))
	m.add_child(Kit.grow(mb))
	v.add_child(m)
	var u := Kit.row(4)
	u.add_child(Kit.grow(Kit.button("Undo", _do_undo, false, "Ctrl Z")))
	u.add_child(Kit.grow(Kit.button("Redo", _do_redo, false, "Ctrl Y")))
	v.add_child(u)

func _right(row: Node) -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 372
	row.add_child(p)
	var v := Kit.col(8)
	p.add_child(v)
	var top := Kit.row(6)
	var plans := Kit.button("Plans", func(): pass, false, "Start from a ready-made ship, or from one you saved")
	_menu = PopupMenu.new()
	_menu.theme = Kit.theme()
	plans.add_child(_menu)
	plans.pressed.connect(func(): _fill_menu(); _menu.position = Vector2i(plans.get_screen_position() + Vector2(0, plans.size.y + 4)); _menu.popup())
	_menu.id_pressed.connect(_menu_pick)
	Kit.put(top, [Kit.grow(plans), Kit.grow(Kit.button("Save plan", _save_plan)), Kit.grow(Kit.button("Leave", func(): closed.emit()))])
	v.add_child(top)
	var s := ScrollContainer.new()
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(s)
	_stats_box = Kit.col(7)
	Kit.grow(_stats_box)
	s.add_child(_stats_box)
	_cost = Kit.label("", 20, Kit.bold, Kit.INK, true)
	v.add_child(_cost)
	v.add_child(Kit.button("Try her at sea", _sea_trial, false, "Sail this plan round the buoys before you pay for it"))
	_build = Kit.button("Build", _buy, true)
	_build.add_theme_font_override("font", Kit.caps)
	_build.add_theme_font_size_override("font_size", 27)
	v.add_child(_build)

# ---- choosing ------------------------------------------------------------------------------------------------------

func _set_deck(d: int) -> void:
	deck = d
	_deck_btn[d].button_pressed = true
	Kit.clear(_parts_box)
	for t in ShipPlan.PARTS:
		var p: Dictionary = ShipPlan.PARTS[t]
		if not p.decks.has(d): continue
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = _group
		b.custom_minimum_size.y = 50
		b.tooltip_text = p.text
		b.set_meta("part", t)
		b.pressed.connect(func(): _pick(t))
		var r := Kit.row(10)
		r.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		r.offset_left = 10; r.offset_right = -10
		r.mouse_filter = MOUSE_FILTER_IGNORE
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(44, 0)
		ic.mouse_filter = MOUSE_FILTER_IGNORE
		ic.draw.connect(func():
			var k := minf(40.0 / maxf(p.w, 2.0), 36.0 / maxf(p.h + 0.4, 2.0))
			ShipArt.at(ic.size * 0.5 - Vector2(p.w, p.h) * k * 0.5, k)
			ShipArt.part(ic, t, Rect2(0, 0, p.w, p.h), true))
		var n := Kit.label(p.name, 19, Kit.bold)
		var c := Kit.label(str(p.c), 19)
		for l in [n, c]:
			l.size_flags_vertical = SIZE_EXPAND_FILL
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.toggled.connect(func(on): for l in [n, c]: l.add_theme_color_override("font_color", Kit.PAPER if on else Kit.INK))
		Kit.put(r, [ic, Kit.grow(n), c])
		b.add_child(r)
		_parts_box.add_child(b)
	if tool not in ["hull", "erase"] and not ShipPlan.PARTS[tool].decks.has(d): tool = "hull"
	_pick(tool)

func _pick(t: String) -> void:
	tool = t
	_hull_btn.button_pressed = t == "hull"
	_erase_btn.button_pressed = t == "erase"
	for b in _parts_box.get_children():
		if b.get_meta("part") == t: b.button_pressed = true
	_canvas.queue_redraw()

# ---- the table -----------------------------------------------------------------------------------------------------

func _fit() -> void:
	if _canvas.size.x < 10: return
	_cell = minf(_canvas.size.x / (ShipPlan.COLS + 2.0), _canvas.size.y / (ShipPlan.ROWS + 8.0))
	_off = (_canvas.size - Vector2(ShipPlan.COLS, ShipPlan.ROWS) * _cell) * Vector2(0.5, 0.80)
	_canvas.queue_redraw()

func _at(p: Vector2) -> Vector2i: return Vector2i(((p - _off) / _cell).floor())

func _draw_table() -> void:
	var c := _canvas
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("e6dabb"))
	c.draw_set_transform(_off, 0, Vector2.ONE * _cell)
	var thin := 1.0 / _cell
	for x in ShipPlan.COLS + 1: c.draw_line(Vector2(x, 0), Vector2(x, ShipPlan.ROWS), Color(Kit.SEA, 0.30 if x % 5 == 0 else 0.13), thin)
	for y in ShipPlan.ROWS + 1: c.draw_line(Vector2(0, y), Vector2(ShipPlan.COLS, y), Color(Kit.SEA, 0.13), thin)
	c.draw_dashed_line(Vector2(0, 6.5), Vector2(ShipPlan.COLS, 6.5), Color(Kit.WAX, 0.5), thin * 1.5, 0.4)
	c.draw_set_transform(Vector2.ZERO)
	ShipArt.at(_off, _cell)
	ShipArt.hull(c, plan, deck, _cell)
	c.draw_set_transform(_off, 0, Vector2.ONE * _cell)
	if deck > 0:
		for x in ShipPlan.COLS:
			for y in ShipPlan.ROWS:
				if plan.has_cell(x, y): c.draw_rect(Rect2(x, y, 1, 1), Color(0, 0, 0, 0.10), false, thin)
	# masts pass through every deck
	if deck > 0:
		for i in plan.items:
			if ShipPlan.PARTS[i.t].has("area"): c.draw_arc(Vector2(i.x + 0.5, i.y + 0.5), 0.32, 0, TAU, 20, Color(Kit.INK, 0.35), thin * 1.5, true)
	c.draw_set_transform(Vector2.ZERO)
	ShipArt.deck_items(c, plan, deck)
	c.draw_set_transform(_off, 0, Vector2.ONE * _cell)
	for i in plan.items:
		if i.d == deck and plan.why_not(i) != "":
			c.draw_rect(Rect2(plan.rect_of(i)), Color(Kit.WAX, 0.35))
			c.draw_rect(Rect2(plan.rect_of(i)), Kit.WAX, false, thin * 2.5)
	c.draw_set_transform(Vector2.ZERO)
	if deck == 0: ShipArt.sails(c, plan, 0.0, 1.0, 0.30)
	if _off.y > 190.0: ShipArt.profile(c, plan, plan.stats(Campaign.load_tons()), Vector2(_off.x, _off.y - _cell * 2.6), _cell)
	c.draw_set_transform(_off, 0, Vector2.ONE * _cell)
	ShipArt.at(_off, _cell)
	# where the sails pull and where the hull grips the water
	if plan.first_col() >= 0 and deck == 0:
		var s := plan.stats(Campaign.load_tons())
		if s.area + s.area_g > 0:
			var mid := (plan.first_col() + plan.last_col() + 1) * 0.5
			var ce: float = mid + s.balance * (plan.last_col() - plan.first_col() + 1)
			_mark(c, Vector2(ce, 12.6), Kit.WAX, "sails pull here")
			_mark(c, Vector2(mid, 13.6), Kit.SEA, "hull turns here")
	# what the mouse would do
	if _hover.x >= 0 and _hover.x < ShipPlan.COLS and _hover.y >= 0 and _hover.y < ShipPlan.ROWS:
		if tool == "hull":
			for y in [_hover.y, ShipPlan.ROWS - 1 - _hover.y]: c.draw_rect(Rect2(_hover.x, y, 1, 1), Color(Kit.SEA, 0.45))
		elif tool == "erase":
			var i := plan.item_at(deck, _hover.x, _hover.y)
			if not i.is_empty(): c.draw_rect(Rect2(plan.rect_of(i)), Color(Kit.WAX, 0.4))
		else:
			for i in _ghosts():
				var ok := plan.why_not(i) == ""
				c.draw_set_transform(Vector2.ZERO)
				ShipArt.part(c, i.t, Rect2(plan.rect_of(i)), i.y < ShipPlan.MID, 0.7)
				c.draw_set_transform(_off, 0, Vector2.ONE * _cell)
				c.draw_rect(Rect2(plan.rect_of(i)), Color(Kit.SEA if ok else Kit.WAX, 0.30))
				c.draw_rect(Rect2(plan.rect_of(i)), Kit.SEA if ok else Kit.WAX, false, thin * 2)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_string(Kit.caps, Vector2(24, 44), ShipPlan.DECKS[deck], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Kit.INK)
	c.draw_string(Kit.ital, Vector2(c.size.x - 84, _off.y + 6.5 * _cell - 12), "bow", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Kit.FADED)
	c.draw_string(Kit.ital, Vector2(14, _off.y + 6.5 * _cell - 12), "stern", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Kit.FADED)
	var h := _hint_text()
	c.draw_string(Kit.sans, Vector2(24, c.size.y - 22), h, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 48, 20, Kit.INK)
	var bar := 10.0 / ShipPlan.CELL * _cell
	c.draw_line(Vector2(c.size.x - 24 - bar, 40), Vector2(c.size.x - 24, 40), Kit.INK, 3)
	c.draw_string(Kit.bold, Vector2(c.size.x - 24 - bar, 32), "10 metres", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.INK)

func _mark(c: Control, p: Vector2, col: Color, s: String) -> void:
	c.draw_colored_polygon(PackedVector2Array([p, p + Vector2(0.4, 0.6), p + Vector2(-0.4, 0.6)]), col)
	c.draw_set_transform(_off + p * _cell + Vector2(14, _cell * 0.6), 0, Vector2.ONE)
	c.draw_string(Kit.sans, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
	c.draw_set_transform(_off, 0, Vector2.ONE * _cell)

func _ghosts() -> Array:
	var i := plan.settle(tool, deck, _hover.x, _hover.y)
	var m := plan.mirrored(i)
	return [i] if not mirror or Rect2(plan.rect_of(i)).intersects(Rect2(plan.rect_of(m))) else [i, m]

func _hint_text() -> String:
	if tool == "hull": return "Drag to widen the hull. The right button narrows it."
	if tool == "erase": return "Click a part to take it out."
	if _hover.x >= 0 and _hover.y >= 0 and _hover.x < ShipPlan.COLS and _hover.y < ShipPlan.ROWS:
		var w := plan.why_not(_ghosts()[0])
		if w != "": return w
	return ShipPlan.PARTS[tool].text

func _table_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var was := _hover
		_hover = _at(e.position)
		if _painting and _hover != was: _apply()
		_canvas.queue_redraw()
	elif e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_hover = _at(e.position)
		if e.pressed:
			_painting = 1 if e.button_index == MOUSE_BUTTON_LEFT else 2
			_before = plan.to_dict()
			_apply()
		elif _painting:
			_painting = 0
			if JSON.stringify(_before) != JSON.stringify(plan.to_dict()):
				_undo.append(_before)
				_redo.clear()
				if _undo.size() > 120: _undo.pop_front()

func _apply() -> void:
	if tool == "hull" and not (_painting == 2 and not plan.item_at(deck, _hover.x, _hover.y).is_empty()):
		if _painting == 1: plan.grow_to(_hover.x, _hover.y)
		else: plan.shrink_from(_hover.x, _hover.y)
	elif tool in ["hull", "erase"] or _painting == 2:
		var i := plan.item_at(deck, _hover.x, _hover.y)
		if i.is_empty(): return
		var m := plan.mirrored(i)
		plan.items.erase(i)
		if mirror:
			for o in plan.items:
				if o.t == m.t and o.d == m.d and o.x == m.x and o.y == m.y: plan.items.erase(o); break
		plan.touch()
		Sound.play("remove")
	else:
		var any := false
		for i in _ghosts():
			if plan.why_not(i) == "": plan.items.append(i); any = true
		if not any: return
		plan.touch()
		Sound.play("place")
	_changed()

func _do_undo() -> void:
	if _undo.is_empty(): return
	_redo.append(plan.to_dict())
	plan = ShipPlan.from_dict(_undo.pop_back())
	_changed()

func _do_redo() -> void:
	if _redo.is_empty(): return
	_undo.append(plan.to_dict())
	plan = ShipPlan.from_dict(_redo.pop_back())
	_changed()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or _trial: return
	if e.ctrl_pressed and e.keycode == KEY_Z: _do_undo()
	elif e.ctrl_pressed and e.keycode == KEY_Y: _do_redo()
	elif e.keycode == KEY_ESCAPE: closed.emit()
	elif e.keycode in [KEY_1, KEY_2, KEY_3]: _set_deck(e.keycode - KEY_1)
	else: return
	get_viewport().set_input_as_handled()

# ---- the numbers ---------------------------------------------------------------------------------------------------

func _changed() -> void:
	_canvas.queue_redraw()
	Kit.clear(_stats_box)
	var v := _stats_box
	var load := Campaign.load_tons()
	var a := old.stats(load)
	var b := plan.stats(load)
	_bar(v, "Speed", b.best, a.best, 16.0, "%.1f knots", "In a 16 knot wind, on her best course. Long, narrow and light is fast.")
	_bar(v, "Turning", 240.0 / b.circle, 240.0 / a.circle, 16.0, "%.1f", "Short ships turn quickly. Badly placed masts fight the rudder.")
	_bar(v, "Stability", b.stand, a.stand, 60.0, "%.0f knots", "The wind she can carry full sail in. Wide hulls and ballast help, tall masts do not.")
	_bar(v, "Depth", b.depth, a.depth, 6.0, "%.1f m", "How deep she sits. Weight makes her deeper, and slower.", true)
	_bar(v, "Cargo", b.cargo, a.cargo, 200.0, "%.0f tonnes", "Room for goods in the hold.")
	v.add_child(HSeparator.new())
	var polar := Control.new()
	polar.custom_minimum_size = Vector2(0, 176)
	polar.tooltip_text = "Her speed in every direction, in a 16 knot wind. The wind blows down from the top. The pale shape is your present ship."
	polar.draw.connect(func(): _draw_polar(polar, load))
	v.add_child(polar)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	for f in [["Hands to sail her", b.hands], ["Gunners", b.gunners], ["Hammocks", b.bunks], ["Your crew", Campaign.crew], ["Rations", b.food], ["Guns", b.barrels], ["Hull", int(b.strength)], ["Weight", "%d t" % int(b.mass)]]:
		g.add_child(Kit.grow(Kit.fact(f[0], str(f[1]))))
	v.add_child(g)
	var pr := plan.problems(Campaign.crew, load, Campaign.cargo_tons())
	for w in pr[0]: v.add_child(Kit.label(w, 19, Kit.bold, Kit.WAX, true))
	for w in pr[1]: v.add_child(Kit.label(w, 18, null, Kit.WAX, true))
	var r := _price()
	if not r.changed: _cost.text = "This is the ship you have. You hold %d crowns." % Campaign.gold
	elif r.gold >= 0: _cost.text = "%d crowns, %d days. You hold %d." % [r.gold, r.days, Campaign.gold]
	else: _cost.text = "You get %d crowns back. %d days." % [-r.gold, r.days]
	_build.disabled = not r.changed or not pr[0].is_empty() or r.gold > Campaign.gold
	_build.text = "Build" if r.gold <= Campaign.gold else "Too dear"

func _price() -> Dictionary:
	var r := plan.refit_cost(old)
	if r.gold > 0 and Campaign.kinds[at_site] != "home": r.gold = roundi(r.gold * 1.25)
	return r

func _bar(v: Node, name_: String, now: float, was: float, top: float, form: String, tip: String, low_good := false) -> void:
	var c := Kit.col(1)
	c.tooltip_text = tip
	c.mouse_filter = MOUSE_FILTER_STOP
	var r := Kit.row(8)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.add_child(Kit.grow(Kit.label(name_, 20, Kit.bold)))
	if form % now != form % was:
		r.add_child(Kit.label(("+" if now > was else "−") + (form % absf(now - was)).split(" ")[0], 18, null, Kit.SEA if (now > was) != low_good else Kit.WAX))
	r.add_child(Kit.label(form % now, 20, Kit.bold))
	c.add_child(r)
	var bar := Control.new()
	bar.custom_minimum_size.y = 9
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.draw.connect(func():
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(Kit.INK, 0.12))
		bar.draw_rect(Rect2(0, 0, bar.size.x * clampf(now / top, 0, 1), bar.size.y), Kit.SEA)
		var x := bar.size.x * clampf(was / top, 0, 1)
		bar.draw_line(Vector2(x, -2), Vector2(x, bar.size.y + 2), Kit.WAX, 2))
	c.add_child(bar)
	v.add_child(c)

func _draw_polar(c: Control, load: float) -> void:
	var o := Vector2(c.size.x * 0.5, 84)
	var k := 76.0 / 12.0
	for r in [4, 8, 12]:
		c.draw_arc(o, r * k, 0, TAU, 48, Color(Kit.INK, 0.18), 1, true)
		c.draw_string(Kit.sans, o + Vector2(3, r * k - 2), str(r), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Kit.FADED)
	c.draw_line(Vector2(o.x, 0), Vector2(o.x, 24), Kit.WAX, 2.5)
	c.draw_colored_polygon(PackedVector2Array([Vector2(o.x, 30), Vector2(o.x - 5, 20), Vector2(o.x + 5, 20)]), Kit.WAX)
	for w in [[old, Color(Kit.FADED, 0.25), Color(Kit.FADED, 0.6)], [plan, Color(Kit.SEA, 0.35), Kit.SEA]]:
		if w[0].first_col() < 0: continue
		var q := PackedVector2Array()
		for i in range(-36, 36):
			var off := i * 5.0
			q.append(o + Vector2(0, -1).rotated(deg_to_rad(off)) * maxf(0.15, w[0].speed(16.0, absf(off), load)) * k)
		c.draw_colored_polygon(q, w[1])
		q.append(q[0])
		c.draw_polyline(q, w[2], 1.8, true)

# ---- plans and building --------------------------------------------------------------------------------------------

func _fill_menu() -> void:
	_menu.clear()
	_menu.add_item("My present ship", 0)
	_menu.add_separator("Ready-made")
	var pr := ShipPlan.presets()
	for i in pr.size(): _menu.add_item("%s, %d crowns" % [pr[i].name, pr[i].cost()], 10 + i)
	_menu.add_item("An empty table", 9)
	var mine := _saved()
	if mine.size() > 0: _menu.add_separator("Saved by you")
	for i in mine.size(): _menu.add_item(mine[i].name, 100 + i)

func _menu_pick(i: int) -> void:
	_undo.append(plan.to_dict())
	if i == 0: plan = old.copy()
	elif i == 9: plan = ShipPlan.new()
	elif i >= 100: plan = ShipPlan.from_dict(_saved()[i - 100])
	else: plan = ShipPlan.presets()[i - 10]
	_changed()

static func _saved() -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string("user://plans.json")) if FileAccess.file_exists("user://plans.json") else []
	return d if d is Array else []

func _save_plan() -> void:
	var list := _saved()
	var d := plan.to_dict()
	d.name = "%s, %d crowns" % [Campaign.date_text(), plan.cost()]
	list.push_front(d)
	if list.size() > 12: list.resize(12)
	var f := FileAccess.open("user://plans.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(list))
	_cost.text = "Plan saved. You will find it under Plans."

func _sea_trial() -> void:
	if not plan.problems()[0].is_empty():
		_cost.text = plan.problems()[0][0]
		return
	_trial = SeaTrial.new()
	_trial.plan = plan.copy()
	_trial.load_tons = Campaign.load_tons()
	_trial.set_anchors_preset(PRESET_FULL_RECT)
	_trial.closed.connect(func(): _trial.queue_free(); _trial = null; Sound.set_mood("yard"))
	add_child(_trial)
	Sound.set_mood("trial")

func _buy() -> void:
	var r := _price()
	Mods.of("shipyard").refit(plan, r.gold, r.days)
	Sound.play("build")
	closed.emit()
