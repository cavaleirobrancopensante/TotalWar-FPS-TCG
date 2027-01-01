extends Node
## Computer against computer, many times over: godot --headless res://modules/battles/fights.tscn
const OFF := [{"name": "Gaspar", "skill": 3}, {"name": "Mary Keane", "skill": 3}, {"name": "Ulf Strand", "skill": 3}]
static func ship(n: int, officers := OFF) -> BattleShip:
	var s := BattleShip.new()
	if n == 4:
		s.setup(ShipPlan.clockwork(), 12, 1.0, [])
		s.engine = 16000.0; s.fearless = true
	else:
		var p: ShipPlan = ShipPlan.presets()[n]
		s.setup(p, [14, 26, 24, 54][n], 1.0, officers)
	s.name = s.plan.name
	return s
func _ready() -> void:
	for o in OFF: print(o.name, " ", Cards.temper(o.name))
	for k in 4: print(ship(k).plan.name, " deck ", Cards.deck(ship(k).plan, OFF).map(func(c): return c[0]))
	for pair in [[1, 1], [0, 1], [1, 2], [1, 3], [0, 0], [2, 2], [3, 3], [1, 4], [3, 4]]:
		var r := {"won": 0, "lost": 0, "away": 0}
		var t := 0.0
		var ends := {}
		var crew := 0.0
		var hull := 0.0
		var t0 := Time.get_ticks_msec()
		for k in 40:
			var sim := BattleSim.new()
			sim.begin(ship(pair[0]), ship(pair[1]), 100 + k)
			r[sim.fight_out()] += 1
			t += sim.time
			var l := sim.b if sim.over == "won" else sim.a
			var w := l.foe
			var e := "sunk" if l.sunk else "struck" if l.struck else "-"
			ends[e] = ends.get(e, 0) + 1
			crew += float(w.crew) / w.crew0
			hull += w.hull / w.hull_max
			sim.finish()
		print("%s v %s  " % [ship(pair[0]).name, ship(pair[1]).name], r, "  %.0f s of sea, %.0f s of play  " % [t / 40, t / 120], ends, "  winner crew %d%% hull %d%%  %d ms each" % [crew * 2.5, hull * 2.5, (Time.get_ticks_msec() - t0) / 40])
	# do the odds we show tell the truth?
	Campaign.plan = ShipPlan.presets()[1]; Campaign.crew = 26; Campaign.hull_max = Campaign.plan.stats().strength; Campaign.hull = Campaign.hull_max
	Mods.of("captain").officers = [{"name": "Gaspar", "skill": 3, "hurt": 0.0}, {"name": "Mary Keane", "skill": 3, "hurt": 0.0}, {"name": "Ulf Strand", "skill": 3, "hurt": 0.0}]
	for e in [[0, 13, 2, 0.9], [1, 20, 2, 0.8], [1, 24, 4, 1.0], [1, 30, 4, 1.0], [2, 24, 3, 1.0], [3, 48, 3, 1.0], [4, 12, 3, 0.7], [4, 12, 3, 0.5]]:
		var f := {"ship": e[0], "crew": e[1], "skill": e[2], "hull": e[3], "name": "X"}
		var n := {"won": 0, "lost": 0, "away": 0}
		for k in 40:
			var sim := BattleSim.new()
			sim.begin(Mods.of("battles").our_ship(), Foes.ship(f), 500 + k)
			n[sim.fight_out()] += 1
			sim.finish()
		print(e, " shown ", Foes.run_chance(f), " real ", roundi(100.0 * n.won / maxf(1, n.won + n.lost)), " ", n)
	get_tree().quit()
