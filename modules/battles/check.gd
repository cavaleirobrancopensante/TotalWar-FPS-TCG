extends RefCounted
## Run by test/check.tscn.
func run(t: Node) -> bool:
	var C := Campaign
	var M: GameModule = Mods.of("battles")
	C.begin({"homeland": 1, "captain": "T", "ship": "S", "seed": 21, "difficulty": 1, "ironman": false})
	# battles in the campaign
	var rr := RandomNumberGenerator.new()
	var kinds_met := {}
	for k in 300:
		C.hours = (59 + k) * 24.0
		var fe := Foes.meet(rr)
		kinds_met[fe.kind + str(fe.ship)] = kinds_met.get(fe.kind + str(fe.ship), 0) + 1
		t.ok(fe.crew > 0 and fe.gold > 0 and Foes.plan_of(fe).problems().size() == 2, "a sound enemy")
	print("met ", kinds_met)
	var e1 := {"kind": "pirate", "ship": 1, "skill": 3, "crew": 20, "name": "The Magpie", "hull": 0.9, "gold": 90, "good": "Wine", "tons": 9, "toll": 40, "seed": 5, "text": ""}
	M.meet(e1)
	var d: Dictionary = C.saves()[0]
	C.load_save(d)
	t.ok(C.pending.get("foe", {}).get("name", "") == "The Magpie", "an enemy waits for you after loading")
	d.pending = {"id": "enemy", "foe": e1}; d.erase("modules"); d.officers = [{"name": "Old Tom", "skill": 4, "hurt": 0.0}, {"name": "A", "skill": 1, "hurt": 0.0}, {"name": "B", "skill": 1, "hurt": 0.0}]
	C.load_save(d)
	t.ok(not C.pending.is_empty() and Mods.of("captain").officers[0].name == "Old Tom", "a save from 0.3 still opens")
	var g1 := C.gold
	var o1: Dictionary = M.after_battle(e1, {"over": "won", "struck": true, "sunk": false, "me_sunk": false, "crew": 15, "hull": 0.5, "foe_crew": 6, "foe_hull": 0.4})
	t.ok(o1.prize and C.gold == g1 + 90 and C.cargo.get("Wine", 0) == 9 and C.crew == 15 and C.pending.is_empty(), "plunder")
	M.take_prize({"ship": 3, "name": "X", "kind": "heir", "hull": 1.0}, {"foe_hull": 0.5})
	t.ok(C.plan.name == "Frigate" and C.cargo_tons() <= C.plan.stats().cargo, "a prize becomes your ship")
	C.crew = 20
	o1 = M.after_battle(e1, {"over": "lost", "struck": false, "sunk": false, "me_sunk": false, "crew": 9, "hull": 0.3, "foe_crew": 6, "foe_hull": 0.4})
	t.ok(C.running and C.crew == 9 and C.cargo.is_empty(), "striking is not the end")
	o1 = M.after_battle(e1, {"over": "lost", "struck": false, "sunk": false, "me_sunk": true, "crew": 9, "hull": 0.0, "foe_crew": 6, "foe_hull": 0.4})
	t.ok(o1.is_empty() and C.running and C.in_port() == C.home_site, "sunk: washed ashore")
	for c in Cards.ALL:          # every card can be played
		var s1 := BattleShip.new(); s1.setup(ShipPlan.presets()[3], 50, 0.5, [])
		var s2 := BattleShip.new(); s2.setup(ShipPlan.presets()[3], 50, 0.5, [])
		var sm := BattleSim.new(); sm.begin(s1, s2, 3)
		s1.pos = s2.pos + Vector2(20, 0); s1.command = 6.0
		s1.hand = [[c, "x", -1]]
		t.ok(s1.play(0), "card " + c)
		for k in 50: sm.step(0.1)
		sm.finish()
	C.delete_save(C.id)
	return true
