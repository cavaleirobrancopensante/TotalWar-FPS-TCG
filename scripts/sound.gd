extends Node
## Music by mood, and the small sounds. Pieces come from Triumviwar and the owner's sound library (see CREDITS.md).

const MOODS := {
	"menu": ["menu_11", "menu_4", "crown_peace_3"],
	"sea": ["crown_peace_10", "menu_4", "crown_peace_3", "clock_peace_3", "crown_peace_5", "clock_peace_5"],
	"port": ["crown_peace_2", "crown_peace", "crown_peace_11", "crown_peace_8", "hub_study"],
	"yard": ["hub_workshop", "clock_peace_5"],
	"danger": ["brood_peace_5", "clock_peace_3"],
	"trial": ["crown_battle_9", "crown_peace_10"],
	"battle": ["crown_battle", "crown_battle_12", "crown_battle_2"],
	"won": ["win_crown"],
	"lost": ["defeat_crown"],
}
const TITLES := {"menu_11": "Crown of Ashes", "menu_4": "Over the High Passes", "crown_peace_3": "Ballad of the Lost Regiment", "crown_peace_10": "Dawn Over the Colony",
	"clock_peace_3": "Rust and Rain", "crown_peace_5": "The Chapel at Dawn", "clock_peace_5": "The Lantern Waltz", "crown_peace_2": "The Orchard Minuet", "crown_peace": "The King's Muster",
	"crown_peace_11": "Candlelit Sarabande", "crown_peace_8": "Court Waltz by Candlelight", "hub_study": "The Last Study", "hub_workshop": "Spring-Wound Remembrance",
	"brood_peace_5": "Mist on the Brood-Mere", "crown_battle_9": "Beating to Quarters", "defeat_crown": "Defeat", "crown_battle": "Pike and Shot", "crown_battle_12": "Campaign of the Crown", "crown_battle_2": "Volley Fire", "win_crown": "Victory"}
## Loudness of each small sound, in decibels
const LEVEL := {"click": -12.0, "open": -14.0, "back": -14.0, "toggle": -14.0, "placed": -8.0, "place": -8.0, "remove": -14.0, "hammer": -10.0, "build": -6.0, "bell": -10.0, "toll": -8.0, "stamp": -8.0, "error": -12.0, "crash": -8.0, "gun1": -9.0, "gun2": -10.0, "hit1": -11.0, "hit2": -11.0, "blast": -5.0, "blades": -12.0, "musket": -12.0, "alert": -12.0}
const FILES := {"place": "placed", "build": "hammer"}
var mood := ""
var now := ""
var _a: Array[AudioStreamPlayer] = []
var _on := 0
var _sfx: Array[AudioStreamPlayer] = []
var _sea: AudioStreamPlayer
var _harbour: AudioStreamPlayer
var _recent: Array = []
var _rest := 0.0
var _streams := {}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for n in ["Music", "Effects", "Sea"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -60.0
		add_child(p)
		_a.append(p)
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		_sfx.append(p)
	_sea = _loop("sea")
	_harbour = _loop("harbour")
	get_tree().node_added.connect(func(n):
		if n is Button and not n.has_meta("quiet"): n.pressed.connect(play.bind("click")))

func _loop(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Sea"
	p.volume_db = -60.0
	var s: AudioStreamOggVorbis = load("res://audio/sfx/%s.ogg" % n)
	s.loop = true
	p.stream = s
	add_child(p)
	return p

func apply() -> void:
	for v in [["Music", Settings.music], ["Effects", Settings.effects], ["Sea", Settings.effects]]:
		var i := AudioServer.get_bus_index(v[0])
		AudioServer.set_bus_mute(i, v[1] <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.001, v[1])))

func play(n: String) -> void:
	var f: String = FILES.get(n, n)
	if not _streams.has(f): _streams[f] = load("res://audio/sfx/%s.ogg" % f)
	for p in _sfx:
		if not p.playing:
			p.stream = _streams[f]
			p.volume_db = LEVEL.get(n, -10.0)
			p.pitch_scale = randf_range(0.95, 1.05) if n in ["place", "placed", "remove", "hammer", "gun1", "gun2", "hit1", "hit2", "blades"] else 1.0
			p.play()
			return

func set_mood(m: String) -> void:
	if m == mood: return
	mood = m
	_next()

func _next() -> void:
	var pool: Array = MOODS[mood].filter(func(x): return not _recent.has(x))
	if pool.is_empty(): pool = MOODS[mood]
	now = pool[0] if mood == "menu" and _recent.is_empty() else pool.pick_random()
	_recent.append(now)
	if _recent.size() > 3: _recent.pop_front()
	_on = 1 - _on
	_a[_on].stream = load("res://audio/music/%s.ogg" % now)
	_a[_on].volume_db = -30.0
	_a[_on].play()
	_rest = 6.0

func _process(dt: float) -> void:
	if mood == "": return
	for i in 2:
		var to := 0.0 if i == _on else -60.0
		_a[i].volume_db = move_toward(_a[i].volume_db, to, dt * (18.0 if i == _on else 24.0))
		if i != _on and _a[i].playing and _a[i].volume_db <= -55.0: _a[i].stop()
	if not _a[_on].playing and mood not in ["lost", "won"]:      # a little silence between pieces
		_rest -= dt
		if _rest <= 0.0: _next()
	var port := Campaign.running and Campaign.in_port() >= 0 and Campaign.friendly(Campaign.in_port())
	_fade(_sea, -15.0 if mood in ["trial", "battle"] else -26.0 if Campaign.running else -28.0, dt)
	_fade(_harbour, -24.0 if port and mood == "port" else -60.0, dt)

func _fade(p: AudioStreamPlayer, to: float, dt: float) -> void:
	p.volume_db = move_toward(p.volume_db, to, dt * 20.0)
	if p.volume_db > -55.0 and not p.playing: p.play()
	elif p.volume_db <= -55.0 and p.playing: p.stop()
