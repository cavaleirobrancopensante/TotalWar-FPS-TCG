class_name ShipPlan
extends RefCounted
## A ship as the shipwright draws her: the shape of the hull, and what stands on each of her three decks.
## Everything about how she sails is worked out from that, in metres, tonnes and newtons.

const COLS := 42                 # longest hull, stern at the left
const ROWS := 13                 # row 6 is the keel; the hull is the same on both sides of it
const MID := 6
const CELL := 1.5                # metres
const DECKS := ["Top deck", "Gun deck", "Hold"]
## w = cells along the ship, h = cells across, t = tonnes, c = crowns. edge: stands against the ship's side.
static var PARTS := {
	"helm": {"name": "Helm", "decks": [0], "w": 2, "h": 1, "t": 1.0, "c": 10, "text": "Steers the ship. She needs exactly one."},
	"square": {"name": "Square mast", "decks": [0], "w": 1, "h": 1, "t": 5.0, "c": 40, "area": 135.0, "tall": 16.0, "text": "Strong with the wind behind her, useless close to it."},
	"great": {"name": "Great mast", "decks": [0], "w": 1, "h": 1, "t": 9.0, "c": 85, "area": 235.0, "tall": 24.0, "text": "Three square sails high. Needs a hull at least seven wide under it."},
	"gaff": {"name": "Gaff mast", "decks": [0], "w": 1, "h": 1, "t": 3.5, "c": 35, "area": 100.0, "tall": 14.0, "gaff": true, "text": "Sails much closer to the wind, but pulls less with it behind."},
	"swivel": {"name": "Swivel gun", "decks": [0], "w": 1, "h": 1, "t": 0.3, "c": 12, "edge": true, "guns": 1, "text": "A small gun against boarders."},
	"boat": {"name": "Ship's boat", "decks": [0], "w": 3, "h": 1, "t": 1.0, "c": 10, "text": "Landings go better with a boat of your own."},
	"six": {"name": "Six-pounder", "decks": [1, 0], "w": 1, "h": 2, "t": 1.2, "c": 25, "edge": true, "guns": 6, "text": "Fires out of the nearest side. Needs powder."},
	"twelve": {"name": "Twelve-pounder", "decks": [1], "w": 1, "h": 3, "t": 2.6, "c": 48, "edge": true, "guns": 12, "text": "Twice the shot, twice the weight, and three cells deep."},
	"bunks": {"name": "Hammocks", "decks": [1, 2], "w": 2, "h": 2, "t": 0.5, "c": 10, "crew": 6, "text": "Room for six more hands."},
	"cabin": {"name": "Great cabin", "decks": [1], "w": 3, "h": 3, "t": 2.0, "c": 30, "text": "Wounded officers recover twice as fast."},
	"galley": {"name": "Galley", "decks": [1], "w": 2, "h": 2, "t": 2.0, "c": 22, "text": "Hot food goes further: the crew eats a tenth less."},
	"surgery": {"name": "Surgery", "decks": [1, 2], "w": 2, "h": 2, "t": 1.0, "c": 30, "text": "One man fewer dies whenever an event goes badly."},
	"charts": {"name": "Chart room", "decks": [1], "w": 2, "h": 2, "t": 1.0, "c": 36, "text": "You chart 25 km further on each side."},
	"chapel": {"name": "Chapel", "decks": [1], "w": 2, "h": 2, "t": 1.0, "c": 28, "text": "Steadies the men: better odds in every event."},
	"workshop": {"name": "Carpenter's shop", "decks": [1, 2], "w": 2, "h": 2, "t": 2.0, "c": 34, "text": "Repairs the hull slowly while at sea."},
	"cargo": {"name": "Cargo bay", "decks": [2], "w": 2, "h": 2, "t": 0.5, "c": 8, "cargo": 12, "text": "Room for twelve tonnes of goods."},
	"stores": {"name": "Stores", "decks": [2, 1], "w": 2, "h": 2, "t": 0.5, "c": 10, "food": 600, "text": "Six hundred rations: a month for twenty people."},
	"magazine": {"name": "Magazine", "decks": [2], "w": 2, "h": 2, "t": 1.5, "c": 24, "powder": 10, "text": "Powder and shot for ten guns."},
	"ballast": {"name": "Ballast", "decks": [2], "w": 2, "h": 1, "t": 10.0, "c": 5, "text": "Stones in the keel. She stands up to more wind, and sits deeper."},
	"pump": {"name": "Pump", "decks": [2], "w": 1, "h": 1, "t": 0.5, "c": 16, "text": "Storms and leaks do a quarter less damage."},
}
const HULL_COST := 2.4           # crowns a cell
const HULL_TONS := 1.5           # tonnes a cell, all decks together

var name := "Brig"
var half := PackedInt32Array()   # for each column, how many cells from the keel to the side, keel included; 0 = no hull
var items: Array = []            # {t: part, d: deck, x, y}
var _stats := {}
var _stats_load := -1.0
var _table := PackedFloat32Array()

func _init() -> void: half.resize(COLS)

# ---- saving and copying --------------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var it := []
	for i in items: it.append([i.t, i.d, i.x, i.y])
	return {"name": name, "half": Array(half), "items": it}

static func from_dict(d: Dictionary) -> ShipPlan:
	var p := ShipPlan.new()
	p.name = str(d.get("name", "Ship"))
	var h: Array = d.get("half", [])
	for i in mini(h.size(), COLS): p.half[i] = clampi(int(h[i]), 0, MID + 1)
	for i in d.get("items", []):
		if PARTS.has(i[0]): p.items.append({"t": i[0], "d": int(i[1]), "x": int(i[2]), "y": int(i[3])})
	return p

func copy() -> ShipPlan: return from_dict(to_dict())
func touch() -> void: _stats = {}

# ---- the shape -----------------------------------------------------------------------------------------------------

func first_col() -> int:
	for i in COLS:
		if half[i] > 0: return i
	return -1

func last_col() -> int:
	for i in range(COLS - 1, -1, -1):
		if half[i] > 0: return i
	return -1

func has_cell(x: int, y: int) -> bool: return x >= 0 and x < COLS and absi(y - MID) < half[x]

func cells() -> int:
	var n := 0
	for h in half:
		if h > 0: n += h * 2 - 1
	return n

## Widen the hull so that this cell is inside it. The hull stays in one piece.
func grow_to(x: int, y: int) -> void:
	if x < 0 or x >= COLS or y < 0 or y >= ROWS: return
	var want := absi(y - MID) + 1
	var a := first_col()
	var b := last_col()
	if a >= 0 and x < a - 1:
		for i in range(x, a): half[i] = maxi(1, half[i])
	elif a >= 0 and x > b + 1:
		for i in range(b + 1, x): half[i] = maxi(1, half[i])
	half[x] = maxi(half[x], want)
	_snap_guns()
	touch()

func shrink_from(x: int, y: int) -> void:
	if x < 0 or x >= COLS or not has_cell(x, y): return
	var want := absi(y - MID)
	if want == 0 and x != first_col() and x != last_col(): want = 1
	half[x] = want
	_snap_guns()
	touch()

func _snap_guns() -> void:
	for i in items:
		if PARTS[i.t].get("edge", false) and half[i.x] > 0: i.y = edge_row(i.x, i.y < MID, PARTS[i.t].h)

func edge_row(x: int, port: bool, h: int) -> int:
	return MID - (half[x] - 1) if port else MID + half[x] - h

# ---- what stands on the decks --------------------------------------------------------------------------------------

func rect_of(i: Dictionary) -> Rect2i: return Rect2i(i.x, i.y, PARTS[i.t].w, PARTS[i.t].h)

func item_at(d: int, x: int, y: int) -> Dictionary:
	for i in items:
		if i.d == d and rect_of(i).has_point(Vector2i(x, y)): return i
	return {}

## Where a part would go if dropped at this cell (guns slide to the ship's side).
func settle(t: String, d: int, x: int, y: int) -> Dictionary:
	var p: Dictionary = PARTS[t]
	var i := {"t": t, "d": d, "x": x - (p.w - 1) / 2, "y": y - (p.h - 1) / 2}
	if p.get("edge", false) and x >= 0 and x < COLS and half[x] > 0: i.y = edge_row(x, y < MID or (y == MID and half[x] == 1), p.h)
	return i

func why_not(i: Dictionary, ignore := {}) -> String:
	var p: Dictionary = PARTS[i.t]
	if not p.decks.has(i.d): return "%s belongs on the %s." % [p.name, DECKS[p.decks[0]].to_lower()]
	var r := rect_of(i)
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			if not has_cell(x, y): return "There is no hull under it."
	if i.t == "great" and half[i.x] < 4: return "A great mast needs a hull at least seven wide."
	if p.get("edge", false):
		if (i.y < MID and i.y + p.h > MID + 1) or half[i.x] < p.h: return "The hull is too narrow here."
	for o in items:
		if is_same(o, ignore) or is_same(o, i) or o.d != i.d: continue
		if rect_of(o).intersects(r): return "Something is already there."
	return ""

func mirrored(i: Dictionary) -> Dictionary:
	return {"t": i.t, "d": i.d, "x": i.x, "y": ROWS - i.y - PARTS[i.t].h}

func count(t: String) -> int:
	var n := 0
	for i in items:
		if i.t == t: n += 1
	return n

func total(key: String) -> int:
	var n := 0
	for i in items: n += int(PARTS[i.t].get(key, 0))
	return n

func cost() -> int:
	var c := cells() * HULL_COST
	for i in items: c += PARTS[i.t].c
	return roundi(c)

## What it costs to turn the ship you have into this one: new work at full price, half back for what is taken out.
func refit_cost(from: ShipPlan) -> Dictionary:
	var add := 0.0
	var back := 0.0
	for x in COLS:
		var n := maxi(0, half[x] * 2 - 1) - maxi(0, from.half[x] * 2 - 1)
		if n > 0: add += n * HULL_COST
	for t in PARTS:
		var n := count(t) - from.count(t)
		if n > 0: add += n * PARTS[t].c
		else: back -= n * PARTS[t].c * 0.5
	var changed := JSON.stringify(to_dict().half) != JSON.stringify(from.to_dict().half) or JSON.stringify(to_dict().items) != JSON.stringify(from.to_dict().items)
	return {"gold": roundi(add - back), "days": 0 if not changed else clampi(ceili(add / 14.0), 1, 60), "changed": changed}

# ---- how she sails -------------------------------------------------------------------------------------------------

static func sail_pull(off: float, gaff: bool) -> float:
	## off = angle between the bow and where the wind comes from, in degrees
	if gaff: return smoothstep(36.0, 62.0, off) * (1.0 - 0.42 * smoothstep(115.0, 180.0, off))
	return smoothstep(58.0, 102.0, off) * (1.0 - 0.10 * smoothstep(155.0, 180.0, off))

func stats(load := 0.0) -> Dictionary:
	if absf(load - _stats_load) < 2.0 and not _stats.is_empty(): return _stats
	_stats_load = load
	_table = PackedFloat32Array()
	var s := {}
	var a := first_col()
	var b := last_col()
	var n := cells()
	var len := maxf(1.0, (b - a + 1) * CELL) if a >= 0 else 1.0
	var wide := 0
	var inertia := 0.0
	for h in half:
		wide = maxi(wide, h * 2 - 1)
		if h > 0: inertia += CELL * pow((h * 2 - 1) * CELL, 3) / 12.0
	var beam := maxf(1.0, wide) * CELL
	var mass := n * HULL_TONS + load
	for i in items: mass += PARTS[i.t].t
	mass = maxf(mass, 1.0)
	var depth := 0.6 + mass / maxf(1.0, n * CELL * CELL * 1.025 * 0.6)
	# where the weight sits, from the keel up
	var moment := n * HULL_TONS * (depth * 0.8 + 0.5) + load * depth * 0.4
	var area := 0.0
	var area_g := 0.0
	var arm := 0.0
	var ce := 0.0
	var masts := []
	for i in items:
		var p: Dictionary = PARTS[i.t]
		var z := depth * 0.3 if i.d == 2 else depth + 0.9 if i.d == 1 else depth + 2.8
		if i.t == "ballast": z = 0.35
		if p.has("area"):
			z = depth + p.tall * 0.42
			masts.append(i)
		moment += p.t * z
	for i in masts:
		var p: Dictionary = PARTS[i.t]
		var clear := 1.0           # sails too close together steal each other's wind
		for o in masts:
			if not is_same(o, i): clear = minf(clear, 0.45 + 0.55 * clampf(absf(o.x - i.x) / 6.0, 0.0, 1.0))
		var ar: float = p.area * clear
		if p.has("gaff"): area_g += ar
		else: area += ar
		arm += ar * (p.tall * 0.5 + 2.0 + depth * 0.5)
		ce += ar * (i.x + 0.5)
	var all := area + area_g
	var vol := mass / 1.025
	var gm := 0.36 * inertia / vol + 0.55 * depth - moment / mass
	arm = arm / all if all > 0.0 else 1.0
	# the wind at which she heels too far and has to shorten sail
	var right: float = mass * 9810.0 * maxf(gm, 0.02) * sin(deg_to_rad(4.6)) * (1.0 + 3.4 * count("ballast") * PARTS.ballast.t / mass)     # stones in the keel count for more than their weight
	var stand := sqrt(right / maxf(1.0, 0.78 * all * arm)) * 1.944
	var q := maxi(1, int((b - a + 1) * 0.16))
	var bow := 0.0
	for k in q: bow += half[b - k] * 2 - 1 if a >= 0 else 0
	var blunt := clampf(bow / q / maxf(1.0, wide), 0.1, 1.0)
	var off := (ce / all - (a + b + 1) * 0.5) / maxf(1.0, b - a + 1) if all > 0.0 else 0.0
	var pull := clampf((absf(off - 0.04) - 0.06) / 0.22, 0.0, 1.0)
	s.mass = mass; s.depth = depth; s.length = len; s.beam = beam; s.area = area; s.area_g = area_g; s.gm = gm; s.stand = stand
	s.blunt = blunt; s.balance = off; s.pull = pull
	s.wet = len * (beam * 0.9 + 2.0 * depth) * 0.82
	s.hullspeed = 2.43 * sqrt(len)             # knots
	s.circle = clampf(9.0 * pow(len / 10.0, 1.15) * (1.0 + 0.9 * pull) * (0.75 + 0.25 * mass / maxf(60.0, len * beam)), 8.0, 400.0)   # seconds for a full turn at speed
	s.bunks = total("crew"); s.food = total("food"); s.cargo = total("cargo"); s.guns = total("guns")
	s.hands = (3 + ceili(all / 55.0)) if all > 0.0 else 3
	s.gunners = 0
	s.barrels = 0
	for i in items:
		if PARTS[i.t].has("guns"):
			s.barrels += 1
			s.gunners += {"swivel": 1, "six": 2, "twelve": 3}[i.t]
	s.strength = roundf(28.0 + n * 0.62)
	_stats = s
	s.best = 0.0
	for o in range(40, 181, 10): s.best = maxf(s.best, _solve(16.0, o))
	return s

func resistance(s: Dictionary, v: float) -> float:       # newtons, at v metres a second
	var kn := v * 1.944
	return 0.5 * 1025.0 * 0.0036 * s.wet * v * v + s.mass * 9810.0 * 0.0125 * (0.45 + 1.15 * s.blunt) * pow(kn / s.hullspeed, 4.0)

func thrust(s: Dictionary, wind_kn: float, off: float, sail := 1.0) -> float:
	var reef := minf(1.0, pow(s.stand / maxf(1.0, wind_kn), 2.0))     # shortens sail rather than capsize
	var w := wind_kn / 1.944
	return 0.5 * 1.22 * 1.42 * w * w * reef * sail * (s.area * sail_pull(off, false) + s.area_g * 1.12 * sail_pull(off, true)) * (1.0 - 0.3 * s.pull)

func _solve(wind_kn: float, off: float) -> float:
	var s := _stats
	var f := thrust(s, wind_kn, off)
	var lo := 0.0
	var hi := 14.0
	for k in 13:
		var m := (lo + hi) * 0.5
		if resistance(s, m) < f: lo = m
		else: hi = m
	return lo * 1.944

## Knots made good along a course at this angle from the wind, tacking back and forth where she must.
func speed(wind_kn: float, off: float, load := 0.0) -> float:
	stats(load)
	if _table.is_empty():
		for w in 16:
			var row := PackedFloat32Array()
			for o in 19: row.append(_solve(w * 3.0, o * 10.0))
			for o in 9:                      # the best zigzag towards the wind
				for t in range(o + 1, 9): row[o] = maxf(row[o], row[t] * cos(deg_to_rad(t * 10.0)) / cos(deg_to_rad(o * 10.0)) * 0.94)
			_table.append_array(row)
	var x := clampf(wind_kn / 3.0, 0.0, 14.999)
	var y := clampf(off / 10.0, 0.0, 17.999)
	var i := int(x)
	var j := int(y)
	return lerpf(lerpf(_table[i * 19 + j], _table[i * 19 + j + 1], y - j), lerpf(_table[i * 19 + 19 + j], _table[i * 19 + 20 + j], y - j), x - i)

## [errors that stop her being built, warnings worth reading]
func problems(crew := 0, load := 0.0, cargo := 0) -> Array:
	var bad := []
	var warn := []
	var s := stats(load)
	if first_col() < 0 or last_col() - first_col() < 6: return [["Draw a hull at least seven cells long."], []]
	for i in items:
		var w := why_not(i)
		if w != "": bad.append("%s: %s" % [PARTS[i.t].name, w[0].to_lower() + w.substr(1)]); break
	if count("helm") != 1: bad.append("She needs one helm." if count("helm") == 0 else "Only one helm can steer her.")
	if s.area + s.area_g <= 0.0: bad.append("She needs a mast.")
	elif s.gm < 0.35 or s.stand < 9.0: bad.append("She would roll over. Make her wider, add ballast, or shorten the masts.")
	if s.bunks < 6: bad.append("The crew needs hammocks.")
	if s.food < 1: bad.append("There is nowhere to keep food.")
	if s.depth > 1.6 + s.beam * 0.42: bad.append("Too heavy for her size. She would sink at the quay.")
	if cargo > s.cargo: bad.append("Your cargo does not fit. Sell some first.")
	if s.barrels > 0 and total("powder") < s.barrels - count("swivel"): warn.append("Not enough magazines for all her guns.")
	if s.area + s.area_g > 0.0 and s.stand < 18.0: warn.append("Tender: she must shorten sail in a fresh wind.")
	if s.pull > 0.15: warn.append("Her sails stand too far %s, and she fights the rudder." % ("forward" if s.balance > 0.04 else "aft"))
	if s.bunks < s.hands + 2: warn.append("She has hammocks for %d, and needs %d just to sail." % [s.bunks, s.hands])
	if crew > s.bunks: warn.append("%d of your crew would have to sleep on deck, and will leave." % (crew - s.bunks))
	return [bad, warn]

# ---- ready-made ships ----------------------------------------------------------------------------------------------

static func make(name_: String, start: int, shape: Array, list: Array) -> ShipPlan:
	var p := ShipPlan.new()
	p.name = name_
	for i in shape.size(): p.half[start + i] = shape[i]
	for l in list:
		var i := {"t": l[0], "d": l[1], "x": l[2], "y": l[3]}
		if PARTS[l[0]].get("edge", false): i.y = p.edge_row(i.x, l[3] < MID, PARTS[l[0]].h)
		p.items.append(i)
	return p

static func presets() -> Array:
	return [
		make("Cutter", 13, [2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 2, 2, 1], [["helm", 0, 14, 6], ["gaff", 0, 20, 6], ["swivel", 0, 17, 0], ["swivel", 0, 17, 12],
			["six", 1, 18, 0], ["six", 1, 18, 12], ["six", 1, 19, 0], ["six", 1, 19, 12], ["magazine", 2, 20, 4], ["bunks", 1, 15, 4], ["bunks", 1, 15, 7], ["bunks", 1, 20, 4], ["stores", 2, 15, 4], ["stores", 2, 15, 7], ["cargo", 2, 18, 4], ["cargo", 2, 18, 7], ["ballast", 2, 15, 6], ["ballast", 2, 17, 6], ["ballast", 2, 19, 6]]),
		make("Brig", 10, [3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 3, 3, 2, 2, 1], [["helm", 0, 11, 6], ["square", 0, 16, 6], ["square", 0, 23, 6], ["boat", 0, 18, 6],
			["cabin", 1, 11, 5], ["six", 1, 15, 0], ["six", 1, 15, 12], ["six", 1, 18, 0], ["six", 1, 18, 12], ["six", 1, 21, 0], ["six", 1, 21, 12],
			["bunks", 1, 16, 5], ["bunks", 1, 18, 5], ["bunks", 1, 20, 5], ["bunks", 1, 22, 5], ["bunks", 1, 24, 5], ["bunks", 2, 24, 5],
			["stores", 2, 12, 3], ["stores", 2, 12, 7], ["stores", 2, 14, 3], ["stores", 2, 14, 7], ["cargo", 2, 17, 3], ["cargo", 2, 17, 7], ["cargo", 2, 19, 3], ["cargo", 2, 19, 7], ["magazine", 2, 21, 3],
			["ballast", 2, 13, 6], ["ballast", 2, 15, 6], ["ballast", 2, 17, 6], ["ballast", 2, 19, 6]]),
		make("Merchantman", 8, [4, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 4, 4, 3, 2], [["helm", 0, 9, 6], ["gaff", 0, 11, 6], ["great", 0, 18, 6], ["square", 0, 26, 6], ["boat", 0, 20, 6],
			["cabin", 1, 9, 5], ["galley", 1, 13, 5], ["six", 1, 15, 0], ["six", 1, 15, 12], ["six", 1, 22, 0], ["six", 1, 22, 12], ["bunks", 1, 16, 5], ["bunks", 1, 18, 5], ["bunks", 1, 20, 5], ["bunks", 1, 24, 5],
			["stores", 2, 9, 3], ["stores", 2, 9, 7], ["stores", 2, 11, 3], ["stores", 2, 11, 7], ["magazine", 2, 25, 3],
			["cargo", 2, 13, 2], ["cargo", 2, 13, 4], ["cargo", 2, 13, 7], ["cargo", 2, 13, 9], ["cargo", 2, 15, 2], ["cargo", 2, 15, 4], ["cargo", 2, 15, 7], ["cargo", 2, 15, 9], ["cargo", 2, 17, 2], ["cargo", 2, 17, 4], ["cargo", 2, 17, 7], ["cargo", 2, 17, 9],
			["cargo", 2, 19, 2], ["cargo", 2, 19, 4], ["cargo", 2, 19, 7], ["cargo", 2, 19, 9], ["ballast", 2, 13, 6], ["ballast", 2, 15, 6], ["ballast", 2, 17, 6], ["ballast", 2, 19, 6]]),
		make("Frigate", 4, [3, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 4, 4, 4, 3, 3, 2, 2, 1], [["helm", 0, 6, 6], ["square", 0, 10, 6], ["great", 0, 17, 6], ["great", 0, 24, 6], ["boat", 0, 12, 6], ["boat", 0, 19, 6],
			["cabin", 1, 5, 5], ["twelve", 1, 9, 0], ["twelve", 1, 9, 12], ["twelve", 1, 11, 0], ["twelve", 1, 11, 12], ["twelve", 1, 13, 0], ["twelve", 1, 13, 12], ["twelve", 1, 15, 0], ["twelve", 1, 15, 12], ["twelve", 1, 17, 0], ["twelve", 1, 17, 12], ["twelve", 1, 19, 0], ["twelve", 1, 19, 12], ["twelve", 1, 21, 0], ["twelve", 1, 21, 12],
			["galley", 1, 25, 5], ["surgery", 2, 24, 5], ["bunks", 2, 7, 3], ["bunks", 2, 7, 7], ["bunks", 2, 9, 3], ["bunks", 2, 9, 7], ["bunks", 2, 11, 3], ["bunks", 2, 11, 7], ["bunks", 2, 13, 3], ["bunks", 2, 13, 7], ["bunks", 2, 15, 3], ["bunks", 2, 15, 7],
			["stores", 2, 17, 3], ["stores", 2, 17, 7], ["stores", 2, 19, 3], ["stores", 2, 19, 7], ["stores", 2, 21, 3], ["magazine", 2, 21, 7], ["magazine", 2, 22, 5],
			["ballast", 2, 7, 6], ["ballast", 2, 9, 6], ["ballast", 2, 11, 6], ["ballast", 2, 13, 6], ["ballast", 2, 15, 6], ["ballast", 2, 17, 6], ["ballast", 2, 19, 6]]),
	]

## A clockwork hulk: no masts and no hammocks. Something inside her turns, and she goes.
static func clockwork() -> ShipPlan:
	return make("Clockwork hulk", 9, [3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 3, 2], [["helm", 0, 11, 6],
		["six", 1, 14, 0], ["six", 1, 14, 12], ["six", 1, 17, 0], ["six", 1, 17, 12], ["six", 1, 19, 0], ["six", 1, 19, 12],
		["workshop", 1, 14, 5], ["workshop", 1, 17, 5], ["magazine", 2, 14, 3], ["pump", 2, 20, 6], ["ballast", 2, 13, 6], ["ballast", 2, 15, 6]])
