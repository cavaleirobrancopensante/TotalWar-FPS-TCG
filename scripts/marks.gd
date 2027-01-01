class_name Marks
extends Control
## Everything written and drawn on top of the map: names, places, the course and the ship.

var map: ChartMap
var selected := -1
var show_ship := false
var show_names := true
var show_wind := false
var homelands_only := false       # while choosing where to begin
var picked_home := 0
var _sea_font := FontVariation.new()
var _land_font := FontVariation.new()
var _hit: Array = []              # [rect, site]
var _pulse := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_sea_font.base_font = Kit.ital
	_sea_font.spacing_glyph = 3
	_land_font.base_font = Kit.caps
	_land_font.spacing_glyph = 3
	map.view_changed.connect(queue_redraw)
	Campaign.changed.connect(queue_redraw)

func _process(dt: float) -> void:
	_pulse = fmod(_pulse + dt, 2.0)
	if selected >= 0 or show_ship: queue_redraw()

func site_at(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for h in _hit:
		if (h[0] as Rect2).grow(5).has_point(p):
			var d := (h[2] as Vector2).distance_to(p)
			if d < bd: bd = d; best = h[1]
	return best

func _free_spot(r: Rect2, taken: Array) -> bool:
	for t in taken:
		if r.intersects(t): return false
	return true

func _text(font: Font, p: Vector2, s: String, sz: int, c: Color, halo: Color) -> void:
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 5, halo)
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

func _draw() -> void:
	if map == null: return
	_hit.clear()
	var taken: Array = []
	if show_wind and show_ship: _winds()
	if show_ship: _course()
	if homelands_only:
		for i in Homelands.LIST.size():
			var s := Campaign.site_index(Homelands.LIST[i].port)
			var p := map.to_screen(Campaign.site_pos(s))
			if i == picked_home: draw_arc(p, 15 + sin(_pulse * PI) * 2.0, 0, TAU, 40, Kit.WAX, 2.5, true)
			draw_circle(p, 6.0 if i != picked_home else 8.0, Kit.WAX if i == picked_home else Kit.INK, true, -1, true)
			var n: String = Homelands.LIST[i].name
			var w := Kit.caps.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			_text(Kit.caps, p + Vector2(14, 8), n, 24, Kit.WAX if i == picked_home else Kit.INK, Color(Kit.PAPER, 0.85))
			_hit.append([Rect2(p + Vector2(-12, -14), Vector2(w + 30, 28)), i, p])
		return
	var zoom := log(map.px / 1600.0) / log(2.0)        # 0 = the whole world on screen
	if Campaign.running and show_ship:
		_targets()
		_sites(zoom, taken)
	if show_names: _names(zoom, taken)
	if show_ship: _ship()

func _targets() -> void:
	for c in Campaign.caches:
		if c.done: continue
		var p := map.to_screen(Campaign.harbour(c.site))
		for k in 2: draw_line(p + Vector2(-9, -9 + 18 * k), p + Vector2(9, 9 - 18 * k), Kit.WAX, 4.0, true)
	for j in Campaign.jobs:
		var at: int = j.from if j.k == "find" and Campaign.found.has(j.to) else j.to
		var p := map.to_screen(Campaign.site_pos(at))
		draw_arc(p, 19, 0, TAU, 40, Color("b98a3a"), 3.0, true)

func _sites(zoom: float, taken: Array) -> void:
	var view := Rect2(Vector2.ZERO, size).grow(30)
	var late: Array = []
	for i in Campaign.sites.size():
		var s: Array = Campaign.sites[i]
		var known: bool = Campaign.found.has(i)
		var rank: int = s[3]
		var wanted: bool = Campaign.heard.has(i) or Campaign.jobs.any(func(j): return j.to == i or j.from == i)
		if i != selected and not wanted and i != Campaign.home_site and (rank > 2.2 + zoom * 1.55 if known else (rank > 1.2 + zoom * 0.7 or rank > 5)): continue
		var p := map.to_screen(Campaign.site_pos(i))
		if not view.has_point(p): continue
		var kind: String = Campaign.kinds[i] if known else ""
		var r := Rect2(p - Vector2(9, 9), Vector2(18, 18))
		if i != selected and not wanted and i != Campaign.home_site and not _free_spot(r, taken): continue
		taken.append(r)
		icon(self, p, kind, i == Campaign.home_site)
		if i == selected: draw_arc(p, 15 + sin(_pulse * PI) * 1.5, 0, TAU, 40, Kit.WAX, 2.0, true)
		late.append([i, p, known, kind, r])
	for l in late:
		var n: String = Campaign.sites[l[0]][0]
		var big: bool = Campaign.sites[l[0]][3] <= 2
		var font: Font = Kit.bold if l[2] else Kit.ital
		var sz := (19 if big else 17) if l[2] else 18
		var w := font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var p: Vector2 = l[1]
		var hit := Rect2(l[4])
		for o: Vector2 in [Vector2(13, 6), Vector2(-13 - w, 6), Vector2(-w / 2, -14), Vector2(-w / 2, 26)]:
			var r := Rect2(p + o + Vector2(-2, -sz * 0.8), Vector2(w + 4, sz))
			if _free_spot(r, taken) or l[0] == selected:
				taken.append(r)
				hit = hit.merge(r)
				_text(font, p + o, n, sz, Kit.INK if l[2] else Color(0.42, 0.29, 0.19), Color(Kit.PAPER, 0.75 if l[2] else 0.45))
				break
		_hit.append([hit, l[0], p])

## One small drawing for each kind of place.
static func icon(ci: CanvasItem, p: Vector2, kind: String, home := false) -> void:
	var ink := Kit.INK
	match kind:
		"home", "town", "heir":
			var c := Kit.SEA if kind == "home" else Color("b98a3a") if kind == "town" else Color("6b3f78")
			if home:
				ci.draw_circle(p, 10, Kit.PAPER, true, -1, true)
				ci.draw_arc(p, 10, 0, TAU, 32, ink, 1.5, true)
			ci.draw_circle(p, 6, c, true, -1, true)
			ci.draw_arc(p, 6, 0, TAU, 24, ink, 1.5, true)
			if kind == "heir":
				ci.draw_polyline(PackedVector2Array([p + Vector2(-5, -8), p + Vector2(-5, -13), p + Vector2(-2, -10), p + Vector2(0, -14), p + Vector2(2, -10), p + Vector2(5, -13), p + Vector2(5, -8)]), ink, 1.6, true)
			elif home:
				ci.draw_line(p, p + Vector2(0, -24), ink, 2.0, true)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(1, -24), p + Vector2(17, -20), p + Vector2(1, -15)]), Kit.WAX)
		"ruin":
			for o in [Vector2(-5, 0), Vector2(0, 0), Vector2(5, 0)]:
				ci.draw_line(p + o + Vector2(0, 5), p + o + Vector2(0, -2 - absf(o.x) * 0.6 + (4 if o.x > 0 else 0)), ink, 2.4)
			ci.draw_line(p + Vector2(-8, 6), p + Vector2(8, 6), ink, 1.6)
		"brood":
			ci.draw_circle(p, 7, Color("4d6b2f"), true, -1, true)
			for a in 3:
				var d := Vector2.from_angle(-PI / 2 + (a - 1) * 0.55)
				ci.draw_line(p - d * 4, p + d * 10, Color("1f2a14"), 2.2, true)
			ci.draw_arc(p, 7, 0, TAU, 24, Color("1f2a14"), 1.5, true)
		"clockwork":
			for a in 8:
				var d := Vector2.from_angle(a * TAU / 8)
				ci.draw_line(p + d * 5, p + d * 10, ink, 3.0, true)
			ci.draw_circle(p, 7, Color("a8472c"), true, -1, true)
			ci.draw_arc(p, 7, 0, TAU, 24, ink, 1.5, true)
			ci.draw_circle(p, 2.5, ink, true, -1, true)
		"empty":
			ci.draw_arc(p, 4.5, 0, TAU, 20, Color(ink, 0.6), 1.2, true)
		_:
			ci.draw_circle(p, 3, Color(0.42, 0.29, 0.19), true, -1, true)
			ci.draw_arc(p, 6, 0, TAU, 20, Color(0.42, 0.29, 0.19, 0.7), 1.0, true)

func _names(zoom: float, taken: Array) -> void:
	var view := Rect2(Vector2(-200, 0), size + Vector2(400, 0))
	for l in Campaign.labels:
		var rank: int = l[3]
		var kind: int = l[4]
		var width: float = l[5] * map.px
		if kind == 2:
			if zoom > 1.8: continue
		elif rank > 0.6 + zoom * 1.25 or width < 46.0 or width > size.x * 4.5: continue
		var p := map.to_screen(Vector2(l[1], l[2]))
		if not view.has_point(p): continue
		var s: String = l[0]
		var font: Font = _sea_font if kind == 0 else _land_font
		var sz := 30 if kind == 2 else clampi(int(width / maxf(s.length(), 6) * 1.1), 17, 32)
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var r := Rect2(p + Vector2(-w / 2, -sz * 0.7), Vector2(w, sz))
		if not _free_spot(r, taken): continue
		taken.append(r)
		var c := Color(0.13, 0.25, 0.30, 0.85) if kind == 0 else Color(0.30, 0.20, 0.12, 0.72)
		if kind == 0 and not (Campaign.running and map.surveyed(Vector2(l[1], l[2]))): c = Color(0.42, 0.29, 0.19, 0.75)
		draw_string(font, p + Vector2(-w / 2, sz * 0.3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

func _course() -> void:
	if Campaign.path.is_empty(): return
	var pts := PackedVector2Array([map.to_screen(Campaign.pos)])
	for q in Campaign.path:
		var prev := pts[-1]
		var s := (q - Vector2(map.cam_x, map.cam_y)) * map.px + size * 0.5
		s.x += roundf((prev.x - s.x) / map.px) * map.px
		pts.append(s)
	for i in pts.size() - 1:
		if Rect2(Vector2.ZERO, size).grow(50).intersects(Rect2(pts[i], Vector2.ZERO).expand(pts[i + 1]).grow(1)):
			draw_dashed_line(pts[i], pts[i + 1], Kit.WAX, 2.5, 9.0, true, true)
	var e := pts[-1]
	draw_line(e + Vector2(-7, -7), e + Vector2(7, 7), Kit.WAX, 3.0, true)
	draw_line(e + Vector2(-7, 7), e + Vector2(7, -7), Kit.WAX, 3.0, true)

func _ship() -> void:
	var p := map.to_screen(Campaign.pos)
	draw_set_transform(p, Campaign.heading, Vector2.ONE * 1.25)
	draw_colored_polygon(PackedVector2Array([Vector2(19, 0), Vector2(10, 6), Vector2(-11, 6), Vector2(-15, 3), Vector2(-15, -3), Vector2(-11, -6), Vector2(10, -6)]), Color("5a3a22"))
	draw_polyline(PackedVector2Array([Vector2(19, 0), Vector2(10, 6), Vector2(-11, 6), Vector2(-15, 3), Vector2(-15, -3), Vector2(-11, -6), Vector2(10, -6), Vector2(19, 0)]), Kit.INK, 1.5, true)
	for x in [7.0, -5.0]:
		var half := 12.0 if x > 0 else 14.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, -half), Vector2(x + 5, 0), Vector2(x, half), Vector2(x - 2, 0)]), Color("fbf6e8"))
		draw_polyline(PackedVector2Array([Vector2(x - 2, 0), Vector2(x, -half), Vector2(x + 5, 0), Vector2(x, half), Vector2(x - 2, 0)]), Kit.INK, 1.2, true)
	draw_set_transform(Vector2.ZERO)

func _winds() -> void:
	var step := 110.0
	var o := Vector2(fposmod(-map.cam_x * map.px, step), fposmod(-map.cam_y * map.px, step))
	for j in range(-1, int(size.y / step) + 2):
		for i in range(-1, int(size.x / step) + 2):
			var s := o + Vector2(i, j) * step
			var w := map.to_world(s)
			if w.y < 0.03 or w.y > 0.97 or not Campaign.lanes.is_sea(w): continue
			var v := Campaign.wind(w)
			var d := v.normalized()
			var l := clampf(v.length() * 1.7, 8.0, 44.0)
			var c := Color(Kit.INK, 0.5)
			draw_line(s - d * l * 0.5, s + d * l * 0.5, c, 1.6, true)
			draw_line(s + d * l * 0.5, s + d * (l * 0.5 - 8) + d.orthogonal() * 4.5, c, 1.6, true)
			draw_line(s + d * l * 0.5, s + d * (l * 0.5 - 8) - d.orthogonal() * 4.5, c, 1.6, true)
