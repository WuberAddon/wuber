# The Stowaways world for Wuber 2.7.0

Job 5277, 14 Dec 2026. Content design only: nothing is built, queued, pushed or posted. Every word and every spot in here is a proposal for the maintainer's yes.

Files: this document, and the data the build jobs can copy, `(a local file)` (83 spots; a Haiku agent loaded it with the game's Lua 5.1 and recounted it: 0 problems).

## The one screen

**What is here.** The eight Stowaways as characters (section 1). A world of 83 spots, each with who turns up there and a reason line (section 2). The daily rules, the surprise included (section 3). The fairness proof (section 4). What the build jobs would change, with a brief ready to paste (section 5).

**The idea in three lines.** The date picks *rows*, not places. A row is either one place both factions can use (43 rows: 23 zones, 9 neutral towns, 11 dungeon doors) or a pair of twins: one Horde place and one Alliance place that match (20 rows; 11 of them are the two towns of one zone, like Tarren Mill and Southshore). Each faction reads its own half of the row. So on every single day both factions get the same number of Stowaways, the same creatures, the same rarity and the same hours. That is true by construction; nothing has to average out.

**Three promises, every day, to both factions.**
1. **A first stop.** One common Stowaway, all day, in a low-level town of your own faction (Crossroads or Sentinel Hill, and four more pairs).
2. **Always one in a guarded town.** At every hour, at least one of the two uncommon Stowaways is in a town with guards: your own or a neutral one.
3. **The rare one on neutral ground.** Jetlag is only ever in one of seven neutral towns with guards, the same town for both factions.

A town is safe at any level once a summon has put you there, so a level 12 character can fill the whole Passenger list. That is also the honest reason to book a summon.

**The numbers, per faction.**

| | Horde | Alliance |
|---|---:|---:|
| Spots | 63 | 63 |
| Shared with the other faction | 43 | 43 |
| Its own (twins) | 20 | 20 |
| Zones / towns / dungeon doors | 23 / 28 / 12 | 23 / 28 / 12 |
| Spots a common creature can use | 28 | 28 |
| Spots an uncommon creature can use | 40 | 40 |
| Spots the rare creature can use | 7 | 7 |
| First stops | 5 | 5 |
| Stowaways out per day | 19 slots | 19 slots |

**What I found on the way (each matters before the release branch is cut).**
- **The pool the core job built is heavier on the Horde side.** It is fair in how many Stowaways are out, but the Horde draws from 67 places and the Alliance from 51 (zones 26 against 23, towns 23 against 14, doors 18 against 14), and the only low-level wide spots (The Barrens, Tirisfal Glades, Silverpine Forest) are Horde only. The cause is Wuber's old place list, which had 14 Horde towns and 5 Alliance towns. The flight places branch adds the missing Alliance towns; this proposal uses them, so the twin rows need that branch merged first.
- **The timetable's three number streams are copies of each other, shifted.** Section 5 has the measurement. It is not a bug a player would see today, but it means the places are not drawn independently of the creatures, nor the Alliance's places of the Horde's. Drawing rows from one generator removes it, and the code gets shorter.
- **Maraudon is out.** By the approximate positions its door is about 450 yards from Shadowprey Village (Horde guards). Every other shared door is at least 649 yards from any one-faction flight master.
- **Wuber's files hold no level numbers.** The low / mid / high bands are the classic zone levels from general knowledge. On this game they may differ; a look at three or four zones in the game would settle it.

**What I need from the maintainer** (my pick is first; the same six are on a decisions card):
1. The eight characters, their bios and their 32 game lines (section 1): yes or changes. My pick: yes, in 2.7.0 (40 new lines for the nine languages).
2. The spot list (section 2) in place of the pool the core job wrote. My pick: yes. It takes out three Horde home zones, four Horde-side doors and Maraudon, and brings in 19 flight masters' towns.
3. The reason lines on screen (83 lines, nine languages each). My pick: **2.7.1**, with the drivers' "spots today" line; they stay in the data file until then. The other way: 2.7.0, one more translation job of about 1.5 hours and a new text line on the game page that has to fit in nine languages.
4. Three twin rows where the two towns are not the same level (Grom'gol and Menethil Harbor, Stonard and Nethergarde Keep, Kargath and Chillwind Camp). My pick: keep them (a town is safe at any level). The other way: drop the three rows, 60 spots each, level-equal in every row.
5. The rare one only in neutral towns with guards, the same town for both factions. My pick: yes. The other way: far dungeon doors too (more variety, but a low character summoned there stands among level 55 monsters, and on a realm with fighting between factions both sides meet at one door for one hour).
6. A first stop every day: one common Stowaway, all day, in a low-level town of your own faction (five pairs). My pick: yes; it is what gives a new character a spot of its own every day. The other way: the common ones only in zones, as built.

Not a question for him, because no player can see it: one draw for both factions (rows) in place of a draw each. It is what makes the proof one paragraph, and it is logged in DECIDED-BY-CLAUDE.md.

**Not proven, and said so:** the level bands (above); that every door's pin is right (Wuber's own comment: "Coordinates are approximate"); travel time (distances are straight lines to the faction's nearest capital on that continent); how the flight masters' new towns answer "am I here" in the real game (the flight places branch is not merged or looked at in the game yet).

---

## 1. The eight Stowaways

Already approved on 14 Dec and left alone: the names, rarity, which game each plays, the hint line while it is a silhouette and the line once it is picked up. New here: the personality (for whoever writes or draws next), the one-line bio, the favourite kind of place, and what each one says in its game.

**Where the new lines would show.** The bio: on its Passenger list entry, once picked up. "Picked up" lines: a small speech line on the payoff. "Miss" lines: beside the cheeky face on a miss, next to the game's own word. Each creature has two of each and they take turns (first, second, first), so no random call is needed. Each creature plays one game in 2.7.0; the lines for the other game are spares for the day the games rotate and are **not** for translation now.

The words "catch", "trainer", "evolve", "shiny" and "-dex" appear nowhere; nothing names a class; nothing points outside the game.

### Fizzle (the spark) · common · Give it a lift
- **Personality:** Jumpy and thrilled by everything. Talks in bursts, cannot keep still, crackles when it is pleased. Brave about storms, nervous of puddles.
- **Bio:** Fell out of a summon in a thunderstorm and kept the spark.
- **Favourite kind of place:** high, open ground under a restless sky: highlands, mesas, burnt country.
- **Give it a lift, picked up:** "Zap! Going up!" · "Ooh, do that again!"
- **Give it a lift, miss:** "Too quick for you!" · "Whoops. Static."
- *Spare, Repeat the address:* "You remembered! Bzzt!" · miss: "Nope! Watch the flashes."

### Hitch (the thumbs-up) · common · Give it a lift
- **Personality:** The most patient creature there is. Friendly to everyone, never in a hurry, sure the next ride is the one. Remembers everybody who went past.
- **Bio:** Has had its thumb out since the very first summon. Not fussy where to.
- **Favourite kind of place:** crossroads, forks, and the side of any road people use.
- **Give it a lift, picked up:** "A lift! Knew you'd stop." · "Thumbs up! Let's go."
- **Give it a lift, miss:** "No rush. I can wait." · "Next one, maybe."
- *Spare, Repeat the address:* "That's my stop!" · miss: "Close. Try once more."

### Shortcut (in glasses) · uncommon · Repeat the address
- **Personality:** Clever, and a little too pleased about it. Has a quicker way to everywhere and has never timed one. Pushes its glasses up before every sentence.
- **Bio:** Knows a quicker way to everywhere. Has never once timed it.
- **Favourite kind of place:** town gates and dungeon doors: anywhere with a way in.
- **Repeat the address, picked up:** "Correct. I'm impressed." · "See? Quicker than walking."
- **Repeat the address, miss:** "Not that one. Think." · "Wrong turn. I'd know."
- *Spare, Give it a lift:* "Straight up. The quick way." · miss: "A bit higher. Obviously."

### Backseat (with the map) · common · Repeat the address
- **Personality:** Bossy, fond and never quiet. Gives directions nobody asked for, from a map it holds upside down. Always certain, sometimes right.
- **Bio:** Holds the map upside down and still tells you where to turn.
- **Favourite kind of place:** forest roads with plenty of turnings to have opinions about.
- **Repeat the address, picked up:** "Finally, someone who listens!" · "Left, left, right. Perfect."
- **Repeat the address, miss:** "No, no. The OTHER one." · "I did say second rune."
- *Spare, Give it a lift:* "Up a bit. There. I helped." · miss: "Higher. No, lower. No..."

### Roundabout (with the halo) · uncommon · Give it a lift
- **Personality:** Dizzy, giggly and delighted. Went round once and liked it too much to stop. Never arrives anywhere and does not mind.
- **Bio:** Took a roundabout once and never looked for the way off.
- **Favourite kind of place:** anything it can go round: hills, crater rims, lake shores, island paths.
- **Give it a lift, picked up:** "Wheee! Up we go!" · "Round and up! Again?"
- **Give it a lift, miss:** "Whoops! Round again!" · "Dizzy? Me too!"
- *Spare, Repeat the address:* "All four corners. Wheee!" · miss: "Wrong way round!"

### Detour (in the traffic cone) · common · Repeat the address
- **Personality:** A dreamy wanderer. Easily distracted, always pleased with where it ended up, sorry about the delay. Wears the cone as a hat.
- **Bio:** Wears a cone so it can close any road it likes. Usually the short one.
- **Favourite kind of place:** swamps and jungles, where no road is straight.
- **Repeat the address, picked up:** "Oh! The long way worked." · "Lovely route. Shall we?"
- **Repeat the address, miss:** "Hmm. Road closed. Again?" · "Wrong turning. Nice view, though."
- *Spare, Give it a lift:* "Up? I'd have gone round." · miss: "Sorry. I wandered off."

### Layover (with the pillow) · common · Give it a lift
- **Personality:** Sleepy, soft and impossible to hurry. Yawns in the middle of words. Can nap on anything, and has.
- **Bio:** Missed its connection long ago and got comfy instead.
- **Favourite kind of place:** warm sand, inn doorsteps, and anywhere with a long wait.
- **Give it a lift, picked up:** "Mmm. Carry me." · "Wake me when we land."
- **Give it a lift, miss:** "Zzz... huh? Again?" · "Too bumpy. Gently..."
- *Spare, Repeat the address:* "Got it. Night night." · miss: "Yawn. Not that one."

### Jetlag (with the moon) · rare · Repeat the address
- **Personality:** Wide awake at the wrong hour and not sure which hour that is. A little dramatic, a little lost, very glad to see anyone at all.
- **Bio:** Came from somewhere it was already tomorrow. Hasn't slept since.
- **Favourite kind of place:** far corners where it snows or the night never ends.
- **Repeat the address, picked up:** "Is it morning? Let's go!" · "At last. I was wide awake."
- **Repeat the address, miss:** "No... or was that yesterday?" · "Too early. Or too late."
- *Spare, Give it a lift:* "Up already? What time is it?" · miss: "Not yet. I think."

**Line count.** For 2.7.0: 8 bios and 32 game lines, 40 new lines. Spares: 16, not for translation yet. None of them is on the words page (`(a local file)`) yet; they should go through that table like every other line.

---

## 2. The spots

### How a place got in

Every spot is a place in Wuber's own list (`Wuber/Core/Places.lua`) as it stands on the flight places branch (`claude/266-flight-places`: the old 79 places plus the 27 flight masters' towns), and every side comes from the game's own flight table (`W.TAXI` in `Wuber/Core/Flights.lua`: 68 flight masters, each marked Horde, Alliance or both). A script checked each of the 83 against both: every name is a place, no place is used twice, and every town's side matches its flight masters' side (0 mismatches).

The rules a place had to pass:
1. **Never a capital**, and never Rut'theran Village (it is Darnassus' own flight point).
2. **A town is yours or neutral.** A town with only Horde flight masters is Horde only; only Alliance, Alliance only; both, shared.
3. **A zone is shared and wide.** Being anywhere in a contested zone counts, so nobody has to walk near an enemy town. Home zones are not used as wide spots (see "Left out").
4. **A dungeon door is shared only if no one-faction flight master is within 600 yards of it** (twice the 300 yards that count as "here"). A door inside one faction's home zone belongs to that faction.
5. **A twin needs a twin.** A one-faction place only gets in with a partner on the other side of the same kind (town with town, door with door), so the two columns stay the same length.

### The level bands

| Band | Zones (classic levels) |
|---|---|
| Low (made for characters up to 30) | The Barrens 10-25, Silverpine Forest 10-20, Westfall 10-20, Darkshore 10-20, Redridge Mountains 15-25, Stonetalon Mountains 15-27, Ashenvale 18-30, Duskwood 18-30, Hillsbrad Foothills 20-30, Wetlands 20-30; the doors of Shadowfang Keep and Gnomeregan stand in starting zones |
| Mid (30 to 50) | Thousand Needles, Desolace, Arathi Highlands, Stranglethorn Vale, Dustwallow Marsh, Badlands, Swamp of Sorrows, Feralas, Tanaris, The Hinterlands |
| High (45 to 60) | Searing Gorge, Azshara, Blasted Lands, Un'Goro Crater, Felwood, Burning Steppes, Western and Eastern Plaguelands, Winterspring, Silithus, Moonglade |

These numbers are general knowledge of the classic zones, not from Wuber's files. The band says what stands around the spot if you walk there. In a town it only matters for the walk.

| | Horde low | mid | high | Alliance low | mid | high |
|---|---:|---:|---:|---:|---:|---:|
| Zones | 3 | 10 | 10 | 3 | 10 | 10 |
| Towns | 8 | 11 | 9 | 9 | 8 | 11 |
| Dungeon doors | 2 | 6 | 4 | 2 | 6 | 4 |
| **All** | **13** | **27** | **23** | **14** | **24** | **25** |

Every day's draw (five simulated years): a Horde character has on average 4.2 low, 7.0 mid and 5.8 high places out of 17; an Alliance character 4.7, 5.8 and 6.5. Never fewer than one low place on any day, for either side.

### Shared zones (23 rows): the common creatures, anywhere in the zone

| id | Zone | Level | Who turns up | Reason (shown with the first name) |
|---|---|---|---|---|
| z01 | Ashenvale | Low | Backseat, Hitch | Backseat is somewhere along the long road through Ashenvale. It is a very long road. |
| z02 | Stonetalon Mountains | Low | Fizzle, Backseat | Fizzle went up Stonetalon for the view and can't find the road back down. |
| z03 | Hillsbrad Foothills | Low | Hitch, Layover | Hitch is out in the Hillsbrad fields, where a cart always comes by sooner or later. |
| z04 | Thousand Needles | Mid | Fizzle, Hitch | Fizzle is on top of one of the Needles, waiting for somebody to give it a lift down. |
| z05 | Desolace | Mid | Fizzle, Detour, Layover | Fizzle is in Desolace, where the sky rumbles all day and nobody comes on purpose. |
| z06 | Arathi Highlands | Mid | Fizzle, Hitch | Fizzle is up in the Arathi Highlands, where the roads cross and the wind never stops. |
| z07 | Stranglethorn Vale | Mid | Detour, Backseat | Detour is in Stranglethorn: one road, a hundred side paths, and it has tried them all. |
| z08 | Dustwallow Marsh | Mid | Detour, Fizzle | Detour is in Dustwallow Marsh. The road sank years ago, which suits it fine. |
| z09 | Badlands | Mid | Layover, Hitch | Layover is in the Badlands, where the next ride is always a long wait away. |
| z10 | Swamp of Sorrows | Mid | Detour, Backseat | Detour is in the Swamp of Sorrows. The map said it was dry land. |
| z11 | Feralas | Mid | Backseat, Detour | Backseat is deep in Feralas, sure the road was right behind that big tree. |
| z12 | Tanaris | Mid | Layover, Hitch | Layover is out on the warm sand of Tanaris. Nothing passes. It doesn't mind. |
| z13 | The Hinterlands | Mid | Backseat, Fizzle | Backseat is up in the Hinterlands, where the paths wind and the clouds sit low. |
| z14 | Azshara | High | Detour, Layover | Detour took the cliff path in Azshara and ended up on a beach. Good beach. |
| z15 | Searing Gorge | High | Fizzle, Layover | Fizzle is in the Searing Gorge. Sparks everywhere, and the ground is lovely and warm. |
| z16 | Un'Goro Crater | High | Detour, Backseat | Detour is in Un'Goro Crater. Every path here was made by something much bigger. |
| z17 | Felwood | High | Backseat, Detour | Backseat is in Felwood, where the one road twists so much it meets itself. |
| z18 | Blasted Lands | High | Fizzle, Layover | Fizzle is in the Blasted Lands, under a red sky that crackles all day. |
| z19 | Burning Steppes | High | Fizzle, Hitch | Fizzle is on the road across the Burning Steppes, where embers drift past like fireflies. |
| z20 | Western Plaguelands | High | Hitch, Backseat | Hitch is by the road in the Western Plaguelands. Carts used to stop here. |
| z21 | Eastern Plaguelands | High | Hitch, Detour | Hitch is in the Eastern Plaguelands, about as far from anywhere as a road goes. |
| z22 | Winterspring | High | Layover, Backseat | Layover is snowed in somewhere in Winterspring and has stopped minding. |
| z23 | Silithus | High | Layover, Hitch | Layover is in Silithus, at the very end of the road, where the sand starts humming. |

### Neutral towns (9 rows): the uncommon creatures, and Jetlag in seven of them

| id | Town | Zone | Who turns up | Reason (shown with the first name) |
|---|---|---|---|---|
| n01 | Ratchet | The Barrens | Shortcut, Roundabout | Shortcut is on the Ratchet docks, watching the boat go there and back and there again. |
| n02 | Booty Bay | Stranglethorn Vale | Roundabout, Shortcut, Jetlag | Roundabout is on the Booty Bay boardwalk, which goes up, down and round with no end to it. |
| n03 | Gadgetzan | Tanaris | Shortcut, Roundabout, Jetlag | Shortcut is in Gadgetzan, the one town in the desert where every road ends up. |
| n04 | Everlook | Winterspring | Shortcut, Roundabout, Jetlag | Shortcut is in Everlook, where it's too cold to stand still and too snowy to leave. |
| n05 | Cenarion Hold | Silithus | Shortcut, Jetlag | Shortcut is at Cenarion Hold, the last lamp before the sand goes on for ever. |
| n06 | Light's Hope Chapel | Eastern Plaguelands | Shortcut, Jetlag | Shortcut is at Light's Hope Chapel, the one safe doorstep at the far end of the Plaguelands. |
| n07 | Marshal's Refuge | Un'Goro Crater | Roundabout, Jetlag | Roundabout is at Marshal's Refuge, at the top end of a crater it would rather not cross. |
| n08 | Thorium Point | Searing Gorge | Shortcut, Roundabout | Shortcut is at Thorium Point, up the cliff path above the gorge. There is a quicker way down. Don't. |
| n09 | Nighthaven | Moonglade | Roundabout, Jetlag | Roundabout is in Nighthaven, where it's always night and the lake path goes all the way round. |

Ratchet and Thorium Point never hold the rare one: Ratchet is 2,629 yards from Orgrimmar and Thorium Point 1,732 yards from Ironforge, which would hand one faction a short trip.

### Dungeon doors both factions use (11 rows): the uncommon creatures

| id | Door | Zone | Level | Who turns up | Reason (shown with the first name) |
|---|---|---|---|---|---|
| d01 | Blackfathom Deeps | Ashenvale | Low | Shortcut, Roundabout | Shortcut is on the beach by Blackfathom Deeps, where the old stairs go down into the sea. |
| d02 | Uldaman | Badlands | Mid | Shortcut | Shortcut is at the Uldaman dig, sure the back door is quicker. |
| d03 | Zul'Farrak | Tanaris | Mid | Shortcut | Shortcut is at the gates of Zul'Farrak, the only shade for a mile. |
| d04 | Sunken Temple | Swamp of Sorrows | Mid | Shortcut, Roundabout | Shortcut is at the lake over the Sunken Temple. The door is at the bottom. It is going round instead. |
| d05 | Zul'Gurub | Stranglethorn Vale | Mid | Shortcut | Shortcut is on the steps of Zul'Gurub, counting them. It has lost count twice. |
| d06 | Dire Maul | Feralas | Mid | Shortcut, Roundabout | Shortcut is in the old arena outside Dire Maul, which has more doors than signposts. |
| d07 | Onyxia's Lair | Dustwallow Marsh | Mid | Shortcut, Roundabout | Shortcut is outside Onyxia's Lair. It is staying outside. |
| d08 | Blackrock Mountain | Burning Steppes | High | Shortcut, Roundabout | Shortcut is at Blackrock Mountain, where one ring of rock leads to five different doors. |
| d09 | Scholomance | Western Plaguelands | High | Shortcut, Roundabout | Shortcut is on the bridge to Scholomance. The island is small enough to walk right round. |
| d10 | Stratholme | Eastern Plaguelands | High | Shortcut | Shortcut is at the gates of Stratholme, as far north as the road goes. |
| d11 | Ahn'Qiraj | Silithus | High | Shortcut | Shortcut is at the gates of Ahn'Qiraj, as far south as the sand goes. |

### Twin rows, the first stops (5 rows): a common creature all day, or an uncommon one

| Row | Side | Place | Zone | Level | Who turns up | Reason (shown with the first name) |
|---|---|---|---|---|---|---|
| t01 | Horde | Crossroads | The Barrens | Low | Hitch, Layover, Backseat, Shortcut | Hitch waits at the Crossroads because everyone passes through. |
| t01 | Alliance | Sentinel Hill | Westfall | Low | Hitch, Layover, Backseat, Shortcut | Hitch waits on Sentinel Hill because every road in Westfall runs past the tower. |
| t02 | Horde | Camp Taurajo | The Barrens | Low | Backseat, Layover, Detour, Roundabout | Backseat is at Camp Taurajo, a quiet stop on the long road south. |
| t02 | Alliance | Lakeshire | Redridge Mountains | Low | Backseat, Layover, Detour, Roundabout | Backseat is in Lakeshire, a quiet stop by the long bridge over the lake. |
| t03 | Horde | The Sepulcher | Silverpine Forest | Low | Fizzle, Detour, Shortcut | Fizzle is at the Sepulcher, where the fog never lifts and a little light goes a long way. |
| t03 | Alliance | Auberdine | Darkshore | Low | Fizzle, Detour, Shortcut | Fizzle is on the pier at Auberdine, where the fog never lifts and a little light goes a long way. |
| t04 | Horde | Zoram'gar Outpost | Ashenvale | Low | Hitch, Detour, Layover, Roundabout | Hitch is on the beach at Zoram'gar Outpost, waiting for a boat. No boat stops there. |
| t04 | Alliance | Darkshire | Duskwood | Low | Hitch, Detour, Layover, Roundabout | Hitch is in the square at Darkshire, waiting for morning. It's always night there. |
| t05 | Horde | Tarren Mill | Hillsbrad Foothills | Low | Fizzle, Backseat, Roundabout | Fizzle is at Tarren Mill, up the hill road, keeping an eye on the town down the river. |
| t05 | Alliance | Southshore | Hillsbrad Foothills | Low | Fizzle, Backseat, Roundabout | Fizzle is in Southshore, down by the water, keeping an eye on the town up the river. |

### Twin rows, the other towns and the one pair of doors (15 rows): the uncommon creatures

| Row | Side | Place | Zone | Level | Who turns up | Reason (shown with the first name) |
|---|---|---|---|---|---|---|
| t06 | Horde | Sun Rock Retreat | Stonetalon Mountains | Low | Roundabout, Shortcut | Roundabout is at Sun Rock Retreat, halfway up Stonetalon, where the road turns into a path. |
| t06 | Alliance | Stonetalon Peak | Stonetalon Mountains | Low | Roundabout, Shortcut | Roundabout is at Stonetalon Peak, right at the top, where the road gives up altogether. |
| t07 | Horde | Splintertree Post | Ashenvale | Low | Shortcut, Roundabout | Shortcut is at Splintertree Post, where the forest road has a place to stop at last. |
| t07 | Alliance | Astranaar | Ashenvale | Low | Shortcut, Roundabout | Shortcut is in Astranaar, the island in the middle of the forest road. |
| t08 | Horde | Freewind Post | Thousand Needles | Mid | Shortcut, Roundabout | Shortcut is at Freewind Post, on top of a needle, sure the lift is the slow way down. |
| t08 | Alliance | Thalanaar | Feralas | Mid | Shortcut, Roundabout | Shortcut is at Thalanaar, the quiet gate between the forest and the Needles. |
| t09 | Horde | Shadowprey Village | Desolace | Mid | Roundabout | Roundabout is at Shadowprey Village, going round the fishing piers and back again. |
| t09 | Alliance | Nijel's Point | Desolace | Mid | Roundabout | Roundabout is at Nijel's Point, going round the hilltop and back again. |
| t10 | Horde | Hammerfall | Arathi Highlands | Mid | Shortcut, Roundabout | Shortcut is at Hammerfall, tucked in a far corner of the highlands behind its big wall. |
| t10 | Alliance | Refuge Pointe | Arathi Highlands | Mid | Shortcut, Roundabout | Shortcut is at Refuge Pointe, tucked in a hollow of the highlands behind its rocks. |
| t11 | Horde | Brackenwall Village | Dustwallow Marsh | Mid | Shortcut, Roundabout | Shortcut is at Brackenwall Village, the only dry ground on its side of the marsh. |
| t11 | Alliance | Theramore | Dustwallow Marsh | Mid | Shortcut, Roundabout | Shortcut is in Theramore, the only dry streets on its side of the marsh. |
| t12 | Horde | Camp Mojache | Feralas | Mid | Roundabout, Shortcut | Roundabout is at Camp Mojache, by the river, where the forest paths all come down to the water. |
| t12 | Alliance | Feathermoon Stronghold | Feralas | Mid | Roundabout, Shortcut | Roundabout is at Feathermoon Stronghold, on its island, where every path ends at the water. |
| t13 | Horde | Revantusk Village | The Hinterlands | Mid | Roundabout | Roundabout is at Revantusk Village, at the bottom of the cliffs, as far down as the Hinterlands go. |
| t13 | Alliance | Aerie Peak | The Hinterlands | Mid | Roundabout | Roundabout is at Aerie Peak, at the top of the cliffs, as far up as the Hinterlands go. |
| t14 | Horde | Valormok | Azshara | High | Roundabout, Shortcut | Roundabout is at Valormok, a small camp at the gate of Azshara, with the cliffs all to itself. |
| t14 | Alliance | Talrendis Point | Azshara | High | Roundabout, Shortcut | Roundabout is at Talrendis Point, a small camp at the gate of Azshara, with the river all to itself. |
| t15 | Horde | Bloodvenom Post | Felwood | High | Shortcut | Shortcut is at Bloodvenom Post, the one place in Felwood with a clear way out. |
| t15 | Alliance | Talonbranch Glade | Felwood | High | Shortcut | Shortcut is at Talonbranch Glade, the one place in Felwood with clean air. |
| t16 | Horde | Flame Crest | Burning Steppes | High | Shortcut, Roundabout | Shortcut is at Flame Crest, on a ledge above the Steppes, out of the way of the embers. |
| t16 | Alliance | Morgan's Vigil | Burning Steppes | High | Shortcut, Roundabout | Shortcut is at Morgan's Vigil, on a rise above the Steppes, out of the way of the embers. |
| t17 | Horde | Grom'gol | Stranglethorn Vale | Mid | Shortcut, Roundabout | Shortcut is at Grom'gol, under the zeppelin tower, watching the quickest way across the sea come and go. |
| t17 | Alliance | Menethil Harbor | Wetlands | Low | Shortcut, Roundabout | Shortcut is at Menethil Harbor, on the pier, watching the quickest way across the sea come and go. |
| t18 | Horde | Stonard | Swamp of Sorrows | Mid | Shortcut | Shortcut is in Stonard, the last dry stop before the road to the Dark Portal. |
| t18 | Alliance | Nethergarde Keep | Blasted Lands | High | Shortcut | Shortcut is at Nethergarde Keep, the last safe stop before the road to the Dark Portal. |
| t19 | Horde | Kargath | Badlands | Mid | Shortcut, Roundabout | Shortcut is at Kargath, a lonely camp at the edge of the Badlands. Visitors are an event. |
| t19 | Alliance | Chillwind Camp | Western Plaguelands | High | Shortcut, Roundabout | Shortcut is at Chillwind Camp, a lonely camp at the edge of the Plaguelands. Visitors are an event. |
| t20 | Horde | Shadowfang Keep | Silverpine Forest | Low | Shortcut | Shortcut is at the gate of Shadowfang Keep. It says the front door is the slow way in. |
| t20 | Alliance | Gnomeregan | Dun Morogh | Low | Shortcut | Shortcut is at the gate of Gnomeregan. It says the front door is the slow way in. |

In rows t17, t18 and t19 the two towns are not in the same band (question 4 on the one screen). In every other twin row they are, and in 11 rows they are the two towns of one zone.

### Left out, and why

| Place | Why it is out of pool v1 |
|---|---|
| The six capitals; Rut'theran Village | Never a capital. |
| Mount Hyjal, Summit of Eternity, Tainted Foothills | Wuber has no map id for Hyjal, and the plan keeps it out of pool v1. |
| Rog'mar, Tidegear Coast, Farholde Keep, Powderfuse Port | New towns of this game. The files give a position but nothing on levels or guards, and two have no zone name. First in line for pool v2 once somebody has stood there (Rog'mar with Tidegear Coast or Farholde Keep would make a twin row; Powderfuse Port has both flight masters). |
| The Barrens, Tirisfal Glades, Silverpine Forest as wide spots | Horde home zones. The place list has no Alliance home zone to match them, so their towns carry the low spots instead. When Places.lua has Westfall, Darkshore and Loch Modan as zones, three and three can come in. |
| Wailing Caverns, Razorfen Kraul, Razorfen Downs, Scarlet Monastery | Doors on Horde ground. The Alliance has one door of its own in the list (Gnomeregan, paired with Shadowfang Keep), so these four have no twin. |
| Maraudon | About 450 yards from Shadowprey Village by the approximate positions. Back in when somebody has stood at the door and found it clear. |
| Thelsamar | The Alliance has 20 usable towns of its own and the Horde 19; one waits on the bench. |

---

## 3. The daily rules

The day is the server clock in whole UTC days, as built. Everything below comes from the date alone, on each player's own PC: 0 messages, 0 bytes.

### The 19 slots of a day (unchanged in number, rarity and hours from the plan)

| Slot | Who | When | Where it may be |
|---|---|---|---|
| c1, the first stop | a common creature | all day | one of the 5 first-stop rows: your own faction's low town |
| c2 | a common creature | all day | a zone, low or mid |
| c3 | a common creature | all day | a zone, high |
| c4 | a common creature | all day | any zone |
| x, the surprise | the fifth common creature | all day, after the first pickup there | the same spot as one of c1 to c4 |
| u1-1 to u6-1 | one uncommon creature | a 4-hour block each | a town row (neutral or twin) |
| u1-2 to u6-2 | the other uncommon creature | the same block | any town or dungeon door row |
| r (twice) | Jetlag | two one-hour windows, 12 hours apart | one of the 7 neutral towns that list it; the same town for both windows |

A slot only takes a row that lists its creature, and never a row already used that day. The seven rare towns are all more than 3,000 yards from both factions' capitals.

### The order of the draw

One generator a day, seeded from the date, drawn in a fixed order:
1. As built today: the order of the five common creatures, which of c1 to c4 hides the surprise, the hour of the first rare window, and which uncommon creature goes first in each block.
2. Then the rows: the rare row; c1; the twelve uncommon slots block by block; c2, c3, c4.
3. Each faction reads its own spot of every row. No second draw.

Belt and braces: if a slot ever found no free row that lists its creature, it would take any free row of the right kind. In five simulated years (1,825 days) that never happened.

### The surprise ("Wait. There's another one!"), rule by rule

1. **One a day, every day, for both factions.**
2. **Who:** the fifth common creature, the one with no spot of its own that day. So all five common creatures can be picked up every single day.
3. **Where:** at the spot of one of the day's four common slots. The date picks which (1 in 4 each; over 1,825 days: 458, 437, 464 and 466 times).
4. **Per faction:** the date picks the *slot*; each faction finds the surprise at its own spot for that slot. If it is a zone, that is the same zone for both. If it is the first stop, it is each side's own town. Neither side ever has a surprise the other lacks.
5. **Hidden until earned.** It is on no list and in no count until that character has picked up the first creature at that spot. Then the line appears and the second game starts from the same place. No second trip.
6. **Its own game.** The second creature plays its own game, so a "Give it a lift" spot can turn into "Repeat the address".
7. **Never the rare or an uncommon one**, and it never moves during the day.
8. **Counted per character per day**, like every other pickup (the saved mark for slot "x").

### What 14 Dec 2026 would look like (day 20,801)

| Slot | Who | When (UTC) | Horde | Alliance |
|---|---|---|---|---|
| c1 | Hitch | all day | Crossroads | Sentinel Hill |
| u1-1 | Shortcut | 00:00 to 04:00 | Brackenwall Village | Theramore |
| u1-2 | Roundabout | 00:00 to 04:00 | Blackfathom Deeps | the same |
| u2-1 | Roundabout | 04:00 to 08:00 | Nighthaven | the same |
| u2-2 | Shortcut | 04:00 to 08:00 | Ahn'Qiraj | the same |
| u3-1 | Roundabout | 08:00 to 12:00 | Gadgetzan | the same |
| u3-2 | Shortcut | 08:00 to 12:00 | Ratchet | the same |
| u4-1 | Roundabout | 12:00 to 16:00 | Revantusk Village | Aerie Peak |
| u4-2 | Shortcut | 12:00 to 16:00 | Booty Bay | the same |
| u5-1 | Shortcut | 16:00 to 20:00 | The Sepulcher | Auberdine |
| u5-2 | Roundabout | 16:00 to 20:00 | Sunken Temple | the same |
| u6-1 | Shortcut | 20:00 to 24:00 | Cenarion Hold | the same |
| u6-2 | Roundabout | 20:00 to 24:00 | Marshal's Refuge | the same |
| c2 | Backseat | all day | Swamp of Sorrows | the same |
| c3 | Detour | all day | Felwood | the same |
| c4 | Layover | all day | Hillsbrad Foothills | the same |
| x | Fizzle | all day, after c4 | Hillsbrad Foothills | the same |
| r | Jetlag | 01:00 to 02:00 | Light's Hope Chapel | the same |
| r | Jetlag | 13:00 to 14:00 | Light's Hope Chapel | the same |

### How often a place comes round (five simulated years)

| Kind of row | How often one row is in the day's draw |
|---|---|
| A first-stop row as the first stop | once in 4 to 6 days (298 to 465 times in 1,825 days) |
| A zone | once in 5 to 10 days |
| A neutral town | about every second day (they are the hubs; summon drivers already work them) |
| A twin town | every two to four days |
| A dungeon door | once in 4 to 11 days |
| Each rare town | about once a week (252 to 275 times in 1,825 days) |

---

## 4. Fairness, on paper

### 4.1 Equal by construction

Both factions' timetables are one list of rows. A shared row is the same place for both. A twin row is a Horde place and an Alliance place with the same row id, the same kind, the same creature list and the same job in the draw. The date picks rows; neither faction has a draw of its own. So for every slot of every day: same creature, same rarity, same hours, same kind of place. Nothing to average, no tolerance needed.

### 4.2 Equal counts and rarity

The table on the one screen, and per creature:

| Creature | Rarity | Spots it can turn up at, Horde | Alliance |
|---|---|---:|---:|
| Fizzle | common | 11 | 11 |
| Hitch | common | 12 | 12 |
| Shortcut | uncommon | 33 | 33 |
| Backseat | common | 13 | 13 |
| Roundabout | uncommon | 28 | 28 |
| Detour | common | 12 | 12 |
| Layover | common | 12 | 12 |
| Jetlag | rare | 7 | 7 |

Per year, on each side: every common creature 365 times, each uncommon one 2,190 times, the rare one 730 windows. These are the numbers the core job's fairness test already holds.

Checked three ways: the script that built the data file; the same counts from a walk of 1,825 days; and a Haiku agent that loaded the finished Lua file and recounted it independently (83 spots, 63 rows, 43 shared and 20 twin; every count above equal on both sides; twins agree on kind and creatures; 0 problems).

### 4.3 Level

- The 23 zones, 9 neutral towns and 11 shared doors are the same places for both, so equal.
- Of the 20 twin rows, 17 put both sides in the same band; 11 of those are the two towns of one zone.
- Three rows are one band apart: Grom'gol (mid) and Menethil Harbor (low); Stonard (mid) and Nethergarde Keep (high); Kargath (mid) and Chillwind Camp (high). One favours the Alliance, two the Horde. They are towns, so the difference is the walk, not the danger.
- The five first stops: The Barrens and Westfall; The Barrens and Redridge; Silverpine and Darkshore; Ashenvale and Duskwood (both 18-30); and Hillsbrad for both.

### 4.4 Distance

Straight lines from the faction's nearest capital on the same continent (flight masters' positions are the game's own; doors and zones are approximate). This is not travel time.

**The first stops:**

| Row | Horde | Zone | Yards from a Horde capital | Alliance | Zone | Yards from an Alliance capital |
|---|---|---|---:|---|---|---:|
| t01 | Crossroads | The Barrens | 2,729 | Sentinel Hill | Westfall | 1,881 |
| t02 | Camp Taurajo | The Barrens | 2,249 | Lakeshire | Redridge Mountains | 2,775 |
| t03 | The Sepulcher | Silverpine Forest | 1,672 | Auberdine | Darkshore | 2,320 |
| t04 | Zoram'gar Outpost | Ashenvale | 4,673 | Darkshire | Duskwood | 2,421 |
| t05 | Tarren Mill | Hillsbrad Foothills | 1,932 | Southshore | Hillsbrad Foothills | 4,160 |

On average 2,651 yards for the Horde and 2,711 for the Alliance. (An earlier draft had seven first stops; Stonetalon Peak and Astranaar are about 6,000 yards from Darnassus, which put the Alliance average at 3,640 against 2,506. They are ordinary twin rows now.)

**The rare towns:**

| Town | Yards from the nearest Horde capital | Yards from the nearest Alliance capital |
|---|---:|---:|
| Booty Bay | 16,029 | 5,626 |
| Gadgetzan | 7,044 | 16,436 |
| Everlook | 5,141 | 5,816 |
| Cenarion Hold | 5,643 | 15,430 |
| Light's Hope Chapel | 5,630 | 8,246 |
| Marshal's Refuge | 5,054 | 14,890 |
| Nighthaven | 6,126 | 3,360 |

Each side has its long ones: the Alliance's only capital on Kalimdor is Darnassus, the Horde's only one in the Eastern Kingdoms is the Undercity. All seven are over 3,000 yards for both, and it is the same town for both on any day.

**All towns and doors:** of a side's 40, the Horde has 30 beyond 3,000 yards from its capitals and the Alliance 31. In the daily draw over five years: 72.2% of the Horde's town and door spots were that far, 77.8% of the Alliance's. The plan allows 10 points of difference; this is 5.6.

### 4.5 Safe for the faction

- **Towns:** every town spot is the faction's own or neutral, by the flight table's own marks.
- **Zones:** anywhere in the zone counts.
- **Shared doors,** distance to the nearest flight master that serves one faction only:

| Door | Nearest Alliance-only flight master | Nearest Horde-only flight master |
|---|---|---|
| Blackfathom Deeps | Stonetalon Peak, 1,727 yd | Zoram'gar Outpost, 912 yd |
| Uldaman | Thelsamar, 649 yd | Kargath, 958 yd |
| Zul'Farrak | Thalanaar, 3,130 yd | Freewind Post, 1,471 yd |
| Sunken Temple | Nethergarde Keep, 1,093 yd | Stonard, 767 yd |
| Zul'Gurub | Darkshire, 1,406 yd | Grom'gol, 1,434 yd |
| Dire Maul | Feathermoon, 2,087 yd | Camp Mojache, 1,149 yd |
| Onyxia's Lair | Theramore, 1,184 yd | Freewind Post, 1,489 yd |
| Blackrock Mountain | Morgan's Vigil, 1,737 yd | Flame Crest, 968 yd |
| Scholomance | Aerie Peak, 1,133 yd | Tarren Mill, 2,122 yd |
| Stratholme | Chillwind Camp, 3,115 yd | Undercity, 4,064 yd |
| Ahn'Qiraj | Feathermoon, 4,426 yd | Camp Mojache, 4,187 yd |

Uldaman's 649 yards to Thelsamar is across a mountain range, in another zone. The two to know about are Sunken Temple (Stonard, 767 yards) and Blackfathom Deeps (Zoram'gar Outpost, 912 yards): both are more than twice the 300 yards that count as "here".
- **The door twins:** Shadowfang Keep stands in Silverpine and Gnomeregan in Dun Morogh, each on its own side's ground. One thing to know: Pyrewood Village, beside Shadowfang Keep, is unfriendly to the Horde. It is a questing spot for them, not a guarded enemy town.

### 4.6 Five years, walked

1,825 days from day 20,850 on the final rows: 19 slots every day; no slot ever empty; the fall-back never used; no row twice in a day; a guarded town in every 4-hour block on every day; at least one low place for each side every day; every one of the 63 rows used.

### 4.7 What is not equal, plainly

- The three rows in 4.3.
- Straight-line distance, row by row (4.4): it evens out in the totals, not in each row.
- Twin towns differ as towns do: Theramore is a walled island city, Brackenwall Village an ogre camp. The creature does not care.
- Outside this pool: the Horde keeps more benched places (three home zones, four doors) than the Alliance (one town). Nothing is lost for play; it is what equal columns cost with today's place list.

---

## 5. For the build jobs

### What changes against the core as built (branch claude/270-stowaways)

| File | Change |
|---|---|
| `Wuber/Stow/Data.lua` | The pool becomes the 83 spots of the data file (copy the table; keep `row`, `faction`, `place`, `kind`, `band`, `first`, `creatures`; `x`, `y`, `map` are for tests only, the game position still comes from `W.ExactPlace(place)`). The habitat words and the `near` field are no longer used by the draw. Still frozen, still never read live from W.PLACES. |
| `Wuber/Stow/Timetable.lua` | One generator a day in place of three streams; the draw by rows and slots as in section 3; `Stow.Spots(day, side)` returns the same shape as now, with each slot's place read from the side's spot of its row. |
| `tests/stow/fairness_test.lua` | The counts (23 zones, 28 towns, 12 doors per side; 63 spots); twins agree on kind and creatures; both sides' lists are equal slot by slot with the same row; plus one evenness check over ten years (every first-stop row within a quarter of its expected share). The yearly creature counts stay as written. |
| `tests/stow/timetable_test.lua` | The three written-down days are recorded again, once. Nothing is released yet, so no pool v2 date is needed. |
| `Wuber/Stow/Here.lua` | Nothing. A flight master's town is found by `W.ExactPlace` and placed by `W.PlaceWorld` on the flight places branch. |

**It needs the flight places branch first.** 19 of the 40 twin spots are flight masters' towns that are only places on that branch (5 Horde: Camp Taurajo, The Sepulcher, Zoram'gar Outpost, Bloodvenom Post, Flame Crest; 14 Alliance). If that branch does not make 2.7.0: use the 43 shared rows and the five twin rows that exist on main today (t05, t11, t12, t17, t20), and let c1 draw a low zone instead of a first stop. Still equal: 48 spots each.

### The generator: what I measured

In `Timetable.lua` the shared facts come from stream 1 and the places from stream 2 (Horde) or 3 (Alliance), seeded as the day's seed plus 1, 2 or 3 times 104,729. Park-Miller is linear, so the k-th number of one stream is always the k-th number of the next plus a fixed amount. Measured over 400 days: the first numbers of streams 1 and 2 always differ by 0.0333, the second numbers by 0.4523; streams 2 and 3 the same. So the three streams are one sequence, shifted.

What that does depends on the pool. On an earlier version of my rows (seven first stops) the first stops came out far from their odds over ten years (a chi-square of 196.5 where chance gives more than 16.8 one time in a hundred). On the final five rows the same construction is within chance (2.8, 4.5, 9.7, 6.6 over four decades). So it is a trap that a later pool change can spring, not a visible fault today. I did not measure it on the built pool with its habitat weights.

One generator per day, drawn in a fixed order, has no such link: 4.8, 5.1, 1.7, 1.5 over the same four decades on the final rows.

### A brief, ready to paste (one Sonnet job, about 1.5 hours)

    after: the flight places pull request merged into main
    dir: (a local file)
    model: claude-sonnet-5-5
    ---
    Wuber 2.7.0, Stowaways: the world. Addon code that ships. Read (a local file) (sections 2 to 5) and (a local file), and (a local file) for the maintainer's answers to the six questions (no answer: build the picks and say so).
    Branch claude/270-stowaways in (a local file); merge origin/main in first (it must hold the flight masters' towns in Core/Places.lua; if it does not, build the fallback in section 5 and say so).
    1. Wuber/Stow/Data.lua: the pool becomes the data file's spots (rows, twins, bands, first stops, creature lists). Reason lines stay out of the addon unless the approvals say 2.7.0.
    2. Wuber/Stow/Timetable.lua: one generator a day; the slots and the order of the draw in section 3; Stow.Spots(day, side) keeps its shape.
    3. tests/stow/fairness_test.lua and timetable_test.lua as section 5 says (record the three fixed days again; add the ten-year evenness check).
    4. If the approvals say yes to the bios and game lines: add them to Data.lua as English keys for the screens job; they go through the words table first.
    Touch nothing else (not Places.lua, not the screens).
    Checks (addon code, by the table): the light gate (bash tools/pr-checks.sh <worktree> --private (a local file)). Haiku runs them.
    Push with ship.py to the open Stowaways pull request. Report, handoff line, token table, done flag.

### The words

- 40 lines for 2.7.0 if question 1 is a yes (8 bios, 32 game lines); 83 reason lines whenever question 3 says. None is on the words page yet.
- Reason lines carry one `%s` (the creature's name, which is not translated). Each was written to fit every creature on its spot's list.
- The longest reason is 98 letters (Grom'gol). On a 360-pixel phone that is three lines of small text; the frame must fit it, in nine languages, which is the main cost of question 3.

---

## 6. Where the facts came from

- Read: the design (`DESIGN-MORNING-IDEAS-14DEC.md`, section 2 and the two notes at its end), `PLAN-270-STOWAWAYS.md`, the approvals of 14 Dec (11:39, 12:03), `WORDS-270.md` (the voice rules and the approved Stowaways lines), the reports of the 2.7.0 jobs written so far, the art pack's README.
- Wuber's data: `Core/Places.lua` on the flight places worktree (106 places: 6 capitals, 55 towns, 18 doors, 27 zones) and the flight table in `Core/Flights.lua` (68 flight masters). The core job's files as they stood at 12:15 on its worktree: `Stow/Data.lua`, `Stow/Timetable.lua`, `Stow/Here.lua`, `tests/stow/fairness_test.lua` (its hand table gave the approximate positions of zones and doors).
- Worked out by script in this job: every count, distance and frequency in this document; the 1,825-day walk; the stream measurement. The Lua file was loaded and recounted by a Haiku agent with `(a local file)`.
- From general knowledge, not from any file: the zone level ranges, and what the places look like (for the reason lines). A wrong detail in a reason line is a wording fix, not a rule.
