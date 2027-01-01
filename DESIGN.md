# Design document

Working title: TotalWar-FPS-TCG. First written 1 January 2027. Version 0.1 (menus, interface and world map) was built the same day.

How to read this page: **Decided** is what the owner chose. **Proposed** is a suggestion he has not confirmed line by line, and can be changed freely. **Open** still needs an answer.

## 1. The game in one paragraph

About a century after *Triumviwar*, the empire has fractured. You belong to a small coastal nation on the real Earth, and nobody knows any more what lies beyond the horizon. You design a sailing ship room by room, cross oceans on real winds, land on wild shores, build outposts with your own hands and fight for them. You try to survive and grow. The world is different every time you play.

## 2. What each inspiration gives us

| Inspiration | What we take |
| --- | --- |
| Total War | The grand map, settlements, large field battles |
| Mount & Blade: Warband | The open-ended goal, a rolling clock, starting small, leading men in person |
| Cosmoteer | Designing the vessel piece by piece, where the layout decides how it performs |
| Banners of Ruin | A small party whose members shape the card deck |
| Crusader Kings | The character sheet, traits, relationships, events |
| Unturned | Building and survival in first person, holding out against waves |
| Deep Rock Galactic | Small squad expeditions in first person; caves later |

## 3. Setting

**Decided**
- The same world as *Triumviwar*, about 100 years later (around 2867).
- The empire has fractured. The player starts in a small coastal nation, chosen at the start.
- The real Earth, with today's coastlines.
- The whole world begins unexplored.

**Proposed**
- The old imperial charts survive. Coastlines are drawn from the start, but everything on them is a century out of date. The mystery is who lives there now, not the shape of the land.
- Why the empire fell stays disputed: each fragment tells its own version. This protects the ending of *Triumviwar*.
- No magic, as in *Triumviwar*. Everything works by physical means.
- Keep the Suez and Panama canals as places to fight over.

## 4. Goal, winning and losing

**Decided**
- Survive and grow, open-ended, as in Warband. There is no required ending.
- Ironman mode: you can die, and then the game is over.

**Proposed**
- Reuniting the empire is possible but never required.
- Normal mode: defeat usually means wounds, capture or being washed ashore, not the end.
- Ironman keeps one save. On death, a final page tells your life story.
- Ironman never kills you by a hidden dice roll. Death follows a risk you could see.
- The world grows with you, so the late game does not go flat: swarms spread, machines wake, rivals unite.

## 5. A new world every campaign

**Decided**
- The geography never changes. Where enemies appear, and the random events, change every time.

**Proposed: what changes**
- The Brood: where Queens nest and how far the swamps have spread.
- The Clockwork: where machines still run, and where they have wound down and wait.
- The empire's heirs: which fragments survived, and whether they are friends, rivals or pretenders.
- Treasure: arsenals, shipyards, relics, rare ship parts.

**Proposed: rules for fairness**
- Each world comes from a seed, so it can be replayed or shared.
- A safe zone around home; danger grows with distance.
- Events should come from the state of the world where possible. A swarm migrates *because* its nest was burned.
- About six starting nations in the first version, each playing differently. Examples: Ireland (isolated, safe, poor), Portugal (open to the Atlantic), Venice (rich, surrounded).

## 6. Character

**Decided**
- Character creation decides who you are.
- Hundreds of possibilities, with a randomiser for each choice.
- A character sheet in the spirit of Crusader Kings.

**Proposed: creation steps**
1. Homeland
2. Birth (noble, merchant, fisherman, orphan, foundling raised by monks...)
3. Youth (cabin boy, seminary, smuggler, shipwright's apprentice...)
4. Career (naval officer, privateer, missionary, engineer, explorer...)
5. Turning point (mutiny, shipwreck, lost family, strange map...)
6. Where you are now: a ruler's heir, a captain with a small ship, or a castaway with nothing. This sets the opening and the difficulty.

Six homelands, 8 births, 8 youths, 10 careers and 10 turning points already give 38,400 lives. Each step has a die, and one die rolls everything. Choices must matter later: a smuggler knows hidden coves, an old shipmate may return as an enemy.

**Proposed: the sheet**
- Skills: Command, Seamanship, Diplomacy, Stewardship, Learning, Fighting.
- Virtues and vices that change through what you do.
- Body: age, wounds, illness, scars.
- People: family, friends, rivals and debts, each with an opinion of you.
- Skills and traits add cards to your deck.
- Officers and rival rulers use a smaller version of the same sheet.

## 7. The ship

**Decided**
- A sailing ship, built in a way similar to Cosmoteer.
- Drag and wind matter.
- A technology tree, helped along by random events, can lead to a boiler or an engine later.

**Proposed: how shape decides sailing**
- Long and narrow: fast, slow to turn, little space.
- Wide: steady, lots of cargo, slow.
- Heavy: sits deeper, has more drag, cannot enter shallow rivers.
- Tall masts or high guns: more speed or range, but the ship leans and can capsize.
- Sails too far forward or back: the ship fights the rudder.
- The player sees five numbers: speed, turning, stability, depth, cargo.
- Three decks: hold, gun deck, top deck.

**Proposed: wind**
- Square sails are strong with the wind behind; triangular sails are better for sailing towards it.
- The world map follows Earth's real wind patterns (trade winds, equatorial calms) with random weather on top.

**Proposed: the ship is the deck of cards**
- Each room adds cards: a gun deck gives *Broadside*, a chapel gives *Steady the Men*, a boiler gives *Full Steam*.
- Officers stationed in rooms add their own.
- When a room is destroyed, its cards leave the deck.

**Proposed: technology**
- Settlements research ordinary improvements. Big leaps need a discovery, such as a Clockwork wreck, a rescued engineer or an imperial workshop.
- Every leap has several routes, so bad luck never locks the player out.
- Steam is a trade-off, not simply better: it ignores the wind, but it is heavy, burns coal and can explode.

## 8. Time

**Decided in principle:** both a rolling clock and passing the turn, with events popping up that you can auto-resolve or play yourself.

**Proposed**
- One clock underneath, used two ways.
- On the move: it rolls while you sail or march, and stops when you stop.
- In port or camp: "pass the week" runs the world ahead while ships are built, wounds heal and research advances.
- Important events stop the clock. Small news goes to a log.

## 9. Events and how they are played

**Proposed rule**
- **First person:** danger on land (raids, rescues, nests, ruins, outposts).
- **Cards:** ships and people (sea duels, negotiations, trials, mutinies).
- **Auto-resolve:** always available, odds shown first. You choose the officer to send; he can gain experience, be hurt or die.
- Only some events offer a choice of style, so that not everything has to be built twice.
- Large field battles are commanded from above, and you can drop into first person as the officer.

## 10. Outposts

**Idea from the owner:** building and survival in first person, for events where you build an outpost and hold it against waves.

**Proposed**
- You land with only the timber, food and guns in your ship's hold.
- Walls, towers and cannon snap together in first person.
- Waves attack, and your soldiers defend with you.
- An outpost that survives stays on the world map and can grow into a town.
- Hunger, thirst and sickness belong to the whole expedition, not to a personal hunger bar.
- Outposts take the place of Deep Rock-style caves in the first version.

## 11. Map data (built in version 0.1)

| Data | Used for | Licence |
| --- | --- | --- |
| GSHHG, full resolution | Coasts and lakes, as lines and shapes at four levels of detail | LGPL 3, credit and licence text included |
| Natural Earth | Relief of land and sea floor, rivers, places, names | Public domain |

- The map takes about 68 MB. Coast lines are drawn, not photographed, so they never blur.
- The relief is about 2 km a pixel. GEBCO (460 m) or Copernicus (30 m) could sharpen it later; both are free, Copernicus needs a credit notice.
- Past the closest data, the map invents its own small detail, always the same in the same place.
- Do not use Google Maps or Google Earth. Avoid OpenStreetMap because of its share-alike licence.

## 12. What can be reused

Nothing has been tested for reuse yet. These are the places to look first.

| From | What |
| --- | --- |
| *Triumviwar*, `scripts/worldwar/` | World War mode: regions, settlements, building chains, armies, sea lanes, computer players. Its map already uses Natural Earth |
| *MusketFPS*, `scripts/` | First-person fighting, regiments and command view, morale, company and supplies, attacks on the camp, character creation with dice, Ironman, weather |
| *TCG-RPG* | The card engine |

*Triumviwar*'s pixel art does not carry over to 3D. *MusketFPS* makes its models in code, which could.

## 13. Technical notes (proposed)

- Godot 4.7, for PC only.
- Store each ship as one grid. Draw it from above for building and in 3D for walking around.
- In large battles, regiments think as blocks rather than man by man. Move heavy code to C++ only if measurements show it is needed.
- All campaign state lives in one saved world. Every play style reads from it and writes its result back.

## 14. Build order (proposed)

Each step must be playable, and fun by itself, before the next begins.

1. **Ship builder and sailing:** a 2D grid, hull, masts, wind, drag and the five numbers. One deck to begin with.
2. **Sea duel with cards:** rooms and officers supply the deck.
3. **World map:** exploration, the clock, starting nations, a handful of events. *First version done in 0.1, ahead of steps 1 and 2 at the owner's request.*
4. **Character creation and sheet.**
5. **Going ashore:** walk the ship in 3D, land, build an outpost, survive waves.
6. **Settlements and field battles.**
7. **More nations, technology, steam, caves.**

**Test for step 1:** is it fun to change the ship, sail her, and feel the difference? If not, change the idea before building further.

## 15. Main risks

- **Size.** This is several games in one. No new system joins the list until step 1 is fun.
- **Attention.** *Triumviwar* is still heading for release. Keep this at prototype size until it is out.
- **Modes that feel separate.** The ship, the crew and the cargo must carry through all of them.

## 16. Open questions

1. In normal mode, can you continue as your heir, with marriage and children? Proposed: yes, but added later.
2. Single-player only, or co-op? This must be settled before first-person code is written, because adding it late is hard.
3. Are card negotiations wanted in the first version, or only sea duels?
4. Are the twelve starting nations in 0.1 the right ones? (Ireland, Portugal, Venice, Iceland, Denmark, Malta, Bahia, Newfoundland, Zanzibar, Cochin, Manila, Nagasaki)
5. What happened to the Brood and the Clockwork over the last 100 years?
6. The game's real name. *The Lost Charts* is only a placeholder; it is set in `scripts/campaign.gd` and `project.godot`.
