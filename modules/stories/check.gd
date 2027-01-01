extends RefCounted
## Run by test/check.tscn: reads every story of every module, looks for broken branches, and plays them all at random.
func run(t: Node) -> bool:
	var C := Campaign
	var M: GameModule = Mods.of("stories")
	var words := ["text", "go", "days"]
	var set_ := {}
	var asked := {}
	var branches := 0
	for id: String in M.all:
		var s: Dictionary = M.all[id]
		t.ok(s.get("where", "") in ["", "sea", "port"], id + ": where is sea or port")
		t.ok(s.scenes.has("start"), id + ": has a start")
		var seen := {"start": true}
		var todo := ["start"]
		while not todo.is_empty():
			var at: String = todo.pop_back()
			var sc: Dictionary = s.scenes[at]
			var here := "%s/%s" % [id, at]
			t.ok(sc.has("title") or s.has("title"), here + ": title")
			t.ok(sc.has("text") and sc.get("options", []).size() > 0, here + ": text and options")
			t.ok(sc.options.any(func(o): return not o.has("if")) or sc.options.size() > 1, here + ": there is always something to choose")
			for o: Dictionary in sc.options:
				_conditions(t, M, o, here, asked)
				t.ok(o.has("say") and o.has("well") and o.well.has("text"), here + ": what is done, and how it ends")
				t.ok(o.get("chance", 100) >= 100 or o.has("badly"), here + ": a risk can go badly")
				for w in ["well", "badly"]:
					var out: Dictionary = o.get(w, {})
					for k in out:
						t.ok(k in words or M.effects.has(k) or k == "fight", "%s: nobody knows the word %s" % [here, k])
						if k == "flag": for f in (out[k] if out[k] is Array else [out[k]]): set_[f] = true
						if k == "know": t.ok(C.discoveries.has(out[k]), here + ": unknown discovery")
						if k == "later": t.ok(M.all.has(out[k].story) and M.all[out[k].story].scenes.has(out[k].get("scene", "start")), here + ": later leads nowhere")
					if out.has("go"):
						branches += 1
						t.ok(s.scenes.has(out.go), here + ": goes to a scene that is not there: " + out.go)
						if s.scenes.has(out.go) and not seen.has(out.go): seen[out.go] = true; todo.append(out.go)
		_conditions(t, M, s, id, asked)
		for x in s.scenes:
			if not seen.has(x) and not M.all.values().any(func(q): return JSON.stringify(q).contains('"scene":"%s"' % x)): t.ok(false, "%s/%s: no way to get there" % [id, x])
	for f in asked: t.ok(set_.has(f), "a story asks for the flag %s, which none sets" % f)
	print("stories ", M.all.size(), ", scene to scene ", branches, ", flags ", set_.size())
	# play them, in any order, and never be left without an answer
	var deepest := {}
	for k in 60:
		C.begin({"homeland": k % 12, "captain": "T", "ship": "S", "seed": 300 + k, "difficulty": k % 3, "ironman": false})
		for n in 40:
			C.gold = 300; C.crew = 20; C.hull = C.hull_max; C.food = 900.0
			if C.pending.is_empty():
				if n % 2 == 0: M.day(n % 4 == 0)
				if C.pending.is_empty(): M.tell(M.all.keys().pick_random(), "start", {"place": "Nowhere", "purse": 50, "chest": 80, "part": 20, "half": 40})
				if C.pending.is_empty() : continue
			if C.pending.mod != "stories": C.settled(); continue
			var list: Array = M.options()
			deepest["%s/%s" % [C.pending.story, C.pending.scene]] = true
			var r: Dictionary = M.choose(list.pick_random(), Mods.of("captain").best())
			t.ok(r.text != "" and not r.text.contains("{"), "the outcome reads well: " + r.text)
			C.hours += 24.0 * 9
		if k == 0:
			C.pending = {"mod": "stories", "story": "wreck", "scene": "log", "vars": {}}
			M.waiting = [{"story": "widow", "scene": "start", "hour": C.hours}]
			C.save(); C.load_save(C.saves()[0])
			t.ok(C.pending.scene == "log" and M.waiting.size() == 1, "a story goes on after loading")
			C.load_save(C.saves()[0].merged({"pending": {"id": "storm"}}, true))
			t.ok(C.pending.get("story", "") == "storm", "a question from an old save is still asked")
		C.delete_save(C.id)
	print("scenes reached ", deepest.size())
	return true

func _conditions(t: Node, M: GameModule, x: Dictionary, here: String, asked: Dictionary) -> void:
	for c: String in x.get("if", []):
		var w := c.trim_prefix("not ").split(" ", true, 1)
		t.ok(w.size() == 2 and M.conditions.has(w[0]), "%s: nobody knows the condition %s" % [here, c])
		if w[0] == "flag" and not c.begins_with("not "): asked[w[1]] = true
