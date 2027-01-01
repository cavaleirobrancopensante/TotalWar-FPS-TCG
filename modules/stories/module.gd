class_name StoriesModule
extends GameModule
## Stories that branch. Each is one file in the stories folder of any module; how to write one is in STORIES.md.
## Another module can teach the stories new words: add to `conditions` and `effects` in its setup.

var all := {}                    # id -> the story
var conditions := {}             # word -> func(what follows the word) -> bool
var effects := {}                # word -> func(value) -> what to tell the player, or ""
var flags := {}                  # what has been decided before
var told := {}                   # stories that are told once, and have been
var waiting: Array = []          # [{story, scene, hour}]: the rest of something begun earlier
var searched := {}
var next := {}                   # the question to ask after this one; an effect may set it
var _screen: SeaScreen

func needs() -> Array: return ["captain"]

func setup() -> void:
	Campaign.discoveries.boiler = ["The boiler", "Your shipwrights have the drawings, and nowhere yet to build it."]
	Campaign.discoveries.charts = ["The surveyor's methods", "Your lookouts chart further."]
	conditions = {
		"know": func(x): return Campaign.known.has(x),
		"flag": func(x): return flags.has(x),
		"gold": func(x): return Campaign.gold >= int(x),
		"crew": func(x): return Campaign.crew >= int(x),
		"food": func(x): return Campaign.food >= int(x) * Campaign.crew,
		"part": func(x): return Campaign.plan.count(x) > 0,
		"day": func(x): return Campaign.hours / 24.0 - 59.0 >= int(x),
		"module": func(x): return Mods.has(x),
	}
	effects = {
		"crew": func(x): Campaign.crew = maxi(0, Campaign.crew + int(x)); return "%+d crew" % int(x),
		"food": func(x): Campaign.food = clampf(Campaign.food + x * Campaign.crew, 0.0, maxf(Campaign.food, Campaign.plan.stats().food)); return "%+d days of food" % int(x),
		"gold": func(x): Campaign.gold = maxi(0, Campaign.gold + int(x)); return "%+d crowns" % int(x),
		"hull": func(x): Campaign.hull = clampf(Campaign.hull + x, 0.0, Campaign.hull_max); return "%+d hull" % int(x),
		"know": func(x): Campaign.known[x] = Campaign.hours; return "Discovery: %s" % Campaign.discoveries[x][0].to_lower(),
		"flag": func(x):
			for f in (x if x is Array else [x]): flags[f] = Campaign.hours
			return "",
		"unflag": func(x): flags.erase(x); return "",
		"later": func(x): waiting.append({"story": x.story, "scene": x.get("scene", "start"), "hour": Campaign.hours + x.days * 24.0}); return "",
	}
	_read.call_deferred()

func _read() -> void:
	for f in Mods.files("stories"):
		var s = JSON.parse_string(FileAccess.get_file_as_string(f))
		if s is Dictionary and s.has("scenes"): all[f.get_file().get_basename()] = s
		else: push_error("This story cannot be read: " + f)

# ---- the campaign ----------------------------------------------------------------------------------------------------

func begin(_opts: Dictionary) -> void: flags = {}; told = {}; waiting = []; searched = {}; next = {}

func save() -> Dictionary: return {"flags": flags, "told": told.keys(), "waiting": waiting, "searched": searched.keys()}

func restore(d: Dictionary) -> void:
	begin({})
	flags = d.get("flags", {})
	waiting = d.get("waiting", [])
	for k in d.get("told", []): told[k] = true
	for i in d.get("searched", []): searched[int(i)] = true

func weight(in_port: bool) -> float: return 0.58 if not _pool(in_port).is_empty() else 0.0

func _pool(in_port: bool) -> Array:
	return all.keys().filter(func(k):
		var s: Dictionary = all[k]
		return s.get("where", "") == ("port" if in_port else "sea") and not s.get("called", false) and not told.has(k) and holds(s))

func happen(in_port: bool) -> void:
	var pool := _pool(in_port)
	var total := 0.0
	for k in pool: total += all[k].get("weight", 1.0)
	var roll := Campaign._rng.randf() * total
	for k in pool:
		roll -= all[k].get("weight", 1.0)
		if roll < 0.0: tell(k); return

func day(in_port: bool) -> void:
	for w in waiting.duplicate():
		if not Campaign.pending.is_empty(): return
		if Campaign.hours < w.hour: continue
		if not all.has(w.story): waiting.erase(w); continue
		var where: String = all[w.story].get("where", "")
		if where != "" and where != ("port" if in_port else "sea"): continue
		waiting.erase(w)
		if holds(all[w.story]): tell(w.story, w.scene)

## Are all its conditions met? "gold 40", "know boiler", "not flag spared"
func holds(x: Dictionary) -> bool:
	for c: String in x.get("if", []):
		var no := c.begins_with("not ")
		var w := c.trim_prefix("not ").split(" ", true, 1)
		if not conditions.has(w[0]) or bool(conditions[w[0]].call(w[1])) == no: return false
	return true

## Begin a story, or go on with it. vars: names and numbers the story may use, like {place}.
func tell(story: String, scene := "start", vars := {}) -> void:
	if all[story].get("once", false): told[story] = true
	Campaign.ask({"mod": id, "story": story, "scene": scene, "vars": vars})
	Campaign.put_again()

func reopen(p: Dictionary) -> bool:
	if p.get("id", "") == "ruin": _ruin(int(p.site)); return true          # saved before 0.4
	if p.has("id") and all.has(p.id): tell(p.id); return true
	if p.get("mod", "") != id or not all.has(p.story) or not all[p.story].scenes.has(p.scene): return false
	if _screen: _show()
	return true

# ---- telling ---------------------------------------------------------------------------------------------------------

func scene() -> Dictionary: return all[Campaign.pending.story].scenes[Campaign.pending.scene]
func style() -> String: return scene().get("style", all[Campaign.pending.story].get("style", "cards"))
func words(t: String) -> String:
	var v: Dictionary = Campaign.pending.get("vars", {}).duplicate()
	v.merge({"ship": Campaign.ship_name, "captain": Campaign.captain})
	return t.format(v)
func title() -> String: return words(scene().get("title", all[Campaign.pending.story].get("title", "")))
func options() -> Array:
	var list: Array = scene().options.filter(holds)
	return list if not list.is_empty() else [{"say": "Carry on", "well": {"text": "You leave it at that."}}]

func odds(o: Dictionary, officer: int) -> int:
	if o.get("chance", 100) >= 100: return 100
	var first := style() == "first person"
	var help := (4 if Campaign.plan.count("chapel") > 0 else 0) + (4 if first and Campaign.plan.count("boat") > 0 else 0)
	var who: Dictionary = Mods.of("captain").officers[officer]
	return clampi(roundi(Mods.modify("odds", o.chance + (who.skill - 2) * 4 + [10, 0, -8][Campaign.difficulty] + help, {"option": o, "officer": who, "style": style()})), 5, 97)

## The player has chosen. Returns {well, text, effects}; what comes next, if anything, is then Campaign.pending.
func choose(o: Dictionary, officer: int) -> Dictionary:
	var C := Campaign
	var vars: Dictionary = C.pending.get("vars", {})
	var who: Dictionary = Mods.of("captain").officers[officer]
	var well: bool = C._rng.randf() * 100.0 < odds(o, officer)
	var out: Dictionary = o.get("well", {}) if well else o.get("badly", {})
	var fx := out.duplicate()
	var text := words(out.get("text", ""))
	var head := title()
	for k in fx:
		if fx[k] is String and vars.has(fx[k]): fx[k] = vars[fx[k]]
	if not well and fx.get("crew", 0) < 0 and C.plan.count("surgery") > 0:
		fx.crew += 1
		if fx.crew == 0: fx.erase("crew")
	if fx.get("hull", 0) < 0 and C.plan.count("pump") > 0: fx.hull = roundi(fx.hull * 0.75)
	next = {"mod": id, "story": C.pending.story, "scene": out.go, "vars": vars} if out.has("go") else {}
	var bits := []
	for k in fx:
		if not effects.has(k): continue
		var say: String = effects[k].call(fx[k])
		if say != "": bits.append(say)
	var days: float = fx.get("days", 0)
	if days > 0: bits.append("%d days lost" % int(days))
	if o.get("chance", 100) < 100:
		if well:
			if Mods.of("captain").learn(who, 0.5): bits.append("%s learns from it" % who.name)
		elif fx.has("crew") and C._rng.randf() < 0.5: who.hurt = 24.0 * 21; bits.append("%s is wounded" % who.name)
	C.note("%s: %s" % [head, text], "plain" if well else "warn")
	if days > 0: C._pass(days * 24.0, false)
	if not C.running or C.pending.is_empty(): next = {}                 # lost on the way
	elif C.crew < 5: next = {}; C._lost("There are too few hands left to work the %s. She drives ashore in the night." % C.ship_name)
	elif C.hull <= 0.0: next = {}; C._lost("The %s cannot take any more. She goes down in an hour." % C.ship_name)
	else:
		C.pending = next
		C.save()
	C.changed.emit()
	return {"well": well, "text": text, "effects": bits}

# ---- on the screen ---------------------------------------------------------------------------------------------------

func enter(s: SeaScreen) -> void:
	_screen = s
	s.tree_exiting.connect(func(): if _screen == s: _screen = null)

func _show() -> void:
	Sound.play("alert")
	var s := _screen
	var v := s.dialog()
	var list := options()
	var head := title()
	var officers: Array = Mods.of("captain").officers
	Kit.put(v, [Kit.label(head, 38, Kit.caps), Kit.label(words(scene().text), 21, null, Kit.INK, true), HSeparator.new()])
	var chosen := [Mods.of("captain").best()]
	var opts := Kit.col(8)
	var fill := func():
		Kit.clear(opts)
		for o: Dictionary in list:
			var n := odds(o, chosen[0])
			var b := Kit.button("", func(): _outcome(head, choose(o, chosen[0])))
			b.custom_minimum_size.y = 48
			var br := Kit.row(8)
			br.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			br.offset_left = 16; br.offset_right = -16
			br.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var a := Kit.grow(Kit.label(words(o.say), 20, Kit.bold)) as Label
			var d := Kit.label("No risk" if n >= 100 else "%d in 100" % n, 20, null, Kit.WAX if n < 55 else Kit.SEA)
			for l: Label in [a, d]:
				l.size_flags_vertical = Control.SIZE_EXPAND_FILL
				l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			Kit.put(br, [a, d])
			b.add_child(br)
			opts.add_child(b)
	if list.any(func(o): return o.get("chance", 100) < 100):
		v.add_child(Kit.label("Who goes?", 20, Kit.ital, Kit.FADED))
		var r := Kit.row(8)
		var g := ButtonGroup.new()
		for i in officers.size():
			var o: Dictionary = officers[i]
			var b := Kit.button("%s, skill %d" % [o.name, o.skill] if o.hurt <= 0 else "%s is wounded" % o.name, func(): chosen[0] = i; fill.call())
			b.toggle_mode = true
			b.button_group = g
			b.button_pressed = i == chosen[0]
			b.disabled = o.hurt > 0.0
			r.add_child(Kit.grow(b))
		v.add_child(r)
	fill.call()
	v.add_child(opts)

func _outcome(head: String, res: Dictionary) -> void:
	var s := _screen
	if s == null or not Campaign.running or s.modal == null or s.modal.has_meta("over"): return
	var v := s.dialog(600)
	Kit.put(v, [Kit.label(head, 34, Kit.caps), Kit.label(res.text, 22, null, Kit.INK, true)])
	if res.effects: v.add_child(Kit.label(",  ".join(res.effects), 20, Kit.bold, Kit.SEA if res.well else Kit.WAX, true))
	var b := Kit.button("Carry on", func(): s.shut(); Campaign.put_again(), true)
	v.add_child(b)
	b.grab_focus()

# ---- ruins -----------------------------------------------------------------------------------------------------------

func place(_s: SeaScreen, i: int, box: VBoxContainer) -> void:
	if Campaign.kinds[i] != "ruin": return
	var b := Kit.button("Already searched" if searched.has(i) else "Send men ashore", _ruin.bind(i), true)
	b.disabled = searched.has(i)
	box.add_child(b)

func _ruin(i: int) -> void:
	searched[i] = true
	tell("ruin", "start", {"place": Campaign.sites[i][0], "purse": 60 + hash(i + Campaign.seed_) % 120})
