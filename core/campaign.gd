extends Node
## The state of one campaign that every module shares: the world, the clock, the ship and her hold. What only one part of the
## game cares about lives in that module. Screens read from here and never keep their own copy.

signal changed                       # numbers worth redrawing
signal logged(text: String, kind: String)
signal found_site(index: int)
signal arrived
signal ended(text: String, final: bool)

const TITLE := "The Lost Charts"     # working title, used everywhere the game shows its name
const START_YEAR := 2867
const SPEEDS := [0.0, 2.0, 8.0, 30.0]           # hours of sailing in one second of play
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const MDAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
var KINDS := {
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
var known := {}                      # discoveries
var found := {}                      # site index -> hour found
var kinds := PackedStringArray()
var charted := 0.0                   # square kilometres
var unsold := 0.0                    # charts not yet delivered home
var journal: Array = []
var plan: ShipPlan = ShipPlan.presets()[1]
var cargo := {}                      # good -> tonnes
var speed := 0
var week_left := 0.0
var pending := {}                    # a question still open: {"mod": who asked, ...}
var discoveries := {}                # key -> [name, what it means]
var _strangers := {}                 # what modules that are not here had saved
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
	cargo = {}; _strangers = {}
	crew = h.crew; gold = h.gold; hull_max = plan.stats().strength; hull = hull_max * minf(1.0, h.hull / 100.0)
	food = minf(h.food * h.crew, plan.stats().food)
	known = {}; found = {}; journal = []; charted = 0.0; unsold = 0.0; week_left = 0.0; pending = {}; _warned = 0
	make_world()
	map.clear_survey()
	map.survey(site_pos(home_site), 260.0)
	_look_around(260.0, true)
	charted = 0.0
	unsold = 0.0
	running = true
	speed = 0
	for m in Mods.all: m.begin(opts)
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
	return Mods.modify("speed", maxf(2.8, plan.speed(wnd.length(), off, load_tons()) * hands) * (0.65 + 0.35 * hull / hull_max))

func cargo_tons() -> int:
	var t := 0
	for g in cargo: t += cargo[g]
	for m in Mods.all: t += m.tons()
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
		_pass(h, true)
		if week_left <= 0.0 and running:
			var say := ""
			for m in Mods.all: say = m.week_over() if say == "" else say
			note(say if say != "" else "A week passes in %s." % sites[maxi(0, in_port())][0], "plain")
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
		save()
		arrived.emit()
		for m in Mods.all: m.arrive(p)

func sight() -> float: return Mods.modify("sight", 85.0 + (35.0 if known.has("charts") else 0.0) + (25.0 if plan.count("charts") > 0 else 0.0))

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
	food -= Mods.modify("eat", crew * h / 24.0 * [0.8, 1.0, 1.2][difficulty] * (0.5 if port else 1.0) * (0.9 if plan.count("galley") > 0 else 1.0))
	for m in Mods.all: m.hours(h, port)
	if plan.count("workshop") > 0 and not port: hull = minf(hull_max, hull + h * 0.08)
	if food <= 0.0:
		food = 0.0
		if _warned < 3: _warned = 3; note("The stores are empty. Men will start to die.", "warn")
	elif food < crew * 5 and _warned < 2: _warned = 2; note("Five days of food left.", "warn"); speed = 0
	elif food < crew * 15 and _warned < 1: _warned = 1; note("Fifteen days of food left. Turn for a harbour.", "warn")
	elif food > crew * 20: _warned = 0
	while hours >= _next_day and running:
		_next_day += 24.0
		if food <= 0.0 and not port:
			crew -= 1
			if crew < 5: _lost("The last of the food went overboard with the men who fought for it. The %s drifts." % ship_name); return
		if hull <= 0.0: _lost("The sea comes in faster than the pumps can send it back. The %s goes down." % ship_name); return
		for m in Mods.all: m.day(port)
		if running and pending.is_empty() and _rng.randf() < (0.075 if not port else 0.06): _something(port)

## Something happens today. Each module says how likely it is to be the one.
func _something(port: bool) -> void:
	var total := 0.0
	for m in Mods.all: total += m.weight(port)
	var roll := _rng.randf() * total
	for m in Mods.all:
		roll -= m.weight(port)
		if roll < 0.0:
			m.happen(port)
			return

## Time stops until the question is answered. d comes back to the module through reopen() if the game is saved meanwhile.
func ask(d: Dictionary) -> void:
	pending = d
	speed = 0
	save()

## Put the open question to the player again. If nobody knows it any more, it is dropped.
func put_again() -> void:
	if pending.is_empty(): return
	for m in Mods.all:
		if m.reopen(pending): return
	pending = {}

func settled() -> void:
	pending = {}
	save()
	changed.emit()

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
	crew = 14; food = 14.0 * 30; gold = gold / 2; hull = hull_max * 0.7; unsold = 0.0; cargo = {}; _warned = 0
	for m in Mods.all: m.lost()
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
		"hull": hull, "hull_max": hull_max, "known": known, "found": found.keys(), "charted": charted, "unsold": unsold,
		"journal": journal, "pending": pending, "plan": plan.to_dict(), "cargo": cargo, "week_left": week_left, "date": date_text(), "rng": str(_rng.state), "saved": Time.get_unix_time_from_system()}
	d.modules = _strangers.duplicate()
	for m in Mods.all: d.modules[m.id] = m.save()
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
	found = {}
	for i in d.found: found[int(i)] = 0.0
	journal = d.journal
	# saves from before 0.2 had no plan: give them the brig, as sound as their old hull was
	plan = ShipPlan.from_dict(d.plan) if d.has("plan") else ShipPlan.presets()[1]
	if not d.has("plan"):
		hull = hull / hull_max * plan.stats().strength
		hull_max = plan.stats().strength
		crew = mini(crew, plan.stats().bunks)
	cargo = {}
	var cg: Dictionary = d.get("cargo", {})
	for g in cg: cargo[g] = int(cg[g])
	_rng.seed = seed_
	_rng.state = int(d.rng)
	make_world()
	var im := Image.load_from_file("user://saves/%s.png" % id)
	im.convert(Image.FORMAT_L8)
	map.set_survey(im)
	pending = {}; speed = 0; week_left = d.get("week_left", 0.0); _warned = 0; _since_survey = 999.0
	running = true
	# saves from before 0.4 kept everything in one heap: each module finds its own things in it
	_strangers = d.get("modules", {}).duplicate()
	for m in Mods.all:
		m.restore(_strangers.get(m.id, {}) if d.has("modules") else d)
		_strangers.erase(m.id)
	changed.emit()
	# a question left unanswered is still waiting
	if d.pending is Dictionary: pending = d.pending
	put_again()

func quit_to_menu() -> void:
	save()
	running = false
	path = PackedVector2Array()
