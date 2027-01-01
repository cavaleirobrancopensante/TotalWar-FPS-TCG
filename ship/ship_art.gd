class_name ShipArt
## Draws a ship from above, from her plan. The same drawing serves the shipyard, the sea trial and, later, battles.
## Everything is in cells; the caller sets the scale.

const WOOD := Color("b98d5c")
const WOOD2 := Color("a87c4d")
const DARK := Color("5a3b23")
const INK := Color("2b2118")
const SAIL := Color("f6efdc")
const IRON := Color("3b3f44")
static var xf := Transform2D.IDENTITY        # cells -> pixels; set it before drawing anything here

static func at(origin: Vector2, scale: float, angle := 0.0, pivot := Vector2.ZERO) -> void:
	xf = Transform2D(angle, Vector2.ONE * scale, 0.0, origin) * Transform2D(0.0, -pivot)

static func _k() -> float: return xf.x.length()
static func _l(ci: CanvasItem, a: Vector2, b: Vector2, c: Color, w := 0.05, _aa := true) -> void: ci.draw_line(xf * a, xf * b, c, maxf(1.0, w * _k()), true)
static func _c(ci: CanvasItem, p: Vector2, r: float, c: Color) -> void: ci.draw_circle(xf * p, r * _k(), c, true, -1.0, true)
static func _a(ci: CanvasItem, p: Vector2, r: float, a: float, b: float, n: int, c: Color, w := 0.05, _aa := true) -> void: ci.draw_arc(xf * p, r * _k(), a, b, n, c, maxf(1.0, w * _k()), true)
static func _p(ci: CanvasItem, q: PackedVector2Array, c: Color) -> void: ci.draw_colored_polygon(xf * q, c)
static func _pl(ci: CanvasItem, q: PackedVector2Array, c: Color, w := 0.05, _aa := true) -> void: ci.draw_polyline(xf * q, c, maxf(1.0, w * _k()), true)
static func _r(ci: CanvasItem, r: Rect2, c: Color, fill := true, w := 0.05) -> void:
	var q := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	if fill: ci.draw_colored_polygon(xf * q, c)
	else:
		q.append(q[0])
		ci.draw_polyline(xf * q, c, maxf(1.0, w * _k()), true)

static func outline(p: ShipPlan, grow := 0.22) -> PackedVector2Array:
	var a := p.first_col()
	var b := p.last_col()
	if a < 0: return PackedVector2Array()
	var side := PackedVector2Array()
	var w := PackedFloat32Array()
	for i in range(a, b + 1): w.append(p.half[i] - 0.5)
	for pass_ in 3:                  # fair the line, as a shipwright would with a batten
		var was := w.duplicate()
		for i in range(1, w.size() - 1): w[i] = maxf((was[i - 1] + was[i] * 2.0 + was[i + 1]) * 0.25, p.half[a + i] - 0.85)
	side.append(Vector2(a - grow, w[0] * 0.8 + grow))
	for i in w.size(): side.append(Vector2(a + i + 0.5, w[i] + grow))
	var tip := minf(2.4, 0.5 + (p.half[b] - 0.5) * 0.9)
	side.append(Vector2(b + 1.0 + tip * 0.45, (p.half[b] - 0.5) * 0.62))
	var smooth := PackedVector2Array()
	for i in side.size() - 1:
		var p0 := side[maxi(0, i - 1)]
		var p1 := side[i]
		var p2 := side[i + 1]
		var p3 := side[mini(side.size() - 1, i + 2)]
		for k in 4:
			var t := k / 4.0
			smooth.append(p1.cubic_interpolate(p2, p0, p3, t))
	smooth.append(side[-1])
	smooth.append(Vector2(b + 1.0 + tip, 0))
	var out := PackedVector2Array()
	for v in smooth: out.append(v + Vector2(0, ShipPlan.MID + 0.5))
	for i in range(smooth.size() - 2, -1, -1): out.append(Vector2(smooth[i].x, ShipPlan.MID + 0.5 - smooth[i].y))
	return out

static func half_at(p: ShipPlan, x: float) -> float:
	var i := clampi(int(x), 0, ShipPlan.COLS - 1)
	return maxf(0.0, p.half[i] - 0.5)

## deck: 0 top, 1 gun deck, 2 hold. px = pixels per cell, used only to keep thin lines thin.
static func hull(ci: CanvasItem, p: ShipPlan, deck: int, px: float) -> void:
	var o := outline(p)
	if o.size() < 3: return
	_p(ci, o, [WOOD, WOOD2, Color("7d5c3c")][deck])
	var a := p.first_col()
	var b := p.last_col()
	var thin := 1.0 / px
	for y in range(0, ShipPlan.ROWS * 2):           # planks
		var yy := y * 0.5 + 0.25
		var from := -1.0
		for x in range(a, b + 2):
			var inside := x <= b and absf(yy - ShipPlan.MID - 0.5) < p.half[x] - 0.45
			if inside and from < 0.0: from = x + 0.05
			elif not inside and from >= 0.0:
				_l(ci, Vector2(from, yy), Vector2(x - 0.05, yy), Color(DARK, 0.28), thin)
				from = -1.0
	for x in range(a, b + 1):
		if (x - a) % 4 == 2:
			var h := p.half[x] - 0.5
			_l(ci, Vector2(x, ShipPlan.MID + 0.5 - h), Vector2(x, ShipPlan.MID + 0.5 + h), Color(DARK, 0.16), thin)
	var ring := o.duplicate()
	ring.append(o[0])
	_pl(ci, ring, DARK, 0.30, true)
	_pl(ci, ring, INK, maxf(0.07, thin * 1.4), true)
	if deck == 0:
		var h: float = p.half[a] - 0.5
		_r(ci, Rect2(a + 0.1, ShipPlan.MID + 0.5 - h * 0.7, 0.3, h * 1.4), Color("8f2f24"))
		_l(ci, Vector2(b + 1.2, ShipPlan.MID + 0.5), Vector2(b + 4.0, ShipPlan.MID + 0.5), DARK, 0.22, true)

static func part(ci: CanvasItem, t: String, r: Rect2, port: bool, alpha := 1.0) -> void:
	var c := r.get_center()
	var ink := Color(INK, alpha)
	var box := r.grow(-0.08)
	match t:
		"helm":
			_r(ci, Rect2(box.position.x, c.y - 0.32, 0.8, 0.64), Color(DARK, alpha))
			_a(ci, Vector2(r.end.x - 0.55, c.y), 0.40, 0, TAU, 20, Color("d8b26a", alpha), 0.13, true)
			for k in 4: _l(ci, Vector2(r.end.x - 0.55, c.y) - Vector2.from_angle(k * PI / 4) * 0.5, Vector2(r.end.x - 0.55, c.y) + Vector2.from_angle(k * PI / 4) * 0.5, ink, 0.06, true)
		"square", "great", "gaff":
			var rr := 0.44 if t == "great" else 0.34
			_c(ci, c, rr, Color("d9b682", alpha))
			_a(ci, c, rr, 0, TAU, 20, ink, 0.09, true)
			_c(ci, c, rr * 0.45, Color(DARK, alpha))
		"swivel", "six", "twelve":
			var d := -1.0 if port else 1.0
			var w: float = {"swivel": 0.15, "six": 0.20, "twelve": 0.27}[t]
			var out := r.position.y if port else r.end.y
			var back := out - d * (r.size.y - 0.35)
			if t != "swivel": _r(ci, Rect2(c.x - 0.34, minf(back, back + d * 0.9), 0.68, 0.9), Color("8a3a2a", alpha))
			_l(ci, Vector2(c.x, back + d * 0.15), Vector2(c.x, out + d * 0.35), Color(IRON, alpha), w * 2.0, true)
			_l(ci, Vector2(c.x, out + d * 0.20), Vector2(c.x, out + d * 0.42), Color(INK, alpha), w * 2.5, true)
			_c(ci, Vector2(c.x, back + d * 0.1), w * 1.15, Color(IRON, alpha))
		"boat":
			var q := PackedVector2Array()
			for k in 17:
				var u := k / 16.0
				q.append(Vector2(lerpf(box.position.x, box.end.x, u), c.y - 0.40 * sin(PI * pow(u, 0.8))))
			for k in range(16, -1, -1): q.append(Vector2(q[k].x, 2 * c.y - q[k].y))
			_p(ci, _clean(q), Color("e6d3a8", alpha))
			q.append(q[0])
			_pl(ci, q, ink, 0.07, true)
			for k in [0.3, 0.5, 0.7]: _l(ci, Vector2(lerpf(box.position.x, box.end.x, k), c.y - 0.33), Vector2(lerpf(box.position.x, box.end.x, k), c.y + 0.33), Color(DARK, alpha), 0.12)
		"bunks":
			_r(ci, box, Color("c9a777", alpha))
			for k in 3:
				var y := box.position.y + 0.3 + k * 0.62
				_l(ci, Vector2(box.position.x + 0.15, y), Vector2(box.end.x - 0.15, y), Color(SAIL, alpha), 0.38, true)
				_l(ci, Vector2(box.position.x + 0.15, y), Vector2(box.position.x + 0.45, y), Color("9db3ab", alpha), 0.38, true)
			_r(ci, box, ink, false, 0.07)
		"stores":
			_r(ci, box, Color("8d6a44", alpha))
			for k in 4:
				var q := box.position + Vector2(0.48 + 0.88 * (k % 2), 0.48 + 0.88 * (k / 2))
				_c(ci, q, 0.37, Color("c79a5e", alpha))
				_a(ci, q, 0.37, 0, TAU, 18, ink, 0.07, true)
				_a(ci, q, 0.22, 0, TAU, 14, Color(DARK, alpha * 0.7), 0.05, true)
			_r(ci, box, ink, false, 0.07)
		"cargo":
			_r(ci, box, Color("6f5234", alpha))
			_r(ci, Rect2(box.position + Vector2(0.1, 0.1), Vector2(1.0, 0.8)), Color("d2ad74", alpha))
			_r(ci, Rect2(box.position + Vector2(1.15, 0.1), Vector2(0.6, 1.0)), Color("b98d5c", alpha))
			_r(ci, Rect2(box.position + Vector2(0.1, 0.98), Vector2(0.7, 0.75)), Color("b98d5c", alpha))
			_r(ci, Rect2(box.position + Vector2(0.88, 1.18), Vector2(0.87, 0.55)), Color("d2ad74", alpha))
			_r(ci, box, ink, false, 0.07)
		"ballast":
			_r(ci, box, Color("5d5a52", alpha))
			for k in 6: _c(ci, box.position + Vector2(0.22 + 0.28 * k, 0.28 + 0.27 * (k % 2)), 0.19, Color("9a968a", alpha))
			_r(ci, box, ink, false, 0.06)
		"pump":
			_c(ci, c, 0.36, Color(IRON, alpha))
			_l(ci, c, c + Vector2(0.4, -0.3), Color("d8b26a", alpha), 0.13, true)
		_:
			var fill: Color = {"cabin": Color("a5483a"), "galley": Color("7c7468"), "surgery": Color("e9e2d2"), "charts": Color("c8b98f"), "chapel": Color("d9c27a"), "workshop": Color("a98658"), "magazine": Color("53585c")}.get(t, WOOD)
			_r(ci, box, Color(fill, alpha))
			_r(ci, box, ink, false, 0.08)
			match t:
				"cabin":
					_r(ci, Rect2(c - Vector2(0.75, 0.42), Vector2(1.5, 0.84)), Color("c79a5e", alpha))
					_r(ci, Rect2(c - Vector2(0.45, 0.28), Vector2(0.9, 0.56)), Color(SAIL, alpha))
				"galley":
					_c(ci, c, 0.5, Color(IRON, alpha))
					_c(ci, c, 0.34, Color("c9642f", alpha))
				"surgery":
					_r(ci, Rect2(c - Vector2(0.13, 0.5), Vector2(0.26, 1.0)), Color("8f2f24", alpha))
					_r(ci, Rect2(c - Vector2(0.5, 0.13), Vector2(1.0, 0.26)), Color("8f2f24", alpha))
				"charts":
					_r(ci, Rect2(c - Vector2(0.6, 0.45), Vector2(1.2, 0.9)), Color(SAIL, alpha))
					_l(ci, c + Vector2(-0.45, 0.2), c + Vector2(0.4, -0.25), Color("8f2f24", alpha), 0.07, true)
					_a(ci, c + Vector2(0.2, 0.1), 0.22, 0, TAU, 14, Color("2c4a50", alpha), 0.06, true)
				"chapel":
					_r(ci, Rect2(c - Vector2(0.09, 0.62), Vector2(0.18, 1.24)), ink)
					_r(ci, Rect2(c - Vector2(0.38, 0.34), Vector2(0.76, 0.18)), ink)
				"workshop":
					_l(ci, c + Vector2(-0.5, 0.45), c + Vector2(0.3, -0.35), Color(DARK, alpha), 0.15, true)
					_l(ci, c + Vector2(0.02, -0.58), c + Vector2(0.55, -0.08), Color(IRON, alpha), 0.30, true)
				"magazine":
					for k in 4: _c(ci, box.position + Vector2(0.5 + 0.84 * (k % 2), 0.5 + 0.84 * (k / 2)), 0.33, Color("8d6a44", alpha))
					for k in 4: _a(ci, box.position + Vector2(0.5 + 0.84 * (k % 2), 0.5 + 0.84 * (k / 2)), 0.33, 0, TAU, 16, Color("d8b26a", alpha), 0.08, true)

static func _clean(q: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in q:
		if out.is_empty() or out[-1].distance_to(v) > 0.01: out.append(v)
	if out.size() > 1 and out[0].distance_to(out[-1]) < 0.01: out.remove_at(out.size() - 1)
	return out

static func deck_items(ci: CanvasItem, p: ShipPlan, deck: int, alpha := 1.0) -> void:
	for i in p.items:
		if i.d == deck: part(ci, i.t, Rect2(p.rect_of(i)), i.y < ShipPlan.MID, alpha)

## yard: how far the yards are braced round, in radians. set_: how much sail is spread, 0..1.
static func sails(ci: CanvasItem, p: ShipPlan, yard: float, set_: float, alpha := 1.0) -> void:
	for i in p.items:
		if i.d != 0 or not ShipPlan.PARTS[i.t].has("area"): continue
		var c := Vector2(i.x + 0.5, i.y + 0.5)
		if i.t == "gaff":
			var back := Vector2.from_angle(PI + clampf(yard, -1.0, 1.0) * 0.75)
			var tip := c + back * lerpf(1.4, 5.0, set_)
			var n := back.orthogonal() * signf(yard if yard != 0.0 else 1.0)
			_p(ci, _clean(PackedVector2Array([c, c.lerp(tip, 0.35) + n * 0.55 * set_, c.lerp(tip, 0.7) + n * 0.5 * set_, tip])), Color(SAIL, alpha))
			_l(ci, c, c + back * 5.0, Color(DARK, alpha), 0.16, true)
			var jib := c + Vector2(4.6, 0)
			_p(ci, PackedVector2Array([c + Vector2(0.4, 0), c + Vector2(2.3, 0) + n * 0.8 * set_ + Vector2(0, 0.06), jib]), Color(SAIL, alpha * 0.92))
			_l(ci, c, jib, Color(INK, alpha * 0.6), 0.06, true)
			continue
		var big: bool = i.t == "great"
		for k in (3 if big else 2):
			var half := ([5.0, 3.9, 2.7] if big else [3.9, 2.8])[k] as float
			var dir := Vector2.from_angle(PI / 2 + yard)
			var fwd := dir.orthogonal()
			if fwd.x < 0: fwd = -fwd
			var o := c + Vector2(0.42 * k, 0)
			if set_ > 0.05:
				var q := PackedVector2Array([o - dir * half])
				for u in range(1, 8): q.append(o + dir * lerpf(-half, half, u / 8.0) + fwd * sin(PI * u / 8.0) * 0.95 * set_)
				q.append(o + dir * half)
				_p(ci, q, Color(SAIL.darkened(0.05 * (2 - k)), alpha))
				_pl(ci, q, Color(INK, alpha * 0.55), 0.06, true)
			_l(ci, o - dir * half, o + dir * half, Color(DARK, alpha), 0.17, true)

## The ship from the side, on the water. base = pixel where the waterline crosses the left edge of column 0.
static func profile(ci: CanvasItem, p: ShipPlan, s: Dictionary, base: Vector2, px: float) -> void:
	var a := p.first_col()
	var b := p.last_col()
	if a < 0: return
	at(base, px)
	var d: float = s.depth / ShipPlan.CELL
	var f := 1.9                     # how high the deck stands above the water
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for k in 25:
		var u := k / 24.0
		var x := lerpf(a - 0.3, b + 2.2, u)
		top.append(Vector2(x, -f - 0.9 * pow(absf(u - 0.45) * 1.8, 2.2) - (0.7 if u < 0.16 else 0.0)))
	for k in 25:
		var u := k / 24.0
		low.append(Vector2(lerpf(a + 0.2, b + 2.0, u), lerpf(d, -f * 0.9, pow(maxf(0.0, (u - 0.80) / 0.20), 2.4)) if u > 0.80 else d * (0.82 + 0.18 * minf(1.0, u * 5.0))))
	var hullp := top.duplicate()
	for k in range(24, -1, -1): hullp.append(low[k])
	for i in p.items:                # masts and sails behind the hull
		var t: Dictionary = ShipPlan.PARTS[i.t]
		if not t.has("area"): continue
		var x: float = i.x + 0.5
		var h: float = t.tall / ShipPlan.CELL
		_l(ci, Vector2(x, -f), Vector2(x, -f - h), DARK, 0.30)
		if t.has("gaff"):
			_p(ci, PackedVector2Array([Vector2(x - 0.2, -f - 1.0), Vector2(x - 0.2, -f - h * 0.72), Vector2(x - 3.4, -f - h * 0.95), Vector2(x - 4.9, -f - 1.0)]), SAIL)
			_p(ci, PackedVector2Array([Vector2(x + 0.3, -f - h * 0.85), Vector2(x + 4.4, -f - 1.2), Vector2(x + 0.4, -f - 1.4)]), SAIL)
			_pl(ci, PackedVector2Array([Vector2(x - 0.2, -f - h * 0.72), Vector2(x - 3.4, -f - h * 0.95), Vector2(x - 4.9, -f - 1.0), Vector2(x, -f - 1.0)]), Color(INK, 0.7), 0.10)
		else:
			var n := 3 if i.t == "great" else 2
			for k in n:
				var y0 := -f - 1.3 - (h - 1.6) * k / n
				var y1 := -f - 1.3 - (h - 1.6) * (k + 0.90) / n
				var wd := ([2.5, 2.1, 1.6][k]) as float
				_p(ci, PackedVector2Array([Vector2(x - wd * 0.55, y1), Vector2(x + wd * 0.55, y1), Vector2(x + wd * 0.95, lerpf(y0, y1, 0.45)), Vector2(x + wd * 0.75, y0), Vector2(x - wd * 0.60, y0)]), SAIL)
				_pl(ci, PackedVector2Array([Vector2(x - wd * 0.60, y0), Vector2(x - wd * 0.55, y1), Vector2(x + wd * 0.55, y1), Vector2(x + wd * 0.95, lerpf(y0, y1, 0.45)), Vector2(x + wd * 0.75, y0), Vector2(x - wd * 0.60, y0)]), Color(INK, 0.7), 0.09)
	_p(ci, _clean(hullp), DARK)
	var band := PackedVector2Array()
	for v in top: band.append(v + Vector2(0, 1.0))
	_pl(ci, band, Color("d8b26a"), 0.55)
	for i in p.items:
		if i.d == 1 and i.y > ShipPlan.MID and ShipPlan.PARTS[i.t].get("edge", false): _r(ci, Rect2(i.x + 0.22, -f + 0.72, 0.56, 0.56), INK)
	_l(ci, Vector2(b + 1.9, -f - 1.0), Vector2(b + 5.0, -f - 2.3), DARK, 0.26)
	_l(ci, Vector2(a - 2, 0), Vector2(b + 6, 0), Color("2c4a50"), 0.12)
	var under := PackedVector2Array([Vector2(a - 2, 0), Vector2(b + 6, 0), Vector2(b + 6, d + 0.9), Vector2(a - 2, d + 0.9)])
	_p(ci, under, Color(0.26, 0.42, 0.46, 0.40))

## A hull of riveted plates with a wheel turning in it.
static func iron_hull(ci: CanvasItem, p: ShipPlan, _px: float, t: float) -> void:
	var o := outline(p)
	_p(ci, o, Color("6e6a62"))
	var a := p.first_col()
	var b := p.last_col()
	for x in range(a + 2, b + 1, 3):
		var h := p.half[x] - 0.5
		_l(ci, Vector2(x, MID_Y - h), Vector2(x, MID_Y + h), Color(INK, 0.45), 0.07)
		for k in range(-int(h), int(h) + 1): _c(ci, Vector2(x + 0.25, MID_Y + k), 0.07, Color(INK, 0.6))
	var ring := o.duplicate()
	ring.append(o[0])
	_pl(ci, ring, Color("8a4a2c"), 0.34)
	_pl(ci, ring, INK, 0.10)
	for g in [[0.38, 1.7, 1.0], [0.60, 1.25, -1.36]]:
		var c := Vector2(lerpf(a, b, g[0]), MID_Y)
		for k in 8:
			var d := Vector2.from_angle(t * g[2] + k * TAU / 8)
			_l(ci, c + d * g[1] * 0.7, c + d * (g[1] + 0.28), Color("b0703c"), 0.5)
		_c(ci, c, g[1], Color("b0703c"))
		_a(ci, c, g[1], 0, TAU, 32, INK, 0.08)
		for k in 4: _l(ci, c, c + Vector2.from_angle(t * g[2] + k * PI / 2) * g[1] * 0.85, Color(INK, 0.6), 0.14)
		_c(ci, c, 0.3, INK)
	var f := Vector2(lerpf(a, b, 0.20), MID_Y)
	_c(ci, f, 0.8, Color("2b2b2b"))
	_c(ci, f, 0.5, Color("0d0d0d"))

const MID_Y := 6.5
