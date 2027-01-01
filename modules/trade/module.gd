class_name TradeModule
extends GameModule
## Markets, work, and what is said in taverns. The sums are in trade.gd.

var glut := {}                       # "site good" -> how far our own trading has moved the price
var jobs: Array = []                 # work we have taken on
var jobs_taken := {}
var heard := {}                      # site -> what people say is there
var caches: Array = []               # {site, gold, done}
var _heard_now := ""
var _s: SeaScreen

func needs() -> Array: return ["stories"]

func begin(_opts: Dictionary) -> void: glut = {}; jobs = []; jobs_taken = {}; heard = {}; caches = []

func save() -> Dictionary: return {"glut": glut, "jobs": jobs, "jobs_taken": jobs_taken.keys(), "heard": heard, "caches": caches}

func restore(d: Dictionary) -> void:
	begin({})
	glut = d.get("glut", {})
	for j in d.get("jobs", []):
		for k in ["from", "to", "tons", "gold", "days"]: j[k] = int(j[k])
		jobs.append(j)
	for k in d.get("jobs_taken", []): jobs_taken[k] = true
	var hd: Dictionary = d.get("heard", {})
	for k in hd: heard[int(k)] = hd[k]
	for c in d.get("caches", []): caches.append({"site": int(c.site), "gold": int(c.gold), "done": c.done})

func day(_in_port: bool) -> void:
	for g in glut.keys():
		glut[g] *= 0.975
		if absf(glut[g]) < 0.01: glut.erase(g)
	for j in jobs.duplicate():
		if Campaign.hours > j.due:
			jobs.erase(j)
			Campaign.note("Too late: %s" % Trade.describe(j), "warn")

func lost() -> void: jobs = []

func tons() -> int:
	var t := 0
	for j in jobs:
		if j.k == "goods": t += j.tons
	return t

func arrive(port: int) -> void:
	if port >= 0: _settle_jobs(port)
	for c in caches:
		if not c.done and Campaign.pending.is_empty() and Geo.km(Campaign.pos, Campaign.harbour(c.site)) < 25.0:
			_search(c)
			return

func _search(c: Dictionary) -> void:
	c.done = true
	Mods.of("stories").tell("cache", "start", {"chest": c.gold, "part": c.gold / 4, "half": c.gold / 2})

func reopen(p: Dictionary) -> bool:            # saved before 0.4
	if p.get("id", "") != "cache": return false
	_search(caches[int(p.cache)])
	return true

func rumour(i: int) -> String: return heard.get(i, "")

func pins() -> Array:
	var out := []
	for c in caches:
		if not c.done: out.append({"site": c.site, "look": "cross"})
	for j in jobs: out.append({"site": _where(j), "look": "ring"})
	return out

func _where(j: Dictionary) -> int: return j.from if j.k == "find" and Campaign.found.has(j.to) else j.to

# ---- dealing -------------------------------------------------------------------------------------------------------

func trade(i: int, g: String, tons: int) -> void:       # above 0 buys, below 0 sells
	var p := Trade.profile(i)
	for k in absi(tons):
		var key := "%d %s" % [i, g]
		if tons > 0:
			var c := Trade.buy_price(i, g, p)
			if Campaign.gold < c or Campaign.cargo_tons() >= Campaign.plan.stats().cargo: break
			Campaign.gold -= c
			Campaign.cargo[g] = Campaign.cargo.get(g, 0) + 1
			glut[key] = glut.get(key, 0.0) + 0.009
		else:
			if Campaign.cargo.get(g, 0) < 1: break
			Campaign.gold += Trade.sell_price(i, g, p)
			Campaign.cargo[g] -= 1
			if Campaign.cargo[g] == 0: Campaign.cargo.erase(g)
			glut[key] = glut.get(key, 0.0) - 0.009
	Campaign.changed.emit()

func take_job(j: Dictionary) -> String:
	if jobs.size() >= 5: return "You have promised enough people already."
	if j.k == "goods" and Campaign.cargo_tons() + j.tons > Campaign.plan.stats().cargo: return "There is no room in the hold."
	j.due = Campaign.hours + j.days * 24.0
	jobs.append(j)
	jobs_taken[j.id] = true
	Campaign.save()
	Campaign.changed.emit()
	return ""

func _settle_jobs(p: int) -> void:
	for j in jobs.duplicate():
		var pay := 0
		var say := ""
		if j.k == "find" and p == j.from and Campaign.found.has(j.to):
			pay = j.gold
			say = "You tell them about %s: %s. They pay you %d crowns." % [Campaign.sites[j.to][0], Campaign.KINDS[Campaign.kinds[j.to]][0].to_lower(), pay]
		elif j.k == "goods" and p == j.to and Campaign.friendly(p):
			pay = j.gold
			say = "The %s is landed at %s. They pay you %d crowns." % [j.good.to_lower(), Campaign.sites[p][0], pay]
		elif j.k == "letter" and p == j.to:
			pay = j.gold if Campaign.friendly(p) else j.gold / 2
			say = "The letter is delivered at %s. You are paid %d crowns." % [Campaign.sites[p][0], pay] if Campaign.friendly(p) else "There is nobody at %s to read the letter. You keep the %d crowns paid in advance." % [Campaign.sites[p][0], pay]
		if say != "":
			Campaign.gold += pay
			jobs.erase(j)
			Campaign.note(say, "find")
			Sound.play("stamp")

## Five crowns of drinks. Returns what you hear.
func hear_news(i: int) -> String:
	if Campaign.gold < 5: return "Nobody talks to a captain who cannot pay for the drinks."
	Campaign.gold -= 5
	var roll := Campaign._rng.randf()
	var near := []
	for s in Campaign.sites.size():
		if not Campaign.found.has(s) and Campaign.has_harbour(s) and not heard.has(s):
			var km := Geo.km(Campaign.site_pos(i), Campaign.site_pos(s))
			if km < 3000.0: near.append([km, s])
	near.sort()
	var say := "Old stories tonight, and nothing you can use."
	if roll < 0.34 and near.size() > 3 and caches.filter(func(c): return not c.done).size() < 3:
		var s: int = near[Campaign._rng.randi_range(mini(2, near.size() - 1), mini(30, near.size() - 1))][1]
		caches.append({"site": s, "gold": Campaign._rng.randi_range(12, 40) * 10, "done": false})
		say = "An old man draws a cove on the table in spilled beer. Near %s, he says, an imperial pay ship went aground. It is marked on your chart." % Campaign.sites[s][0]
	elif roll < 0.78 and near.size() > 0:
		var s: int = near[Campaign._rng.randi() % mini(14, near.size())][1]
		heard[s] = Campaign.kinds[s] if Campaign._rng.randf() < 0.8 else ["town", "ruin", "brood", "clockwork"].pick_random()
		say = "A sailor swears there is a %s at %s. He has not seen it himself." % [Campaign.KINDS[heard[s]][0].to_lower(), Campaign.sites[s][0]] if heard[s] != "empty" else "A sailor swears there is nothing left at %s, not one stone." % Campaign.sites[s][0]
	else:
		var ports := Campaign.found.keys().filter(func(x): return x != i and Campaign.friendly(x))
		if ports.size() > 0:
			var s: int = ports[Campaign._rng.randi() % ports.size()]
			var pr := Trade.profile(s)
			say = "A merchant complains that %s pays any price for %s, and nearly gives away %s." % [Campaign.sites[s][0], pr.wants[0].to_lower(), pr.makes[0].to_lower()]
	Campaign.note(say, "plain")
	Campaign.save()
	Campaign.changed.emit()
	return say

# ---- on the screen -------------------------------------------------------------------------------------------------

func enter(s: SeaScreen) -> void: _s = s

func books(_screen: SeaScreen) -> Array: return [[30, "Orders", _orders_book]]

func harbour(s: SeaScreen, _site: int) -> Array:
	return [Kit.button("Market", func(): s.toggle_book("Market", _market_book, 820), true), Kit.button("Work", func(): _heard_now = ""; s.toggle_book("Work and news", _work_book), true)]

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
	for good in Goods.ALL:
		var have: int = Campaign.cargo.get(good, 0)
		var n := Kit.label(good, 20, Kit.bold, Kit.SEA if good in p.makes else Kit.WAX if good in p.wants else Kit.INK)
		n.custom_minimum_size.x = 170
		var sells: bool = good in p.sells
		var bb := Kit.row(4)
		var sb := Kit.row(4)
		for q in [1, 10]:
			var b := Kit.button("Buy %d" % q, func(): trade(i, good, q); _s.reopen_book())
			b.disabled = not sells or Campaign.gold < Trade.buy_price(i, good, p) or Campaign.cargo_tons() >= s.cargo
			b.visible = sells
			bb.add_child(b)
			var c := Kit.button("Sell %d" % q if q == 1 else "Sell all", func(): trade(i, good, -q if q == 1 else -have); _s.reopen_book())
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
			var no := take_job(j)
			if no != "": _s.toast(no, "warn")
			else: Sound.play("stamp")
			_s.reopen_book(), true)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Kit.put(r, [Kit.grow(c), b])
		v.add_child(r)
	if list.is_empty(): v.add_child(Kit.label("Nobody has work for you. Ask again in a week or two.", 20, null, Kit.FADED))
	v.add_child(HSeparator.new())
	v.add_child(Kit.label("The tavern", 26, Kit.caps))
	if _heard_now != "": v.add_child(Kit.label(_heard_now, 20, Kit.ital, Kit.INK, true))
	var d := Kit.button("Buy drinks and listen, 5 crowns", func(): _heard_now = hear_news(i); _s.reopen_book())
	d.disabled = Campaign.gold < 5
	v.add_child(d)

func _orders_book(v: VBoxContainer) -> void:
	v.add_child(Kit.label("Promises you have made", 24, Kit.caps))
	for j in jobs:
		var at := _where(j)
		var r := Kit.row(12)
		var c := Kit.col(0)
		Kit.put(c, [Kit.label(Trade.describe(j) if at == j.to else "Go back to %s and tell them about %s." % [Campaign.sites[j.from][0], Campaign.sites[j.to][0]], 20, Kit.bold, Kit.INK, true), Kit.label("%d crowns, %d days left" % [j.gold, maxi(0, int((j.due - Campaign.hours) / 24.0))], 18, null, Kit.FADED)])
		Kit.put(r, [Kit.grow(c), Kit.button("Show", func(): _s.close_book(); _s.select(at); _s.main.map.fly_to(Campaign.site_pos(at), 1400.0))])
		v.add_child(r)
	if jobs.is_empty(): v.add_child(Kit.label("None. Friendly harbours have work to offer.", 20, null, Kit.FADED))
	var open := caches.filter(func(x): return not x.done)
	if open.size() > 0:
		v.add_child(HSeparator.new())
		v.add_child(Kit.label("Places people have told you about", 24, Kit.caps))
		for c in open:
			var r := Kit.row(12)
			Kit.put(r, [Kit.grow(Kit.label("A pay ship aground near %s" % Campaign.sites[c.site][0], 20, Kit.bold, Kit.INK, true)), Kit.button("Show", func(): _s.close_book(); _s.select(c.site); _s.main.map.fly_to(Campaign.harbour(c.site), 1400.0))])
			v.add_child(r)
