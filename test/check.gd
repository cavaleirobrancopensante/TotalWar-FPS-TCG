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
	# ships
	for p: ShipPlan in ShipPlan.presets(): ok(p.problems()[0].is_empty(), "ready-made ship is sound: " + p.name)
	var q: ShipPlan = ShipPlan.presets()[1]
	var was_best: float = q.stats().best
	ok(JSON.stringify(ShipPlan.from_dict(JSON.parse_string(JSON.stringify(q.to_dict()))).to_dict()) == JSON.stringify(q.to_dict()), "a plan survives saving")
	for x in range(18, 24): q.grow_to(x, 0)
	ok(q.stats().best < was_best and q.stats().stand > 32.0, "wider is slower and steadier")
	var tall: ShipPlan = ShipPlan.presets()[0]
	for i in tall.items:
		if i.t == "ballast": i.t = "pump"
	tall.touch()
	ok(tall.stats().stand < ShipPlan.presets()[0].stats().stand - 3.0, "ballast steadies her")
	var ring: ShipPlan = ShipPlan.presets()[0]
	ok(ring.speed(16, 50) > ShipPlan.presets()[1].speed(16, 50) * 1.5, "gaffs sail closer to the wind")
	# a save from version 0.1 has no plan
	C.begin({"homeland": 0, "captain": "T", "ship": "S", "seed": 11, "difficulty": 1, "ironman": false})
	d = C.saves()[0]
	for k in ["plan", "cargo", "glut", "jobs", "jobs_taken", "heard", "caches", "yard", "week_left"]: d.erase(k)
	d.hull_max = 100.0; d.hull = 50.0
	C.load_save(d)
	ok(C.plan.name == "Brig" and absf(C.hull / C.hull_max - 0.5) < 0.01, "old saves get a brig")
	# the yard
	C.gold = 2000
	var r: Dictionary = ShipPlan.presets()[2].refit_cost(C.plan)
	C.refit(ShipPlan.presets()[2], r.gold, r.days)
	var t1 := C.hours
	for i in 4000:
		if C.week_left <= 0.0: break
		C.pending = {}
		C._process(1.0 / 60.0)
	ok(C.plan.name == "Merchantman" and absf((C.hours - t1) / 24.0 - r.days) < 0.1, "the yard takes its days")
	print("merchantman refit ", r)
	# trade: run a cargo between the two best-matched friendly harbours within reach, and count the profit
	for i in C.sites.size(): C.found[i] = 0.0
	var best_run := [0, "", 0, 0, 0.0]
	for i in C.sites.size():
		if not C.friendly(i) or not C.has_harbour(i) or Geo.km(C.site_pos(i), C.pos) > 2500: continue
		var pi := Trade.profile(i)
		for j in C.sites.size():
			if i == j or not C.friendly(j) or not C.has_harbour(j) or Geo.km(C.site_pos(i), C.site_pos(j)) > 1500: continue
			var pj := Trade.profile(j)
			for g in pi.makes:
				var gain := Trade.sell_price(j, g, pj) - Trade.buy_price(i, g, pi)
				if gain > best_run[0]: best_run = [gain, g, i, j, Geo.km(C.site_pos(i), C.site_pos(j))]
	C.gold = 300
	C.cargo = {}
	var g0 := C.gold
	C.trade(best_run[2], best_run[1], 48)
	var carried: int = C.cargo.get(best_run[1], 0)
	C.trade(best_run[3], best_run[1], -carried)
	print("best run ", best_run[1], " ", C.sites[best_run[2]][0], " to ", C.sites[best_run[3]][0], " ", int(best_run[4]), " km, ", carried, " t, profit ", C.gold - g0)
	ok(C.gold > g0, "trade can pay")
	C.gold = 500
	C.trade(best_run[2], best_run[1], 20); C.trade(best_run[2], best_run[1], -20)
	ok(C.gold < 500, "no profit from standing still")
	# work
	C.found = {C.home_site: 0.0}
	C.jobs = []
	var jl := Trade.jobs(C.home_site)
	ok(jl.size() == 3, "three pieces of work")
	for j in jl: print("  ", Trade.describe(j), " ", j.gold, " crowns, ", j.days, " days")
	var fj: Dictionary = {"id": "x", "k": "find", "from": C.home_site, "to": C.site_index("Lisbon"), "good": "Iron", "tons": 5, "gold": 100, "days": 90}
	C.take_job(fj)
	C.found[C.site_index("Lisbon")] = 0.0
	var gb := C.gold
	C._settle_jobs(C.home_site)
	ok(C.gold == gb + 100 and C.jobs.is_empty(), "news is paid for")
	for i in 40: C.hear_news(C.home_site)
	print("heard ", C.heard.size(), " caches ", C.caches.size())
	C.save()
	d = C.saves()[0]
	var nc := C.caches.size()
	C.load_save(d)
	ok(C.caches.size() == nc and C.heard.size() > 0, "rumours survive saving")
	C.delete_save(C.id)
	# battles in the campaign
	C.begin({"homeland": 1, "captain": "T", "ship": "S", "seed": 21, "difficulty": 1, "ironman": false})
	var rr := RandomNumberGenerator.new()
	var kinds_met := {}
	for k in 300:
		C.hours = (59 + k) * 24.0
		var fe := Foes.meet(rr)
		kinds_met[fe.kind + str(fe.ship)] = kinds_met.get(fe.kind + str(fe.ship), 0) + 1
		ok(fe.crew > 0 and fe.gold > 0 and Foes.plan_of(fe).problems().size() == 2, "a sound enemy")
	print("met ", kinds_met)
	var e1 := {"kind": "pirate", "ship": 1, "skill": 3, "crew": 20, "name": "The Magpie", "hull": 0.9, "gold": 90, "good": "Wine", "tons": 9, "toll": 40, "seed": 5, "text": ""}
	C.meet(e1)
	d = C.saves()[0]
	var got := [{}]
	C.enemy_met.connect(func(x): got[0] = x)
	C.load_save(d)
	ok(got[0].get("name", "") == "The Magpie", "an enemy waits for you after loading")
	var g1 := C.gold
	var o1: Dictionary = C.after_battle(got[0], {"over": "won", "struck": true, "sunk": false, "me_sunk": false, "crew": 15, "hull": 0.5, "foe_crew": 6, "foe_hull": 0.4})
	ok(o1.prize and C.gold == g1 + 90 and C.cargo.get("Wine", 0) == 9 and C.crew == 15 and C.pending.is_empty(), "plunder")
	C.take_prize({"ship": 3, "name": "X", "kind": "heir", "hull": 1.0}, {"foe_hull": 0.5})
	ok(C.plan.name == "Frigate" and C.cargo_tons() <= C.plan.stats().cargo, "a prize becomes your ship")
	C.crew = 20
	o1 = C.after_battle(e1, {"over": "lost", "struck": false, "sunk": false, "me_sunk": false, "crew": 9, "hull": 0.3, "foe_crew": 6, "foe_hull": 0.4})
	ok(C.running and C.crew == 9 and C.cargo.is_empty(), "striking is not the end")
	o1 = C.after_battle(e1, {"over": "lost", "struck": false, "sunk": false, "me_sunk": true, "crew": 9, "hull": 0.0, "foe_crew": 6, "foe_hull": 0.4})
	ok(o1.is_empty() and C.running and C.in_port() == C.home_site, "sunk: washed ashore")
	for c in Cards.ALL:          # every card can be played
		var s1 := BattleShip.new(); s1.setup(ShipPlan.presets()[3], 50, 0.5, [])
		var s2 := BattleShip.new(); s2.setup(ShipPlan.presets()[3], 50, 0.5, [])
		var sm := BattleSim.new(); sm.begin(s1, s2, 3)
		s1.pos = s2.pos + Vector2(20, 0); s1.command = 6.0
		s1.hand = [[c, "x", -1]]
		ok(s1.play(0), "card " + c)
		for k in 50: sm.step(0.1)
		sm.finish()
	C.delete_save(C.id)
	C.running = false
	# the sea trial: every ready-made ship can get round the buoys with a simple helmsman
	for p: ShipPlan in ShipPlan.presets():
		var tr := SeaTrial.new()
		tr.plan = p
		tr.size = Vector2(1600, 900)
		add_child(tr)
		tr.set_process(false)
		var n := 0
		while tr._next < 4 and n < 40000:
			n += 1
			var want: float = (tr._buoys[tr._next] - tr.pos).angle()
			var wd := tr.wind.angle() + PI
			if absf(angle_difference(want, wd)) < deg_to_rad(72 if p.name != "Cutter" else 50): want = wd + deg_to_rad(74 if p.name != "Cutter" else 52) * (1.0 if int(n / 4200) % 2 == 0 else -1.0)
			tr.rudder = clampf(angle_difference(tr.heading, want) * 2.5, -1.0, 1.0)
			tr.step(1.0 / 15.0)
			tr._race(1.0 / 15.0)
		print("trial ", p.name, " ", SeaTrial._mmss(tr._clock), " buoys ", tr._next)
		ok(tr._next == 4, "round the buoys: " + p.name)
		tr.queue_free()
	print("PASSED" if bad == 0 else "%d PROBLEMS" % bad)
	get_tree().quit(bad)
