extends RefCounted
## Run by test/check.tscn.
func run(t: Node) -> bool:
	var C := Campaign
	var M: GameModule = Mods.of("trade")
	C.begin({"homeland": 1, "captain": "T", "ship": "S", "seed": 31, "difficulty": 1, "ironman": false})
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
	M.trade(best_run[2], best_run[1], 48)
	var carried: int = C.cargo.get(best_run[1], 0)
	M.trade(best_run[3], best_run[1], -carried)
	print("best run ", best_run[1], " ", C.sites[best_run[2]][0], " to ", C.sites[best_run[3]][0], " ", int(best_run[4]), " km, ", carried, " t, profit ", C.gold - g0)
	t.ok(C.gold > g0, "trade can pay")
	C.gold = 500
	M.trade(best_run[2], best_run[1], 20); M.trade(best_run[2], best_run[1], -20)
	t.ok(C.gold < 500, "no profit from standing still")
	# work
	C.found = {C.home_site: 0.0}
	M.jobs = []
	var jl := Trade.jobs(C.home_site)
	t.ok(jl.size() == 3, "three pieces of work")
	for j in jl: print("  ", Trade.describe(j), " ", j.gold, " crowns, ", j.days, " days")
	var fj: Dictionary = {"id": "x", "k": "find", "from": C.home_site, "to": C.site_index("Lisbon"), "good": "Iron", "tons": 5, "gold": 100, "days": 90}
	M.take_job(fj)
	C.found[C.site_index("Lisbon")] = 0.0
	var gb := C.gold
	M._settle_jobs(C.home_site)
	t.ok(C.gold == gb + 100 and M.jobs.is_empty(), "news is paid for")
	for i in 40: M.hear_news(C.home_site)
	print("heard ", M.heard.size(), " caches ", M.caches.size())
	C.save()
	var d: Dictionary = C.saves()[0]
	var nc: int = M.caches.size()
	C.load_save(d)
	t.ok(M.caches.size() == nc and M.heard.size() > 0, "rumours survive saving")
	C.delete_save(C.id)
	return true
