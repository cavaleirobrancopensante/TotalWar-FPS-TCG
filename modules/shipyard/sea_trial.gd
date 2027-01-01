class_name SeaTrial
extends Control
## Sailing one ship by hand, from above: four buoys, real wind, and the plan exactly as it was drawn.

signal closed
const TIME := 4.0                # the sea runs four times faster than life, so a turn does not take a minute
const M := 1.5                   # metres in a cell
var plan: ShipPlan
var load_tons := 0.0
var wind := Vector2(15.0, 0)
var pos := Vector2.ZERO          # metres
var heading := -PI / 2
var v := 0.0                     # metres a second
var turn := 0.0
var sail := 1.0
var rudder := 0.0
var yard := 0.0
var _t := 0.0
var _scale := 7.0
var _water: ColorRect
var _sea: Control
var _hud: Label
var _msg: Label
var _wake: Array = []
var _buoys: Array = []
var _next := 0
var _clock := 0.0
var _racing := false
static var best := {}            # best time for each plan, by its shape
var _wind_slider: HSlider

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	_water = ColorRect.new()
	_water.set_anchors_preset(PRESET_FULL_RECT)
	_water.mouse_filter = MOUSE_FILTER_IGNORE
	_water.material = ShaderMaterial.new()
	_water.material.shader = preload("res://shaders/water.gdshader")
	add_child(_water)
	_sea = Control.new()
	_sea.set_anchors_preset(PRESET_FULL_RECT)
	_sea.mouse_filter = MOUSE_FILTER_IGNORE
	_sea.draw.connect(_draw_sea)
	add_child(_sea)
	_buoys = [Vector2(0, -110), Vector2(150, -170), Vector2(190, 10), Vector2(40, 60)]
	var p := PanelContainer.new()
	p.position = Vector2(20, 18)
	add_child(p)
	var c := Kit.col(6)
	c.custom_minimum_size.x = 330
	p.add_child(c)
	Kit.put(c, [Kit.label("Sea trial", 32, Kit.caps), Kit.label("A and D steer. W and S set more or less sail. Pass the buoys in order.", 19, null, Kit.INK, true)])
	_hud = Kit.label("", 20, Kit.bold)
	c.add_child(_hud)
	var r := Kit.row(8)
	r.add_child(Kit.label("Wind", 19, null, Kit.FADED))
	_wind_slider = HSlider.new()
	_wind_slider.min_value = 4; _wind_slider.max_value = 45; _wind_slider.value = 15
	_wind_slider.focus_mode = FOCUS_NONE
	_wind_slider.size_flags_vertical = SIZE_SHRINK_CENTER
	_wind_slider.value_changed.connect(func(x): wind = wind.normalized() * x)
	r.add_child(Kit.grow(_wind_slider))
	c.add_child(r)
	var b := Kit.row(6)
	var turn_w := Kit.button("Turn the wind", func(): wind = wind.rotated(PI / 4))
	var again := Kit.button("Start again", _reset)
	var out := Kit.button("Back to the yard", func(): closed.emit(), true)
	for x in [turn_w, again, out]: x.focus_mode = FOCUS_NONE
	Kit.put(b, [turn_w, again])
	c.add_child(b)
	c.add_child(out)
	_msg = Kit.label("", 30, Kit.caps)
	_msg.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_msg.grow_horizontal = GROW_DIRECTION_BOTH
	_msg.offset_top = 30
	_msg.add_theme_constant_override("outline_size", 8)
	_msg.add_theme_color_override("font_outline_color", Color(Kit.PAPER, 0.9))
	add_child(_msg)
	_reset()

func _reset() -> void:
	pos = Vector2(0, 40)
	heading = -PI / 2
	v = 0.0; turn = 0.0; sail = 1.0
	_next = 0; _clock = 0.0; _racing = false
	_wake.clear()
	_msg.text = ""

func _process(dt: float) -> void:
	_t += dt
	if visible and is_inside_tree():
		rudder = move_toward(rudder, float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)), dt * 3.0)
		sail = clampf(sail + (float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))) * dt * 0.7, 0.0, 1.0)
	step(dt * TIME)
	_scale = lerpf(_scale, clampf(size.y / (plan.stats(load_tons).length * 4.2), 3.5, 11.0), minf(1.0, dt * 3.0))
	var m: ShaderMaterial = _water.material
	m.set_shader_parameter("world", pos - size * 0.5 / _scale)
	m.set_shader_parameter("scale", _scale)
	m.set_shader_parameter("view", size)
	m.set_shader_parameter("wind", wind)
	m.set_shader_parameter("t", _t * TIME * 0.5)
	_sea.queue_redraw()
	_race(dt * TIME)
	var s := plan.stats(load_tons)
	var reef: bool = wind.length() > s.stand
	_hud.text = "%.1f knots      sail %d%%      wind %d%s" % [v * 1.944, roundi(sail * 100), roundi(wind.length()), "\nToo much wind: sails shortened" if reef else ""]
	_hud.add_theme_color_override("font_color", Kit.WAX if reef else Kit.INK)

## One step of the sea, in real seconds.
func step(h: float) -> void:
	var s := plan.stats(load_tons)
	var off := rad_to_deg(PI - absf(angle_difference(heading, wind.angle())))
	var f := plan.thrust(s, wind.length(), off, sail)
	f -= plan.resistance(s, absf(v)) * signf(v) + absf(turn) * v * s.mass * 120.0        # turning costs way
	if off < 50.0 and sail > 0.1: f -= 0.10 * wind.length_squared() * (s.area + s.area_g * 0.3) * 0.265 * sail     # sails aback
	v = clampf(v + f / (s.mass * 1150.0) * h, -1.0, 14.0)
	var rate: float = TAU / s.circle * clampf(absf(v) / maxf(1.0, s.best / 1.944 * 0.7), 0.06, 1.15)
	turn = lerpf(turn, rudder * rate * (1.0 if v >= 0 else -1.0), 1.0 - exp(-h * 0.35))
	heading = wrapf(heading + turn * h, -PI, PI)
	pos += Vector2.from_angle(heading) * v * h + wind / 1.944 * 0.008 * h
	var w := wrapf(wind.angle() - heading, -PI, PI)
	yard = lerp_angle(yard, clampf(w * 0.55, -1.0, 1.0), 1.0 - exp(-h * 0.4))
	if _wake.is_empty() or _wake[-1][0].distance_to(pos) > 3.0:
		_wake.append([pos, heading, absf(v), _t])
		if _wake.size() > 90: _wake.pop_front()

func _race(h: float) -> void:
	if _next >= _buoys.size(): return
	if v > 0.3 and not _racing and _next == 0: _racing = true
	if _racing: _clock += h
	if pos.distance_to(_buoys[_next]) < 22.0:
		_next += 1
		Sound.play("bell")
		if _next == _buoys.size():
			var k := JSON.stringify(plan.to_dict().half)
			var was: float = best.get("all", 1e9)
			if _clock < was: best["all"] = _clock
			_msg.text = "Round in %s" % _mmss(_clock) + ("  the best yet" if _clock < was and was < 1e8 else "  best %s" % _mmss(best["all"]) if was < 1e8 else "")
			return
	_msg.text = "%s   buoy %d of %d" % [_mmss(_clock), _next + 1, _buoys.size()]

static func _mmss(x: float) -> String: return "%d:%02d" % [int(x) / 60, int(x) % 60]

func _scr(w: Vector2) -> Vector2: return (w - pos) * _scale + size * 0.5

func _draw_sea() -> void:
	var c := _sea
	for i in _wake.size() - 1:
		var w: Array = _wake[i]
		var age: float = (_t - w[3]) * TIME
		var a := clampf(1.0 - age / 55.0, 0.0, 1.0) * clampf(w[2] / 4.0, 0.0, 1.0) * 0.55
		if a <= 0.01: continue
		var n: Vector2 = Vector2.from_angle(w[1] + PI / 2) * (plan.stats(load_tons).beam * 0.35 + age * 0.13)
		var n2: Vector2 = Vector2.from_angle(_wake[i + 1][1] + PI / 2) * (plan.stats(load_tons).beam * 0.35 + (_t - _wake[i + 1][3]) * TIME * 0.13)
		for side in [-1.0, 1.0]: c.draw_line(_scr(w[0] + n * side), _scr(_wake[i + 1][0] + n2 * side), Color(0.93, 0.95, 0.9, a), 2.5, true)
	for i in _buoys.size():
		var p := _scr(_buoys[i])
		var live := i == _next
		if live: c.draw_arc(p, 22.0 * _scale, 0, TAU, 64, Color(Kit.PAPER, 0.6), 2, true)
		c.draw_circle(p, 9, Kit.WAX if live else Color(Kit.PAPER, 0.8), true, -1, true)
		c.draw_arc(p, 9, 0, TAU, 24, Kit.INK, 1.6, true)
		c.draw_string(Kit.caps, p + Vector2(14, -6), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Kit.PAPER)
		if live and not Rect2(Vector2.ZERO, size).grow(-20).has_point(p):
			var d := (p - size * 0.5).normalized()
			var e := size * 0.5 + d * minf(size.x, size.y) * 0.36
			c.draw_colored_polygon(PackedVector2Array([e + d * 18, e + d.orthogonal() * 10, e - d.orthogonal() * 10]), Kit.WAX)
	var k := _scale * M
	var mid := Vector2((plan.first_col() + plan.last_col() + 1) * 0.5, ShipPlan.MID + 0.5)
	var heel := clampf(wind.length() / plan.stats(load_tons).stand, 0.0, 1.0) * sail
	# a soft shadow on the water, then the ship, then her sails
	ShipArt.at(size * 0.5 + Vector2(0.9, 1.1) * k, k, heading, mid)
	ShipArt._p(c, ShipArt.outline(plan), Color(0.05, 0.13, 0.16, 0.30))
	ShipArt.at(size * 0.5, k, heading, mid)
	ShipArt.hull(c, plan, 0, k)
	ShipArt.deck_items(c, plan, 0)
	for i in plan.items:       # gun muzzles show from the deck below
		if i.d == 1 and ShipPlan.PARTS[i.t].get("edge", false):
			var port: bool = i.y < ShipPlan.MID
			var y: float = i.y if port else i.y + ShipPlan.PARTS[i.t].h
			ShipArt._l(c, Vector2(i.x + 0.5, y), Vector2(i.x + 0.5, y + (-0.7 if port else 0.7)), ShipArt.IRON, 0.3)
	ShipArt.sails(c, plan, yard, sail * (1.0 - 0.3 * (1.0 - heel)))
	# the wind, top right
	var q := Vector2(size.x - 90, 90)
	c.draw_circle(q, 56, Color(Kit.PAPER, 0.94), true, -1, true)
	c.draw_arc(q, 56, 0, TAU, 48, Kit.INK, 1.6, true)
	var d := wind.normalized()
	c.draw_line(q - d * 40, q + d * 30, Kit.WAX, 4, true)
	c.draw_colored_polygon(PackedVector2Array([q + d * 44, q + d * 24 + d.orthogonal() * 9, q + d * 24 - d.orthogonal() * 9]), Kit.WAX)
	var hh := Vector2.from_angle(heading)
	c.draw_line(q, q + hh * 40, Kit.SEA, 3, true)

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and e.keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()
