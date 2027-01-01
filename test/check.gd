extends Node
## godot --headless res://test/check.tscn : plays without pictures and reports anything wrong.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c: bad += 1; print("FAIL ", what)
func _ready() -> void:
	var main: Control = load("res://main.tscn").instantiate()
	add_child(main)
	for i in 5: await get_tree().process_frame
	while not Campaign.lanes.ready: await get_tree().process_frame
	var C := Campaign
	C.set_process(false)
	var worst := 0.0
	for h in Homelands.LIST.size():
		C.begin({"homeland": h, "captain": "T", "ship": "S", "seed": 1000 + h, "difficulty": 1, "ironman": false})
		ok(C.home_site >= 0 and C.has_harbour(C.home_site), "home " + Homelands.LIST[h].name)
		ok(C.in_port() == C.home_site, "starts in port " + Homelands.LIST[h].name)
		var n := {}
		for i in C.sites.size(): n[C.kinds[i]] = n.get(C.kinds[i], 0) + 1
		var near := 0
		for i in C.sites.size():
			if C.kinds[i] in ["brood", "clockwork"] and Geo.km(C.site_pos(i), C.site_pos(C.home_site)) < 700: near += 1
		ok(near == 0, "danger near home")
		print(Homelands.LIST[h].name, " ", n)
		var none := 0
		var tot := 0
		for i in range(h, C.sites.size(), 12):
			if not C.has_harbour(i) or i == C.home_site: continue
			tot += 1
			var t := Time.get_ticks_usec()
			var r := C.lanes.route(C.pos, C.harbour(i))
			worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
			if r.size() < 2: none += 1; print("  no route to ", C.sites[i][0])
		ok(none == 0, "routes from " + Homelands.LIST[h].name)
		C.delete_save(C.id)
	print("slowest route ms ", worst)
	# same seed, same world
	C.begin({"homeland": 1, "captain": "T", "ship": "S", "seed": 7, "difficulty": 1, "ironman": false}); var a := C.kinds.duplicate(); C.delete_save(C.id)
	C.make_world(); ok(a == C.kinds, "seed repeats")
	# Nagasaki to San Francisco must go east, over the date line, and not take a year
	C.begin({"homeland": 11, "captain": "T", "ship": "S", "seed": 8, "difficulty": 0, "ironman": false})
	C.food = 1e7
	C.set_process(true)
	C.sail_to(C.harbour(C.site_index("Los Angeles")), C.site_index("Los Angeles"))
	while C.path.is_empty(): await get_tree().process_frame
	C.set_process(false)
	var t0 := C.hours
	var last_x := C.pos.x
	var guard := 0
	while not C.path.is_empty() and guard < 20000:
		guard += 1
		C._sail(4.0)
		if not C.pending.is_empty(): C.pending = {}
		last_x = C.pos.x
	print("Pacific crossing days ", (C.hours - t0) / 24.0, " food ok ", C.food > 0, " ended in port ", C.sites[maxi(0, C.in_port())][0], " charted ", int(C.charted), " worth ", C.chart_value())
	ok(C.in_port() == C.site_index("Los Angeles"), "crossed the Pacific")
	ok((C.hours - t0) / 24.0 < 130, "crossing time")
	# save and load give the same campaign back
	C.save()
	var was := [C.pos, C.gold, C.crew, C.found.size(), C.kinds, int(C.hours), C.survey_hash() if C.has_method("survey_hash") else 0]
	var d: Dictionary = C.saves()[0]
	C.load_save(d)
	ok(was[0].distance_to(C.pos) < 1e-6 and was[1] == C.gold and was[3] == C.found.size() and was[4] == C.kinds and was[5] == int(C.hours), "save and load")
	ok(main.map.surveyed(C.pos), "charts kept")
	C.delete_save(C.id)
	# a year of weeks in harbour, settling every event
	C.begin({"homeland": 2, "captain": "T", "ship": "S", "seed": 9, "difficulty": 2, "ironman": false})
	C.gold = 5000
	var ev := 0
	for w in 52:
		for k in 7:
			C._pass(24.0, true)
			if not C.pending.is_empty():
				ev += 1
				var e := Happenings.find(C.pending.id)
				C.resolve(e, ev % e.options.size(), ev % 3)
		while C.food < C.crew * 10 and C.gold > 20: C.buy_stores(C.home_site)
	print("a year in harbour: events ", ev, " crew ", C.crew, " gold ", C.gold, " ", C.date_text())
	C.delete_save(C.id)
	# Ironman: dead is dead
	C.begin({"homeland": 3, "captain": "T", "ship": "S", "seed": 10, "difficulty": 1, "ironman": true})
	var the_id := C.id
	C.food = 0.0
	for k in 60:
		if C.running: C.pending = {}; C._pass(24.0, false)
	ok(not C.running and not FileAccess.file_exists("user://saves/%s.json" % the_id), "ironman ends and removes the save")
	# zooming hard at one spot must leave that spot where it is
	var m: ChartMap = main.map
	m.look_at_world(Geo.from_lonlat(76.0, 10.0), 5600.0)
	m.size = Vector2(1600, 900)
	var at := Vector2(475, 360)
	var spot := m.to_world(at)
	for dir: float in [30.0, 30.0, -12.0]:
		m.zoom_by(pow(1.28, dir), at)
		for i in 90: m._process(1.0 / 60.0)
		ok(m.to_world(at).distance_to(spot) < 2e-5, "zoom keeps its place")
	print("PASSED" if bad == 0 else "%d PROBLEMS" % bad)
	get_tree().quit(bad)
