class_name BattleSim
extends RefCounted
## Two ships, the wind and everything in the air between them. Knows nothing about the screen, so the computer can also
## fight a battle out by itself in a moment.

const BALL := 105.0              # metres a second: slower than life, so that you can see it
var a: BattleShip
var b: BattleShip
var wind := Vector2(14, 0)
var rng := RandomNumberGenerator.new()
var balls: Array = []
var boarding := {}
var time := 0.0
var over := ""                   # "won", "lost", "away" (from a's side)
# what happened since the screen last looked
var news: Array = []             # [text, ship]
var played: Array = []           # [ship, card]
var bangs: Array = []            # ["gun"/"hit"/"splash"/"blast"/"chain"/"blades", world position, angle]
var _far := 0.0

func begin(a_: BattleShip, b_: BattleShip, seed_: int) -> void:
	a = a_; b = b_
	rng.seed = seed_
	a.sim = self; b.sim = self
	a.foe = b; b.foe = a
	wind = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(9.0, 22.0)
	# they meet with the wind across their path, neither upwind of the other
	var across := wind.angle() + PI / 2 * (1 if rng.randf() < 0.5 else -1)
	a.pos = -Vector2.from_angle(across) * 210.0
	b.pos = Vector2.from_angle(across) * 210.0
	a.heading = across; b.heading = across + PI
	a.v = 2.5; b.v = 2.5
	a.deal(rng); b.deal(rng)

func result() -> Dictionary:
	return {"over": over, "struck": b.struck, "sunk": b.sunk, "me_sunk": a.sunk, "crew": a.crew, "hull": clampf(a.hull / a.hull_max, 0.0, 1.0), "foe_crew": b.crew, "foe_hull": clampf(b.hull / b.hull_max, 0.0, 1.0)}

## Let go of everything that points at everything else.
func finish() -> void:
	balls.clear(); boarding = {}; played.clear(); news.clear()
	for s: BattleShip in [a, b]:
		if s: s.foe = null; s.sim = null; s.pilot = null
	a = null; b = null

func say(t: String, s: BattleShip) -> void: news.append([t.replace("The The ", "The ").replace("the The ", "the "), s])
func boom(s: BattleShip) -> void: bangs.append(["blast", s.pos, 0.0])

func step(h: float) -> void:
	if over != "": return
	time += h
	for s: BattleShip in [a, b]:
		if s.pilot: s.pilot.run(s, h, wind)
		s.step(h, wind)
	_bump(h)
	_fly(h)
	_deck_fight(h)
	var d := a.pos.distance_to(b.pos)
	_far = _far + h if d > 620.0 else 0.0
	if b.sunk or b.struck: over = "won"
	elif a.sunk or a.struck: over = "lost"
	elif _far > 12.0: over = "away"

func _bump(h: float) -> void:
	var d := b.pos - a.pos
	var near: float = (a.plan.stats(a.load_tons).length + b.plan.stats(b.load_tons).length) * 0.27
	if d.length() < near and d.length() > 0.1:
		var push := d.normalized() * (near - d.length()) * minf(1.0, h * 2.0) * 0.5
		a.pos -= push
		b.pos += push
		var hard := (a.velocity() - b.velocity()).length()
		if hard > 2.0:
			a.hull -= hard * 0.35 * h; b.hull -= hard * 0.35 * h
		a.v *= 1.0 - 0.25 * h; b.v *= 1.0 - 0.25 * h

func _fly(h: float) -> void:
	for q in balls.duplicate():
		if q.wait > 0.0:
			q.wait -= h
			if q.wait <= 0.0:
				var i: Dictionary = q.from.plan.items[q.gun]
				q.pos = q.from.to_world(Vector2(i.x + 0.5, i.y if i.y < ShipPlan.MID else i.y + ShipPlan.PARTS[i.t].h))
				bangs.append(["gun", q.pos, q.a])
			continue
		var t: BattleShip = q.from.foe
		var go := BALL * h
		var n := maxi(1, ceili(go / 1.2))
		for k in n:
			q.pos += q.vel * h / n
			var c := t.to_cell(q.pos)
			if t.plan.has_cell(int(floorf(c.x)), int(floorf(c.y))):
				t.take(q, c, q.vel.rotated(-t.heading).normalized())
				bangs.append(["chain" if q.kind == "chain" else "hit", q.pos, q.a])
				q.left = -1.0
				break
		q.left -= go
		if q.left <= 0.0:
			if q.left > -go - 0.5: bangs.append(["splash", q.pos, 0.0])
			balls.erase(q)

func _deck_fight(h: float) -> void:
	if boarding.is_empty(): return
	var x: BattleShip = boarding.by
	var y := x.foe
	if x.pos.distance_to(y.pos) > 70.0 or not x.alive() or not y.alive():
		boarding = {}
		return
	# the grapples drag them together
	x.v = lerpf(x.v, 0.0, h * 0.4); y.v = lerpf(y.v, 0.0, h * 0.4)
	x.pos = x.pos.move_toward(y.pos, h * 1.5 if x.pos.distance_to(y.pos) > 16.0 else 0.0)
	boarding.t += h
	if boarding.t < 1.6: return
	boarding.t = 0.0
	bangs.append(["blades", (x.pos + y.pos) * 0.5, 0.0])
	for p in [[x, y], [y, x]]:
		var s: BattleShip = p[0]
		var o: BattleShip = p[1]
		var hit := s.crew * (0.35 + s.morale / 150.0) * 0.055 * rng.randf_range(0.5, 1.5) * (1.15 if s == x else 1.0) + s.plan.count("swivel") * 0.06
		var n := int(hit) + int(rng.randf() < hit - int(hit))
		if n > 0: o.lose_crew(n)

## Both ships in the hands of the computer, to the end or for six minutes of sea time at most.
func fight_out(limit := 600.0) -> String:
	for s: BattleShip in [a, b]:
		if s.pilot == null: s.pilot = BattlePilot.new()
	while over == "" and time < limit: step(0.1)
	if over == "": over = "away"
	return over
