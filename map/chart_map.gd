class_name ChartMap
extends Control
## The world map. Zooms from the whole Earth to a single bay with lines that stay sharp, and shows only what has been
## surveyed in full; everywhere else is the empire's old chart.

signal tapped(world: Vector2, screen: Vector2)
signal hovered(world: Vector2)
signal view_changed

const LEVELS := [1, 3, 5, 7]
const MAX_PX := 1500000.0        # world width in pixels at the closest zoom (about 27 m a pixel at the equator)
const SURVEY := 2048
# engraved water lines along every coast, drawn widest first: a line, then the sea painted back inside it
const RINGS := [[37.0, Color(0.16, 0.24, 0.27, 0.20)], [35.0, Color(0, 0, 0, 0)], [23.0, Color(0.16, 0.24, 0.27, 0.32)],
	[21.2, Color(0, 0, 0, 0)], [12.0, Color(0.16, 0.24, 0.27, 0.46)], [10.4, Color(0, 0, 0, 0)]]

var cam_x := 0.5
var cam_y := 0.38
var px := 2400.0                 # how many pixels wide the whole world is now
var goal_px := 2400.0
var active := true               # false behind the main menu
var fill_shader: Shader = preload("res://shaders/fill.gdshader")
var line_shader: Shader = preload("res://shaders/line.gdshader")
var survey_img: Image
var survey_tex: ImageTexture
var blank: ImageTexture
var _survey_dirty := false
var _vec := MapPack.new("res://data/map/vector.pack")
var _relief := MapPack.new("res://data/map/relief.pack")
var _tiles := {}
var _shown := 1
var _paper: ColorRect
var _old: Array[Node2D] = []
var _level_nodes := {}
var _world: Node2D
var _drag := false
var _drag_moved := 0.0
var _anchor := Vector2.ZERO      # the point on screen that stays put while zooming
var _last := [0.0, 0.0, 0.0, Vector2.ZERO]
var _fly: Array = []

func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	var im := Image.create(4, 4, false, Image.FORMAT_L8)
	blank = ImageTexture.create_from_image(im)
	survey_img = Image.create(SURVEY, SURVEY, false, Image.FORMAT_L8)
	survey_tex = ImageTexture.create_from_image(survey_img)
	_paper = ColorRect.new()
	_paper.set_anchors_preset(PRESET_FULL_RECT)
	_paper.mouse_filter = MOUSE_FILTER_IGNORE
	_paper.material = ShaderMaterial.new()
	_paper.material.shader = preload("res://shaders/paper.gdshader")
	add_child(_paper)
	_build_old()
	_world = Node2D.new()
	add_child(_world)
	for z in LEVELS:
		var lv := Node2D.new()
		for i in 13: lv.add_child(Node2D.new())
		_world.add_child(lv)
		_level_nodes[z] = lv
	var v := ColorRect.new()
	v.set_anchors_preset(PRESET_FULL_RECT)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.material = ShaderMaterial.new()
	v.material.shader = preload("res://shaders/vignette.gdshader")
	add_child(v)

func level_node(z: int) -> Node2D: return _level_nodes[z]

func set_engraving(on: bool) -> void:
	for z in LEVELS:
		for i in RINGS.size(): _level_nodes[z].get_child(1 + i).visible = on

func _build_old() -> void:
	var pack := MapPack.new("res://data/map/old.pack")
	var lines := PackedFloat32Array()
	var f := ChartTile._fill(pack.read_raw(0, 0, 0), [0], lines)
	var mesh := ChartTile._mesh(f)
	var n := lines.size() / 4
	var tex := ChartTile.points_texture(lines)
	for copy in 3:
		var nd := Node2D.new()
		add_child(nd)
		_old.append(nd)
	for pass_ in 5:
		for nd in _old:
			if pass_ == 3:
				var land := MeshInstance2D.new()
				land.mesh = mesh
				land.material = ShaderMaterial.new()
				land.material.shader = fill_shader
				land.material.set_shader_parameter("kind", 3)
				nd.add_child(land)
				continue
			var first := 0
			while first < n - 1:
				var c := mini(ChartTile.CHUNK, n - 1 - first)
				var m := ShaderMaterial.new()
				m.shader = line_shader
				for kv in [["kind", 2], ["points", tex], ["first", first], ["count", c], ["width", [17.0, 15.4, 8.0, 0.0, 1.6][pass_]],
					["ink", [Color(0.45, 0.33, 0.22, 0.28), Color(0.867, 0.808, 0.671, 0.55), Color(0.45, 0.33, 0.22, 0.20), Color.BLACK, Color(0.36, 0.24, 0.15, 0.85)][pass_]]]:
					m.set_shader_parameter(kv[0], kv[1])
				var it := MeshInstance2D.new()
				it.mesh = ChartTile.line_mesh(c)
				it.material = m
				nd.add_child(it)
				first += c

# ---- where things are ----------------------------------------------------------------------------------------------

func to_screen(w: Vector2) -> Vector2:
	return Vector2((Geo.near_x(w.x, cam_x) - cam_x) * px, (w.y - cam_y) * px) + size * 0.5

func to_world(s: Vector2) -> Vector2:
	return Vector2(cam_x + (s.x - size.x * 0.5) / px, cam_y + (s.y - size.y * 0.5) / px)

func km_per_px() -> float: return Geo.km_per_unit(cam_y) / px

func min_px() -> float: return maxf(size.x * 1.02, size.y * 1.12)

func look_at_world(w: Vector2, width_km := -1.0) -> void:
	_fly = []
	cam_x = w.x; cam_y = w.y
	if width_km > 0.0:
		px = clampf(Geo.km_per_unit(w.y) / width_km * size.x, min_px(), MAX_PX)
		goal_px = px

func fly_to(w: Vector2, width_km := -1.0, secs := 1.6) -> void:
	var to := px if width_km <= 0.0 else clampf(Geo.km_per_unit(w.y) / width_km * size.x, min_px(), MAX_PX)
	_fly = [0.0, secs, cam_x, cam_y, log(px), Geo.near_x(w.x, cam_x), w.y, log(to)]

func zoom_by(f: float, at := Vector2(-1, -1)) -> void:
	_fly = []
	goal_px = clampf(goal_px * f, min_px(), MAX_PX)
	_anchor = size * 0.5 if at.x < 0 else at

# ---- surveying -----------------------------------------------------------------------------------------------------

func clear_survey() -> void:
	survey_img.fill(Color.BLACK)
	_survey_dirty = true

func set_survey(im: Image) -> void:
	survey_img = im
	_survey_dirty = true

## Charts everything within km of a point. Returns how much of it was new, in square kilometres.
func survey(w: Vector2, km: float) -> float:
	var r := km / Geo.km_per_unit(w.y) * SURVEY
	var cx := fposmod(w.x, 1.0) * SURVEY
	var cy := w.y * SURVEY
	var gained := 0.0
	var cell := pow(Geo.km_per_unit(w.y) / SURVEY, 2)
	for j in range(int(cy - r * 1.3) - 1, int(cy + r * 1.3) + 2):
		if j < 0 or j >= SURVEY: continue
		for i in range(int(cx - r * 1.3) - 1, int(cx + r * 1.3) + 2):
			var d := Vector2(i + 0.5 - cx, j + 0.5 - cy).length() / maxf(r, 0.1)
			var v := clampf(1.5 - d, 0.0, 1.0)
			if v <= 0.0: continue
			var ii := posmod(i, SURVEY)
			var old := survey_img.get_pixel(ii, j).r
			if v > old + 0.002:
				survey_img.set_pixel(ii, j, Color(v, v, v))
				if v >= 0.5 and old < 0.5: gained += cell
				_survey_dirty = true
	return gained

func surveyed(w: Vector2) -> bool:
	return survey_img.get_pixel(posmod(int(floorf(w.x * SURVEY)), SURVEY), clampi(int(w.y * SURVEY), 0, SURVEY - 1)).r >= 0.47

# ---- every frame ---------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if size.x < 2.0: return
	if _survey_dirty:
		survey_tex.update(survey_img)
		_survey_dirty = false
	if _fly:
		_fly[0] += dt / _fly[1]
		var t: float = clampf(_fly[0], 0.0, 1.0)
		t = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		px = exp(lerpf(_fly[4], _fly[7], t))
		cam_x = lerpf(_fly[2], _fly[5], t)
		cam_y = lerpf(_fly[3], _fly[6], t)
		goal_px = px
		if _fly[0] >= 1.0: _fly = []
	elif absf(goal_px / px - 1.0) > 0.0005:
		var w := to_world(_anchor)
		px = exp(lerpf(log(px), log(goal_px), 1.0 - exp(-dt * 11.0)))
		cam_x = w.x - (_anchor.x - size.x * 0.5) / px
		cam_y = w.y - (_anchor.y - size.y * 0.5) / px
	if active and get_viewport().gui_get_focus_owner() == null:
		var m := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		if Input.is_physical_key_pressed(KEY_A): m.x -= 1
		if Input.is_physical_key_pressed(KEY_D): m.x += 1
		if Input.is_physical_key_pressed(KEY_W): m.y -= 1
		if Input.is_physical_key_pressed(KEY_S): m.y += 1
		if m != Vector2.ZERO:
			_fly = []
			cam_x += m.x * dt * 900.0 / px
			cam_y += m.y * dt * 900.0 / px
	px = clampf(px, min_px(), MAX_PX)
	goal_px = maxf(goal_px, min_px())
	var half := size.y * 0.5 / px
	cam_y = clampf(cam_y, 0.035 + half, 0.90 - half) if half < 0.43 else 0.4675
	cam_x = fposmod(cam_x, 1.0) if not _fly else cam_x
	_update_tiles()
	var now := [cam_x, cam_y, px, size]
	if now != _last:
		_last = now
		var pm: ShaderMaterial = _paper.material
		pm.set_shader_parameter("cam", Vector2(cam_x, cam_y))
		pm.set_shader_parameter("world_px", px)
		pm.set_shader_parameter("view", size)
		for i in 3:
			_old[i].transform = Transform2D(Vector2(px, 0), Vector2(0, px), Vector2((i - 1 - cam_x) * px, -cam_y * px) + size * 0.5)
		for k in _tiles:
			var t: ChartTile = _tiles[k]
			if t.built: t.place(cam_x, cam_y, px, size * 0.5)
		view_changed.emit()

func _level_for(p: float) -> int:
	var best: int = LEVELS[0]
	for z in LEVELS:
		if p / (1 << z) >= 420.0: best = z
	return best

func _needed(z: int) -> Array:
	var n := 1 << z
	var a := to_world(Vector2(-40, -40)) * n
	var b := to_world(size + Vector2(40, 40)) * n
	var out := []
	for j in range(maxi(0, int(floorf(a.y))), mini(n - 1, int(floorf(b.y))) + 1):
		for i in range(int(floorf(a.x)), int(floorf(b.x)) + 1): out.append(Vector3i(z, i, j))
	return out

func _update_tiles() -> void:
	var want := _level_for(px)
	var need := {}
	for k in _needed(1): need[k] = true
	var complete := true
	if want != 1:
		for k in _needed(want):
			need[k] = true
			if not _tiles.has(k) or not _tiles[k].built: complete = false
	if complete: _shown = want
	var begun := 0
	for k in need:
		if not _tiles.has(k):
			# browsers have no worker threads here: read one tile a frame, so the picture never stands still for long
			if begun > 0 and not OS.has_feature("threads"): break
			begun += 1
			var t := ChartTile.new(k.x, k.y, k.z)
			_tiles[k] = t
			t.task = WorkerThreadPool.add_task(t.load_data.bind(_vec, _relief))
	var budget := 3 if OS.has_feature("threads") else 1
	for k in _tiles.keys():
		var t: ChartTile = _tiles[k]
		if t.ready and not t.built and budget > 0:
			if t.task >= 0:
				WorkerThreadPool.wait_for_task_completion(t.task)
				t.task = -1
			if need.has(k):
				t.build(self)
				t.place(cam_x, cam_y, px, size * 0.5)
				budget -= 1
		# keep the level we are leaving until the new one is whole, then let it go
		if not need.has(k) and t.ready and (k.x != _shown or complete):
			if t.task >= 0: WorkerThreadPool.wait_for_task_completion(t.task)
			t.free_items()
			_tiles.erase(k)
	for z in LEVELS: _level_nodes[z].visible = z == 1 or z == want or z == _shown

func busy() -> bool:
	if _shown != _level_for(px): return true
	for k in _tiles:
		if not _tiles[k].built: return true
	return false

func _exit_tree() -> void:
	for k in _tiles:
		if _tiles[k].task >= 0: WorkerThreadPool.wait_for_task_completion(_tiles[k].task)

# ---- mouse ---------------------------------------------------------------------------------------------------------

func _gui_input(e: InputEvent) -> void:
	if not active: return
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if e.pressed: zoom_by(1.28 if e.factor == 0.0 else pow(1.28, e.factor), e.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if e.pressed: zoom_by(1.0 / 1.28 if e.factor == 0.0 else pow(1.28, -e.factor), e.position)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				if e.pressed:
					get_viewport().gui_release_focus()
					_drag = true
					_drag_moved = 0.0
				else:
					if _drag and _drag_moved < 6.0 and e.button_index == MOUSE_BUTTON_LEFT: tapped.emit(to_world(e.position), e.position)
					_drag = false
	elif e is InputEventMouseMotion:
		if _drag:
			_drag_moved += e.relative.length()
			if _drag_moved >= 6.0:
				_fly = []
				cam_x -= e.relative.x / px
				cam_y -= e.relative.y / px
				goal_px = px
		else: hovered.emit(to_world(e.position))
	elif e is InputEventMagnifyGesture: zoom_by(e.factor, e.position)
	elif e is InputEventPanGesture: zoom_by(pow(1.1, -e.delta.y), e.position)
