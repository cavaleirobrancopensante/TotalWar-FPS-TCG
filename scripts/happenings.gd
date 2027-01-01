class_name Happenings
## Events. Each has a play style ("first person" or "cards") for when those exist; for now an officer settles it.
## An option is [what you do, base chance in 100, {if it goes well}, {if it does not}, "well", "badly"].
## Effects: crew, food (days), gold, hull, days, know (a discovery).

const SEA := [
	{"id": "storm", "title": "A falling glass", "style": "cards", "text": "The barometer has dropped since dawn and the swell is coming from two directions. There is an hour to decide.",
		"options": [["Run before it under a scrap of sail", 62, {"days": -1}, {"hull": -18, "crew": -1}, "You fly before the storm and come out a day ahead of your reckoning.", "A following sea breaks over the stern and carries away the rail, and a man with it."],
			["Heave to and wait it out", 82, {"days": 2}, {"hull": -10, "days": 2}, "Two wet days, and nothing worse.", "She lies badly to the sea, and the pumps work for two days."]]},
	{"id": "wreck", "title": "A hull without masts", "style": "first person", "text": "A ship lies low in the water with no colours and no boats. Her hatches are nailed shut from the outside.",
		"options": [["Board her and open the hatches", 55, {"gold": 90, "food": 12}, {"crew": -3}, "Only cargo below, and a log that stops in the middle of a sentence. You take what will keep.", "Something young had hatched in the hold. Three men do not come back up the ladder."],
			["Take what is on deck and go", 88, {"gold": 25}, {"hull": -5}, "Rope, a bell, a good anchor. Enough.", "She rolls as you come alongside and stoves in some planking."],
			["Leave her", 100, {}, {}, "You note her position and sail on.", ""]]},
	{"id": "sail", "old": true, "title": "A strange sail", "style": "cards", "text": "A brig has kept the same distance behind you since noon. At sunset she hoists an imperial ensign, seventy years out of date.",
		"options": [["Hail her captain", 64, {"gold": 70, "food": 8}, {"gold": -60}, "They are traders, and lonelier than they are dangerous. You exchange goods and news.", "They are polite, armed and thorough. Your strongbox is lighter when they leave."],
			["Put out the lamps and alter course", 76, {}, {"days": 1, "hull": -6}, "By morning the horizon is empty.", "She guesses the turn. You lose her only after a day of hard sailing."]]},
	{"id": "fever", "title": "Fever below", "style": "cards", "text": "Four men cannot stand, and the surgeon does not like the water in the third cask.",
		"options": [["Throw the casks over and ration the rest", 80, {"food": -6}, {"food": -10, "crew": -1}, "Thirsty days, but the fever goes no further.", "It was in more than one cask. One man dies before you find the clean water."],
			["Boil everything and press on", 58, {}, {"crew": -3}, "Fuel well spent. All four are on their feet within the week.", "It was not the water. You bury three men at sea."]]},
	{"id": "whales", "title": "Whales at dawn", "style": "first person", "text": "Dozens of them, unhurried, close enough to smell. The crew has gone quiet.",
		"options": [["Lower a boat", 48, {"food": 30, "gold": 40}, {"crew": -2}, "One whale, and oil and meat for a month.", "The boat comes back in pieces, and two men short."],
			["Let them pass", 100, {}, {}, "Nobody speaks of it, but the watch is cheerful for days.", ""]]},
	{"id": "ticking", "title": "Something ticking", "style": "first person", "text": "The net comes up with a brass case the size of a coffin. It is sealed, and it is still running.",
		"options": [["Open it", 46, {"know": "boiler"}, {"hull": -16, "crew": -1}, "Inside is a pressure vessel no bigger than a barrel, perfect in every seam. Your carpenter begins to draw.", "A spring as long as the ship lets go at once."],
			["Sell it unopened at home", 90, {"gold": 110}, {"gold": 40}, "A collector asks no questions.", "It stops ticking on the way, and with it most of its price."]]},
]
const PORT := [
	{"id": "engineer", "title": "The woman with the drawings", "style": "cards", "text": "She has walked here from the interior with a roll of plans under her coat. She says she kept an imperial pumping engine alive for nine years, alone.",
		"options": [["Take her into service", 72, {"know": "boiler", "gold": -40}, {"gold": -60}, "She asks for a shed, iron, and to be left alone. The drawings are real.", "She takes the advance and the best mule in town."],
			["Buy the drawings", 50, {"know": "boiler", "gold": -80}, {"gold": -80}, "Half of it is mathematics. The other half is a boiler.", "They turn out to be plans for a fountain."]]},
	{"id": "brawl", "title": "A broken tavern", "style": "first person", "text": "Your crew and the harbour guard have settled an old argument with the furniture. The landlord has a bill, and the guard has two of your men.",
		"options": [["Pay for everything", 95, {"gold": -45}, {"gold": -70}, "Everyone shakes hands, some of them gently.", "The bill grows while you are reading it."],
			["Go down there and get them out", 56, {}, {"crew": -2, "gold": -30}, "A loud voice and a clean coat still count for something here.", "You get a lecture, a fine and a ship two men short."]]},
	{"id": "refugees", "title": "Boats from the south", "style": "cards", "text": "Six fishing boats, eighty people, no luggage. They will not say what they left, only that it was quiet, and then it was not.",
		"options": [["Take them in, and feed them from your stores", 84, {"food": -14, "crew": 5}, {"food": -20}, "Five of them have been to sea and ask to sign on.", "They are ill, and need more than you planned to give."],
			["Send them along the coast", 100, {}, {}, "They row on before the light goes. Your crew watches them out of sight.", ""]]},
	{"id": "surveyor", "title": "An imperial surveyor", "style": "cards", "text": "He is ninety and insists he is still on duty. He offers to correct your charts in exchange for a dinner and an argument.",
		"options": [["Give him both", 85, {"food": -2, "know": "charts"}, {"food": -3}, "He is rude about your navigation and right about the currents. Your lookouts will chart further from now on.", "He falls asleep over the soup."]]},
]

static func find(id: String) -> Dictionary:
	for e in SEA + PORT:
		if e.id == id: return e
	return {}
