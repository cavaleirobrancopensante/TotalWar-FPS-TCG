class_name Settings
## What the player has chosen for the interface. Kept between campaigns.

static var fullscreen := true
static var scale := 1.0
static var engraving := true
static var stop_on_find := true
static var music := 0.7
static var effects := 0.8

static func read() -> void:
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") != OK: return
	fullscreen = c.get_value("view", "fullscreen", fullscreen)
	scale = c.get_value("view", "scale", scale)
	engraving = c.get_value("view", "engraving", engraving)
	music = c.get_value("sound", "music", music)
	effects = c.get_value("sound", "effects", effects)
	stop_on_find = c.get_value("play", "stop_on_find", stop_on_find)

static func write() -> void:
	var c := ConfigFile.new()
	c.set_value("view", "fullscreen", fullscreen)
	c.set_value("view", "scale", scale)
	c.set_value("view", "engraving", engraving)
	c.set_value("play", "stop_on_find", stop_on_find)
	c.set_value("sound", "music", music)
	c.set_value("sound", "effects", effects)
	c.save("user://settings.cfg")

static func apply(tree: SceneTree, map: ChartMap) -> void:
	tree.root.content_scale_factor = scale
	Sound.apply()
	map.set_engraving(engraving)
	if OS.has_feature("web") or OS.get_cmdline_user_args().has("--windowed"): return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want: DisplayServer.window_set_mode(want)
