class_name BattlePilot
extends RefCounted
## The computer captain: keeps her broadside to you at a good range, fires when it bears, and plays her cards.

var think := 0.0
var care := 1.0                  # how soon he gives up and runs
var _tack := 1.0
var _tack_t := 0.0

func run(s: BattleShip, h: float, wind: Vector2) -> void:
	var f := s.foe
	var to := f.pos - s.pos
	var dist := to.length()
	var port := s.to_cell(f.pos).y < s.mid().y
	_tack_t -= h
	var want := 0.0
	var flee := (s.morale < 24.0 * care or s.hull < s.hull_max * 0.22) and not s.fearless and f.hull > f.hull_max * 0.25
	var reach := maxf(70.0, s.reach() * 0.62)
	for c in s.hand:             # with boarders in hand and the better crew, close in
		if c[0] == "board" and s.crew > f.crew * 1.25 and not f.fearless: reach = 25.0
	if flee: want = to.angle() + PI
	else:
		# sail so that she lies on our loaded side, closing or opening to the range we like
		var side := port if s.loaded(port) > 0 or s.ready_part(port) >= s.ready_part(not port) - 0.25 else not port
		var lead := clampf((dist - reach) / reach, -0.9, 1.0) * 1.25
		want = to.angle() + (PI / 2 - lead) * (1.0 if side else -1.0)
	# no ship sails into the wind: beat towards it instead
	if s.engine <= 0.0:
		var eye := wind.angle() + PI
		var close := deg_to_rad(50.0 if s.plan.stats(s.load_tons).area_g > s.plan.stats(s.load_tons).area else 76.0)
		var d := angle_difference(eye, want)
		if absf(d) < close:
			if _tack_t <= 0.0:
				_tack = signf(d) if d != 0.0 else 1.0
				_tack_t = 28.0
			want = eye + close * _tack
	s.rudder = clampf(angle_difference(s.heading, want) * 2.2 - s.turn * 6.0, -1.0, 1.0)
	s.sail = 1.0 if dist > 60.0 or flee else 0.55
	for p in [true, false]:
		if s.loaded(p) > 0 and s.bears(p, f.pos) and dist < s.reach() * 0.95 and s.ready_part(p) >= 1.0: s.fire(p)
	think -= h
	if think > 0.0: return
	think = s.sim.rng.randf_range(1.6, 3.2)
	var best := -1
	var score := 0.9
	for k in s.hand.size():
		if s.can_play(s.hand[k]) != "": continue
		var v := worth(s, s.hand[k][0], dist)
		if v > score: score = v; best = k
	if best >= 0: s.play(best)

func worth(s: BattleShip, c: String, dist: float) -> float:
	var f := s.foe
	var near := dist < s.reach()
	var soon := maxf(s.ready_part(true), s.ready_part(false)) > 0.6
	match c:
		"double": return 3.0 if near and soon and dist < s.reach() * 0.7 else 0.0
		"aimed", "rake": return 2.2 if near and soon else 0.0
		"chain": return 1.8 if near and soon and f.rig > 0.5 and f.engine <= 0.0 else 0.0
		"grape": return 2.4 if soon and dist < s.reach() * 0.45 and not f.fearless else 0.0
		"runout": return 3.0 if near and s.ready_part(true) < 0.5 and s.ready_part(false) < 0.5 else 0.0
		"volley": return 1.6
		"pray", "rally": return 3.0 if s.morale < 55.0 else 0.0
		"wounds": return 2.0 if s.wounded >= 2 else 0.0
		"plug": return 2.4 if s.hull < s.hull_max - 14.0 else 0.0
		"pumps": return 2.8 if s.leaks + s.fires * 2 >= 3 else 0.0
		"rations", "orders": return 1.5
		"wind": return 1.1 if dist > s.reach() else 0.0
		"allhands": return 1.7 if near else 0.0
		"helm": return 1.3 if absf(s.rudder) > 0.9 and dist < 300.0 else 0.0
		"tow": return 1.4 if near and not s.bears(true, f.pos) and not s.bears(false, f.pos) else 0.0
		"jury": return 1.6 if s.rig < 0.7 else 0.0
		"board": return 4.0 if s.crew * (0.4 + s.morale / 160.0) > f.crew * (0.4 + f.morale / 160.0) * 1.1 else 0.0
	return 0.0
