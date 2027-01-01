# Writing a story

A story is one file in a folder called `stories`, here or in any other module. The name of the file is the name of the story.
No code, and no list to add it to.

```json
{
	"title": "A hull without masts",
	"where": "sea",
	"scenes": {
		"start": {
			"text": "A ship lies low in the water with no colours and no boats.",
			"options": [
				{
					"say": "Board her",
					"chance": 55,
					"well": { "text": "On the captain's table a log lies open.", "food": 12, "go": "log" },
					"badly": { "text": "Three men do not come back up the ladder.", "crew": -3 }
				},
				{ "say": "Leave her", "well": { "text": "You note her position and sail on." } }
			]
		},
		"log": { "title": "The last page", "text": "...", "options": [] }
	}
}
```

It begins at `start`. `go` leads to another scene, and that is how it branches. Without `go`, the story ends there.

## The story

| Word | Meaning |
| --- | --- |
| `title`, `text` | May contain `{ship}` and `{captain}`. A scene may have its own title. |
| `where` | `sea` or `port` |
| `style` | `cards` or `first person`: how it will be played one day. A ship's boat helps in first person. |
| `if` | Conditions for it to happen at all |
| `called` | `true`: never by chance, only when another story asks for it |
| `once` | `true`: once in a campaign |
| `weight` | 1 is usual, 3 is three times as often |

## An option

| Word | Meaning |
| --- | --- |
| `say` | What you do |
| `chance` | Out of 100, for a middling officer. Without it there is no risk, and nobody has to be sent. |
| `if` | Conditions. An option that does not fit is not shown. |
| `well`, `badly` | How it ends |

## How it ends

| Word | Example |
| --- | --- |
| `text` | What happened |
| `crew`, `gold`, `hull` | `-3` |
| `food`, `days` | In days |
| `know` | `"boiler"`, a discovery |
| `flag`, `unflag` | `"log"`: remember this for later, or forget it. A list works too. |
| `go` | `"log"`: the next scene, at once |
| `later` | `{"story": "widow", "days": 25}`: another story, weeks from now. It waits until you are in port or at sea, whichever it needs. |
| `fight` | `{"ship": 1, "skill": 4, "name": "Marguerite"}`: a battle. Ships: 0 cutter, 1 brig, 2 merchantman, 3 frigate, 4 clockwork. Ask for it with `"if": ["module battles"]` when the story is not in the battles folder. |

## Conditions

`"gold 40"`, `"crew 10"`, `"food 5"`, `"day 200"` (at least that much), `"flag log"`, `"know boiler"`, `"part chapel"`, `"module battles"`.
Put `not` in front for the opposite: `"not flag log"`.

## Is it right?

`test/check.tscn` reads every story and names any branch that leads nowhere, scene nobody can reach, unknown word, or flag that
is asked for and never set. Then it plays them all, sixty campaigns long.

To follow one that branches, read `wreck.json`, then `widow.json`, then `widow_brother.json`.
