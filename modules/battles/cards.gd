class_name Cards
## Every card, and which room, gun or officer puts it in the deck. To add one from another module: put it in ALL with a
## "play": func(ship), and name the part that brings it in FROM_PART.

static var ALL := {
	# what: how many seconds it lasts, or what it loads; the text is what the player reads
	"helm": {"name": "Hard Over", "cost": 1, "text": "She turns twice as fast for 10 seconds."},
	"aback": {"name": "Sails Aback", "cost": 1, "text": "Lose most of your speed at once."},
	"double": {"name": "Double Shot", "cost": 2, "text": "Your next broadside hits twice as hard, at three quarters of the range."},
	"chain": {"name": "Chain Shot", "cost": 1, "text": "Your next broadside tears sails and rigging instead of the hull."},
	"grape": {"name": "Grape Shot", "cost": 1, "text": "Your next broadside kills crew. Half the range."},
	"runout": {"name": "Run Out the Guns", "cost": 3, "text": "Every gun is loaded, now."},
	"volley": {"name": "Swivels", "cost": 1, "text": "Sweep her deck, if she is within 90 metres."},
	"pray": {"name": "Steady the Men", "cost": 1, "text": "Morale rises by 20, and falls half as fast for 15 seconds."},
	"wounds": {"name": "Bind the Wounds", "cost": 1, "text": "Three of the fallen get back on their feet."},
	"plug": {"name": "Plug the Holes", "cost": 2, "text": "Mend 12 hull and stop two leaks."},
	"pumps": {"name": "Man the Pumps", "cost": 1, "text": "Stop every leak and put out every fire."},
	"rations": {"name": "Hot Rations", "cost": 0, "text": "Morale rises by 8. Draw a card."},
	"orders": {"name": "Captain's Orders", "cost": 0, "text": "Gain 2 command."},
	"wind": {"name": "Read the Wind", "cost": 1, "text": "A third more pull from every sail for 15 seconds."},
	"tow": {"name": "Boats Away", "cost": 2, "text": "The boats tow her head round by a quarter turn towards the enemy's side."},
	"allhands": {"name": "All Hands", "cost": 1, "text": "Guns load half as fast again for 15 seconds."},
	"jury": {"name": "Jury Rig", "cost": 2, "text": "A quarter of her lost rigging is set up again."},
	"aimed": {"name": "Aimed Fire", "cost": 1, "text": "Your next broadside flies much straighter."},
	"rake": {"name": "On the Down Roll", "cost": 2, "text": "Your next broadside strikes low: every hit starts a leak."},
	"board": {"name": "Boarders Away", "cost": 2, "text": "Grapple her if she is within 45 metres, and fight it out on deck."},
	"rally": {"name": "Rally", "cost": 1, "text": "Morale rises by 15, and by 15 more if it is below 40."},
}
## Parts that bring cards. A list means the first such part brings the first card, and so on round.
static var FROM_PART := {"helm": ["helm"], "chapel": ["pray"], "surgery": ["wounds"], "workshop": ["plug", "jury"], "pump": ["pumps"], "galley": ["rations"], "cabin": ["orders"],
	"charts": ["wind"], "boat": ["tow"], "magazine": ["double"], "swivel": ["volley"], "six": ["chain", "", "grape", "", "runout", ""], "twelve": ["double", "", "grape", "", "runout", "", "chain", ""],
	"bunks": ["allhands", "", "", "", "aback", "", "", ""]}
## What kind of officer each one is, and the cards he brings. A skill of 5 or more brings both twice.
const TEMPER := {"gunner": ["aimed", "rake"], "boatswain": ["wind", "jury"], "marine": ["board", "rally"], "steward": ["rally", "plug"]}

static func temper(name_: String) -> String: return TEMPER.keys()[absi(hash(name_)) % 4]

## The deck: [card, where it comes from, the item that carries it (or -1 for an officer)]
static func deck(plan: ShipPlan, officers: Array) -> Array:
	var out := []
	var seen := {}
	for k in plan.items.size():
		var t: String = plan.items[k].t
		if not FROM_PART.has(t): continue
		var list: Array = FROM_PART[t]
		var n: int = seen.get(t, 0)
		seen[t] = n + 1
		if t == "swivel" and n % 2 == 1: continue
		var c: String = list[n % list.size()]
		if t == "swivel": c = "volley"
		if c == "" or (n >= list.size() * 2): continue
		out.append([c, ShipPlan.PARTS[t].name, k])
	for o in officers:
		if o.get("hurt", 0.0) > 0.0: continue
		for r in (2 if o.skill >= 5 else 1):
			for c in TEMPER[temper(o.name)]: out.append([c, o.name, -1])
	return out
