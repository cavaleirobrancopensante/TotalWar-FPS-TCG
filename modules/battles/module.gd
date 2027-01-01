class_name BattlesModule
extends GameModule
## Enemies at sea, and the battles with them. Who they are is in foes.gd, the cards in cards.gd, the fight in battle_sim.gd.

var _s: SeaScreen

func needs() -> Array: return ["captain"]

func setup() -> void:
	Sound.MOODS.merge({"battle": ["crown_battle", "crown_battle_12", "crown_battle_2"], "won": ["win_crown"]})
	# a word for the stories: {"fight": {"ship": 1, "skill": 3, "name": "Imperator"}}
	if Mods.has("stories"):
		Mods.of("stories").effects.fight = func(x):
			var e := Foes.meet(Campaign._rng)
			e.merge({"kind": "pirate", "text": "There is nothing left to say, and she has run out her guns.", "crew": [13, 24, 24, 48, 12][int(x.ship)]}, true)
			e.merge(x, true)
			Mods.of("stories").next = {"mod": id, "foe": e}
			return ""

func weight(in_port: bool) -> float: return 0.42 if not in_port and Campaign.hours > 62 * 24 else 0.0
func happen(_in_port: bool) -> void: meet(Foes.meet(Campaign._rng))

func meet(e: Dictionary) -> void:
	Campaign.ask({"mod": id, "foe": e})
	Campaign.put_again()

func reopen(p: Dictionary) -> bool:
	if p.get("mod", "") != id and p.get("id", "") != "enemy": return false        # "id" in saves from before 0.4
	if _s: _enemy(p.foe)
	return true

func our_ship() -> BattleShip:
	var s := BattleShip.new()
	s.setup(Campaign.plan, Campaign.crew, Campaign.hull / Campaign.hull_max, Mods.of("captain").officers, Campaign.load_tons())
	s.name = Campaign.ship_name
	return s

## Running, paying, or nothing at all. Returns what happened, or "" when it comes to a fight.
func slip_away(e: Dictionary) -> String:
	if Campaign._rng.randf() * 100.0 >= Foes.run_chance(e): return ""
	Campaign.settled()
	Campaign.note("The %s shows %s her stern." % [Campaign.ship_name, Foes.said(e)], "plain")
	return "By dark there is nothing behind you but your own wake."

func pay_toll(e: Dictionary) -> String:
	Campaign.gold = maxi(0, Campaign.gold - int(e.toll))
	Campaign.settled()
	Campaign.note("You pay %s %d crowns to let you pass." % [Foes.said(e), int(e.toll)], "warn")
	return "The money goes across in a bucket on a line. They count it twice, and let you go."

## After a battle: what is left of us, what we may take, and whether it was the end.
func after_battle(e: Dictionary, r: Dictionary) -> Dictionary:
	Campaign.crew = int(r.crew)
	Campaign.hull = maxf(1.0, Campaign.hull_max * r.hull)
	var out := {"title": "", "text": "", "prize": false}
	match r.over:
		"won":
			Campaign.gold += int(e.gold)
			var t := mini(int(e.tons), Campaign.plan.stats(Campaign.load_tons()).cargo - Campaign.cargo_tons())
			if t > 0 and not r.sunk: Campaign.cargo[e.good] = Campaign.cargo.get(e.good, 0) + t
			elif r.sunk: t = 0
			out.title = "She is yours" if r.struck else "She is gone"
			out.text = "You take %d crowns%s out of %s." % [int(e.gold), " and %d tonnes of %s" % [t, e.good.to_lower()] if t > 0 else "", Foes.said(e)] if r.struck else "Boats pick up what floats: %d crowns in a sealed chest, and a few men glad to be taken." % int(e.gold)
			out.prize = r.struck and int(e.ship) < 4
			if int(e.ship) == 4 and not Campaign.known.has("boiler") and Campaign._rng.randf() < 0.45:
				Campaign.known.boiler = Campaign.hours
				out.text += " Wedged in the wreckage is a boiler, whole. Your carpenter will not leave it alone."
			for o in Mods.of("captain").officers:
				if o.hurt <= 0.0: Mods.of("captain").learn(o, 0.35)
			Campaign.note("Victory over %s." % Foes.said(e), "find")
		"away":
			out.title = "Out of sight"
			out.text = "The distance opens, the light goes, and neither of you finds the other again."
			Campaign.note("The %s and %s lose each other." % [Campaign.ship_name, Foes.said(e)], "plain")
		"lost":
			for o in Mods.of("captain").officers:
				if Campaign._rng.randf() < 0.4: o.hurt = 24.0 * 30
			if r.me_sunk or Campaign.crew < 5:
				Campaign.pending = {}
				Campaign._lost("The %s fights until there is no ship left to fight with." % Campaign.ship_name)
				return {}
			out.title = "Struck"
			out.text = "They take the strongbox, the cargo and the best of the rigging, and leave you the ship, because she is not worth the towing."
			Campaign.gold = Campaign.gold / 4
			Campaign.cargo = {}
			Campaign.hull = maxf(Campaign.hull * 0.8, Campaign.hull_max * 0.15)
			Campaign.note("The %s strikes to %s." % [Campaign.ship_name, Foes.said(e)], "warn")
	Campaign.settled()
	return out

func prize_money(e: Dictionary) -> int: return roundi(Foes.plan_of(e).cost() * 0.16 * (0.4 + 0.6 * e.hull))

## Move across to the ship you have beaten. She is battered, and your own goes to the bottom or to the scavengers.
func take_prize(e: Dictionary, r: Dictionary) -> void:
	Campaign.plan = Foes.plan_of(e).copy()
	Campaign.hull_max = Campaign.plan.stats().strength
	Campaign.hull = maxf(Campaign.hull_max * 0.25, Campaign.hull_max * r.foe_hull)
	Campaign.food = minf(Campaign.food, Campaign.plan.stats().food)
	Campaign.crew = mini(Campaign.crew, Campaign.plan.stats().bunks)
	while Campaign.cargo_tons() > Campaign.plan.stats().cargo and Campaign.cargo.size() > 0:
		var g: String = Campaign.cargo.keys()[0]
		Campaign.cargo[g] -= 1
		if Campaign.cargo[g] <= 0: Campaign.cargo.erase(g)
	Campaign.note("You shift your flag to %s. She sails as the %s now." % [Foes.said(e), Campaign.ship_name], "find")
	Campaign.save()
	Campaign.changed.emit()

# ---- on the screen -------------------------------------------------------------------------------------------------

func enter(s: SeaScreen) -> void:
	_s = s
	s.tree_exiting.connect(func(): if _s == s: _s = null)

func menu(m: MainMenu) -> Array: return [["Sea battle", func(): m.open(QuickBattle.new())]]

## A battle over everything else; then is called with how it ended.
func fight(me: BattleShip, foe: BattleShip, seed_: int, then: Callable) -> void:
	var sim := BattleSim.new()
	sim.begin(me, foe, seed_)
	var b := BattleScreen.new()
	b.start(sim)
	Mods.main.cover(b)
	b.finished.connect(func(r):
		Mods.main.uncover(b)
		then.call(r))

func _enemy(e: Dictionary) -> void:
	Sound.play("alert")
	Sound.set_mood("danger")
	var p := Foes.plan_of(e)
	var v := _s.dialog(760)
	_s.modal.set_meta("foe", true)
	Kit.put(v, [Kit.label(Foes.called(e), 38, Kit.caps), Kit.label(e.text, 21, null, Kit.INK, true)])
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(0, 250)
	pic.draw.connect(func():
		var s := p.stats()
		var k := 11.5
		var mid := (p.first_col() + p.last_col() + 1) * 0.5
		pic.draw_rect(Rect2(0, 212, pic.size.x, 38), Color(0.26, 0.42, 0.46, 0.5))
		ShipArt.profile(pic, p, s, Vector2(pic.size.x * 0.5 - mid * k, 212), k))
	v.add_child(pic)
	var guns: int = p.stats().barrels
	v.add_child(Kit.label("%s, %d guns, about %d %s" % [p.name, guns, int(e.crew), "hands" if e.kind != "clockwork" else "parts that move"], 21, Kit.ital, Kit.SEA))
	var bold := func(t: String, right: String, go: Callable, first := false) -> Button:
		var b := Kit.button("%s     %s" % [t, right], go, first)
		b.custom_minimum_size.y = 46
		v.add_child(b)
		return b
	bold.call("Beat to quarters, and fight her yourself", "", func(): _s.shut(); fight(our_ship(), Foes.ship(e), int(e.seed), func(r): _after(e, r)), true)
	var auto: Button = bold.call("Let your officers fight her", "weighing her up", func():
		var sim := BattleSim.new()
		sim.begin(our_ship(), Foes.ship(e), int(e.seed))
		sim.fight_out()
		var r := sim.result()
		sim.finish()
		_after(e, r))
	_weigh(e, auto)
	bold.call("Crowd on sail and run", "%d in 100" % Foes.run_chance(e), func():
		var t := slip_away(e)
		if t != "": _s.plain("Clear away", t)
		else:
			_s.plain("She is faster", "She comes up with you before noon. There is nothing left to do but fight.", func(): fight(our_ship(), Foes.ship(e), int(e.seed), func(r): _after(e, r))))
	if e.kind != "clockwork":
		var b: Button = bold.call("Pay what they ask" if e.kind == "pirate" else "Pay the tenth", "%d crowns" % int(e.toll), func(): _s.plain("Let go", pay_toll(e)))
		b.disabled = Campaign.gold < int(e.toll)

## The officers' odds are not a formula: the battle is really fought, several times over, a little in every frame.
func _weigh(e: Dictionary, b: Button) -> void:
	var won := 0
	var n := 0
	for k in 12:
		var sim := BattleSim.new()
		sim.begin(our_ship(), Foes.ship(e), 7000 + k * 31)
		sim.a.pilot = BattlePilot.new()
		while sim.over == "" and sim.time < 600.0:
			var until := Time.get_ticks_usec() + 9000
			while sim.over == "" and sim.time < 600.0 and Time.get_ticks_usec() < until: sim.step(0.1)
			await get_tree().process_frame
			if not is_instance_valid(b) or not b.is_inside_tree():
				sim.finish()
				return
		won += int(sim.over == "won")
		n += 1
		sim.finish()
		if n >= 3: b.text = "Let your officers fight her     about %d in 100" % clampi(roundi(100.0 * (won + 0.5) / (n + 1)), 3, 97)

func _after(e: Dictionary, r: Dictionary) -> void:
	var out := after_battle(e, r)
	if out.is_empty(): return
	_s.set_mood()
	var v := _s.dialog(680)
	Kit.put(v, [Kit.label(out.title, 38, Kit.caps, Kit.SEA if r.over == "won" else Kit.INK), Kit.label(out.text, 22, null, Kit.INK, true),
		Kit.label("You have %d hands and a hull at %d of %d." % [Campaign.crew, roundi(Campaign.hull), roundi(Campaign.hull_max)], 20, Kit.bold, Kit.FADED)])
	if out.prize:
		var m := prize_money(e)
		v.add_child(Kit.button("Send her home as a prize, for %d crowns" % m, func(): Campaign.gold += m; Campaign.save(); _s.shut(); _s.refresh(), true))
		v.add_child(Kit.button("Take her for your own, a %s with a hull at %d%%" % [Foes.plan_of(e).name.to_lower(), maxi(25, roundi(r.foe_hull * 100))], func(): take_prize(e, r); _s.shut(); _s.refresh()))
	v.add_child(Kit.button("Carry on" if not out.prize else "Leave her", _s.shut, not out.prize))
