class_name Trade
## Goods and prices, the work ports offer, and what people say in taverns. All of it follows from the world's number,
## so the same world has the same markets.

const GOODS := {"Grain": 7, "Salt fish": 9, "Timber": 6, "Iron": 15, "Cloth": 19, "Wine": 17, "Medicine": 34, "Books": 29, "Powder": 24, "Spices": 42}
const FORTNIGHT := 336.0

static func _rng(parts: Array) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(JSON.stringify([Campaign.seed_] + parts))
	return r

static func _can_make(g: String, la: float) -> bool:
	var a := absf(la)
	match g:
		"Spices": return a < 24.0
		"Wine": return a > 28.0 and a < 49.0
		"Salt fish": return a > 40.0
		"Timber": return a > 44.0 or a < 14.0
		"Grain": return a > 18.0 and a < 58.0
	return true

## What a port makes cheaply, what it wants badly, and what it has for sale.
static var _known := {}

static func profile(i: int) -> Dictionary:
	var key := "%d %d" % [Campaign.seed_, i]
	if not _known.has(key): _known[key] = _profile(i)
	return _known[key]

## Prices change gradually across the map, so neighbours want much the same and a long voyage is worth more.
static func _profile(i: int) -> Dictionary:
	var r := _rng(["goods", i])
	var p := Campaign.site_pos(i)
	var la := Geo.lat(p.y)
	var f := {}
	for g in GOODS:
		var a := _rng(["good", g])
		var n := 0.0
		for k in 3: n += sin(p.x * TAU * a.randi_range(6, 15) + a.randf() * TAU) * cos(p.y * TAU * a.randf_range(7.0, 16.0) + a.randf() * TAU)
		f[g] = (1.0 + 0.36 * tanh(n * 1.1)) * r.randf_range(0.94, 1.06) * (1.0 if _can_make(g, la) else 1.22)
	var names := GOODS.keys()
	names.sort_custom(func(x, y): return f[x] < f[y])
	var makes := names.slice(0, 2)
	var wants := [names[-1], names[-2]]
	return {"makes": makes, "wants": wants, "sells": names.slice(0, 5), "f": f}

static func price(i: int, g: String, p := {}) -> float:
	if p.is_empty(): p = profile(i)
	var drift := 1.0 + 0.09 * sin(Campaign.hours / 24.0 / 37.0 + hash(g + str(i)) % 100)
	return GOODS[g] * p.f[g] * drift * clampf(1.0 + Campaign.glut.get("%d %s" % [i, g], 0.0), 0.35, 2.2)

static func buy_price(i: int, g: String, p := {}) -> int: return maxi(1, ceili(price(i, g, p) * 1.07))
static func sell_price(i: int, g: String, p := {}) -> int: return maxi(1, floori(price(i, g, p) * 0.93))

## Up to three pieces of work, new ones every fortnight.
static func jobs(i: int) -> Array:
	var when := int(Campaign.hours / FORTNIGHT)
	var r := _rng(["jobs", i, when])
	var here := Campaign.site_pos(i)
	var out := []
	for n in 3:
		var id := "%d-%d-%d" % [i, when, n]
		var kind: String = ["find", "goods", "letter", "find", "goods"][r.randi() % 5]
		var pool := []
		for s in Campaign.sites.size():
			if s == i or not Campaign.has_harbour(s): continue
			if kind == "find" and (Campaign.found.has(s) or Campaign.sites[s][3] > 6): continue
			if kind == "goods" and not (Campaign.found.has(s) and Campaign.friendly(s)): continue
			if kind == "letter" and Campaign.found.has(s) and not Campaign.friendly(s): continue
			if kind == "letter" and Campaign.sites[s][3] > 5: continue
			var km := Geo.km(here, Campaign.site_pos(s))
			if km > 250.0 and km < 2600.0: pool.append([km, s])
		var roll := r.randf()
		var tons := r.randi_range(4, 24)
		var good: String = GOODS.keys()[r.randi() % GOODS.size()]
		if pool.is_empty():              # nothing of that kind near here: somebody always wants to know about somewhere
			kind = "find"
			for s in Campaign.sites.size():
				if s != i and Campaign.has_harbour(s) and not Campaign.found.has(s):
					var km := Geo.km(here, Campaign.site_pos(s))
					if km > 200.0 and km < 3500.0: pool.append([km, s])
		if pool.is_empty(): continue
		pool.sort()
		var pick: Array = pool[int(pow(roll, 1.7) * pool.size())]
		if Campaign.jobs_taken.has(id): continue
		var j := {"id": id, "k": kind, "from": i, "to": pick[1], "good": good, "tons": tons, "due": 0.0}
		j.gold = roundi({"find": 45.0 + pick[0] / 11.0, "goods": 18.0 + tons * pick[0] / 210.0, "letter": 16.0 + pick[0] / 19.0}[kind] / 5.0) * 5
		j.days = roundi({"find": 90.0 + pick[0] / 25.0, "goods": 25.0 + pick[0] / 55.0, "letter": 20.0 + pick[0] / 60.0}[kind] / 5.0) * 5
		out.append(j)
	return out

static func describe(j: Dictionary) -> String:
	var to: String = Campaign.sites[j.to][0]
	match j.k:
		"find": return "Find out what became of %s, and come back to tell." % to
		"goods": return "Carry %d tonnes of %s to %s." % [j.tons, j.good.to_lower(), to]
	return "Carry a letter to %s, if there is anyone there to read it." % to
