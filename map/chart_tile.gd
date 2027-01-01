class_name ChartTile
extends RefCounted
## One square of the map. The heavy reading happens on a worker thread; the pictures and shapes are made on the main one.

const Q := 60000.0
const MARGIN := 0.02
const CHUNK := 8192          # line segments drawn with one shared mesh
const BREAK := Vector2(-9.0, 0.0)

var z: int
var x: int                   # may be below 0 or past the edge: the world repeats sideways
var y: int
var ready := false           # data read
var built := false           # on screen
var items: Array[CanvasItem] = []
var _land: Array = []
var _lake: Array = []
var _isle: Array = []
var _coast := PackedFloat32Array()
var _shore := PackedFloat32Array()
var _river := PackedFloat32Array()
var _sea_img: Image
var _land_img: Image
var _fit := Vector4(0, 0, 1, 1)
var task := -1

static var _line_meshes := {}
static var _quad: ArrayMesh
static var _blank: ImageTexture

func _init(z_: int, x_: int, y_: int) -> void:
	z = z_; x = x_; y = y_

# ---- on the worker thread ------------------------------------------------------------------------------------------

func load_data(vec: MapPack, relief: MapPack) -> void:
	var n := 1 << z
	var wx := posmod(x, n)
	var b := vec.read_raw(z, wx, y)
	if not b.is_empty():
		var at := [0]
		_land = _fill(b, at, _coast, wx, n)
		_lake = _fill(b, at, _shore, wx, n)
		_isle = _fill(b, at, _shore, wx, n)
		_lines(b, at)
	# the relief goes down to level 5; deeper tiles show their part of a level 5 picture
	var rz := mini(z, 5)
	var k := 1 << (z - rz)
	var rx := wx / k
	var ry := y / k
	_sea_img = _webp(relief.read(rz, rx, ry * 2))
	_land_img = _webp(relief.read(rz, rx, ry * 2 + 1))
	if _sea_img:
		var s := float(_sea_img.get_width())
		var inner := (s - 4.0) / s
		_fit = Vector4(2.0 / s + inner * (wx % k) / k, 2.0 / s + inner * (y % k) / k, inner / k, inner / k)
		if z == 1:
			_sea_img.generate_mipmaps()
			if _land_img: _land_img.generate_mipmaps()
	ready = true

static func _webp(b: PackedByteArray) -> Image:
	if b.is_empty(): return null
	var im := Image.new()
	return im if im.load_webp_from_buffer(b) == OK else null

static func _coords(b: PackedByteArray, o: int, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var v := 0
	for i in n:
		v = (v + b[o + i] + (b[o + n + i] << 8)) & 0xFFFF
		out[i] = v / Q * (1.0 + 2.0 * MARGIN) - MARGIN
	return out

## Reads rings and triangles; adds the rings to lines, leaving out the edges where a shape was cut at the tile's border.
static func _fill(b: PackedByteArray, at: Array, lines: PackedFloat32Array, tx := 0, n := 1) -> Array:
	var o: int = at[0]
	var nr := b.decode_u32(o)
	var np := b.decode_u32(o + 4)
	var ni := b.decode_u32(o + 8)
	o += 12
	at[0] = o + nr * 4 + np * 4 + ni * 3
	if np == 0: return []
	var px := _coords(b, o + nr * 4, np)
	var py := _coords(b, o + nr * 4 + np * 2, np)
	var verts := PackedVector2Array()
	verts.resize(np)
	for i in np: verts[i] = Vector2(px[i], py[i])
	var lo := -MARGIN + 1e-4
	var hi := 1.0 + MARGIN - 1e-4
	# the source cuts some land along the 0 and 180 degree meridians; that cut is not a coast
	var seams := PackedFloat32Array()
	for m: float in [0.0, 0.5, 1.0]:
		var sx := m * n - tx
		if sx > -MARGIN * 2.0 and sx < 1.0 + MARGIN * 2.0: seams.append(sx)
	var base := 0
	for r in nr:
		var cnt := b.decode_u32(o + r * 4)
		var open := false
		for i in cnt:
			var p := verts[base + i]
			var q := verts[base + (i + 1) % cnt]
			if (p.x < lo and q.x < lo) or (p.x > hi and q.x > hi) or (p.y < lo and q.y < lo) or (p.y > hi and q.y > hi):
				open = false
				continue
			var seam := false
			for sx in seams:
				if absf(p.x - sx) < 6e-4 and absf(q.x - sx) < 6e-4 and absf(p.y - q.y) > 8.0 * absf(p.x - q.x): seam = true
			if seam:
				open = false
				continue
			if not open:
				_push(lines, BREAK.x, 0.0, 0.0)
				_push(lines, p.x, p.y, 0.0)
				open = true
			lines.push_back(q.x); lines.push_back(q.y); lines.push_back(0.0); lines.push_back(0.0)
		base += cnt
	var io := o + nr * 4 + np * 4
	var idx := PackedInt32Array()
	idx.resize(ni)
	var v := 0
	for i in ni:
		v = (v + b[io + i] + (b[io + ni + i] << 8) + (b[io + 2 * ni + i] << 16)) & 0xFFFFFF
		idx[i] = v
	return [verts, idx]

static func _push(a: PackedFloat32Array, x_: float, y_: float, w: float) -> void:
	a.push_back(x_); a.push_back(y_); a.push_back(w); a.push_back(0.0)

func _lines(b: PackedByteArray, at: Array) -> void:
	var o: int = at[0]
	var nl := b.decode_u32(o)
	var np := b.decode_u32(o + 4)
	o += 8
	if np == 0: return
	var px := _coords(b, o + nl * 8, np)
	var py := _coords(b, o + nl * 8 + np * 2, np)
	var base := 0
	for l in nl:
		var cnt := b.decode_u32(o + l * 4)
		var rank := b.decode_u32(o + nl * 4 + l * 4)
		var w := maxf(0.0, 2.4 - rank * 0.3) * (0.5 if z <= 3 else 1.0)
		_push(_river, BREAK.x, 0.0, 0.0)
		for i in cnt: _push(_river, px[base + i], py[base + i], w)
		base += cnt

# ---- on the main thread --------------------------------------------------------------------------------------------

static func quad() -> ArrayMesh:
	if _quad == null:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_quad = ArrayMesh.new()
		_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _quad

## A mesh of n empty quads; the line shader moves every corner into place.
static func line_mesh(n: int) -> ArrayMesh:
	var size := 64
	while size < n: size *= 2
	if not _line_meshes.has(size):
		var v := PackedVector2Array()
		v.resize(size * 4)
		var idx := PackedInt32Array()
		idx.resize(size * 6)
		for i in size:
			var k := i * 6
			var q := i * 4
			idx[k] = q; idx[k + 1] = q + 1; idx[k + 2] = q + 2; idx[k + 3] = q; idx[k + 4] = q + 2; idx[k + 5] = q + 3
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.custom_aabb = AABB(Vector3(-0.1, -0.1, 0), Vector3(1.2, 1.2, 0))
		_line_meshes[size] = m
	return _line_meshes[size]

static func points_texture(p: PackedFloat32Array) -> ImageTexture:
	p = p.duplicate()
	var h := (p.size() / 4 + 1023) / 1024
	p.resize(h * 1024 * 4)
	return ImageTexture.create_from_image(Image.create_from_data(1024, h, false, Image.FORMAT_RGBAF, p.to_byte_array()))

func build(map: ChartMap) -> void:
	built = true
	var n := 1 << z
	var sea_tex: Texture2D = ImageTexture.create_from_image(_sea_img) if _sea_img else map.blank
	var land_tex: Texture2D = ImageTexture.create_from_image(_land_img) if _land_img else map.blank
	var common := {"origin": Vector2(float(posmod(x, n)) / n, float(y) / n), "span": 1.0 / n, "survey": map.survey_tex,
		"relief_sea": sea_tex, "relief_land": land_tex, "uv_fit": _fit}
	var lv := map.level_node(z)
	_add(lv, 0, quad(), map.fill_shader, common, {"kind": 0})
	if _coast.size() > 0:
		var tex := points_texture(_coast)
		if z > 1:
			for i in map.RINGS.size():
				_add_lines(map, lv, 1 + i, tex, _coast.size() / 4, common, {"kind": 1, "width": map.RINGS[i][0], "ink": map.RINGS[i][1]})
		_add_lines(map, lv, 12, tex, _coast.size() / 4, common, {"width": 1.0 if z == 1 else 1.7, "ink": Color(0.17, 0.13, 0.10, 0.95)})
	if _land: _add(lv, 8, _mesh(_land), map.fill_shader, common, {"kind": 1})
	if _river.size() > 0:
		_add_lines(map, lv, 9, points_texture(_river), _river.size() / 4, common, {"width": 0.8, "ink": Color(0.20, 0.38, 0.45, 0.85)})
	if _lake: _add(lv, 10, _mesh(_lake), map.fill_shader, common, {"kind": 2})
	if _isle: _add(lv, 11, _mesh(_isle), map.fill_shader, common, {"kind": 1})
	if _shore.size() > 0:
		_add_lines(map, lv, 12, points_texture(_shore), _shore.size() / 4, common, {"width": 0.8, "ink": Color(0.18, 0.28, 0.32, 0.8)})
	_land = []; _lake = []; _isle = []; _coast = PackedFloat32Array(); _shore = PackedFloat32Array(); _river = PackedFloat32Array()
	_sea_img = null; _land_img = null

static func _mesh(f: Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = f[0]
	a[Mesh.ARRAY_INDEX] = f[1]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _add_lines(map: ChartMap, lv: Node2D, layer: int, tex: Texture2D, n: int, common: Dictionary, extra: Dictionary) -> void:
	var first := 0
	while first < n - 1:
		var c := mini(CHUNK, n - 1 - first)
		var e := extra.duplicate()
		e.merge({"points": tex, "first": first, "count": c})
		_add(lv, layer, line_mesh(c), map.line_shader, common, e)
		first += c

func _add(lv: Node2D, layer: int, mesh: Mesh, shader: Shader, common: Dictionary, extra: Dictionary) -> void:
	var m := ShaderMaterial.new()
	m.shader = shader
	for k in common: m.set_shader_parameter(k, common[k])
	for k in extra: m.set_shader_parameter(k, extra[k])
	var it := MeshInstance2D.new()
	it.mesh = mesh
	it.material = m
	lv.get_child(layer).add_child(it)
	items.append(it)

func place(cam_x: float, cam_y: float, world_px: float, mid: Vector2) -> void:
	var n := 1 << z
	var s := world_px / n
	var t := Transform2D(Vector2(s, 0), Vector2(0, s), Vector2((float(x) / n - cam_x) * world_px + mid.x, (float(y) / n - cam_y) * world_px + mid.y))
	for i in items: i.transform = t

func free_items() -> void:
	for i in items: i.queue_free()
	items.clear()
