extends Control
## Puts the screens together. The map is always there; menus and the sea screen are laid over it.

var map: ChartMap
var marks: Marks
var screen: Control              # the one on top: menu, new game, or the sea screen
var _drift := true

func _ready() -> void:
	theme = Kit.theme()
	get_tree().auto_accept_quit = false
	Settings.read()
	map = ChartMap.new()
	map.set_anchors_preset(PRESET_FULL_RECT)
	add_child(map)
	marks = Marks.new()
	marks.map = map
	marks.set_anchors_preset(PRESET_FULL_RECT)
	add_child(marks)
	Campaign.map = map
	Settings.apply(get_tree(), map)
	await get_tree().process_frame
	show_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if Campaign.running: Campaign.save()
		get_tree().quit()

func _swap(s: Control) -> void:
	if screen: screen.queue_free()
	screen = s
	s.set_anchors_preset(PRESET_FULL_RECT)
	s.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(s)

func show_menu() -> void:
	map.active = false
	Sound.set_mood("menu")
	marks.show_ship = false
	marks.homelands_only = false
	marks.show_names = true
	marks.selected = -1
	map.clear_survey()
	# a little of the Atlantic already charted, to show what the game is about
	map.survey(Geo.from_lonlat(-9.0, 40.0), 1150.0)
	map.survey(Geo.from_lonlat(-17.0, 29.5), 700.0)
	map.survey(Geo.from_lonlat(-5.0, 50.5), 700.0)
	map.look_at_world(Geo.from_lonlat(-25.0, 41.0), 5200.0)
	_drift = true
	var m := MainMenu.new()
	m.main = self
	_swap(m)

## Puts a battle over everything; then is called with how it ended.
func fight(me: BattleShip, foe: BattleShip, seed_: int, then: Callable) -> void:
	var s := BattleSim.new()
	s.begin(me, foe, seed_)
	var b := BattleScreen.new()
	b.start(s)
	b.set_anchors_preset(PRESET_FULL_RECT)
	add_child(b)
	map.visible = false
	marks.visible = false
	if screen: screen.visible = false
	map.active = false
	b.finished.connect(func(r):
		b.queue_free()
		map.visible = true
		marks.visible = true
		map.active = Campaign.running
		if screen: screen.visible = true
		then.call(r))

func show_new_game() -> void:
	_drift = false
	map.active = true
	map.clear_survey()
	marks.homelands_only = true
	marks.show_names = false
	var n := NewGame.new()
	n.main = self
	_swap(n)

func start(opts: Dictionary) -> void:
	marks.homelands_only = false
	_swap(Control.new())
	Campaign.begin(opts)
	_enter()

func resume(d: Dictionary) -> void:
	_swap(Control.new())
	var s := _enter.bind()
	s.call()
	Campaign.load_save(d)
	map.look_at_world(Campaign.pos, 1400.0)

func _enter() -> void:
	_drift = false
	map.active = true
	marks.show_ship = true
	marks.show_names = true
	if Campaign.running: map.fly_to(Campaign.pos, 1100.0, 2.2)
	var s := SeaScreen.new()
	s.main = self
	_swap(s)

func _process(dt: float) -> void:
	if _drift: map.cam_x += dt * 2.2 / map.px
