class_name BattleScreen
extends Control
## A sea fight, seen from above. You steer and fire; the space bar stops time, and cards can be played while it stands still.

signal finished(result: Dictionary)
const TIME := 3.0                # the sea runs three times faster than life
var sim: BattleSim
var me: BattleShip
var foe: BattleShip
var paused := true
var canvas: Control
var _water: ColorRect
var _scale := 4.0
var _cam := Vector2.ZERO
var _t := 0.0
var _puffs: Array = []           # [kind, pos, age, life, size, drift]
var _wakes := {}
var _hand: Control
var _hand_sig := ""
var _bars := {}
var _banner: Label
var _news: VBoxContainer
var _pause_btn: Button
var _fire := {}
var _hold := {}                  # on-screen buttons being held
var _pips: Control
var _shot: Label
var _done := false
var _end_in := 2.6
var _gun_quiet := 0.0
var _shake := 0.0

func start(sim_: BattleSim) -> void:
	sim = sim_
	me = sim.a
	foe = sim.b
	if foe.pilot == null: foe.pilot = BattlePilot.new()
	_cam = (me.pos + foe.pos) * 0.5
	_scale = 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	Sound.set_mood("battle")
	_water = ColorRect.new()
	_water.set_anchors_preset(PRESET_FULL_RECT)
	_water.mouse_filter = MOUSE_FILTER_IGNORE
	_water.material = ShaderMaterial.new()
	_water.material.shader = preload("res://shaders/water.gdshader")
	add_child(_water)
	canvas = Control.new()
	canvas.set_anchors_preset(PRESET_FULL_RECT)
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_sea)
	add_child(canvas)
	_status(me, true)
	_status(foe, false)
	_banner = Kit.label("", 40, Kit.caps, Kit.INK)
	_banner.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_banner.grow_horizontal = GROW_DIRECTION_BOTH
	_banner.offset_top = 72
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override("outline_size", 12)
	_banner.add_theme_color_override("font_outline_color", Color(Kit.PAPER, 0.92))
	add_child(_banner)
	_news = Kit.col(2)
	_news.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_news.grow_horizontal = GROW_DIRECTION_BOTH
	_news.offset_top = 128
	_news.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_news)
	# the middle of the top: time
	_pause_btn = Kit.button("", _toggle, true)
	_pause_btn.focus_mode = FOCUS_NONE
	_pause_btn.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_pause_btn.grow_horizontal = GROW_DIRECTION_BOTH
	_pause_btn.offset_top = 18
	_pause_btn.custom_minimum_size = Vector2(190, 44)
	add_child(_pause_btn)
	# the hand
	_hand = Control.new()
	_hand.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_hand.offset_top = -236
	_hand.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hand)
	_pips = Control.new()
	_pips.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_pips.offset_top = -286; _pips.offset_bottom = -250
	_pips.offset_left = -200; _pips.offset_right = 200
	_pips.mouse_filter = MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	add_child(_pips)
	_shot = Kit.label("", 22, Kit.caps, Kit.WAX)
	_shot.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_shot.grow_horizontal = GROW_DIRECTION_BOTH
	_shot.offset_top = -318
	_shot.add_theme_constant_override("outline_size", 8)
	_shot.add_theme_color_override("font_outline_color", Color(Kit.PAPER, 0.9))
	add_child(_shot)
	# the helm, bottom left, and the guns, bottom right; the same as the keys, for fingers
	var helm := GridContainer.new()
	helm.columns = 2
	helm.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	helm.grow_vertical = GROW_DIRECTION_BEGIN
	helm.offset_left = 20; helm.offset_bottom = -20
	add_child(helm)
	for b in [["A  Left", "left"], ["Right  D", "right"], ["S  Less sail", "less"], ["More sail  W", "more"]]:
		var x := Kit.button(b[0], func(): pass)
		x.set_meta("quiet", true)
		x.focus_mode = FOCUS_NONE
		x.custom_minimum_size = Vector2(128, 50)
		x.button_down.connect(func(): _hold[b[1]] = true)
		x.button_up.connect(func(): _hold.erase(b[1]))
		helm.add_child(x)
	var guns := Kit.col(6)
	guns.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	guns.grow_horizontal = GROW_DIRECTION_BEGIN
	guns.grow_vertical = GROW_DIRECTION_BEGIN
	guns.offset_right = -20; guns.offset_bottom = -20
	add_child(guns)
	for port in [true, false]:
		var x := Kit.button("", _shoot.bind(port))
		x.set_meta("quiet", true)
		x.focus_mode = FOCUS_NONE
		x.custom_minimum_size = Vector2(262, 50)
		x.draw.connect(func():
			var r := me.ready_part(port)
			x.draw_rect(Rect2(3, x.size.y - 9, (x.size.x - 6) * r, 6), Kit.SEA if r >= 1.0 else Kit.FADED))
		_fire[port] = x
		guns.add_child(x)
	_say("Space stops and starts time. Cards can be played at any moment.", null)
	_show_pause()

func _status(s: BattleShip, left: bool) -> void:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(PRESET_TOP_LEFT if left else PRESET_TOP_RIGHT)
	if left: p.position = Vector2(20, 18)
	else:
		p.grow_horizontal = GROW_DIRECTION_BEGIN
		p.offset_right = -20; p.offset_top = 18
	add_child(p)
	var v := Kit.col(5)
	v.custom_minimum_size.x = 290
	p.add_child(v)
	v.add_child(Kit.label(s.name, 28, Kit.caps))
	var c := Control.new()
	c.custom_minimum_size = Vector2(290, 112)
	c.draw.connect(_draw_bars.bind(c, s))
	v.add_child(c)
	_bars[s] = c

func _draw_bars(c: Control, s: BattleShip) -> void:
	var y := 0.0
	for b in [["Hull", s.hull / s.hull_max, str(maxi(0, ceili(s.hull)))], ["Rigging", s.rig, "%d%%" % roundi(s.rig * 100)] if s.engine <= 0.0 else ["Engine", clampf(s.hull / s.hull_max * 1.6, 0.0, 1.0), ""],
			["Crew" if not s.fearless else "Parts", float(s.crew) / s.crew0, str(s.crew)], ["Morale", s.morale / 100.0, str(roundi(s.morale))] if not s.fearless else ["Morale", 1.0, "no fear"]]:
		c.draw_string(Kit.sans, Vector2(0, y + 16), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.FADED)
		c.draw_rect(Rect2(74, y + 5, 156, 11), Color(Kit.INK, 0.14))
		c.draw_rect(Rect2(74, y + 5, 156 * clampf(b[1], 0, 1), 11), Kit.WAX if b[1] < 0.35 else Kit.SEA)
		c.draw_string(Kit.bold, Vector2(238, y + 17), b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.INK)
		y += 22
	var t := []
	if s.leaks > 0: t.append("%d leak%s" % [s.leaks, "s" if s.leaks > 1 else ""])
	if s.fires > 0: t.append("on fire")
	if s.shot != "": t.append(Cards.ALL[s.shot].name.to_lower() + " loaded")
	for k in s.fx: t.append(Cards.ALL[k].name.to_lower())
	c.draw_string(Kit.bold, Vector2(0, y + 18), ", ".join(t), HORIZONTAL_ALIGNMENT_LEFT, 290, 16, Kit.WAX if s.leaks + s.fires > 0 else Kit.SEA)

func _draw_pips() -> void:
	var n := int(me.command_max)
	var x := 200.0 - n * 17.0
	for k in n:
		var p := Vector2(x + 17 + k * 34, 18)
		_pips.draw_circle(p, 13, Color(Kit.PAPER, 0.9), true, -1, true)
		var f := clampf(me.command - k, 0.0, 1.0)
		if f > 0.0: _pips.draw_circle(p, 11.0 * f, Kit.SEA if f >= 1.0 else Color(Kit.SEA, 0.5), true, -1, true)
		_pips.draw_arc(p, 13, 0, TAU, 28, Kit.INK, 1.5, true)

func _toggle() -> void:
	if _done: return
	paused = not paused
	_show_pause()

func _show_pause() -> void:
	_pause_btn.text = "Sail on  (space)" if paused else "Stop time  (space)"
	_banner.text = "Time stands still" if paused else ""

func _shoot(port: bool) -> void:
	if _done or paused: return
	if me.fire(port) == 0: Sound.play("error")

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	match e.physical_keycode:
		KEY_SPACE: _toggle()
		KEY_Q: _shoot(true)
		KEY_E: _shoot(false)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6: _play(e.physical_keycode - KEY_1)
		_: return
	get_viewport().set_input_as_handled()

func _play(k: int) -> void:
	if _done or k >= me.hand.size(): return
	var no := me.can_play(me.hand[k])
	if no != "":
		_say(no, me)
		Sound.play("error")
		return
	me.play(k)
	Sound.play("open")

func _key(a: Key, b: Key, h: String) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) or _hold.has(h) else 0.0

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if not paused and not _done or _done and _end_in > 0.0:
		_t += dt
		if me.pilot == null and not _done:
			me.rudder = move_toward(me.rudder, _key(KEY_D, KEY_RIGHT, "right") - _key(KEY_A, KEY_LEFT, "left"), dt * 3.5)
			me.sail = clampf(me.sail + (_key(KEY_W, KEY_UP, "more") - _key(KEY_S, KEY_DOWN, "less")) * dt * 0.8, 0.0, 1.0)
		var left := dt * TIME
		while left > 0.0:
			var h := minf(left, 0.05)
			sim.step(h)
			left -= h
		_events()
		for p in _puffs: p[2] += dt
		_puffs = _puffs.filter(func(p): return p[2] < p[3])
		for s: BattleShip in [me, foe]: _wake(s)
	if sim.over != "" and not _done:
		_done = true
		_banner.text = {"won": "Victory" if not foe.struck else "She strikes her colours", "lost": "Defeat", "away": "The ships lose sight of each other"}[sim.over]
		Sound.set_mood("won" if sim.over == "won" else "lost" if sim.over == "lost" else "sea")
		_pause_btn.visible = false
	if _done:
		_end_in -= dt
		if _end_in <= 0.0 and _end_in > -100.0:
			_end_in = -1000.0
			finished.emit(sim.result())
	_gun_quiet -= dt
	_shake = maxf(0.0, _shake - dt * 3.0)
	_look(dt)
	_cards()
	for s in _bars: _bars[s].queue_redraw()
	_pips.queue_redraw()
	_shot.text = "" if me.shot == "" else "%s: next broadside" % Cards.ALL[me.shot].name
	for port in _fire:
		var n := me.loaded(port)
		var on := foe.alive() and me.bears(port, foe.pos) and me.pos.distance_to(foe.pos) < me.reach()
		_fire[port].text = "%s guns  (%s)%s" % ["Left" if port else "Right", "Q" if port else "E", "   on target" if on and n > 0 else ""]
		_fire[port].theme_type_variation = "Primary" if on and n > 0 else ""
		_fire[port].queue_redraw()
	canvas.queue_redraw()

func _exit_tree() -> void: sim.finish()

# ---- showing what happened -----------------------------------------------------------------------------------------

func _say(t: String, s: BattleShip) -> void:
	var l := Kit.label(t, 21, Kit.bold, Kit.WAX if s == me else Kit.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(Kit.PAPER, 0.88))
	_news.add_child(l)
	while _news.get_child_count() > 4:
		var o := _news.get_child(0)
		_news.remove_child(o)
		o.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(3.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.tween_callback(l.queue_free)

func _events() -> void:
	for n in sim.news: _say(n[0], n[1])
	sim.news.clear()
	for p in sim.played:
		if p[0] == foe: _say("They play %s" % Cards.ALL[p[1][0]].name, foe)
	sim.played.clear()
	for b in sim.bangs:
		match b[0]:
			"gun":
				var d := Vector2.from_angle(b[2])
				for k in 4: _puffs.append(["smoke", b[1] + d * (1.5 + k * 2.2), 0.0, randf_range(1.6, 2.8), randf_range(2.2, 4.0), d * randf_range(2.0, 5.0) + sim.wind * 0.35])
				_puffs.append(["flash", b[1] + d * 1.5, 0.0, 0.13, 3.4, Vector2.ZERO])
				if _gun_quiet <= 0.0: Sound.play("gun1" if randf() < 0.6 else "gun2"); _gun_quiet = 0.07
			"hit":
				for k in 6: _puffs.append(["splinter", b[1], 0.0, randf_range(0.4, 0.9), randf_range(0.5, 1.1), Vector2.from_angle(randf() * TAU) * randf_range(6, 16)])
				_puffs.append(["smoke", b[1], 0.0, 0.8, 1.8, sim.wind * 0.2])
				Sound.play("hit1" if randf() < 0.5 else "hit2")
				if b[1].distance_to(me.pos) < 30.0: _shake = minf(1.0, _shake + 0.35)
			"chain": _puffs.append(["smoke", b[1], 0.0, 0.5, 1.4, sim.wind * 0.2])
			"splash": _puffs.append(["splash", b[1], 0.0, 0.9, randf_range(2.0, 3.2), Vector2.ZERO])
			"blast":
				for k in 14: _puffs.append(["fire" if k < 6 else "smoke", b[1] + Vector2.from_angle(randf() * TAU) * randf() * 9.0, 0.0, randf_range(0.8, 3.4), randf_range(4, 9), Vector2.from_angle(randf() * TAU) * randf() * 7.0])
				Sound.play("blast")
				_shake = 1.0
			"blades": Sound.play("blades" if randf() < 0.6 else "musket")
	sim.bangs.clear()

func _wake(s: BattleShip) -> void:
	if not _wakes.has(s): _wakes[s] = []
	var w: Array = _wakes[s]
	if w.is_empty() or w[-1][0].distance_to(s.pos) > 4.0:
		w.append([s.pos, s.heading, absf(s.v), _t])
		if w.size() > 70: w.pop_front()
	if s.fires > 0 and randf() < 0.25 * s.fires: _puffs.append(["fire" if randf() < 0.5 else "smoke", s.pos + Vector2.from_angle(randf() * TAU) * randf() * 8.0, 0.0, randf_range(0.7, 2.6), randf_range(2, 4), sim.wind * 0.5])

func _look(dt: float) -> void:
	var d := foe.pos - me.pos
	var room := Vector2(size.x - 560.0, size.y - 500.0)
	var fit := minf(room.x / maxf(60.0, absf(d.x) + 50.0), room.y / maxf(50.0, absf(d.y) + 40.0))
	fit = clampf(fit, 1.0, 7.0)
	_scale = fit if _scale <= 0.0 else lerpf(_scale, fit, minf(1.0, dt * 1.8))
	var far := clampf((d.length() - 420.0) / 300.0, 0.0, 1.0)      # when she is far off, stay with our own ship
	_cam = _cam.lerp(me.pos.lerp(foe.pos, 0.5 * (1.0 - far)), minf(1.0, dt * 2.2))
	var m: ShaderMaterial = _water.material
	m.set_shader_parameter("world", _cam - _mid() / _scale)
	m.set_shader_parameter("scale", _scale)
	m.set_shader_parameter("view", size)
	m.set_shader_parameter("wind", sim.wind)
	m.set_shader_parameter("t", _t * TIME * 0.5)

func _mid() -> Vector2: return Vector2(size.x * 0.5, size.y * 0.5 - 62.0) + Vector2(randf() - 0.5, randf() - 0.5) * _shake * 10.0
func _scr(w: Vector2) -> Vector2: return (w - _cam) * _scale + Vector2(size.x * 0.5, size.y * 0.5 - 62.0)

func _cards() -> void:
	var sig := str(me.hand.map(func(c): return [c[0], c[2], c[1]]))
	if sig != _hand_sig:
		_hand_sig = sig
		Kit.clear(_hand)
		for k in me.hand.size():
			var c := CardView.new(me.hand[k], me, k + 1)
			c.chosen.connect(_play.bind(k))
			_hand.add_child(c)
	var n := _hand.get_child_count()
	var gap := minf(CardView.SIZE.x + 8.0, (size.x - 620.0) / maxf(1.0, n))
	for k in n: _hand.get_child(k).position = Vector2(size.x * 0.5 - gap * n * 0.5 + gap * k, 0)

func _draw_sea() -> void:
	var c := canvas
	for s in _wakes:
		var w: Array = _wakes[s]
		var half: float = s.plan.stats(s.load_tons).beam * 0.35
		for i in w.size() - 1:
			var age: float = (_t - w[i][3]) * TIME
			var a := clampf(1.0 - age / 50.0, 0.0, 1.0) * clampf(w[i][2] / 4.0, 0.0, 1.0) * 0.5
			if a <= 0.02: continue
			var n: Vector2 = Vector2.from_angle(w[i][1] + PI / 2) * (half + age * 0.13)
			var n2: Vector2 = Vector2.from_angle(w[i + 1][1] + PI / 2) * (half + (_t - w[i + 1][3]) * TIME * 0.13)
			for side in [-1.0, 1.0]: c.draw_line(_scr(w[i][0] + n * side), _scr(w[i + 1][0] + n2 * side), Color(0.93, 0.95, 0.9, a), 2.0, true)
	# where our guns can reach
	if me.alive() and not _done:
		for port in [true, false]:
			if me.loaded(port) == 0: continue
			var beam := me.heading + (-PI / 2 if port else PI / 2)
			var r := me.reach()
			var q := PackedVector2Array([_scr(me.pos)])
			for k in 13: q.append(_scr(me.pos + Vector2.from_angle(beam + deg_to_rad(-33 + 5.5 * k)) * r))
			var on := me.bears(port, foe.pos) and me.pos.distance_to(foe.pos) < r
			c.draw_colored_polygon(q, Color(Kit.WAX if on else Kit.PAPER, 0.20 if on else 0.09))
			c.draw_arc(_scr(me.pos), r * _scale, beam - deg_to_rad(33), beam + deg_to_rad(33), 24, Color(Kit.WAX if on else Kit.PAPER, 0.75 if on else 0.35), 2, true)
	for s: BattleShip in ([foe, me] if not me.sunk else [me, foe]): _draw_ship(s)
	if not sim.boarding.is_empty():
		for k in 4:
			var u := (k - 1.5) * 5.0
			c.draw_line(_scr(me.pos + Vector2.from_angle(me.heading) * u), _scr(foe.pos + Vector2.from_angle(foe.heading) * u), Color(Kit.PAPER, 0.8), 2, true)
	for q in sim.balls:
		if q.wait <= 0.0:
			var p := _scr(q.pos)
			c.draw_line(p - q.vel.normalized() * 7, p, Color(0.1, 0.1, 0.1, 0.35), 2, true)
			c.draw_circle(p, clampf(0.55 * _scale, 2.0, 4.0), Color("1c1c1c"), true, -1, true)
	for p in _puffs:
		var u: float = p[2] / p[3]
		var at := _scr(p[1] + p[5] * p[2])
		match p[0]:
			"smoke": c.draw_circle(at, p[4] * (0.5 + u) * _scale, Color(0.90, 0.88, 0.82, 0.42 * (1.0 - u)), true, -1, true)
			"flash": c.draw_circle(at, p[4] * _scale, Color(1.0, 0.85, 0.45, 0.9 * (1.0 - u)), true, -1, true)
			"fire": c.draw_circle(at, p[4] * (0.6 + 0.6 * u) * _scale, Color(0.95, 0.55 - 0.3 * u, 0.15, 0.75 * (1.0 - u)), true, -1, true)
			"splinter": c.draw_line(at, at + p[5].normalized() * p[4] * _scale, Color(0.45, 0.30, 0.16, 1.0 - u), 2, true)
			"splash":
				c.draw_arc(at, p[4] * (0.4 + u * 1.4) * _scale, 0, TAU, 20, Color(0.95, 0.97, 0.94, 0.8 * (1.0 - u)), 2, true)
				if u < 0.5: c.draw_circle(at, p[4] * 0.5 * _scale, Color(0.95, 0.97, 0.94, 0.8 * (1.0 - u * 2)), true, -1, true)
	_draw_wind(c)
	if me.alive() and foe.alive():
		var d := me.pos.distance_to(foe.pos)
		var p := _scr(foe.pos)
		if not Rect2(Vector2.ZERO, size).grow(-60).has_point(p):
			var dir := (p - size * 0.5).normalized()
			var e := size * 0.5 + dir * minf(size.x, size.y) * 0.30
			c.draw_colored_polygon(PackedVector2Array([e + dir * 20, e + dir.orthogonal() * 11, e - dir.orthogonal() * 11]), Kit.WAX)
		var txt := "%d metres" % int(d)
		c.draw_string_outline(Kit.bold, _scr(foe.pos) + Vector2(-34, 17.0 * _scale + 22), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(Kit.PAPER, 0.8))
		c.draw_string(Kit.bold, _scr(foe.pos) + Vector2(-34, 17.0 * _scale + 22), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.INK)

func _draw_ship(s: BattleShip) -> void:
	var c := canvas
	var k := _scale * ShipPlan.CELL
	var o := _scr(s.pos)
	var a := 1.0
	if s.sunk: a = clampf((_end_in) / 2.6, 0.0, 1.0)
	ShipArt.at(o + Vector2(0.9, 1.1) * k, k, s.heading, s.mid())
	ShipArt._p(c, ShipArt.outline(s.plan), Color(0.05, 0.13, 0.16, 0.30 * a))
	ShipArt.at(o, k, s.heading, s.mid())
	if s.engine > 0.0: ShipArt.iron_hull(c, s.plan, k, _t)
	else: ShipArt.hull(c, s.plan, 0, k)
	ShipArt.deck_items(c, s.plan, 0)
	for q in s.plan.items.size():
		var i: Dictionary = s.plan.items[q]
		if i.d == 1 and ShipPlan.PARTS[i.t].get("edge", false) and s.hp[q] > 0.0:
			var port: bool = i.y < ShipPlan.MID
			var y: float = i.y if port else i.y + ShipPlan.PARTS[i.t].h
			ShipArt._l(c, Vector2(i.x + 0.5, y), Vector2(i.x + 0.5, y + (-0.7 if port else 0.7)), ShipArt.IRON, 0.3)
	for h in s.holes:
		ShipArt._c(c, h, 0.42, Color("2a1a10"))
		ShipArt._c(c, h + Vector2(0.1, 0.05), 0.24, Color("0f0a07"))
	if s.engine <= 0.0: ShipArt.sails(c, s.plan, s.yard, s.sail * (0.25 + 0.75 * s.rig), 0.45 + 0.5 * s.rig)
	if s.struck:
		c.draw_line(o, o + Vector2(0, -44), Kit.INK, 2.5, true)
		c.draw_rect(Rect2(o + Vector2(2, -44), Vector2(30, 19)), Color("fbf8ef"))
		c.draw_rect(Rect2(o + Vector2(2, -44), Vector2(30, 19)), Kit.INK, false, 1.2)
	if s.sunk: c.draw_circle(o, 18.0 * _scale * (1.0 - a * 0.5), Color(0.32, 0.49, 0.52, 0.85 * (1.0 - a)), true, -1, true)
	# a pennant, so friend and foe are never confused
	var tip: Vector2 = o + Vector2.from_angle(s.heading + PI) * s.plan.stats(s.load_tons).length * 0.5 * _scale
	c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2.from_angle(sim.wind.angle() + 0.22) * 24, tip + Vector2.from_angle(sim.wind.angle() - 0.22) * 24]), Kit.SEA if s == me else Kit.WAX)

func _draw_wind(c: Control) -> void:
	var q := Vector2(size.x - 70, 232)
	c.draw_circle(q, 42, Color(Kit.PAPER, 0.92), true, -1, true)
	c.draw_arc(q, 42, 0, TAU, 48, Kit.INK, 1.4, true)
	var d := sim.wind.normalized()
	c.draw_line(q - d * 28, q + d * 20, Kit.WAX, 3.5, true)
	c.draw_colored_polygon(PackedVector2Array([q + d * 33, q + d * 16 + d.orthogonal() * 8, q + d * 16 - d.orthogonal() * 8]), Kit.WAX)
	var s := "wind %d" % roundi(sim.wind.length())
	c.draw_string_outline(Kit.bold, q + Vector2(-28, 62), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(Kit.PAPER, 0.8))
	c.draw_string(Kit.bold, q + Vector2(-28, 62), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Kit.INK)
