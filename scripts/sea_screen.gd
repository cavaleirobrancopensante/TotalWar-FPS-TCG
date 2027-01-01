class_name SeaScreen
extends Control
## The interface while you play: the clock, your ship, the place you are looking at, the log and the books.

var main: Control
var _date: Label
var _speeds: Array[Button] = []
var _week: Button
var _stats := {}
var _place: Frame
var _place_box: VBoxContainer
var _toasts: VBoxContainer
var _book: Control               # an open book: ship, captain, charts or log
var _book_name := ""
var _book_make: Callable
var _heard_now := ""
var _tabs := {}
var _modal: Control
var _where: Label
var _hint: Label
var _sel := -1
var _last_port := -2
var _rose_info: Label
var _yard_open := false

func _ready() -> void:
	_top()
	_right()
	_bottom()
	_toasts = Kit.col(6)
	_toasts.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_toasts.position = Vector2(20, -20)
	_toasts.grow_vertical = GROW_DIRECTION_BEGIN
	_toasts.anchor_top = 1.0; _toasts.anchor_bottom = 1.0
	_toasts.offset_left = 20; _toasts.offset_bottom = -20; _toasts.offset_top = -20
	_toasts.custom_minimum_size.x = 430
	_toasts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toasts)
	Campaign.changed.connect(_refresh)
	Campaign.logged.connect(_toast)
	Campaign.event_raised.connect(_event)
	Campaign.found_site.connect(_found)
	Campaign.enemy_met.connect(_enemy)
	Campaign.arrived.connect(_arrived)
	Campaign.ended.connect(_ended)
	main.map.tapped.connect(_tap)
	main.map.hovered.connect(_hover)
	_refresh()
	if Campaign.running: _select(Campaign.home_site)

func _exit_tree() -> void:
	main.map.tapped.disconnect(_tap)
	main.map.hovered.disconnect(_hover)

# ---- the top of the screen -----------------------------------------------------------------------------------------

func _top() -> void:
	# ship, top left
	var p := PanelContainer.new()
	p.position = Vector2(20, 18)
	add_child(p)
	var v := Kit.col(4)
	p.add_child(v)
	_stats.ship = Kit.label("", 28, Kit.caps)
	v.add_child(_stats.ship)
	var g := Kit.row(20)
	v.add_child(g)
	for k in [["crew", "Crew", "Men and women aboard. Below five, the ship cannot be worked."], ["food", "Food", "How many days the stores will last. Half is eaten in harbour."], ["hull", "Hull", "Damage slows the ship. At nothing, she sinks. A week in harbour repairs her."], ["cargo", "Cargo", "Goods in the hold. Build more cargo bays to carry more."], ["gold", "Crowns", "Imperial coin. Trade, take on work, or sell your charts at home to earn more."]]:
		var c := Kit.col(-3)
		var n := Kit.label("", 23, Kit.bold)
		_stats[k[0]] = n
		Kit.put(c, [n, Kit.label(k[1], 16, null, Kit.FADED)])
		c.tooltip_text = k[2]
		c.mouse_filter = MOUSE_FILTER_STOP
		g.add_child(c)
	# clock, top middle
	var c := PanelContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	c.grow_horizontal = GROW_DIRECTION_BOTH
	c.offset_top = 18
	add_child(c)
	var cv := Kit.col(6)
	c.add_child(cv)
	_date = Kit.label("", 26, Kit.caps)
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_date)
	var r := Kit.row(6)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_child(r)
	for i in 4:
		var b := Kit.button(["Stop", "Slow", "Sail", "Fast"][i], func(): Campaign.set_speed(i), false, ["Stop the clock (space)", "Two hours a second (1)", "Eight hours a second (2)", "Thirty hours a second (3)"][i])
		b.toggle_mode = true
		b.focus_mode = FOCUS_NONE
		_speeds.append(b)
		r.add_child(b)
	_week = Kit.button("Pass the week", Campaign.pass_week, true, "In harbour: let seven days go by while the ship is repaired.")
	_week.focus_mode = FOCUS_NONE
	r.add_child(_week)

func _right() -> void:
	var col := Kit.col(10)
	col.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	col.grow_horizontal = GROW_DIRECTION_BEGIN
	col.offset_right = -20; col.offset_left = -20; col.offset_top = 18
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(col)
	var r := Kit.row(10)
	r.size_flags_horizontal = SIZE_SHRINK_END
	r.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(r)
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", Kit.box(Color(Kit.PAPER, 0.96), Kit.LINE, 1, Vector2(14, 8), 3))
	info.size_flags_vertical = SIZE_SHRINK_CENTER
	_rose_info = Kit.label("", 18)
	_rose_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(_rose_info)
	var menu := Kit.button("Menu", _pause, false, "Settings, save and leave (Esc)")
	menu.focus_mode = FOCUS_NONE
	menu.size_flags_vertical = SIZE_SHRINK_BEGIN
	Kit.put(r, [info, Rose.new(), menu])
	_place = Frame.new(Vector2(30, 28))
	_place.custom_minimum_size.x = 400
	_place.size_flags_horizontal = SIZE_SHRINK_END
	_place.visible = false
	_place_box = Kit.col(8)
	_place.add_child(_place_box)
	col.add_child(_place)

func _bottom() -> void:
	var r := Kit.row(6)
	r.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	r.grow_horizontal = GROW_DIRECTION_BOTH
	r.grow_vertical = GROW_DIRECTION_BEGIN
	r.offset_bottom = -20
	add_child(r)
	for t in [["Ship", _ship_book], ["Captain", _captain_book], ["Orders", _orders_book], ["Charts", _chart_book], ["Log", _log_book]]:
		var b := Kit.button(t[0], func(): _toggle_book(t[0], t[1]))
		b.toggle_mode = true
		b.focus_mode = FOCUS_NONE
		b.add_theme_font_override("font", Kit.caps)
		b.add_theme_font_size_override("font_size", 25)
		b.custom_minimum_size.x = 112
		_tabs[t[0]] = b
		r.add_child(b)
	var c := Kit.col(4)
	c.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	c.grow_horizontal = GROW_DIRECTION_BEGIN
	c.grow_vertical = GROW_DIRECTION_BEGIN
	c.offset_right = -20; c.offset_bottom = -18
	c.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(c)
	_hint = Kit.label("", 18, Kit.bold, Kit.INK)
	_where = Kit.label("", 18, null, Kit.INK)
	for l in [_hint, _where]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(Kit.PAPER, 0.8))
	var sb := ScaleBar.new()
	sb.map = main.map
	sb.size_flags_horizontal = SIZE_SHRINK_END
	var z := Kit.row(6)
	z.size_flags_horizontal = SIZE_SHRINK_END
	var wind := Kit.button("Winds", func(): pass, false, "Show the wind everywhere on the sea (V)")
	wind.toggle_mode = true
	wind.toggled.connect(func(on): main.marks.show_wind = on; main.marks.queue_redraw())
	_tabs.winds = wind
	for b in [wind, Kit.button("World", func(): main.map.fly_to(Vector2(Campaign.pos.x, 0.42), 40000.0, 1.4), false, "See the whole map (M)"),
			Kit.button("My ship", _to_ship, false, "Go back to the ship (F)"),
			Kit.button("−", func(): main.map.zoom_by(0.5), false, "Further away (mouse wheel)"), Kit.button("+", func(): main.map.zoom_by(2.0), false, "Closer (mouse wheel)")]:
		b.focus_mode = FOCUS_NONE
		z.add_child(b)
	Kit.put(c, [_hint, _where, sb, z])

func _to_ship() -> void:
	main.map.fly_to(Campaign.pos, minf(main.map.km_per_px() * main.map.size.x, 900.0), 1.2)

# ---- keeping it up to date -----------------------------------------------------------------------------------------

func _refresh() -> void:
	if not Campaign.running: return
	_mood()
	_stats.ship.text = Campaign.ship_name
	_stats.crew.text = str(Campaign.crew)
	_colour(_stats.crew, Campaign.crew < 9)
	var days := int(Campaign.food / maxf(1, Campaign.crew))
	_stats.food.text = "%d days" % days
	_colour(_stats.food, days < 15)
	_stats.hull.text = "%d / %d" % [roundi(Campaign.hull), roundi(Campaign.hull_max)]
	_colour(_stats.hull, Campaign.hull < 35)
	_stats.gold.text = str(Campaign.gold)
	_stats.cargo.text = "%d / %d t" % [Campaign.cargo_tons(), Campaign.plan.stats(Campaign.load_tons()).cargo]
	_date.text = "%s   %s" % [Campaign.date_text(), Campaign.clock_text()]
	for i in 4: _speeds[i].set_pressed_no_signal(Campaign.speed == i)
	var port := Campaign.in_port()
	_week.visible = port >= 0
	_week.text = "Pass the week" if Campaign.week_left <= 0.0 else "%d days left" % ceili(Campaign.week_left / 24.0)
	_week.disabled = Campaign.week_left > 0.0
	var w := Campaign.wind(Campaign.pos)
	_rose_info.text = "Wind %d knots\n%s" % [roundi(w.length()), "Making %.1f knots" % Campaign.knots if not Campaign.path.is_empty() else "In harbour" if port >= 0 else "At anchor"]
	if port != _last_port:
		_last_port = port
		if port >= 0: _select(port)
		elif _sel >= 0: _select(_sel)
	elif _place.visible and port == _sel: _fill_place()
	if _book_make.is_valid() and _book_name in ["Market", "Work and news"]:
		if port < 0: _close_book()

func _colour(l: Label, bad: bool) -> void: l.add_theme_color_override("font_color", Kit.WAX if bad else Kit.INK)

func _toast(text: String, kind: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.PAPER, 0.94), Kit.LINE, 1, Vector2(12, 7), 3))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var l := Kit.label(text, 19, Kit.bold if kind in ["danger", "warn"] else null, Kit.WAX if kind in ["danger", "warn"] else Kit.INK, true)
	l.custom_minimum_size.x = 400
	p.add_child(l)
	_toasts.add_child(p)
	while _toasts.get_child_count() > 5:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var t := p.create_tween()
	t.tween_interval(7.0)
	t.tween_property(p, "modulate:a", 0.0, 1.0)
	t.tween_callback(p.queue_free)
	if _book_name == "Log": _open_book("Log", _log_book)

func _found(i: int) -> void:
	if Campaign.kinds[i] in ["brood", "clockwork"] and Settings.stop_on_find and Campaign.speed > 0 and Campaign.week_left <= 0.0:
		Campaign.set_speed(0)
		_select(i)

func _arrived() -> void:
	if Campaign.in_port() < 0: _toast("You have reached the end of your course.", "plain")

# ---- the map under the mouse ---------------------------------------------------------------------------------------

func _hover(w: Vector2) -> void:
	_where.text = "%s     %s km from the ship" % [Geo.coords(w), Kit.thousands(Geo.km(w, Campaign.pos))]
	_hint.text = "" if Campaign.lanes.ready else "Reading the sea lanes"

func _tap(w: Vector2, s: Vector2) -> void:
	if _modal: return
	var i: int = main.marks.site_at(s)
	if i >= 0:
		_select(i)
		return
	if not Campaign.lanes.ready: return
	_sel = -1
	main.marks.selected = -1
	if not Campaign.lanes.is_sea(w) and Campaign.lanes.nearest_water(w, 25.0) == null:
		_place.visible = false
		return
	# open water: offer to sail there
	_place.visible = true
	Kit.clear(_place_box)
	Kit.put(_place_box, [Kit.label("Open water", 30, Kit.caps), Kit.label(Geo.coords(w), 19, null, Kit.FADED),
		Kit.label("Charted" if main.map.surveyed(w) else "Nobody has sailed here in living memory.", 19, null, Kit.INK, true),
		Kit.button("Sail here", func(): _sail(w, -1), true)])

func _sail(w: Vector2, site: int) -> void:
	if not Campaign.sail_to(w, site): _toast("There is no way there by water.", "warn")
	else: main.map.fly_to(Campaign.pos, -1.0, 0.8)

func _select(i: int) -> void:
	_sel = i
	main.marks.selected = i
	main.marks.queue_redraw()
	_place.visible = true
	_fill_place()

func _fill_place() -> void:
	var i := _sel
	if i < 0: return
	var s: Array = Campaign.sites[i]
	var known: bool = Campaign.found.has(i)
	var here := Campaign.in_port() == i
	var k: String = Campaign.kinds[i]
	Kit.clear(_place_box)
	var v := _place_box
	v.add_child(Kit.label(s[0], 32, Kit.caps))
	if known:
		v.add_child(Kit.label("Your home port" if i == Campaign.home_site else Campaign.KINDS[k][0], 22, Kit.ital, Kit.WAX if k in ["brood", "clockwork"] else Kit.SEA))
		v.add_child(Kit.label(Campaign.KINDS[k][1], 19, null, Kit.INK, true))
	else:
		v.add_child(Kit.label("On the old charts only" if not Campaign.heard.has(i) else "They say: " + Campaign.KINDS[Campaign.heard[i]][0].to_lower(), 22, Kit.ital, Kit.FADED if not Campaign.heard.has(i) else Color("8a6420")))
		v.add_child(Kit.label("An imperial city, a hundred years ago. Nobody can tell you what is there now." if s[3] <= 3 else "A name on an old chart. Nobody can tell you what is there now.", 19, null, Kit.INK, true))
	if not here:
		v.add_child(Kit.fact("Distance", Kit.thousands(Geo.km(Campaign.pos, Campaign.site_pos(i))) + " km"))
		if Campaign.has_harbour(i): v.add_child(Kit.button("Sail here", func(): _sail(Campaign.harbour(i), i), true))
		else: v.add_child(Kit.label("It lies inland, out of reach of a ship.", 18, null, Kit.FADED, true))
		return
	v.add_child(HSeparator.new())
	if Campaign.friendly(i):
		if i == Campaign.home_site:
			var val := Campaign.chart_value()
			var b := Kit.button("Sell your charts for %d crowns" % val if val > 0 else "No new charts to sell", Campaign.sell_charts, val > 0)
			b.disabled = val <= 0
			v.add_child(b)
		var full: bool = Campaign.food >= Campaign.plan.stats(Campaign.load_tons()).food
		var f := Kit.button("Five days of food, %d crowns" % Campaign.store_price(i) if not full else "The stores are full", Campaign.buy_stores.bind(i))
		f.disabled = Campaign.gold < Campaign.store_price(i) or full
		var room: bool = Campaign.crew < Campaign.plan.stats(Campaign.load_tons()).bunks
		var h := Kit.button("Hire a hand, 10 crowns" if room else "No hammocks left", Campaign.hire.bind(i))
		h.disabled = Campaign.gold < 10 or not room
		var go := Kit.row(6)
		var busy: bool = Campaign.week_left > 0.0
		for b in [Kit.button("Market", func(): _toggle_book("Market", _market_book), true), Kit.button("Work", func(): _heard_now = ""; _toggle_book("Work and news", _work_book), true), Kit.button("Shipyard", _shipyard, true)]:
			b.disabled = busy or (b.text == "Shipyard" and not Campaign.has_yard(i))
			if b.disabled and not busy: b.tooltip_text = "There is no shipyard here. Larger towns have one."
			go.add_child(Kit.grow(b))
		v.add_child(go)
		Kit.put(v, [f, h])
	elif k == "ruin":
		var b := Kit.button("Already searched" if Campaign.searched.has(i) else "Send men ashore", Campaign.search_ruin.bind(i), true)
		b.disabled = Campaign.searched.has(i)
		v.add_child(b)
	elif k != "empty":
		v.add_child(Kit.label("You have no force to land here yet. Landings and outposts come in a later version.", 18, null, Kit.FADED, true))

# ---- the books -----------------------------------------------------------------------------------------------------

func _toggle_book(n: String, make: Callable) -> void:
	if _book_name == n: _close_book()
	else: _open_book(n, make)

func _close_book() -> void:
	if _book: _book.queue_free()
	_book = null
	_book_name = ""
	for t in _tabs:
		if t != "winds": _tabs[t].set_pressed_no_signal(false)
	_book_make = Callable()

func _open_book(n: String, make: Callable) -> void:
	_close_book()
	_book_name = n
	_book_make = make
	if _tabs.has(n): _tabs[n].set_pressed_no_signal(true)
	Sound.play("open")
	var f := Frame.new()
	f.custom_minimum_size = Vector2(820 if n == "Market" else 680, 0)
	f.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	f.grow_horizontal = GROW_DIRECTION_BOTH
	f.grow_vertical = GROW_DIRECTION_BEGIN
	f.offset_bottom = -82
	if n == "Market": f.offset_left = -60; f.offset_right = -60
	var v := Kit.col(8)
	f.add_child(v)
	var head := Kit.row(8)
	var x := Kit.button("Close", _close_book)
	x.focus_mode = FOCUS_NONE
	Kit.put(head, [Kit.grow(Kit.label(n, 34, Kit.caps)), x])
	v.add_child(head)
	make.call(v)
	add_child(f)
	_book = f

func _ship_book(v: VBoxContainer) -> void:
	var w := Campaign.wind(Campaign.pos)
	var st: Dictionary = Campaign.plan.stats(Campaign.load_tons())
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(0, 190)
	pic.draw.connect(func():
		var k := minf(pic.size.x / 42.0, 15.0)
		var mid := (Campaign.plan.first_col() + Campaign.plan.last_col() + 1) * 0.5
		ShipArt.at(Vector2(pic.size.x * 0.5 - mid * k, 95 - 6.5 * k), k)
		ShipArt.hull(pic, Campaign.plan, 0, k)
		ShipArt.deck_items(pic, Campaign.plan, 0)
		ShipArt.sails(pic, Campaign.plan, 0.25, 1.0, 0.92))
	v.add_child(pic)
	Kit.put(v, [Kit.label("The %s" % Campaign.ship_name, 22, Kit.ital, Kit.SEA),
		Kit.fact("Hull", "%d of %d" % [roundi(Campaign.hull), roundi(Campaign.hull_max)]),
		Kit.fact("Best speed in this wind", "%.1f knots" % Campaign.sailing_speed(w.angle() + 0.7, w)),
		Kit.fact("Against this wind", "%.1f knots" % Campaign.sailing_speed(w.angle() + PI, w)),
		Kit.fact("Crew", "%d, with %d hammocks. She needs %d to sail." % [Campaign.crew, st.bunks, st.hands]),
		Kit.fact("Guns", str(st.barrels)), Kit.fact("Full sail up to", "%d knots of wind" % int(st.stand)),
		Kit.fact("Food", "%d days" % int(Campaign.food / maxf(1, Campaign.crew))),
		Kit.fact("Lookouts chart", "%d km on each side" % int(Campaign.sight())),
		HSeparator.new(), Kit.label("Discoveries", 24, Kit.caps)])
	if Campaign.known.has("boiler"): v.add_child(Kit.label("The boiler. Your shipwrights have the drawings, and nowhere yet to build it.", 19, null, Kit.INK, true))
	if Campaign.known.has("charts"): v.add_child(Kit.label("The surveyor's methods. Your lookouts chart further.", 19, null, Kit.INK, true))
	if Campaign.known.is_empty(): v.add_child(Kit.label("None yet. They come from people and places you meet, not from a list.", 19, null, Kit.FADED, true))
	v.add_child(Kit.label("Rebuild her in the shipyard of any large friendly town.", 18, null, Kit.FADED, true))

func _mood() -> void:
	if _modal and _modal.has_meta("over"): return
	if _yard_open: return
	var p := Campaign.in_port()
	if p >= 0: Sound.set_mood("port" if Campaign.friendly(p) else "danger")
	elif not Campaign.path.is_empty(): Sound.set_mood("sea")
	elif Sound.mood in ["menu", "yard"]: Sound.set_mood("sea")

func _shipyard() -> void:
	_close_book()
	_yard_open = true
	Sound.set_mood("yard")
	var y := Shipyard.new()
	y.at_site = Campaign.in_port()
	y.set_anchors_preset(PRESET_FULL_RECT)
	y.closed.connect(func(): y.queue_free(); _yard_open = false; _refresh(); _fill_place())
	add_child(y)

func _reopen() -> void:
	if _book_make.is_valid(): _open_book(_book_name, _book_make)

func _market_book(v: VBoxContainer) -> void:
	var i := Campaign.in_port()
	if i < 0: return
	var p := Trade.profile(i)
	var s: Dictionary = Campaign.plan.stats(Campaign.load_tons())
	v.add_child(Kit.label("%s makes %s and %s. It wants %s and %s." % [Campaign.sites[i][0], p.makes[0].to_lower(), p.makes[1].to_lower(), p.wants[0].to_lower(), p.wants[1].to_lower()], 20, Kit.ital, Kit.SEA, true))
	v.add_child(Kit.label("You hold %d crowns. The hold carries %d of %d tonnes." % [Campaign.gold, Campaign.cargo_tons(), s.cargo], 19, Kit.bold))
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 5)
	for h in ["Goods, by the tonne", "Aboard", "They ask", "", "They pay", ""]: g.add_child(Kit.label(h, 17, null, Kit.FADED))
	for good in Trade.GOODS:
		var have: int = Campaign.cargo.get(good, 0)
		var n := Kit.label(good, 20, Kit.bold, Kit.SEA if good in p.makes else Kit.WAX if good in p.wants else Kit.INK)
		n.custom_minimum_size.x = 170
		var sells: bool = good in p.sells
		var bb := Kit.row(4)
		var sb := Kit.row(4)
		for q in [1, 10]:
			var b := Kit.button("Buy %d" % q, func(): Campaign.trade(i, good, q); _reopen())
			b.disabled = not sells or Campaign.gold < Trade.buy_price(i, good, p) or Campaign.cargo_tons() >= s.cargo
			b.visible = sells
			bb.add_child(b)
			var c := Kit.button("Sell %d" % q if q == 1 else "Sell all", func(): Campaign.trade(i, good, -q if q == 1 else -have); _reopen())
			c.disabled = have < 1
			sb.add_child(c)
		bb.custom_minimum_size.x = 168
		for c in [n, Kit.label(str(have) if have else "", 20, Kit.bold), Kit.label(str(Trade.buy_price(i, good, p)) if sells else "", 20), bb, Kit.label(str(Trade.sell_price(i, good, p)), 20), sb]: g.add_child(c)
	v.add_child(g)
	v.add_child(Kit.label("Green is made here and cheap. Red is wanted here and dear. The more you trade, the more the price moves against you.", 17, null, Kit.FADED, true))

func _work_book(v: VBoxContainer) -> void:
	var i := Campaign.in_port()
	if i < 0: return
	var list := Trade.jobs(i)
	for j in list:
		var r := Kit.row(12)
		var c := Kit.col(0)
		Kit.put(c, [Kit.label(Trade.describe(j), 20, Kit.bold, Kit.INK, true), Kit.label("%s km away.  %d crowns, within %d days." % [Kit.thousands(Geo.km(Campaign.site_pos(i), Campaign.site_pos(j.to))), j.gold, j.days], 18, null, Kit.FADED)])
		var b := Kit.button("Take it", func():
			var no := Campaign.take_job(j)
			if no != "": _toast(no, "warn")
			else: Sound.play("stamp")
			_reopen(), true)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		Kit.put(r, [Kit.grow(c), b])
		v.add_child(r)
	if list.is_empty(): v.add_child(Kit.label("Nobody has work for you. Ask again in a week or two.", 20, null, Kit.FADED))
	v.add_child(HSeparator.new())
	v.add_child(Kit.label("The tavern", 26, Kit.caps))
	if _heard_now != "": v.add_child(Kit.label(_heard_now, 20, Kit.ital, Kit.INK, true))
	var d := Kit.button("Buy drinks and listen, 5 crowns", func(): _heard_now = Campaign.hear_news(i); _reopen())
	d.disabled = Campaign.gold < 5
	v.add_child(d)

func _orders_book(v: VBoxContainer) -> void:
	v.add_child(Kit.label("Promises you have made", 24, Kit.caps))
	for j in Campaign.jobs:
		var at: int = j.from if j.k == "find" and Campaign.found.has(j.to) else j.to
		var r := Kit.row(12)
		var c := Kit.col(0)
		Kit.put(c, [Kit.label(Trade.describe(j) if at == j.to else "Go back to %s and tell them about %s." % [Campaign.sites[j.from][0], Campaign.sites[j.to][0]], 20, Kit.bold, Kit.INK, true), Kit.label("%d crowns, %d days left" % [j.gold, maxi(0, int((j.due - Campaign.hours) / 24.0))], 18, null, Kit.FADED)])
		Kit.put(r, [Kit.grow(c), Kit.button("Show", func(): _close_book(); _select(at); main.map.fly_to(Campaign.site_pos(at), 1400.0))])
		v.add_child(r)
	if Campaign.jobs.is_empty(): v.add_child(Kit.label("None. Friendly harbours have work to offer.", 20, null, Kit.FADED))
	var open := Campaign.caches.filter(func(c): return not c.done)
	if open.size() > 0:
		v.add_child(HSeparator.new())
		v.add_child(Kit.label("Places people have told you about", 24, Kit.caps))
		for c in open:
			var r := Kit.row(12)
			Kit.put(r, [Kit.grow(Kit.label("A pay ship aground near %s" % Campaign.sites[c.site][0], 20, Kit.bold, Kit.INK, true)), Kit.button("Show", func(): _close_book(); _select(c.site); main.map.fly_to(Campaign.harbour(c.site), 1400.0))])
			v.add_child(r)

func _captain_book(v: VBoxContainer) -> void:
	Kit.put(v, [Kit.label("%s of %s" % [Campaign.captain, Homelands.LIST[Campaign.homeland].name], 24, Kit.ital, Kit.SEA),
		Kit.fact("Difficulty", ["Easy", "Normal", "Hard"][Campaign.difficulty] + (", Ironman" if Campaign.ironman else "")),
		Kit.fact("Days since you took command", str(int(Campaign.hours / 24.0) - 59)),
		Kit.fact("Waters charted", Kit.thousands(Campaign.charted) + " km²"),
		Kit.fact("Places found", "%d of %d" % [Campaign.found.size(), Campaign.sites.size()]),
		Kit.fact("World", str(Campaign.seed_)), HSeparator.new(), Kit.label("Your officers", 24, Kit.caps)])
	for o in Campaign.officers:
		v.add_child(Kit.fact(o.name, "Skill %d%s" % [o.skill, ", wounded for %d days" % ceili(o.hurt / 24.0) if o.hurt > 0 else ""], Kit.WAX if o.hurt > 0 else Kit.INK))

func _chart_book(v: VBoxContainer) -> void:
	v.add_child(Kit.label("What the marks mean, and how many you have found", 20, null, Kit.FADED))
	var n := {}
	for i in Campaign.found: n[Campaign.kinds[i]] = n.get(Campaign.kinds[i], 0) + 1
	for k in ["home", "town", "heir", "ruin", "brood", "clockwork", "empty"]:
		var r := Kit.row(12)
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(34, 32)
		ic.draw.connect(func(): Marks.icon(ic, Vector2(17, 18), k))
		Kit.put(r, [ic, Kit.grow(Kit.label(Campaign.KINDS[k][0] if k != "empty" else "Gone, if it was ever there", 20)), Kit.label(str(n.get(k, 0)), 21, Kit.bold)])
		v.add_child(r)
	v.add_child(HSeparator.new())
	v.add_child(Kit.label("Names in faded italics come from the empire's charts. They are a hundred years old.", 19, null, Kit.INK, true))

func _log_book(v: VBoxContainer) -> void:
	var s := ScrollContainer.new()
	s.custom_minimum_size.y = 420
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(s)
	var c := Kit.col(6)
	Kit.grow(c)
	s.add_child(c)
	var last := ""
	for i in range(Campaign.journal.size() - 1, maxi(-1, Campaign.journal.size() - 80), -1):
		var e: Array = Campaign.journal[i]
		if e[0] != last:
			last = e[0]
			c.add_child(Kit.label(last, 20, Kit.ital, Kit.FADED))
		c.add_child(Kit.label(e[1], 19, null, Kit.WAX if e[2] in ["danger", "warn"] else Kit.INK, true))

# ---- events and endings --------------------------------------------------------------------------------------------

func _dialog(width := 680.0) -> VBoxContainer:
	if _modal: _modal.queue_free()
	_close_book()
	_modal = ColorRect.new()
	_modal.color = Color(0.10, 0.07, 0.04, 0.45)
	_modal.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_modal)
	var c := CenterContainer.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	_modal.add_child(c)
	var f := Frame.new(Vector2(38, 32))
	f.custom_minimum_size.x = width
	c.add_child(f)
	var v := Kit.col(12)
	f.add_child(v)
	return v

func _shut() -> void:
	if _modal: _modal.queue_free()
	_modal = null
	_mood()

func _event(e: Dictionary) -> void:
	Sound.play("alert")
	var v := _dialog()
	Kit.put(v, [Kit.label(e.title, 38, Kit.caps), Kit.label(e.text, 21, null, Kit.INK, true), HSeparator.new(), Kit.label("Who goes?", 20, Kit.ital, Kit.FADED)])
	var chosen := [0]
	var best := 0
	for i in 3:
		if Campaign.officers[i].hurt <= 0.0 and (Campaign.officers[best].hurt > 0.0 or Campaign.officers[i].skill > Campaign.officers[best].skill): best = i
	chosen[0] = best
	var r := Kit.row(8)
	var g := ButtonGroup.new()
	var opts := Kit.col(8)
	var fill := func():
		Kit.clear(opts)
		for oi in e.options.size():
			var o: Array = e.options[oi]
			var odds := Campaign.odds(o, chosen[0], e.style)
			var b := Kit.button("", func(): _outcome(e, Campaign.resolve(e, oi, chosen[0])))
			b.custom_minimum_size.y = 48
			var br := Kit.row(8)
			br.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			br.offset_left = 16; br.offset_right = -16
			br.mouse_filter = MOUSE_FILTER_IGNORE
			var a := Kit.grow(Kit.label(o[0], 20, Kit.bold)) as Label
			a.size_flags_vertical = SIZE_EXPAND_FILL
			a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var d := Kit.label("No risk" if odds >= 100 else "%d in 100" % odds, 20, null, Kit.WAX if odds < 55 else Kit.SEA)
			d.size_flags_vertical = SIZE_EXPAND_FILL
			d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			Kit.put(br, [a, d])
			b.add_child(br)
			opts.add_child(b)
	for i in 3:
		var o: Dictionary = Campaign.officers[i]
		var b := Kit.button("%s, skill %d" % [o.name, o.skill] if o.hurt <= 0 else "%s is wounded" % o.name, func(): chosen[0] = i; fill.call())
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = i == best
		b.disabled = o.hurt > 0.0
		r.add_child(Kit.grow(b))
	fill.call()
	Kit.put(v, [r, opts, Kit.label("Later you will be able to play this yourself%s." % (", in first person" if e.style == "first person" else ""), 18, null, Kit.FADED)])

func _enemy(e: Dictionary) -> void:
	Sound.play("alert")
	Sound.set_mood("danger")
	var p := Foes.plan_of(e)
	var v := _dialog(760)
	_modal.set_meta("foe", true)
	Kit.put(v, [Kit.label(Foes.called(e), 38, Kit.caps), Kit.label(e.text, 21, null, Kit.INK, true)])
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(0, 250)
	pic.draw.connect(func():
		var s := p.stats()
		var k := 11.5
		var mid := (p.first_col() + p.last_col() + 1) * 0.5
		pic.draw_rect(Rect2(0, 212, pic.size.x, 38), Color(0.26, 0.42, 0.46, 0.5))
		ShipArt.profile(pic, p, s, Vector2(pic.size.x * 0.5 - mid * k, 212), k))
	v.add_child(pic)
	var guns: int = p.stats().barrels
	v.add_child(Kit.label("%s, %d guns, about %d %s" % [p.name, guns, int(e.crew), "hands" if e.kind != "clockwork" else "parts that move"], 21, Kit.ital, Kit.SEA))
	var bold := func(t: String, right: String, go: Callable, first := false) -> Button:
		var b := Kit.button("%s     %s" % [t, right], go, first)
		b.custom_minimum_size.y = 46
		v.add_child(b)
		return b
	bold.call("Beat to quarters, and fight her yourself", "", func(): _shut(); main.fight(Campaign.our_ship(), Foes.ship(e), int(e.seed), func(r): _after(e, r)), true)
	var auto: Button = bold.call("Let your officers fight her", "weighing her up", func():
		var sim := BattleSim.new()
		sim.begin(Campaign.our_ship(), Foes.ship(e), int(e.seed))
		sim.fight_out()
		var r := sim.result()
		sim.finish()
		_after(e, r))
	_weigh(e, auto)
	bold.call("Crowd on sail and run", "%d in 100" % Foes.run_chance(e), func():
		var t := Campaign.slip_away(e)
		if t != "": _plain("Clear away", t)
		else:
			_plain("She is faster", "She comes up with you before noon. There is nothing left to do but fight.", func(): main.fight(Campaign.our_ship(), Foes.ship(e), int(e.seed), func(r): _after(e, r))))
	if e.kind != "clockwork":
		var b: Button = bold.call("Pay what they ask" if e.kind == "pirate" else "Pay the tenth", "%d crowns" % int(e.toll), func(): _plain("Let go", Campaign.pay_toll(e)))
		b.disabled = Campaign.gold < int(e.toll)

## The officers' odds are not a formula: the battle is really fought, several times over, a little in every frame.
func _weigh(e: Dictionary, b: Button) -> void:
	var won := 0
	var n := 0
	for k in 12:
		var sim := BattleSim.new()
		sim.begin(Campaign.our_ship(), Foes.ship(e), 7000 + k * 31)
		sim.a.pilot = BattlePilot.new()
		while sim.over == "" and sim.time < 600.0:
			var until := Time.get_ticks_usec() + 9000
			while sim.over == "" and sim.time < 600.0 and Time.get_ticks_usec() < until: sim.step(0.1)
			await get_tree().process_frame
			if not is_instance_valid(b) or not is_inside_tree():
				sim.finish()
				return
		won += int(sim.over == "won")
		n += 1
		sim.finish()
		if n >= 3: b.text = "Let your officers fight her     about %d in 100" % clampi(roundi(100.0 * (won + 0.5) / (n + 1)), 3, 97)

func _plain(title: String, text: String, then := Callable()) -> void:
	var v := _dialog(600)
	Kit.put(v, [Kit.label(title, 36, Kit.caps), Kit.label(text, 22, null, Kit.INK, true), Kit.button("Carry on", func(): _shut(); if then.is_valid(): then.call(), true)])

func _after(e: Dictionary, r: Dictionary) -> void:
	var out := Campaign.after_battle(e, r)
	if out.is_empty(): return
	_mood()
	var v := _dialog(680)
	Kit.put(v, [Kit.label(out.title, 38, Kit.caps, Kit.SEA if r.over == "won" else Kit.INK), Kit.label(out.text, 22, null, Kit.INK, true),
		Kit.label("You have %d hands and a hull at %d of %d." % [Campaign.crew, roundi(Campaign.hull), roundi(Campaign.hull_max)], 20, Kit.bold, Kit.FADED)])
	if out.prize:
		var m := Campaign.prize_money(e)
		v.add_child(Kit.button("Send her home as a prize, for %d crowns" % m, func(): Campaign.gold += m; Campaign.save(); _shut(); _refresh(), true))
		v.add_child(Kit.button("Take her for your own, a %s with a hull at %d%%" % [Foes.plan_of(e).name.to_lower(), maxi(25, roundi(r.foe_hull * 100))], func(): Campaign.take_prize(e, r); _shut(); _refresh()))
	v.add_child(Kit.button("Carry on" if not out.prize else "Leave her", _shut, not out.prize))

func _outcome(e: Dictionary, res: Dictionary) -> void:
	if _modal == null or (not Campaign.running): return
	if _modal.has_meta("over"): return
	var v := _dialog(600)
	Kit.put(v, [Kit.label(e.title, 34, Kit.caps), Kit.label(res.text, 22, null, Kit.INK, true)])
	if res.effects: v.add_child(Kit.label(",  ".join(res.effects), 20, Kit.bold, Kit.SEA if res.well else Kit.WAX, true))
	var b := Kit.button("Carry on", _shut, true)
	v.add_child(b)
	b.grab_focus()

func _ended(text: String, final: bool) -> void:
	var v := _dialog(640)
	_modal.set_meta("over", true)
	Sound.set_mood("lost")
	Sound.play("toll")
	Kit.put(v, [Kit.label("Lost at sea" if final else "Washed ashore", 42, Kit.caps, Kit.WAX), Kit.label(text, 22, null, Kit.INK, true)])
	if final:
		v.add_child(HSeparator.new())
		Kit.put(v, [Kit.label("%s, captain of the %s" % [Campaign.captain, Campaign.ship_name], 24, Kit.ital), Kit.fact("Born in", Homelands.LIST[Campaign.homeland].name),
			Kit.fact("Lost on", Campaign.date_text()), Kit.fact("Days in command", str(int(Campaign.hours / 24.0) - 59)), Kit.fact("Waters charted", Kit.thousands(Campaign.charted) + " km²"), Kit.fact("Places found", str(Campaign.found.size()))])
		v.add_child(Kit.button("Back to the menu", main.show_menu, true))
	else:
		v.add_child(Kit.label("Two months later a fishing boat brings you home, with fourteen hands and a borrowed hull. The charts are gone, but you remember the coast.", 20, null, Kit.INK, true))
		v.add_child(Kit.button("Begin again", func(): _shut(); _select(Campaign.home_site); main.map.fly_to(Campaign.pos, 1100.0), true))

func _pause() -> void:
	Campaign.set_speed(0)
	var v := _dialog(420)
	_modal.set_meta("pause", true)
	Kit.put(v, [Kit.label("At anchor", 38, Kit.caps), Kit.button("Return to the ship", _shut, true)])
	if not Campaign.ironman: v.add_child(Kit.button("Save", func(): Campaign.save(); _shut(); _toast("Saved.", "plain")))
	Kit.put(v, [Kit.button("Settings", func():
			var s := SettingsPanel.new(main.map)
			var d := _dialog(600)
			d.get_parent().add_sibling(s)
			d.get_parent().queue_free()
			s.get_child(0).add_child(Kit.button("Done", _shut, true))),
		Kit.button("Save and leave", func(): Campaign.quit_to_menu(); main.show_menu())])

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or not Campaign.running: return
	if _yard_open: return
	if e.keycode == KEY_ESCAPE:
		if _modal:
			if Campaign.pending.is_empty() and not _modal.has_meta("over"): _shut()
		elif _book: _close_book()
		else: _pause()
		get_viewport().set_input_as_handled()
		return
	if _modal or _yard_open: return
	match e.keycode:
		KEY_SPACE: Campaign.set_speed(0 if Campaign.speed > 0 else 2)
		KEY_1: Campaign.set_speed(1)
		KEY_2: Campaign.set_speed(2)
		KEY_3: Campaign.set_speed(3)
		KEY_M: main.map.fly_to(Vector2(Campaign.pos.x, 0.42), 40000.0, 1.4)
		KEY_F: _to_ship()
		KEY_V: _tabs.winds.button_pressed = not _tabs.winds.button_pressed
