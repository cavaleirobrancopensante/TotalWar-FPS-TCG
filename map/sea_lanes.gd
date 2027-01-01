class_name SeaLanes
extends RefCounted
## Finds a way by water between any two points, round capes and through straits, across the date line if that is shorter.

const N := 8192
var ready := false
var _sea: PackedByteArray
var _star := AStar2D.new()
var _count := 0

func load_data() -> void:
	_sea = MapPack.new("res://data/map/sea.pack").read_raw(0, 0, 0)
	var b := MapPack.new("res://data/map/nav.pack").read_raw(0, 0, 0)
	_count = b.decode_u32(0)
	var ne := b.decode_u32(4)
	var xy := b.slice(8, 8 + _count * 8).to_float32_array()
	var e := b.slice(8 + _count * 8).to_int32_array()
	# the world twice, side by side, so a voyage can cross the edge of the map
	_star.reserve_space(_count * 2 + 16)
	for i in _count:
		var p := Vector2(xy[i * 2], xy[i * 2 + 1])
		_star.add_point(i, p)
		_star.add_point(i + _count, p + Vector2(N, 0))
	for k in ne:
		var i := e[k * 2]
		var j := e[k * 2 + 1]
		if absf(xy[i * 2] - xy[j * 2]) < N / 2.0:
			_star.connect_points(i, j)
			_star.connect_points(i + _count, j + _count)
		elif xy[i * 2] > xy[j * 2]: _star.connect_points(i, j + _count)
		else: _star.connect_points(j, i + _count)
	ready = true

func is_sea(w: Vector2) -> bool:
	return _water(int(floorf(w.x * N)), int(w.y * N))

func _water(x: int, y: int) -> bool:
	if y < 0 or y >= N: return false
	var i := y * N + posmod(x, N)
	return (_sea[i >> 3] >> (i & 7)) & 1 == 1

func _clear(a: Vector2, b: Vector2) -> bool:
	var n := int(maxf(absf(a.x - b.x), absf(a.y - b.y)) * 1.5) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if not _water(int(floorf(p.x)), int(p.y)): return false
	return true

## The nearest point a ship can lie to w, or null if there is no water within reach.
func nearest_water(w: Vector2, reach_km := 60.0) -> Variant:
	if is_sea(w): return w
	var p := _star.get_point_position(_star.get_closest_point(Vector2(fposmod(w.x, 1.0) * N, w.y * N))) / N
	return p if Geo.km(w, p) < reach_km else null

func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := Vector2(fposmod(from.x, 1.0), from.y)
	var b := Vector2(Geo.near_x(to.x, a.x), to.y)
	if b.x < 0.0: a.x += 1.0; b.x += 1.0
	a *= N; b *= N
	if _clear(a, b): return PackedVector2Array([a / N, b / N])
	var ids := _star.get_point_path(_star.get_closest_point(a), _star.get_closest_point(b))
	if ids.is_empty(): return PackedVector2Array()
	var p := PackedVector2Array([a])
	p.append_array(ids)
	p.append(b)
	for pass_ in 3:            # pull the string tight
		var q := PackedVector2Array([p[0]])
		var i := 0
		while i < p.size() - 1:
			var step := 1
			for k: int in [96, 48, 24, 12, 7, 5, 4, 3, 2]:
				if i + k < p.size() and _clear(p[i], p[i + k]):
					step = k
					break
			i += step
			q.append(p[i])
		p = q
	for i in p.size(): p[i] /= N
	return p
