extends Node
## Plays through the screens and saves a picture of each: godot res://test/shots.tscn -- --windowed
var main: Control
func wait(n := 4) -> void:
	for i in n: await get_tree().process_frame
func shot(n: String) -> void:
	for i in 400:
		await get_tree().process_frame
		if not main.map.busy() and main.map._fly.is_empty(): break
	RenderingServer.render_loop_enabled = true       # drawing is off in between (software rendering is slow); needs --fixed-fps
	await wait(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/keep/%s.png" % n)
	RenderingServer.render_loop_enabled = false
	print("shot ", n)
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	for s in Campaign.saves(): Campaign.delete_save(s.id)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(6)
	await shot("01_menu")
	main.show_new_game()
	await wait()
	main.screen._choose(0)
	await shot("02_new")
	main.start({"homeland": 0, "captain": "Brigid O'Shea", "ship": "Stella Maris", "seed": 424242, "difficulty": 1, "ironman": false})
	while not Campaign.lanes.ready: await get_tree().process_frame
	await shot("03_home")
	if OS.get_environment("ONLY") == "letters":
		main.map.look_at_world(Campaign.site_pos(Campaign.site_index("Ōsaka")), 1500.0); await shot("30_osaka")
		main.map.look_at_world(Geo.from_lonlat(18.0, 54.5), 900.0); await shot("31_gdansk")
		get_tree().quit(); return
	if OS.get_environment("ONLY") == "yard": await yard()
	if OS.get_environment("ONLY") == "fight": await battle()
	main.screen.select(Campaign.site_index("Lisbon"))
	main.screen._sail(Campaign.harbour(Campaign.site_index("Lisbon")), Campaign.site_index("Lisbon"))
	while Campaign._route_task >= 0: await get_tree().process_frame
	print("route points ", Campaign.path.size())
	var n := 0
	while not Campaign.path.is_empty() and n < 4000 and Campaign.running:
		n += 1
		if not Campaign.pending.is_empty():
			if n > 0: await shot("04_event"); n = -3000
			_any(); main.screen.shut()
		if Campaign.speed == 0: Campaign.set_speed(2)
		await get_tree().process_frame
		if Campaign.path.size() > 0 and Geo.lat(Campaign.pos.y) < 45.0 and not has_meta("mid"):
			set_meta("mid", true)
			main.map.look_at_world(Campaign.pos, 2600.0)
			main.screen._tabs.winds.button_pressed = true
			await shot("05_sailing")
			main.screen._tabs.winds.button_pressed = false
	print("arrived ", Campaign.date_text(), " food ", Campaign.food / Campaign.crew, " port ", Campaign.in_port())
	main.map.look_at_world(Campaign.pos, 700.0)
	await shot("06_lisbon")
	main.screen.toggle_book("Charts", main.screen._chart_book)
	await shot("07_charts")
	main.screen.toggle_book("Captain", Mods.of("captain")._book)
	await shot("08_captain")
	main.screen.close_book()
	main.map.look_at_world(Vector2(Campaign.pos.x, 0.42), 40000.0)
	await shot("09_world")
	main.map.look_at_world(Vector2(0.55, 0.78), 9000.0)
	main.map.survey(Geo.from_lonlat(0.0, -70.5), 700.0)
	await shot("17_south")
	main.map.look_at_world(Campaign.pos, 60.0)
	await shot("10_close")
	Campaign._lost("Test.")
	await shot("11_lost")
	main.screen.shut()
	Mods.of("stories").tell("wreck")
	await shot("13_event")
	for k in 9:
		Mods.of("stories").tell("wreck")
		var res: Dictionary = Mods.of("stories").choose(Mods.of("stories").options()[0], 0)
		if res.well:
			Mods.of("stories")._outcome("A hull without masts", res)
			break
	await shot("14_outcome")
	for b in main.screen.find_children("*", "Button", true, false):
		if b.text == "Carry on" and not b.is_queued_for_deletion(): b.pressed.emit(); break
	await shot("14_branch")
	Campaign.pending = {}
	main.screen.shut()
	main.screen._pause()
	await shot("12_pause")
	main.screen.shut()
	Campaign.quit_to_menu()
	main.show_menu()
	main.screen._campaigns()
	await shot("15_load")
	main.resume(Campaign.saves()[0])
	main.screen.toggle_book("Ship", main.screen._ship_book)
	main.map.look_at_world(Campaign.pos, 40.0)
	await shot("16_resumed")
	get_tree().quit()

func yard() -> void:
	Campaign.gold = 900
	main.screen.toggle_book("Market", Mods.of("trade")._market_book, 820)
	Mods.of("trade").trade(Campaign.home_site, Trade.profile(Campaign.home_site).makes[0], 10)
	main.screen.reopen_book()
	await shot("20_market")
	main.screen.toggle_book("Work and news", Mods.of("trade")._work_book)
	Mods.of("trade")._heard_now = Mods.of("trade").hear_news(Campaign.home_site)
	for j in Trade.jobs(Campaign.home_site): Mods.of("trade").take_job(j)
	main.screen.reopen_book()
	await shot("21_work")
	main.screen.toggle_book("Orders", Mods.of("trade")._orders_book)
	await shot("22_orders")
	main.screen.toggle_book("Ship", main.screen._ship_book)
	await shot("23_ship")
	Mods.of("shipyard")._open(main.screen)
	var y: Shipyard = main.screen._room
	await wait(6)
	await shot("24_yard")
	y._set_deck(1); y._pick("six"); y._hover = Vector2i(24, 9)
	await shot("25_gundeck")
	y._set_deck(2); y._pick("hull")
	for x in range(20, 24): y.plan.grow_to(x, 1)
	y._changed()
	await shot("26_hold")
	y.plan = ShipPlan.presets()[3]; y._set_deck(0); y._changed()
	await shot("27_frigate")
	y._sea_trial()
	for i in 500: y._trial._process(1.0 / 60.0); y._trial.rudder = 0.25 if i > 200 else 0.0
	await shot("28_trial")
	get_tree().quit()

func battle() -> void:
	main.show_menu()
	await wait()
	var q := QuickBattle.new()
	main.screen.open(q)
	await shot("40_quick")
	main.resume(Campaign.saves()[0])
	await wait(6)
	Mods.of("battles").meet({"kind": "pirate", "ship": 1, "skill": 3, "crew": 24, "name": "The Magpie", "hull": 1.0, "gold": 90, "good": "Wine", "tons": 9, "toll": 40, "seed": 5, "text": "She came out from behind the headland with no colours at all, and she has altered course towards you twice."})
	await wait(150)
	await shot("41_meet")
	for w in ["a", "b"]:
		if w == "b": Mods.of("battles").meet({"kind": "clockwork", "ship": 4, "skill": 3, "crew": 12, "name": "Clockwork hulk", "hull": 0.6, "gold": 60, "good": "Iron", "tons": 9, "toll": 40, "seed": 9, "text": "It makes no answer to your signals."})
		await wait(5)
		for x in main.screen.find_children("*", "Button", true, false):
			if x.text.begins_with("Beat to quarters"): x.pressed.emit(); break
		await wait(3)
		var b: BattleScreen = main.get_child(main.get_child_count() - 1)
		if w == "a": await shot("42_start")
		b.me.pilot = BattlePilot.new()
		b.paused = false; b._show_pause()
		var n := 0
		while is_instance_valid(b) and b.sim.over == "" and n < 9000:
			n += 1
			if n > 1500: b.sim.step(0.05)
			await get_tree().process_frame
			if n in [700, 1500]: await shot("43_%s%d" % [w, n])
		print("over ", b.sim.over, " after ", n)
		await wait(40)
		await shot("44_%send" % w)
		n = 0
		while is_instance_valid(b) and n < 1500: n += 1; await get_tree().process_frame
		await wait(10)
		await shot("45_after_" + w)
		main.screen.shut()
	get_tree().quit()

func _any() -> void:
	if Campaign.pending.get("mod", "") == "stories": Mods.of("stories").choose(Mods.of("stories").options()[0], 0)
	Campaign.pending = {}
