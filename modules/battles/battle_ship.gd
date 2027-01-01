class_name BattleShip
extends RefCounted
## One ship in a fight: her sailing, guns, damage, crew and cards. Player and computer ships follow exactly the same rules.

const GUN := {"swivel": [1.2, 80.0, 7.0, 1], "six": [3.0, 250.0, 13.0, 2], "twelve": [6.0, 330.0, 19.0, 3]}     # damage, range, seconds to load, gunners
var name := ""
var plan: ShipPlan
var load_tons := 20.0
var engine := 0.0                # newtons from a machine, for ships that need no wind
var crew := 20
var crew0 := 20
var hull := 100.0
var hull_max := 100.0
var rig := 1.0
var morale := 100.0
var fearless := false            # clockwork does not lose heart
var pos := Vector2.ZERO
var heading := 0.0
var v := 0.0
var turn := 0.0
var sail := 1.0
var rudder := 0.0
var yard := 0.0
var guns: Array = []             # {item, port, kind, t}
var hp: Array = []
var leaks := 0
var fires := 0
var fx := {}                     # name -> seconds left
var shot := ""                   # special shot for the next broadside
var struck := false
var sunk := false
var away := false
var holes: Array = []
var wounded := 0
# cards
var pile: Array = []
var hand: Array = []
var spent: Array = []
var command := 2.0
var command_max := 5.0
var draw_in := 2.0
var pilot: BattlePilot           # the computer captain, or null
var foe: BattleShip
var sim: BattleSim

func setup(plan_: ShipPlan, crew_: int, hull_part: float, officers: Array, load_ := 20.0) -> void:
	plan = plan_
	load_tons = load_
	crew = crew_; crew0 = maxi(1, crew_)
	hull_max = plan.stats(load_tons).strength
	hull = hull_max * hull_part
	for k in plan.items.size():
		var i: Dictionary = plan.items[k]
		hp.append(14.0 if i.t == "cabin" else 9.0)
		if GUN.has(i.t): guns.append({"item": k, "port": i.y < ShipPlan.MID, "kind": i.t, "t": 0.0})
	pile = Cards.deck(plan, officers)
	if plan.count("cabin") > 0: command_max = 6.0

func deal(r: RandomNumberGenerator) -> void:
	_shuffle(pile, r)
	for k in 4: draw()

func _shuffle(a: Array, r: RandomNumberGenerator) -> void:
	for k in range(a.size() - 1, 0, -1):
		var j := r.randi() % (k + 1)
		var t = a[k]; a[k] = a[j]; a[j] = t

func draw() -> void:
	if hand.size() >= 6: return
	if pile.is_empty():
		pile = spent
		spent = []
		_shuffle(pile, sim.rng)
	if not pile.is_empty(): hand.append(pile.pop_back())

func alive() -> bool: return not struck and not sunk and not away

func mid() -> Vector2: return Vector2((plan.first_col() + plan.last_col() + 1) * 0.5, ShipPlan.MID + 0.5)
func to_world(cell: Vector2) -> Vector2: return pos + ((cell - mid()) * ShipPlan.CELL).rotated(heading)
func to_cell(w: Vector2) -> Vector2: return (w - pos).rotated(-heading) / ShipPlan.CELL + mid()
func velocity() -> Vector2: return Vector2.from_angle(heading) * v

# ---- sailing -------------------------------------------------------------------------------------------------------

func step(h: float, wind: Vector2) -> void:
	var s := plan.stats(load_tons)
	for k in fx.keys():
		fx[k] -= h
		if fx[k] <= 0.0: fx.erase(k)
	var off := rad_to_deg(PI - absf(angle_difference(heading, wind.angle())))
	var hands := clampf(float(crew) / maxf(1.0, s.hands), 0.35, 1.0)
	var f := plan.thrust(s, wind.length(), off, sail) * (0.12 + 0.88 * rig) * hands * (1.35 if fx.has("wind") else 1.0) + engine * sail * clampf(hull / hull_max * 1.6, 0.3, 1.0)
	f -= plan.resistance(s, absf(v)) * signf(v) + absf(turn) * v * s.mass * 120.0
	if engine <= 0.0 and off < 50.0 and sail > 0.1: f -= 0.0265 * wind.length_squared() * (s.area + s.area_g * 0.3) * sail * rig
	v = clampf(v + f / (s.mass * 1150.0) * h, -1.0, 14.0)
	var best: float = maxf(s.best, 7.0) / 1.944
	var rate: float = TAU / s.circle * clampf(absf(v) / (best * 0.7), 0.10, 1.15) * (2.0 if fx.has("helm") else 1.0) * (0.5 if _dead("helm") else 1.0)
	turn = lerpf(turn, rudder * rate * (1.0 if v >= -0.1 else -1.0), 1.0 - exp(-h * 0.45))
	if fx.has("tow"): heading = wrapf(heading + fx_tow * h, -PI, PI)
	heading = wrapf(heading + turn * h, -PI, PI)
	pos += velocity() * h + wind / 1.944 * 0.008 * h
	var w := wrapf(wind.angle() - heading, -PI, PI)
	yard = lerp_angle(yard, clampf(w * 0.55, -1.0, 1.0), 1.0 - exp(-h * 0.4))
	# guns
	var need := 0
	for g in guns: need += GUN[g.kind][3]
	var speed := clampf(float(crew) / maxf(1.0, need * 0.5 + 2.0), 0.3, 1.0) * (1.5 if fx.has("allhands") else 1.0)
	for g in guns: g.t = maxf(0.0, g.t - h * speed)
	# water and fire
	if leaks > 0:
		hull -= leaks * 0.055 * h
		if sim.rng.randf() < h * 0.022 * minf(1.0, crew / 12.0): leaks -= 1
	if fires > 0:
		hull -= fires * 0.20 * h
		lose_heart(fires * 0.35 * h)
		if sim.rng.randf() < h * 0.075: fires -= 1
		elif sim.rng.randf() < h * 0.012: fires += 1
	if not fearless: morale = minf(100.0, morale + 0.16 * h)
	# cards
	command = minf(command_max, command + h / 7.5)
	draw_in -= h
	if draw_in <= 0.0:
		draw_in = 9.0
		draw()
	if hull <= 0.0 and not sunk:
		sunk = true
		sim.say("The %s goes down." % name, self)
	elif (morale <= 0.0 or crew <= 2) and not struck and not fearless:
		struck = true
		sim.say("The %s strikes her colours." % name, self)

var fx_tow := 0.0

func _dead(t: String) -> bool:
	for k in plan.items.size():
		if plan.items[k].t == t and hp[k] > 0.0: return false
	return true

# ---- guns ----------------------------------------------------------------------------------------------------------

func loaded(port: bool) -> int:
	var n := 0
	for g in guns:
		if g.port == port and g.t <= 0.0 and hp[g.item] > 0.0 and g.kind != "swivel": n += 1
	return n

func ready_part(port: bool) -> float:     # how far the slowest gun of this side is loaded, 0..1
	var worst := 1.0
	var any := false
	for g in guns:
		if g.port == port and hp[g.item] > 0.0 and g.kind != "swivel":
			any = true
			worst = minf(worst, 1.0 - g.t / GUN[g.kind][2])
	return worst if any else 0.0

func reach() -> float:
	var r := 0.0
	for g in guns:
		if hp[g.item] > 0.0 and g.kind != "swivel": r = maxf(r, GUN[g.kind][1])
	return r * {"double": 0.75, "grape": 0.5}.get(shot, 1.0)

## Is the enemy inside the arc this side can fire into?
func bears(port: bool, w: Vector2) -> bool:
	var beam := heading + (-PI / 2 if port else PI / 2)
	return absf(angle_difference(beam, (w - pos).angle())) < deg_to_rad(33.0)

func fire(port: bool) -> int:
	var n := 0
	var beam := heading + (-PI / 2 if port else PI / 2)
	var skill := 0.55 if shot == "aimed" else 1.0
	for g in guns:
		if g.port != port or g.t > 0.0 or hp[g.item] <= 0.0 or g.kind == "swivel": continue
		var d: Array = GUN[g.kind]
		var i: Dictionary = plan.items[g.item]
		var from := to_world(Vector2(i.x + 0.5, i.y if port else i.y + ShipPlan.PARTS[i.t].h))
		var at := beam
		if foe and bears(port, foe.pos):
			var t := from.distance_to(foe.pos) / BattleSim.BALL
			var aim := foe.to_world(foe.mid() + Vector2(sim.rng.randf_range(-0.36, 0.36) * (foe.plan.last_col() - foe.plan.first_col()), 0)) + foe.velocity() * t
			at = (aim - from).angle()
		at += sim.rng.randfn(0.0, deg_to_rad(3.6) * skill)
		var rng_: float = d[1] * {"double": 0.75, "grape": 0.5}.get(shot, 1.0) * sim.rng.randf_range(0.96, 1.06)
		sim.balls.append({"wait": n * 0.34 + sim.rng.randf() * 0.25, "pos": from, "gun": g.item, "a": at, "vel": Vector2.from_angle(at) * BattleSim.BALL, "left": rng_, "dmg": d[0] * (2.0 if shot == "double" else 1.0), "kind": shot, "from": self})
		g.t = d[2]
		n += 1
	if n > 0: shot = ""
	return n

func lose_heart(x: float) -> void:
	if fearless: return
	morale = maxf(0.0, morale - x * (0.5 if fx.has("pray") else 1.0))

func lose_crew(n: int) -> void:
	n = mini(n, crew)
	crew -= n
	wounded += n
	lose_heart(n * 62.0 / crew0)

## A ball has come aboard at this cell, travelling in this direction (in ship's cells).
func take(ball: Dictionary, cell: Vector2, dir: Vector2) -> void:
	var r := sim.rng
	match ball.kind:
		"chain":
			rig = maxf(0.0, rig - ball.dmg * 0.017)
			lose_heart(1.0)
			return
		"grape":
			if r.randf() < 0.28 * ball.dmg / 3.0 + 0.16: lose_crew(1 + int(r.randf() < 0.3))
			hull -= ball.dmg * 0.15
			return
	hull -= ball.dmg
	holes.append(cell)
	if holes.size() > 40: holes.pop_front()
	lose_heart(ball.dmg / hull_max * 88.0)
	if ball.kind == "rake" or r.randf() < 0.13: leaks += 1
	if r.randf() < 0.035: fires += 1
	if r.randf() < 0.05: rig = maxf(0.0, rig - 0.04)
	# it goes on through her: a shot along the deck does far more harm than one across it
	var power: float = ball.dmg * 2.2
	var p := cell
	for k in 14:
		if not plan.has_cell(int(floorf(p.x)), int(floorf(p.y))): break
		if r.randf() < 0.055: lose_crew(1)
		for q in plan.items.size():
			if hp[q] <= 0.0 or plan.items[q].d == 2 and r.randf() < 0.75: continue
			if plan.rect_of(plan.items[q]).has_point(Vector2i(p.floor())) and r.randf() < 0.4:
				var bite := minf(power, r.randf_range(2.0, 5.5))
				hp[q] -= bite
				power -= bite
				if hp[q] <= 0.0: _broken(q)
		if power <= 0.0: break
		p += dir

func _broken(q: int) -> void:
	var t: String = plan.items[q].t
	lose_heart(2.0)
	if ShipPlan.PARTS[t].has("area"): rig = maxf(0.0, rig - 0.3)
	sim.say("%s: %s destroyed" % [name, ShipPlan.PARTS[t].name.to_lower()], self)
	for a in [pile, hand, spent]:
		for c in a.duplicate():
			if c[2] == q: a.erase(c)
	if t == "magazine" and sim.rng.randf() < 0.3:
		hull -= 26.0
		fires += 2
		lose_heart(20.0)
		sim.boom(self)
		sim.say("The %s's magazine goes up!" % name, self)

# ---- cards ---------------------------------------------------------------------------------------------------------

func can_play(c: Array) -> String:
	var d: Dictionary = Cards.ALL[c[0]]
	if command + 0.001 < d.cost: return "Not enough command yet."
	var away_ := pos.distance_to(foe.pos)
	if c[0] == "board" and away_ > 45.0: return "She is %d metres away. Get within 45." % int(away_)
	if c[0] == "board" and foe.fearless: return "There is nobody aboard her to fight."
	if c[0] == "volley" and away_ > 90.0: return "She is %d metres away. Get within 90." % int(away_)
	if c[0] in ["double", "chain", "grape", "aimed", "rake"] and shot != "": return "The guns are already loaded with something special."
	if c[0] == "board" and not sim.boarding.is_empty(): return "You are already fighting on her deck."
	return ""

func play(k: int) -> bool:
	var c: Array = hand[k]
	if can_play(c) != "": return false
	hand.remove_at(k)
	spent.append(c)
	command -= Cards.ALL[c[0]].cost
	if Cards.ALL[c[0]].has("play"): Cards.ALL[c[0]].play.call(self)
	match c[0]:
		"helm": fx.helm = 10.0
		"aback": v *= 0.3
		"double", "chain", "grape", "aimed", "rake": shot = c[0]
		"runout": for g in guns: g.t = 0.0
		"volley":
			for q in maxi(1, plan.count("swivel") / 2):
				if sim.rng.randf() < 0.75: foe.lose_crew(1)
		"pray":
			morale = minf(100.0, morale + 20.0)
			fx.pray = 15.0
		"wounds":
			var n := mini(3, wounded)
			crew += n
			wounded -= n
		"plug":
			hull = minf(hull_max, hull + 12.0)
			leaks = maxi(0, leaks - 2)
		"pumps": leaks = 0; fires = 0
		"rations": morale = minf(100.0, morale + 8.0); draw()
		"orders": command = minf(command_max, command + 2.0)
		"wind": fx.wind = 15.0
		"tow":
			var to := (foe.pos - pos).angle()
			var a := angle_difference(heading, to + PI / 2)
			var b := angle_difference(heading, to - PI / 2)
			fx_tow = clampf(a if absf(a) < absf(b) else b, -PI / 2, PI / 2) / 6.0
			fx.tow = 6.0
		"allhands": fx.allhands = 15.0
		"jury": rig = minf(1.0, rig + 0.25)
		"rally": morale = minf(100.0, morale + (30.0 if morale < 40.0 else 15.0))
		"board": sim.boarding = {"by": self, "t": 0.0}
	sim.played.append([self, c])
	return true
