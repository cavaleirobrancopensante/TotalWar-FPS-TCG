extends RefCounted
## Run by test/check.tscn.
func run(t: Node) -> bool:
	var C := Campaign
	var M: GameModule = Mods.of("captain")
	C.begin({"homeland": 1, "captain": "T", "ship": "S", "seed": 31, "difficulty": 1, "ironman": false})
	t.ok(M.officers.size() == 3, "three officers")
	M.officers[0].hurt = 48.0; M.officers[0].skill = 9
	t.ok(M.best() != 0, "a wounded officer stays aboard")
	var was := JSON.stringify(M.officers)
	C.save(); C.load_save(C.saves()[0])
	t.ok(JSON.stringify(M.officers) == was, "officers survive saving")
	C.delete_save(C.id)
	return true
