-- tests/lib/danger_on.lua: the older tests that look at the danger mark (the shield, its word, the warning before a ride).
-- 3.0.2 shows it only to a player who switched "Danger warnings" on (tests/v302/crowded_pins_test.lua holds that). For the names below the
-- fake game has it on (tests/harness.lua), so they check all they did. A new test switches it on itself: W.db.dangerMarks = true.
local on = {}
for name in ([==[
attack words-request-de-drawn: the driver's page: enemies near the driver and a longer price
attack words-request-de-stuck: the driver's page: enemies near the driver and a longer price
attack words-request-ru-drawn: the driver's page: enemies near the driver and a longer price
attack words-request-ru-stuck: the driver's page: enemies near the driver and a longer price
attack words-ride-de-drawn: the ride's page: enemies near the driver
attack words-ride-de-stuck: the ride's page: enemies near the driver
attack words-ride-ru-drawn: the ride's page: enemies near the driver
attack words-ride-ru-stuck: the ride's page: enemies near the driver
d4 a2: a smaller portal turns too, and as fast
d4 a2: the size follows the room: a fuller page gets a smaller picture, never a typed number per state
danger words: on a card with a long name the shield and its word overlap neither the name nor the price
danger words: the booking sheet's danger card is amber for enemies seen, red for a fight, with no PvP
danger words: the booking sheet's danger card is amber for enemies seen, red for a fight, with no PvP (as drawn)
danger words: the driver card says Danger beside the shield, amber then red, and its tooltip has no PvP
lab photo: the tour shoots every screen, folded and unfolded (720 wide), nothing sent, WuberDB byte-identical, the shot list logged
mutation b5 ui driver draw: console shows Fix pill, closed said once, and PvP level 2 tooltip
mutation b5 ui rider cards: DangerOf parses string 'level:secs' and returns level and seconds
r30 F HUNT-05: the queue line and the PvP warning card are one under the other, not on top of each other
r30 P HUNT-05: the passphrase line goes back up when the PvP warning card goes away
r32 l3: danger starts after booking: the beacon's level shows without a new phase message
r32 l3: the tracker's level still shows when the beacon has none
r32 l3: tracker said no danger, the driver's beacon says a fight -> Hot drop
r33 n3: the fight age grows with the clock after the beacon came
r47 g6: pressing the danger shield and releasing off the card is not a click
r47 g6: the PvP shield on a driver card passes hover and clicks to the card
r8 c e2e: a hot drop on the driver's beacon warns on Confirm; Request is still there
r8 c: confirm - PvP card per level; dial + PvP fit 544
r8 c: found - the passphrase (2.3.0 drivers only), the gold ring for a genuine founder, the PvP line
r8 driver e2e: Cal fights an enemy player; Ana's console shows the PvP chip
r8 driver: pvp - 'Danger nearby · riders are warned' on the console at level 1 (amber) and 2 (red)
slots-request place: driver, deDE, drawn: Request keeps its place when words change in a fight, and the first click works
slots-request place: driver, deDE, stuck: Request keeps its place when words change in a fight, and the first click works
slots-request place: driver, ruRU, drawn: Request keeps its place when words change in a fight, and the first click works
slots-request place: driver, ruRU, stuck: Request keeps its place when words change in a fight, and the first click works
ui.driver.draw r19: folded with the PvP warning, no rider row is sliced by the bottom of the list
ui.rider.cards: DangerOf clamps the level to 0..2 and reads strings and times; DangerLine words each level
ui.rider.cards: Founder word and rank medal, the PvP shield and the avatar initial come and go with the driver
v3 drivers click: pressed on one driver, who goes and leaves the row to another before the button is let go: nothing opens
v3 drivers data: a very cheap driver is quiet: no card, no word about it, the true fare
v3 drivers data: what matters most is said first
v3 drivers data: what must be said: the place, the danger, the wait, the Group Finder and the helpers with it; the note only where there is room
v3 drivers layout: a short row stays short: a danger the shield shows, a long place beside a long fare, an even gap between the signs
v3 drivers layout: in a narrow font the signs stand as close to the name as in any other
v3 drivers names: the longest name with every mark is read at a glance, deDE
v3 drivers names: the longest name with every mark is read at a glance, enUS
v3 drivers names: the longest name with every mark is read at a glance, esES
v3 drivers names: the longest name with every mark is read at a glance, esMX
v3 drivers names: the longest name with every mark is read at a glance, frFR
v3 drivers names: the longest name with every mark is read at a glance, koKR
v3 drivers names: the longest name with every mark is read at a glance, ptBR
v3 drivers names: the longest name with every mark is read at a glance, ruRU
v3 drivers names: the longest name with every mark is read at a glance, zhCN
v3 drivers names: the longest name with every mark is read at a glance, zhTW
v3 drivers rows: a very cheap driver is last of those as ready as they are, and lower, readable, and opens like any other
v3 drivers rows: two lines and a Ride button in no more than 38 of the page's height, all of them alike
v3 page data: the facts, each with its tone, and nothing without news
v3 riding data: riding, paid_before to stall_next
v3 riding data: riding, wrong_map to creator_portal
v3 riding page: a warning, a place in the line and the passphrase together: nothing lies over anything, nothing is cut, and what stood under the warning moves up when it goes
v3 the driver's page: with everything to say the comparison steps aside whole, and nothing fades away at the edge
]==]):gmatch("[^\r\n]+") do on[name] = true end
return on
