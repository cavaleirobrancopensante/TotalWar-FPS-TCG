class_name Homelands
## The coastal nations you can begin from. To add one, copy a block: "port" must be a name in data/map/places.json.

const LIST := [
	{"name": "Ireland", "port": "Cork", "line": "A green island on the edge of the ocean",
		"text": "The swarms never crossed the water, and the machines never came. Nor did anyone else. The harbours are quiet, the granaries are low, and the young have begun to look west.",
		"good": "Far from every danger", "bad": "Little money and few seamen", "crew": 20, "food": 55, "gold": 120, "hull": 100},
	{"name": "Portugal", "port": "Lisbon", "line": "The last shipwrights of the Atlantic",
		"text": "Lisbon kept its slipways when the empire let everything else go. The trade winds begin at its door and lead to both halves of the world.",
		"good": "A sound ship and open ocean", "bad": "Land borders nobody watches", "crew": 26, "food": 70, "gold": 200, "hull": 100},
	{"name": "Venice", "port": "Venice", "line": "Rich, old and surrounded",
		"text": "The city bought its way out of the fall. Its banks still honour imperial coin, but every road out of the lagoon belongs to somebody else.",
		"good": "A full purse", "bad": "A narrow sea with crowded shores", "crew": 24, "food": 60, "gold": 480, "hull": 90},
	{"name": "Iceland", "port": "Reykjavík", "line": "Ash, ice and very good sailors",
		"text": "A few thousand people who never stopped going to sea. They have fish, patience, and old maps of a coast further west.",
		"good": "A hardy crew", "bad": "Hard seas on every side", "crew": 30, "food": 90, "gold": 80, "hull": 95},
	{"name": "Denmark", "port": "Copenhagen", "line": "Keepers of the strait",
		"text": "Whoever sails between the Baltic and the ocean passes under Danish guns. Lately, nobody has sailed at all.",
		"good": "Two seas within reach", "bad": "The old Clockwork heartland is not far", "crew": 26, "food": 60, "gold": 240, "hull": 100},
	{"name": "Malta", "port": "Valletta", "line": "A fortress in the middle sea",
		"text": "The Knights held the walls after the capital stopped answering. They have cannon, a hospital, and no land to grow bread.",
		"good": "Trained men", "bad": "Stores for a month", "crew": 34, "food": 32, "gold": 220, "hull": 100},
	{"name": "Bahia", "port": "Salvador", "line": "Brazil's first harbour",
		"text": "The upper city still rings its bells. Inland there are only rumours, and the forest has taken the imperial road.",
		"good": "Food in plenty", "bad": "A continent behind you, and no news from it", "crew": 26, "food": 110, "gold": 160, "hull": 90},
	{"name": "Newfoundland", "port": "St. John's", "line": "Fog, cod and the nearest shore",
		"text": "Fishing families around one deep harbour. When the supply ships stopped they simply went on fishing.",
		"good": "Food, and a continent next door", "bad": "Poor, and the ice comes early", "crew": 22, "food": 95, "gold": 90, "hull": 95},
	{"name": "Zanzibar", "port": "Zanzibar", "line": "The island of the monsoon",
		"text": "Half the year the wind blows to India, and half the year it blows back. The merchants here have lived by that since before the empire.",
		"good": "Steady winds both ways", "bad": "Nobody has come from the south in years", "crew": 24, "food": 70, "gold": 260, "hull": 90},
	{"name": "Cochin", "port": "Kochi", "line": "The pepper coast",
		"text": "An old Christian coast of lagoons and boatyards. Its ships once carried spice to every port the empire had.",
		"good": "Goods worth selling", "bad": "The interior is silent", "crew": 26, "food": 75, "gold": 320, "hull": 90},
	{"name": "Manila", "port": "Manila", "line": "Between two oceans",
		"text": "Seven thousand islands, one walled city. The great Pacific crossing used to begin here, and the sailing orders are still on file.",
		"good": "Islands to chart on every side", "bad": "Storm season", "crew": 28, "food": 70, "gold": 200, "hull": 95},
	{"name": "Nagasaki", "port": "Nagasaki", "line": "The closed harbour",
		"text": "One port open to strangers, by old custom. The engineers on the hill have kept their books dry and their questions to themselves.",
		"good": "A careful people with money put by", "bad": "No friends, and no enemies yet", "crew": 24, "food": 65, "gold": 320, "hull": 100},
]
const CAPTAINS := ["Tomás Ferreira", "Brigid O'Shea", "Marco Zen", "Inês Duarte", "Conn Mac Cárthaigh", "Anna Lindqvist", "João Batista Reis", "Lucia Contarini", "Peter Holm", "Maria da Glória", "Ignatius Chacko", "Diego Salonga", "Teresa Cassar", "Father Michael Roche", "Paulo Miki Sato", "Helga Jónsdóttir", "Simon Galea", "Catarina Nunes", "Edmund Power", "Rafael Lacson", "Agnes Kuriakose", "Niels Brahe", "Salim bin Said", "Rosa Mendes"]
const SHIPS := ["Stella Maris", "Saint Brendan", "Perseverance", "Good Hope", "Santa Cruz", "Northern Light", "Fair Return", "Morning Star", "Saint Nicholas", "Constancy", "Pilgrim", "Kittiwake", "São Gabriel", "Deo Gratias", "Saint Elmo", "Second Wind"]
const MATES := ["Joana Pires", "Old Cathal", "Bento Lopes", "Mary Keane", "Gaspar", "Ulf Strand", "Zita Camilleri", "Thomas Varghese", "Little Andrés", "Hanna Bech", "Domingos", "Sister Clare", "Kenji", "Fionn Daly", "Rui Teles"]
