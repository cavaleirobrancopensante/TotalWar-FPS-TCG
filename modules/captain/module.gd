class_name CaptainModule
extends GameModule
## The captain and the officers: who they are, how good, and whether they are on their feet.

var officers: Array = []         # {name, skill, hurt (hours until well)}

func begin(_opts: Dictionary) -> void:
	officers = []
	var names := Homelands.MATES.duplicate()
	for i in 3:
		officers.append({"name": names.pop_at(Campaign._rng.randi() % names.size()), "skill": Campaign._rng.randi_range(1, 5), "hurt": 0.0})

func save() -> Dictionary: return {"officers": officers}

func restore(d: Dictionary) -> void:
	if not d.has("officers"): begin({}); return
	officers = []
	for o in d.officers: officers.append({"name": o.name, "skill": int(o.skill), "hurt": float(o.hurt)})

func hours(h: float, _in_port: bool) -> void:
	for o in officers: o.hurt = maxf(0.0, o.hurt - h * (2.0 if Campaign.plan.count("cabin") > 0 else 1.0))

## The one to send: on his feet, and the most skilled.
func best() -> int:
	var b := 0
	for i in officers.size():
		if officers[i].hurt <= 0.0 and (officers[b].hurt > 0.0 or officers[i].skill > officers[b].skill): b = i
	return b

func learn(o: Dictionary, chance: float) -> bool:
	if Campaign._rng.randf() >= chance or o.skill >= 9: return false
	o.skill += 1
	return true

func books(_screen: SeaScreen) -> Array: return [[20, "Captain", _book]]

func _book(v: VBoxContainer) -> void:
	Kit.put(v, [Kit.label("%s of %s" % [Campaign.captain, Homelands.LIST[Campaign.homeland].name], 24, Kit.ital, Kit.SEA),
		Kit.fact("Difficulty", ["Easy", "Normal", "Hard"][Campaign.difficulty] + (", Ironman" if Campaign.ironman else "")),
		Kit.fact("Days since you took command", str(int(Campaign.hours / 24.0) - 59)),
		Kit.fact("Waters charted", Kit.thousands(Campaign.charted) + " km²"),
		Kit.fact("Places found", "%d of %d" % [Campaign.found.size(), Campaign.sites.size()]),
		Kit.fact("World", str(Campaign.seed_)), HSeparator.new(), Kit.label("Your officers", 24, Kit.caps)])
	for o in officers:
		v.add_child(Kit.fact(o.name, "Skill %d%s" % [o.skill, ", wounded for %d days" % ceili(o.hurt / 24.0) if o.hurt > 0 else ""], Kit.WAX if o.hurt > 0 else Kit.INK))
