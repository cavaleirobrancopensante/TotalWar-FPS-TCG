extends RefCounted
## Run by test/check.tscn.
func run(t: Node) -> bool:
	var C := Campaign
	var M: GameModule = Mods.of("shipyard")
	C.begin({"homeland": 1, "captain": "T", "ship": "S", "seed": 31, "difficulty": 1, "ironman": false})
	# the yard
	C.gold = 2000
	var r: Dictionary = ShipPlan.presets()[2].refit_cost(C.plan)
	M.refit(ShipPlan.presets()[2], r.gold, r.days)
	var t1 := C.hours
	for i in 4000:
		if C.week_left <= 0.0: break
		C.pending = {}
		C._process(1.0 / 60.0)
	t.ok(C.plan.name == "Merchantman" and absf((C.hours - t1) / 24.0 - r.days) < 0.1, "the yard takes its days")
	print("merchantman refit ", r)
	# the sea trial: every ready-made ship can get round the buoys with a simple helmsman
	for p: ShipPlan in ShipPlan.presets():
		var tr := SeaTrial.new()
		tr.plan = p
		tr.size = Vector2(1600, 900)
		t.add_child(tr)
		tr.set_process(false)
		var n := 0
		while tr._next < 4 and n < 40000:
			n += 1
			var want: float = (tr._buoys[tr._next] - tr.pos).angle()
			var wd := tr.wind.angle() + PI
			if absf(angle_difference(want, wd)) < deg_to_rad(72 if p.name != "Cutter" else 50): want = wd + deg_to_rad(74 if p.name != "Cutter" else 52) * (1.0 if int(n / 4200) % 2 == 0 else -1.0)
			tr.rudder = clampf(angle_difference(tr.heading, want) * 2.5, -1.0, 1.0)
			tr.step(1.0 / 15.0)
			tr._race(1.0 / 15.0)
		print("trial ", p.name, " ", SeaTrial._mmss(tr._clock), " buoys ", tr._next)
		t.ok(tr._next == 4, "round the buoys: " + p.name)
		tr.queue_free()
	C.delete_save(C.id)
	return true
