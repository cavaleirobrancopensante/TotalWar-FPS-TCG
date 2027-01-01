class_name Foes
## Who you may meet at sea, and what you can take from them.

const PIRATES := ["Black Annie", "Widow's Son", "The Magpie", "Sans Pitié", "Red Duchess", "Lucky Devil", "Boca Negra", "The Long Debt"]
const EAGLES := ["Imperator", "Lawful Authority", "Marshal Brandt", "The Regency", "Golden Eagle", "Concordia"]

## An enemy to suit the captain: stronger ones come as the years pass and the ship grows.
static func meet(r: RandomNumberGenerator) -> Dictionary:
	var C := Campaign
	var might := power(C.plan, C.crew, C.hull / C.hull_max)
	var days := C.hours / 24.0 - 59.0
	var near := ""
	for i in C.sites.size():
		if C.kinds[i] in ["heir", "clockwork"] and Geo.km(C.site_pos(i), C.pos) < 700.0: near = C.kinds[i]; break
	var roll := r.randf()
	var e := {}
	if near == "clockwork" and roll < 0.6 or roll < 0.08 and days > 60:
		e = {"kind": "clockwork", "ship": 4, "crew": 12, "skill": 3, "name": "Clockwork hulk", "hull": r.randf_range(0.45, 0.7),
			"text": "It makes no answer to your signals. There are no masts and nobody on deck, only a wake too straight for any helmsman, and a sound like a mill."}
	elif near == "heir" and roll < 0.5:
		e = {"kind": "heir", "ship": 3 if might > 60 and r.randf() < 0.5 else 1, "skill": 4, "name": EAGLES[r.randi() % EAGLES.size()], "hull": 1.0,
			"text": "She flies the imperial eagle and signals you to heave to. All ships in these waters, she says, owe the empire a tenth of what they carry."}
	else:
		var s := 0 if might < 26 or r.randf() < 0.35 else 1
		if might > 75 and days > 120 and r.randf() < 0.35: s = 3
		e = {"kind": "pirate", "ship": s, "skill": r.randi_range(1, 4), "name": PIRATES[r.randi() % PIRATES.size()], "hull": r.randf_range(0.75, 1.0),
			"text": "She came out from behind the headland with no colours at all, and she has altered course towards you twice."}
	if not e.has("crew"): e.crew = roundi([13, 24, 24, 48][e.ship] * r.randf_range(0.8, 1.15) * [0.8, 1.0, 1.15][C.difficulty])
	e.hull *= [0.85, 1.0, 1.1][C.difficulty]
	e.gold = roundi([35, 80, 110, 190, 70][e.ship] * r.randf_range(0.7, 1.4))
	e.good = Trade.GOODS.keys()[r.randi() % Trade.GOODS.size()]
	e.tons = r.randi_range(2, [8, 18, 60, 20, 12][e.ship])
	e.toll = clampi(roundi(C.gold * r.randf_range(0.15, 0.35)), 10, 400)
	e.seed = r.randi() % 1000000
	return e

## Her name as a title: "The Red Duchess", but never "The The Magpie".
static func called(e: Dictionary) -> String:
	return e.name if e.name.begins_with("The ") else "A clockwork hulk" if e.kind == "clockwork" else "The " + e.name

## The same inside a sentence.
static func said(e: Dictionary) -> String:
	return "the " + e.name.trim_prefix("The ") if e.kind != "clockwork" else "the clockwork hulk"

static func plan_of(e: Dictionary) -> ShipPlan: return ShipPlan.clockwork() if int(e.ship) == 4 else ShipPlan.presets()[int(e.ship)]

static func ship(e: Dictionary) -> BattleShip:
	var s := BattleShip.new()
	var sk := int(e.skill)
	s.setup(plan_of(e), int(e.crew), e.hull, [] if int(e.ship) == 4 else [{"name": "Mate", "skill": sk}, {"name": "Gunner", "skill": sk}, {"name": "Marine", "skill": sk}].slice(0, clampi(sk, 1, 3)))
	s.name = e.name
	s.pilot = BattlePilot.new()
	if int(e.ship) == 4:
		s.engine = 15000.0
		s.fearless = true
	return s

## A rough measure of strength: weight of guns, hull and hands.
static func power(p: ShipPlan, crew: int, hull: float) -> float:
	var s := p.stats()
	var guns := 0.0
	for i in p.items:
		if BattleShip.GUN.has(i.t): guns += BattleShip.GUN[i.t][0] / BattleShip.GUN[i.t][2] * 10.0
	return sqrt(maxf(2.0, guns) * s.strength * hull * 0.5) * clampf(0.45 + 0.55 * crew / maxf(6.0, s.hands + s.gunners * 0.7), 0.4, 1.1)

## Chances of getting away, in 100.
static func run_chance(e: Dictionary) -> int:
	var C := Campaign
	var w := C.wind(C.pos).length()
	var fast: float = C.plan.speed(w, 110, C.load_tons()) * (0.6 + 0.4 * C.hull / C.hull_max)
	var slow := 5.5 if int(e.ship) == 4 else plan_of(e).speed(w, 110, 20.0)
	return clampi(roundi(50.0 + (fast - slow) * 14.0), 8, 94)
