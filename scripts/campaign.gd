extends Node
## The state of one campaign, and everything that moves it forward. Screens read from here and never keep their own copy.

signal changed                       # numbers worth redrawing
signal logged(text: String, kind: String)
signal event_raised(event: Dictionary)
signal found_site(index: int)
signal arrived
signal enemy_met(foe: Dictionary)
signal ended(text: String, final: bool)

const TITLE := "The Lost Charts"     # working title, used everywhere the game shows its name
const START_YEAR := 2867
const SPEEDS := [0.0, 2.0, 8.0, 30.0]           # hours of sailing in one second of play
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const MDAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const KINDS := {
	"home": ["Your own people", "A harbour of your nation. They know you here."],
	"town": ["Free town", "It answers to nobody. The market is open, and so are the gates, for now."],
	"heir": ["Heir of the empire", "The old eagle still flies here, over a government that says it is the only lawful one."],
	"ruin": ["Ruin", "Walls, weeds and silence. Whoever lived here left in a hurry, or did not leave."],
	"brood": ["Brood swamp", "The ground is wet where it should not be, and nothing with feathers lands here."],
	"clockwork": ["Clockwork foundry", "Chimneys without smoke, and a beat you feel in your teeth before you hear it."],
	"empty": ["Nothing", "The old charts are wrong. There is no town here, and no sign there ever was."],
}

var sites: Array = []                # [name, x, y, rank, capital, harbour x, harbour y]
var labels: Array = []
var lanes := SeaLanes.new()
var map: ChartMap
var running := false
var id := ""
var seed_ := 0
var homeland := 0
var home_site := 0
var captain := ""
var ship_name := ""
var difficulty := 1                  # 0 easy, 1 normal, 2 hard
var ironman := false
var hours := 0.0
var pos := Vector2.ZERO
var path := PackedVector2Array()
var target := -1                     # the site we are sailing to, if any
var heading := 0.0
var knots := 0.0
var crew := 0
var food := 0.0                      # rations: one man, one day
var gold := 0
var hull := 100.0
var hull_max := 100.0
var officers: Array = []             # {name, skill, hurt (hours until well)}
var known := {}                      # discoveries
var found := {}                      # site index -> hour found
var searched := {}
var kinds := PackedStringArray()
var charted := 0.0                   # square kilometres
var unsold := 0.0                    # charts not yet delivered home
var journal: Array = []
var plan: ShipPlan = ShipPlan.presets()[1]
var cargo := {}                      # good -> tonnes
var glut := {}                       # "site good" -> how far our own trading has moved the price
var jobs: Array = []                 # work we have taken on
var jobs_taken := {}
var heard := {}                      # site -> what people say is there
var caches: Array = []               # {site, gold, done}
var _yard := ""
var speed := 0
var week_left := 0.0
var pending := {}
var _rng := RandomNumberGenerator.new()
var _since_survey := 999.0
var _next_day := 0.0
var _warned := 0
var _load_task := -1
var _route_task := -1
var _route: PackedVector2Array
var _route_to: Vector2

func _ready() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/places.json"))
	sites = d.sites
	labels = d.labels
	_load_task = WorkerThreadPool.add_task(lanes.load_data)
	DirAccess.make_dir_recursive_absolute("user://saves")

func _exit_tree() -> void:
	for t in [_load_task, _route_task]:
		if t >= 0: WorkerThreadPool.wait_for_task_completion(t)

func site_index(name_: String) -> int:
	for i in sites.size():
		if sites[i][0] == name_: return i
	return -1

func site_pos(i: int) -> Vector2: return Vector2(sites[i][1], sites[i][2])
func harbour(i: int) -> Vector2: return Vector2(sites[i][5], sites[i][6])
func has_harbour(i: int) -> bool: return sites[i][5] >= 0.0

# ---- a new world ---------------------------------------------------------------------------------------------------

func begin(opts: Dictionary) -> void:
	seed_ = opts.seed
	homeland = opts.homeland
	captain = opts.captain
	ship_name = opts.ship
	difficulty = opts.difficulty
	ironman = opts.ironman
	id = "%d-%d" % [int(Time.get_unix_time_from_system()), seed_ % 10000]
	var h: Dictionary = Homelands.LIST[homeland]
	home_site = site_index(h.port)
	_rng.seed = seed_
	hours = 59 * 24 + 8.0                       # eight in the morning, the first of March
	_next_day = hours + 24.0
	pos = harbour(home_site)
	path = PackedVector2Array(); target = -1; heading = 0.0; knots = 0.0
	plan = ShipPlan.presets()[1]
	cargo = {}; glut = {}; jobs = []; jobs_taken = {}; heard = {}; caches = []; _yard = ""
	crew = h.crew; gold = h.gold; hull_max = plan.stats().strength; hull = hull_max * minf(1.0, h.hull / 100.0)
	food = minf(h.food * h.crew, plan.stats().food)
	known = {}; found = {}; searched = {}; journal = []; charted = 0.0; unsold = 0.0; week_left = 0.0; pending = {}; _warned = 0
	officers = []
	var names := Homelands.MATES.duplicate()
	for i in 3:
		officers.append({"name": names.pop_at(_rng.randi() % names.size()), "skill": _rng.randi_range(1, 5), "hurt": 0.0})
	make_world()
	map.clear_survey()
	map.survey(site_pos(home_site), 260.0)
	_look_around(260.0, true)
	charted = 0.0
	unsold = 0.0
	running = true
	speed = 0
	note("%s, %s. The %s is ready for sea." % [h.port, date_text(), ship_name], "plain")
	save()
	changed.emit()

## Who lives where. The coasts never change; this does, with every seed.
func make_world() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash("world %d" % seed_)
	kinds = PackedStringArray()
	kinds.resize(sites.size())
	var home := site_pos(home_site)
	var hearts := {"brood": [], "clockwork": [], "heir": []}
	for want in [["brood", 17, 1300.0, 48.0], ["clockwork", 11, 1000.0, 65.0], ["heir", 8, 600.0, 70.0]]:
		for guard in 4000:
			if hearts[want[0]].size() >= want[1]: break
			var s := r.randi() % sites.size()
			var p := site_pos(s)
			if Geo.km(p, home) < want[2] or absf(Geo.lat(p.y)) > want[3]: continue
			var ok := true
			for k in hearts:
				for o in hearts[k]:
					if Geo.km(site_pos(o[0]), p) < (1400.0 if k == want[0] else 500.0): ok = false
			if ok: hearts[want[0]].append([s, r.randf_range(0.7, 1.35)])
	var reach := {"brood": 950.0, "clockwork": 650.0, "heir": 620.0}
	for i in sites.size():
		var p := site_pos(i)
		var d := Geo.km(p, home)
		var roll := r.randf()
		var k := "town" if roll < 0.42 else "ruin" if roll < 0.82 else "empty"
		if k == "empty" and sites[i][3] <= 2: k = "ruin"          # a great city leaves something behind
		if d < 320.0: k = "home" if roll < 0.55 else "town" if roll < 0.9 else "ruin"
		else:
			for w in ["heir", "clockwork", "brood"]:
				for o in hearts[w]:
					var near: float = Geo.km(site_pos(o[0]), p) / (reach[w] * o[1])
					if near < 1.0 and r.randf() < 0.92 - near * 0.5 and (w == "heir" or d > 700.0): k = w
		kinds[i] = k
	kinds[home_site] = "home"

# ---- time and weather ----------------------------------------------------------------------------------------------

func date_text() -> String:
	var day := int(hours / 24.0)
	var y := START_YEAR + day / 365
	day = day % 365
	var m := 0
	while day >= MDAYS[m]:
		day -= MDAYS[m]
		m += 1
	return "%d %s %d" % [day + 1, MONTHS[m], y]

func clock_text() -> String: return "%02d:00" % (int(hours) % 24)

## The wind at a place: where it blows towards (radians, 0 = east, y down) and its strength in knots.
## Trade winds, westerlies and the calm belt are where they are on the real Earth, and shift with the season.
func wind(w: Vector2) -> Vector2:
	var season := sin((hours / 24.0 / 365.0 - 0.22) * TAU) * 6.0
	var la := Geo.lat(w.y) - season
	var a := absf(la)
	var south := la < 0.0
	var ew := 0.0          # eastward
	var eq := 0.0          # towards the equator
	if a < 30.0:
		var t := smoothstep(2.0, 12.0, a) * (1.0 - smoothstep(24.0, 32.0, a))
		ew = -13.0 * t; eq = 9.0 * t
	elif a < 62.0:
		var t := smoothstep(29.0, 37.0, a) * (1.0 - smoothstep(58.0, 66.0, a) * 0.6)
		ew = 15.0 * t * (1.35 if south else 1.0); eq = -5.0 * t
	else:
		ew = -9.0; eq = 5.0
	var d := hours / 24.0
	var g := Vector2(sin(w.x * 41.0 + d * 0.9 + seed_ % 97) + sin(w.y * 57.0 - d * 0.53), cos(w.y * 47.0 + d * 0.71) + sin(w.x * 63.0 - d * 0.37 + seed_ % 31))
	return (Vector2(ew, eq if not south else -eq) + g * 3.4) * 1.2

## How fast she goes with the wind at this angle on this course, by the plan she was built to.
func sailing_speed(course: float, wnd: Vector2) -> float:
	var off := 180.0 - rad_to_deg(absf(angle_difference(course, wnd.angle())))
	var hands := clampf(float(crew) / plan.stats(load_tons()).hands, 0.3, 1.0)
	return maxf(2.8, plan.speed(wnd.length(), off, load_tons()) * hands) * (0.65 + 0.35 * hull / hull_max)

func cargo_tons() -> int:
	var t := 0
	for g in cargo: t += cargo[g]
	for j in jobs:
		if j.k == "goods": t += j.tons
	return t

func load_tons() -> float: return cargo_tons() + food * 0.0025 + crew * 0.1

func in_port() -> int:
	if not path.is_empty(): return -1
	var best := -1
	var bd := 14.0
	for i in found:
		if has_harbour(i):
			var d := Geo.km(pos, harbour(i))
			if d < bd: bd = d; best = i
	return best

# ---- orders --------------------------------------------------------------------------------------------------------

func sail_to(w: Vector2, site := -1) -> bool:
	if not lanes.ready or _route_task >= 0: return false
	var to: Variant = w if site >= 0 else lanes.nearest_water(w)      # harbours are already in good water
	if to == null: return false
	_route_to = to
	target = site
	_route_task = WorkerThreadPool.add_task(func(): _route = lanes.route(pos, _route_to))
	return true

func drop_anchor() -> void:
	path = PackedVector2Array()
	target = -1
	knots = 0.0
	speed = 0
	changed.emit()

func set_speed(s: int) -> void:
	speed = s if week_left <= 0.0 else speed
	changed.emit()

func pass_week() -> void:
	if in_port() >= 0 and pending.is_empty() and week_left <= 0.0:
		week_left = 168.0
		speed = 0

# ---- the clock -----------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if not running: return
	if _route_task >= 0 and WorkerThreadPool.is_task_completed(_route_task):
		WorkerThreadPool.wait_for_task_completion(_route_task)
		_route_task = -1
		path = _route
		if path.size() > 1: pos = path[0]; path.remove_at(0)
		else: path = PackedVector2Array(); note("No way by water.", "warn")
		if speed == 0 and not path.is_empty(): speed = 2
		changed.emit()
	if not pending.is_empty(): return
	if week_left > 0.0:
		var h := minf(week_left, dt * 120.0)
		week_left -= h
		hull = minf(hull_max, hull + h * 0.15)
		var yard_done := _yard != "" and week_left <= 0.0
		_pass(h, true)
		if week_left <= 0.0 and running:
			note(_yard if yard_done else "A week passes in %s." % sites[maxi(0, in_port())][0], "plain")
			if yard_done: _yard = ""; Sound.play("bell")
			save()
		changed.emit()
	elif speed > 0 and not path.is_empty():
		_sail(minf(dt, 0.1) * SPEEDS[speed])
		changed.emit()
	elif speed > 0:
		_pass(minf(dt, 0.1) * SPEEDS[speed], in_port() >= 0)
		changed.emit()

func _sail(h: float) -> void:
	while h > 0.0 and not path.is_empty() and running and pending.is_empty():
		var step := minf(h, 1.0)
		var to := path[0]
		var d := to - pos
		heading = d.angle()
		knots = sailing_speed(heading, wind(pos))
		var go := knots * 1.852 * step / Geo.km_per_unit(pos.y)
		var used := step
		if go >= d.length():
			used = step * d.length() / maxf(go, 1e-12)
			pos = to
			path.remove_at(0)
		else: pos += d / d.length() * go
		_since_survey += knots * 1.852 * used
		if _since_survey > 18.0:
			_since_survey = 0.0
			_look_around(sight())
		_pass(used, false)
		h -= step
	if path.is_empty():
		pos.x = fposmod(pos.x, 1.0)
		knots = 0.0
		speed = 0
		_look_around(sight())
		var p := in_port()
		if p >= 0:
			note("The %s drops anchor off %s." % [ship_name, sites[p][0]], "plain")
			Sound.play("bell")
			_settle_jobs(p)
		save()
		arrived.emit()
		for k in caches.size():
			if not caches[k].done and Geo.km(pos, harbour(caches[k].site)) < 25.0 and pending.is_empty():
				search_cache(k)
				break

func sight() -> float: return 85.0 + (35.0 if known.has("charts") else 0.0) + (25.0 if plan.count("charts") > 0 else 0.0)

func _look_around(km: float, quiet := false) -> void:
	var got := map.survey(pos, km)
	charted += got
	unsold += got
	var span := km / Geo.km_per_unit(pos.y)
	for i in sites.size():
		if found.has(i): continue
		if absf(sites[i][2] - pos.y) > span: continue
		var dx := absf(sites[i][1] - fposmod(pos.x, 1.0))
		if minf(dx, 1.0 - dx) > span: continue
		if Geo.km(site_pos(i), pos) > km: continue
		found[i] = hours
		if not quiet:
			found_site.emit(i)
			if kinds[i] != "empty" or sites[i][3] <= 3:
				note("%s: %s." % [sites[i][0], KINDS[kinds[i]][0].to_lower()], "danger" if kinds[i] in ["brood", "clockwork"] else "find")

func _pass(h: float, port: bool) -> void:
	hours += h
	food -= crew * h / 24.0 * [0.8, 1.0, 1.2][difficulty] * (0.5 if port else 1.0) * (0.9 if plan.count("galley") > 0 else 1.0)
	for o in officers: o.hurt = maxf(0.0, o.hurt - h * (2.0 if plan.count("cabin") > 0 else 1.0))
	if plan.count("workshop") > 0 and not port: hull = minf(hull_max, hull + h * 0.08)
	if food <= 0.0:
		food = 0.0
		if _warned < 3: _warned = 3; note("The stores are empty. Men will start to die.", "warn")
	elif food < crew * 5 and _warned < 2: _warned = 2; note("Five days of food left.", "warn"); speed = 0
	elif food < crew * 15 and _warned < 1: _warned = 1; note("Fifteen days of food left. Turn for a harbour.", "warn")
	elif food > crew * 20: _warned = 0
	while hours >= _next_day and running:
		_next_day += 24.0
		for g in glut.keys():
			glut[g] *= 0.975
			if absf(glut[g]) < 0.01: glut.erase(g)
		for j in jobs.duplicate():
			if hours > j.due:
				jobs.erase(j)
				note("Too late: %s" % Trade.describe(j), "warn")
		if food <= 0.0 and not port:
			crew -= 1
			if crew < 5: _lost("The last of the food went overboard with the men who fought for it. The %s drifts." % ship_name); return
		if hull <= 0.0: _lost("The sea comes in faster than the pumps can send it back. The %s goes down." % ship_name); return
		if pending.is_empty() and _rng.randf() < (0.075 if not port else 0.06):
			if not port and _rng.randf() < 0.42 and hours > 62 * 24: meet(Foes.meet(_rng))
			else: raise_event(port)

func raise_event(port: bool) -> void:
	var pool: Array = Happenings.PORT if port else Happenings.SEA
	var e: Dictionary = pool[_rng.randi() % pool.size()]
	if e.get("old", false): return
	if known.has("boiler") and e.id in ["engineer", "ticking"]: return
	if known.has("charts") and e.id == "surveyor": return
	pending = {"id": e.id}
	speed = 0
	event_raised.emit(e)

func meet(e: Dictionary) -> void:
	pending = {"id": "enemy", "foe": e}
	speed = 0
	save()
	enemy_met.emit(e)

func our_ship() -> BattleShip:
	var s := BattleShip.new()
	s.setup(plan, crew, hull / hull_max, officers, load_tons())
	s.name = ship_name
	return s

## Running, paying, or nothing at all. Returns what happened, or "" when it comes to a fight.
func slip_away(e: Dictionary) -> String:
	if _rng.randf() * 100.0 >= Foes.run_chance(e): return ""
	_done_with_foe()
	note("The %s shows %s her stern." % [ship_name, Foes.said(e)], "plain")
	return "By dark there is nothing behind you but your own wake."

func pay_toll(e: Dictionary) -> String:
	gold = maxi(0, gold - int(e.toll))
	_done_with_foe()
	note("You pay %s %d crowns to let you pass." % [Foes.said(e), int(e.toll)], "warn")
	return "The money goes across in a bucket on a line. They count it twice, and let you go."

func _done_with_foe() -> void:
	pending = {}
	save()
	changed.emit()

## After a battle: what is left of us, what we may take, and whether it was the end.
func after_battle(e: Dictionary, r: Dictionary) -> Dictionary:
	crew = int(r.crew)
	hull = maxf(1.0, hull_max * r.hull)
	var out := {"title": "", "text": "", "prize": false}
	match r.over:
		"won":
			gold += int(e.gold)
			var t := mini(int(e.tons), plan.stats(load_tons()).cargo - cargo_tons())
			if t > 0 and not r.sunk: cargo[e.good] = cargo.get(e.good, 0) + t
			elif r.sunk: t = 0
			out.title = "She is yours" if r.struck else "She is gone"
			out.text = "You take %d crowns%s out of %s." % [int(e.gold), " and %d tonnes of %s" % [t, e.good.to_lower()] if t > 0 else "", Foes.said(e)] if r.struck else "Boats pick up what floats: %d crowns in a sealed chest, and a few men glad to be taken." % int(e.gold)
			out.prize = r.struck and int(e.ship) < 4
			if int(e.ship) == 4 and not known.has("boiler") and _rng.randf() < 0.45:
				known.boiler = hours
				out.text += " Wedged in the wreckage is a boiler, whole. Your carpenter will not leave it alone."
			for o in officers:
				if o.hurt <= 0.0 and _rng.randf() < 0.35 and o.skill < 9: o.skill += 1
			note("Victory over %s." % Foes.said(e), "find")
		"away":
			out.title = "Out of sight"
			out.text = "The distance opens, the light goes, and neither of you finds the other again."
			note("The %s and %s lose each other." % [ship_name, Foes.said(e)], "plain")
		"lost":
			for o in officers:
				if _rng.randf() < 0.4: o.hurt = 24.0 * 30
			if r.me_sunk or crew < 5:
				pending = {}
				_lost("The %s fights until there is no ship left to fight with." % ship_name)
				return {}
			out.title = "Struck"
			out.text = "They take the strongbox, the cargo and the best of the rigging, and leave you the ship, because she is not worth the towing."
			gold = gold / 4
			cargo = {}
			hull = maxf(hull * 0.8, hull_max * 0.15)
			note("The %s strikes to %s." % [ship_name, Foes.said(e)], "warn")
	pending = {}
	save()
	changed.emit()
	return out

func prize_money(e: Dictionary) -> int: return roundi(Foes.plan_of(e).cost() * 0.16 * (0.4 + 0.6 * e.hull))

## Move across to the ship you have beaten. She is battered, and your own goes to the bottom or to the scavengers.
func take_prize(e: Dictionary, r: Dictionary) -> void:
	plan = Foes.plan_of(e).copy()
	hull_max = plan.stats().strength
	hull = maxf(hull_max * 0.25, hull_max * r.foe_hull)
	food = minf(food, plan.stats().food)
	crew = mini(crew, plan.stats().bunks)
	while cargo_tons() > plan.stats().cargo and cargo.size() > 0:
		var g: String = cargo.keys()[0]
		cargo[g] -= 1
		if cargo[g] <= 0: cargo.erase(g)
	note("You shift your flag to %s. She sails as the %s now." % [Foes.said(e), ship_name], "find")
	save()
	changed.emit()

func search_ruin(i: int) -> void:
	searched[i] = true
	pending = {"id": "ruin", "site": i}
	speed = 0
	event_raised.emit({"id": "ruin", "title": "Ashore at %s" % sites[i][0], "style": "first person",
		"text": "The boats grind up on the old quay. From here you can see a church, an arsenal with half a roof, and a street nobody has walked down in years.",
		"options": [["Search the arsenal", 58, {"gold": 60 + hash(i + seed_) % 120}, {"crew": -2}, "Powder gone to paste, but the brass is good and so is the silver in the office.", "The floor was not a floor. Two men are lost, and the rest want to go home."],
			["Search the houses", 80, {"food": 15, "gold": 20}, {"food": 3}, "Jars, seed corn, salt. Somebody meant to come back.", "Rats were here first."]]})

func search_cache(k: int) -> void:
	caches[k].done = true
	pending = {"id": "cache", "cache": k}
	speed = 0
	event_raised.emit({"id": "cache", "title": "The place they spoke of", "style": "first person",
		"text": "It is where the old man in the tavern said it would be: a cove you would miss from a mile out, a broken mast standing in the shallows, and a path cut into the rock.",
		"options": [["Follow the path", 64, {"gold": caches[k].gold}, {"crew": -2, "gold": caches[k].gold / 4}, "An imperial paymaster's chest, and the paymaster still sitting beside it.", "The path gives way under the second boat's crew. You bring up what you can reach."],
			["Dive on the wreck", 82, {"gold": caches[k].gold / 2}, {"gold": 15}, "Cold work, and worth it.", "The sea has had it for too long. A few coins, and a bell."]]})

func odds(opt: Array, officer: int, style := "") -> int:
	if opt[1] >= 100: return 100
	var help := (4 if plan.count("chapel") > 0 else 0) + (4 if style == "first person" and plan.count("boat") > 0 else 0)
	return clampi(opt[1] + (officers[officer].skill - 2) * 4 + [10, 0, -8][difficulty] + help, 5, 97)

func resolve(e: Dictionary, oi: int, officer: int) -> Dictionary:
	var opt: Array = e.options[oi]
	var well := _rng.randf() * 100.0 < odds(opt, officer, e.style)
	var fx: Dictionary = (opt[2] if well else opt[3]).duplicate()
	if not well and fx.get("crew", 0) < 0 and plan.count("surgery") > 0:
		fx.crew += 1
		if fx.crew == 0: fx.erase("crew")
	if fx.get("hull", 0) < 0 and plan.count("pump") > 0: fx.hull = roundi(fx.hull * 0.75)
	var bits := []
	var o: Dictionary = officers[officer]
	if fx.has("crew"): crew = maxi(0, crew + fx.crew); bits.append("%+d crew" % fx.crew)
	if fx.has("food"): food = clampf(food + fx.food * crew, 0.0, maxf(food, plan.stats().food)); bits.append("%+d days of food" % fx.food)
	if fx.has("gold"): gold = maxi(0, gold + fx.gold); bits.append("%+d crowns" % fx.gold)
	if fx.has("hull"): hull = clampf(hull + fx.hull, 0.0, hull_max); bits.append("%+d hull" % fx.hull)
	if fx.get("days", 0) > 0: bits.append("%d days lost" % fx.days)
	if fx.has("know"):
		known[fx.know] = hours
		bits.append({"boiler": "Discovery: the boiler", "charts": "Discovery: surveyor's methods"}[fx.know])
	if opt[1] < 100:
		if well and _rng.randf() < 0.5 and o.skill < 9: o.skill += 1; bits.append("%s learns from it" % o.name)
		elif not well and fx.has("crew") and _rng.randf() < 0.5: o.hurt = 24.0 * 21; bits.append("%s is wounded" % o.name)
	pending = {}
	if fx.get("days", 0) > 0: _pass(fx.days * 24.0, false)
	note("%s: %s" % [e.title, opt[4] if well else opt[5]], "plain" if well else "warn")
	if running:
		if crew < 5: _lost("There are too few hands left to work the %s. She drives ashore in the night." % ship_name)
		elif hull <= 0.0: _lost("The %s cannot take any more. She goes down in an hour." % ship_name)
		else: save()
	changed.emit()
	return {"well": well, "text": opt[4] if well else opt[5], "effects": bits}

func _lost(why: String) -> void:
	path = PackedVector2Array(); target = -1; speed = 0; week_left = 0.0; pending = {}
	if ironman:
		running = false
		delete_save(id)
		ended.emit(why, true)
		return
	pos = harbour(home_site)
	hours += 24.0 * 60
	_next_day = hours + 24.0
	crew = 14; food = 14.0 * 30; gold = gold / 2; hull = hull_max * 0.7; unsold = 0.0; cargo = {}; jobs = []; _warned = 0
	note("%s comes home two months later, on a fishing boat." % captain, "warn")
	save()
	changed.emit()
	ended.emit(why, false)

# ---- harbours ------------------------------------------------------------------------------------------------------

func friendly(i: int) -> bool: return i >= 0 and kinds[i] in ["home", "town", "heir"]
func store_price(i: int) -> int: return 6 if kinds[i] == "home" else 9 if kinds[i] == "town" else 12
func chart_value() -> int: return int(unsold / 3200.0)

func buy_stores(i: int) -> void:
	if gold >= store_price(i) and food < plan.stats().food:
		gold -= store_price(i)
		food = minf(food + crew * 5, plan.stats().food)
		changed.emit()

func hire(_i: int) -> void:
	if gold >= 10 and crew < plan.stats().bunks:
		gold -= 10
		crew += 1
		changed.emit()

func sell_charts() -> void:
	gold += chart_value()
	note("The Admiralty pays %d crowns for your charts." % chart_value(), "find")
	unsold = 0.0
	save()
	changed.emit()

func has_yard(i: int) -> bool: return friendly(i) and (kinds[i] == "home" or sites[i][3] <= 6)

## The yard rebuilds her to this plan. The days pass in harbour, and she comes out sound.
func refit(p: ShipPlan, price: int, days: int) -> void:
	gold -= price
	plan = p.copy()
	hull_max = plan.stats().strength
	hull = hull_max
	food = minf(food, plan.stats().food)
	if crew > plan.stats().bunks: crew = plan.stats().bunks
	_yard = "The yard is finished with the %s." % ship_name
	note("The %s goes into the yard for %d days." % [ship_name, days], "plain")
	week_left = days * 24.0
	speed = 0
	changed.emit()

func trade(i: int, g: String, tons: int) -> void:       # above 0 buys, below 0 sells
	var p := Trade.profile(i)
	for k in absi(tons):
		var key := "%d %s" % [i, g]
		if tons > 0:
			var c := Trade.buy_price(i, g, p)
			if gold < c or cargo_tons() >= plan.stats().cargo: break
			gold -= c
			cargo[g] = cargo.get(g, 0) + 1
			glut[key] = glut.get(key, 0.0) + 0.009
		else:
			if cargo.get(g, 0) < 1: break
			gold += Trade.sell_price(i, g, p)
			cargo[g] -= 1
			if cargo[g] == 0: cargo.erase(g)
			glut[key] = glut.get(key, 0.0) - 0.009
	changed.emit()

func take_job(j: Dictionary) -> String:
	if jobs.size() >= 5: return "You have promised enough people already."
	if j.k == "goods" and cargo_tons() + j.tons > plan.stats().cargo: return "There is no room in the hold."
	j.due = hours + j.days * 24.0
	jobs.append(j)
	jobs_taken[j.id] = true
	save()
	changed.emit()
	return ""

func _settle_jobs(p: int) -> void:
	for j in jobs.duplicate():
		var pay := 0
		var say := ""
		if j.k == "find" and p == j.from and found.has(j.to):
			pay = j.gold
			say = "You tell them about %s: %s. They pay you %d crowns." % [sites[j.to][0], KINDS[kinds[j.to]][0].to_lower(), pay]
		elif j.k == "goods" and p == j.to and friendly(p):
			pay = j.gold
			say = "The %s is landed at %s. They pay you %d crowns." % [j.good.to_lower(), sites[p][0], pay]
		elif j.k == "letter" and p == j.to:
			pay = j.gold if friendly(p) else j.gold / 2
			say = "The letter is delivered at %s. You are paid %d crowns." % [sites[p][0], pay] if friendly(p) else "There is nobody at %s to read the letter. You keep the %d crowns paid in advance." % [sites[p][0], pay]
		if say != "":
			gold += pay
			jobs.erase(j)
			note(say, "find")
			Sound.play("stamp")

## Five crowns of drinks. Returns what you hear.
func hear_news(i: int) -> String:
	if gold < 5: return "Nobody talks to a captain who cannot pay for the drinks."
	gold -= 5
	var roll := _rng.randf()
	var near := []
	for s in sites.size():
		if not found.has(s) and has_harbour(s) and not heard.has(s):
			var km := Geo.km(site_pos(i), site_pos(s))
			if km < 3000.0: near.append([km, s])
	near.sort()
	var say := "Old stories tonight, and nothing you can use."
	if roll < 0.34 and near.size() > 3 and caches.filter(func(c): return not c.done).size() < 3:
		var s: int = near[_rng.randi_range(mini(2, near.size() - 1), mini(30, near.size() - 1))][1]
		caches.append({"site": s, "gold": _rng.randi_range(12, 40) * 10, "done": false})
		say = "An old man draws a cove on the table in spilled beer. Near %s, he says, an imperial pay ship went aground. It is marked on your chart." % sites[s][0]
	elif roll < 0.78 and near.size() > 0:
		var s: int = near[_rng.randi() % mini(14, near.size())][1]
		heard[s] = kinds[s] if _rng.randf() < 0.8 else ["town", "ruin", "brood", "clockwork"].pick_random()
		say = "A sailor swears there is a %s at %s. He has not seen it himself." % [KINDS[heard[s]][0].to_lower(), sites[s][0]] if heard[s] != "empty" else "A sailor swears there is nothing left at %s, not one stone." % sites[s][0]
	else:
		var ports := found.keys().filter(func(x): return x != i and friendly(x))
		if ports.size() > 0:
			var s: int = ports[_rng.randi() % ports.size()]
			var pr := Trade.profile(s)
			say = "A merchant complains that %s pays any price for %s, and nearly gives away %s." % [sites[s][0], pr.wants[0].to_lower(), pr.makes[0].to_lower()]
	note(say, "plain")
	save()
	changed.emit()
	return say

func note(text: String, kind: String) -> void:
	journal.append([date_text(), text, kind])
	if journal.size() > 300: journal.pop_front()
	logged.emit(text, kind)

# ---- saving --------------------------------------------------------------------------------------------------------

func save() -> void:
	if not running: return
	var p := []
	for q in path: p.append([q.x, q.y])
	var d := {"v": 1, "id": id, "seed": seed_, "homeland": homeland, "captain": captain, "ship": ship_name, "difficulty": difficulty, "ironman": ironman,
		"hours": hours, "next_day": _next_day, "pos": [pos.x, pos.y], "path": p, "target": target, "heading": heading, "crew": crew, "food": food, "gold": gold,
		"hull": hull, "hull_max": hull_max, "officers": officers, "known": known, "found": found.keys(), "searched": searched.keys(), "charted": charted, "unsold": unsold,
		"journal": journal, "pending": pending, "plan": plan.to_dict(), "cargo": cargo, "glut": glut, "jobs": jobs, "jobs_taken": jobs_taken.keys(), "heard": heard, "caches": caches, "yard": _yard, "week_left": week_left, "date": date_text(), "rng": str(_rng.state), "saved": Time.get_unix_time_from_system()}
	var f := FileAccess.open("user://saves/%s.json" % id, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(d, "", true, true))
	f.close()
	map.survey_img.save_png("user://saves/%s.png" % id)

static func saves() -> Array:
	var out := []
	for n in DirAccess.get_files_at("user://saves"):
		if not n.ends_with(".json"): continue
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://saves/" + n))
		if d is Dictionary and d.get("v") == 1 and FileAccess.file_exists("user://saves/" + n.replace(".json", ".png")): out.append(d)
	out.sort_custom(func(a, b): return a.saved > b.saved)
	return out

static func delete_save(which: String) -> void:
	for e in [".json", ".png"]:
		var n := "user://saves/%s%s" % [which, e]
		if FileAccess.file_exists(n): DirAccess.remove_absolute(n)

func load_save(d: Dictionary) -> void:
	id = d.id; seed_ = int(d.seed); homeland = int(d.homeland); captain = d.captain; ship_name = d.ship; difficulty = int(d.difficulty); ironman = d.ironman
	home_site = site_index(Homelands.LIST[homeland].port)
	hours = d.hours; _next_day = d.next_day; pos = Vector2(d.pos[0], d.pos[1]); target = int(d.target); heading = d.heading
	path = PackedVector2Array()
	for q in d.path: path.append(Vector2(q[0], q[1]))
	crew = int(d.crew); food = d.food; gold = int(d.gold); hull = d.hull; hull_max = d.hull_max; known = d.known; charted = d.charted; unsold = d.unsold
	officers = []
	for o in d.officers: officers.append({"name": o.name, "skill": int(o.skill), "hurt": float(o.hurt)})
	found = {}; searched = {}
	for i in d.found: found[int(i)] = 0.0
	for i in d.searched: searched[int(i)] = true
	journal = d.journal
	# saves from before 0.2 had no plan: give them the brig, as sound as their old hull was
	plan = ShipPlan.from_dict(d.plan) if d.has("plan") else ShipPlan.presets()[1]
	if not d.has("plan"):
		hull = hull / hull_max * plan.stats().strength
		hull_max = plan.stats().strength
		crew = mini(crew, plan.stats().bunks)
	cargo = {}; glut = d.get("glut", {}); jobs = []; jobs_taken = {}; heard = {}; caches = []; _yard = d.get("yard", "")
	var cg: Dictionary = d.get("cargo", {})
	for g in cg: cargo[g] = int(cg[g])
	for j in d.get("jobs", []):
		for k in ["from", "to", "tons", "gold", "days"]: j[k] = int(j[k])
		jobs.append(j)
	for k in d.get("jobs_taken", []): jobs_taken[k] = true
	var hd: Dictionary = d.get("heard", {})
	for k in hd: heard[int(k)] = hd[k]
	for c in d.get("caches", []): caches.append({"site": int(c.site), "gold": int(c.gold), "done": c.done})
	_rng.seed = seed_
	_rng.state = int(d.rng)
	make_world()
	var im := Image.load_from_file("user://saves/%s.png" % id)
	im.convert(Image.FORMAT_L8)
	map.set_survey(im)
	pending = {}; speed = 0; week_left = d.get("week_left", 0.0); _warned = 0; _since_survey = 999.0
	running = true
	changed.emit()
	# an event left unanswered is still waiting
	if d.pending is Dictionary and d.pending.has("id"):
		pending = d.pending
		if d.pending.id == "ruin": search_ruin(int(d.pending.site))
		elif d.pending.id == "enemy": enemy_met.emit(d.pending.foe)
		elif d.pending.id == "cache": search_cache(int(d.pending.cache))
		else: event_raised.emit(Happenings.find(d.pending.id))

func quit_to_menu() -> void:
	save()
	running = false
	path = PackedVector2Array()
