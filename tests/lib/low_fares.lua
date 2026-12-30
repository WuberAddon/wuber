-- tests/lib/low_fares.lua: the older tests whose drivers ask under 1g (50s was the lowest fare until 3.0.0).
-- 3.0.1 offers such a driver to nobody but in WUBER HOUR (Net.Beacons Mod.tooLow; tests/v301/lowest_fare_test.lua holds that). What
-- these tests check has nothing to do with it, so for the names below the fake game leaves that rule out (tests/harness.lua) and
-- they check all they did. No new test belongs here: give its drivers a fare of 1g or more.
local on = {}
for name in ([==[
10a empty ride: SeenToday reader: 1 driver is enough, 24h window, capped at 3, no names; RecentPlaces stays 2+
10a empty ride: block shows with no driver open, greyed, no price or Book, bell works, gone when driver opens
10a empty ride: minimap hover at zero drivers names place seen earlier, or stays as today without one
10c empty home: visibility in three cases (empty, filter misses while driver open elsewhere, driver listed)
10c fix-r1: WuberShareButton lies on Tell a Warlock while it shows, at every size of the list, and goes with it
10c fix-r1: the first refresh into an empty list shows Tell a Warlock whole, with the secure button's place free
2.8.1 ride home: Sort and Open now are off by default; W.db.listButtons brings them back
2.8.1 ride home: the narrow list has the whole page, and the first two driver rows show in full
2.8.1 ride home: what an older version saved about its map changes nothing, narrow or wide
296 busy world: three real marks and three false ones cost no more than their limits, and no rider waits (world 1)
296 count: one heard over the community's channel, which crosses worlds, is neither judged nor saved nor shown
296 mark: a claimer dropped from the full table while their proof waits stops nobody else's check
296 mark: a proof lights only the row of its own name; an odd name has no gold from another and is never left out
296 mark: a second sender under a proven name changes nothing: the gold, the row and its price stay the first one's
296 mark: a second sender's wrong proofs: nobody under that name is left out, and the right proof still counts
296 mark: a sender the game spells with a hyphen for the space is the same sender
296 mark: a sender who takes another world for theirs is not left out: their stamp says so
296 mark: two senders who show the same proof are both heard: neither keeps the other off the list
296 mark: while my world is not known there is no gold and nobody is left out; the proofs heard then count once it is
296 odd name: drivers named so in a passed-on list stay in the list, a game that bounces them
296 odd name: drivers named so in a passed-on list stay in the list, a game that forgives them
296 one message: a false mark with a count that leaps: listed without the gold, with the believed count
296 one message: a real mark with a count that leaps: the gold and the first place stay, only the count waits
296 one message: an older driver's count is judged, the mark gives no gold, and the driver is listed
296 settled: at version 3's fares, a very low one among them: the lowered price waits its ten minutes too
2961 new rider: among many open drivers she still answers only in her turn
2961 new rider: one other driver who opens right after the question does not silence her
2961 server type: with a driver listed the guess is enough and nobody is asked
297 places: City of Dalaran: a 2.9.9 rider with a 2.9.6 driver, the whole ride
297 places: Ragefire Chasm: a 2.9.9 rider with a 2.9.6 driver, the whole ride
298 close fares: a WUBER HOUR driver goes first and never sets the fare for the others, nor does a VIG under the lowest fare, who is last
298 close fares: a price lowered for a moment brings nobody in and pushes nobody out
298 close fares: only open drivers heard first-hand: a cheap one named by others does not set the fare
298 close fares: the edge to the copper: 1 gold above the cheapest's step, and never more than half as much again
298 server type: three players who say another type put the pick in doubt: kept, saved, told to nobody, leaves nobody out
298 vig first: WUBER HOUR: the hour's drivers come first, a VIG goes by the price
299 fit guard: a D that is no driver for me at all says nothing about the driver of that name here
299 fit guard: a D that is no driver for me at all says nothing about the driver of that name here (names no version)
299 fit guard: a D whose texts were all cut to nothing
299 fit guard: a reload of the rider's window starts with nothing
299 fit guard: a reload of the rider's window starts with nothing (names no version)
299 fit guard: a reset of the module forgets who was left out
299 fit guard: a ride asked for or under way goes on; the driver is left out once it is cleared
299 fit guard: a ride asked for or under way goes on; the driver is left out once it is cleared (names no version)
299 fit guard: a sender whose name could be somebody else's too is never judged, so nobody can do this to another
299 fit guard: a sender whose name could be somebody else's too is never judged, so nobody can do this to another (names no version)
299 fit guard: a version that can't be read, is unknown, new, or a test build's: never left out
299 fit guard: a version that is only strange is not none
299 fit guard: field 34 with anything but "1", a D with more fields than any known, or without its number: never left out
299 fit guard: names none and has no number: the same text is a repeat for a minute, on the channel and by whisper
299 fit guard: names none, and nothing in it is from 2.6.5 or later: perhaps a copy older than any known
299 fit guard: names none: one that fits in between, or that leaves a doubt, starts the count anew
299 fit guard: no other field is judged: WUBER HOUR beside 2.9.0 was sent by real copies
299 fit guard: one is not enough, however long ago and however often the same one is heard
299 fit guard: one is not enough, however long ago and however often the same one is heard (names no version)
299 fit guard: one that fits in between, or that leaves a doubt, starts the count anew
299 fit guard: over the community's channel somebody else may have the name: no word against a driver, and one for them
299 fit guard: over the community's channel somebody else may have the name: no word against a driver, and one for them (names no version)
299 fit guard: several at one moment are one (a loading screen lets go of many at once)
299 fit guard: several at one moment are one (a loading screen lets go of many at once) (names no version)
299 fit guard: when something in it throws, the driver is listed
299 fit guard: when something in it throws, the driver is listed (names no version)
299 fit: a D that does not fit its version: listed after the first, left out from the second, back with the first that fits
299 fit: a D that does not fit its version: listed after the first, left out from the second, back with the first that fits (names no version)
299 fit: a usual summon under 20 seconds is read as not sent, everywhere; exactly 20 is believed
299 fit: left out of every place that offers a driver, and back in all of them
299 fit: left out of every place that offers a driver, and back in all of them (names no version)
299 fit: one of each kind are two that do not fit
299 no version look: a driver who names no version, with an order number: listed after one message, left out from the second
299 no version look: a driver who names no version, without one: listed after one message, left out from the second
299 no version look: a driver who updates or steps back in the middle of a session is listed at every second
299 no version look: a player who is asked, closed and open again: what is no D of theirs says nothing
299 no version look: a ride asked for goes on, and the rider can still end it
299 no version look: a version that says something, whatever it is, is no missing one: listed
299 no version look: another player of the name, named with their world, says nothing about the driver of ours
299 no version look: misfits only after a long quiet time, for both reasons: the first is one, the second is two, one that fits ends it
299 no version look: several at one moment are one, with an order number
299 no version look: several at one moment are one, without one
299 no version look: without a number the same words within a minute are one message, other words 20 seconds on are two
299 releases: a half-copied update, the files of two releases mixed: nobody is left out
299 releases: an update in the middle of a session, newer and back to an older one, by /reload and by a new login: nobody is left out
299 releases: the network code of each release, in every state: nobody is left out
299 releases: the network code of the oldest releases, in every state: nobody is left out
299 releases: the whole window of each release, driven as a player does: nobody is left out
AU24-25: typing a driver's whole name finds that driver even when the name starts a place's name
D carries badge (12) and queue (13); the rider reads them; unknown badges show nothing
H24-04: dragging Wuber by the phone's status bar or pill over a price tag leaves the tag under the window until the next 1 s check
a driver who moved: a busy one whom a table calls open elsewhere is not shown open before they say so
a driver who moved: a table that names the new place gets them asked, and their own answer moves the row
all for one: 'gone' in a table never removes a driver the rider heard herself; a row only one driver told, whose owner never answers, goes after 150 s and is not taken from her again
all for one: a driver only one other driver hears is listed from that table, never blinks out while open, and is the rider's own row within 150 s
all for one: a row two tables carry is merged once; a fifth table and rows past 48 are ignored
all for one: a table's own row of its teller refreshes the rider's first-hand row of her (state, price, heard) and never builds one
all for one: an older driver a fresh table names is asked herself at most once in 300 s; with no table naming her, on the rounds' schedule
all for one: at most 48 rows are read for one question, however many the tables hold
all for one: drivers of 2.6.3 and 2.6.4 are asked the old way (plain questions, the rounds' schedule); an updated driver is still asked in turn beside them
all for one: one table behaves as before: its 12 rows, no more
all for one: three tables of 12 different rows for one question list 12 of them: one teller's word alone fills at most K.TOLD_PER_TELLER rows
attack rings-ask: Where to? asks the open driver its home told it about
attack rings-moved: the page moves in the code: the question still goes out, or an error says it does not
attack rings-tile: a driver is open in one place: the driver told of at an empty tile is still asked
b4 probe: home_search -> Undercity <Button> @ListBar.lua
b5 proof hover: both hover checks pass in the fake game, send nothing, and restore state
bounce source: a driver whose whisper bounced, or who closed, is in no K of this client
bounce source: a founder's client stops passing on a driver who closed or whose whisper bounced, until she is heard again
breakit Core.Places: a driver standing exactly at a town's edge is still shown at that town
breakit Core.Places: a rider sees the zone name a driver beaconed, not Unknown
breakit Core.Places: a rider's card names the map a driver beaconed as its destination
breakit Core.Places: a rider's request keeps the driver's own spelling of a map-name place
breakit Core.Places: a rider's request says Unknown for a destination that names no place
breakit Core.Places: the confirm card shows the map-name destination (4 cases)
breakit Drive.Log: another driver is still a rival when crew checks are unavailable
breakit Drive.Net: a blocked rider is declined (2 cases)
breakit Drive.Net: a broken block check does not turn an ordinary rider away
breakit Drive.Net: a rider just declined for an old price is not queued by their summon whisper
breakit Drive.Net: a rider who is not blocked is accepted for the ride
breakit Drive.Net: driver's beacon goes out again at once after turning down an old price
breakit Drive.Net: rider is told crew mate Bob's name in the driver's ride stage messages (3 cases)
breakit Net.Favourites: a favourite driver's online toast shows up about four seconds after she opens
breakit Net.Favourites: favourite online toast picks the free driver before a one-copper driver
breakit Net.Rides: out-of-range rating is clamped to five stars
breakit Net.Rides: rating a finished ride preserves the chosen rating in trip history
breakit Net.Rides: rating a finished ride saves the star rating on the recorded trip
breakit Net.Rides: rating a ride above five stars caps the rating sent at five stars
breakit Net.Rides: rating a ride with one star sends a one-star rating to the driver
breakit Net.Rides: rating is sent on a completed ride that is not unpaid even without payment
breakit Net.Rides: rating is sent once arrived and paid
bs2 item03: flight price tag appears when TaxiFrame opens without TAXIMAP_OPENED
bs2 item03: flight price tag stays aligned with Daylight-resized TaxiFrame and shifted node
buttons b12 Bird: Book pill opens confirm screen and hides Bird card
buttons b12 Bird: Close button hides Bird card
buttons b12 Bird: clicking Bird card itself opens confirm screen and hides card
buttons b12 Bird: the card has no Don't show again button, and Close leaves birdTip on
buttons b12 FlightPins: clicking flight price tag opens confirm screen for driver
buttons b12 WorldMap: clicking driver pin opens confirm screen
buttons b15 HomeMap: driver pin opens confirm screen for that driver
buttons glow rider: a row's GLOW UP badge shows its tooltip, and a click on it is the row's click
cant_fly: UI.Bird shows Can't fly card once for unreachable node; reachable keeps today's card
cant_fly: UI.FlightPins marks only unreachable places with no flight
cards clear: a tall toast over the offer card: its Book button still takes the click
cards clear: a tall toast over the offer card: its x still takes the click
cards clear: the big button dragged onto the offer card that shows: the card moves clear within a second or so
cards clear: the offer card is clear of the big button that stands where it would go
cards clear: the offer card's x closes it while the going-online toast is still up (Google's case)
chatgpt 4: another driver's newer row of her, long after her own D, changes nothing; her own answer brings the change within a turn
chatgpt 4: another driver's row of her never changes the price her own D gave; she is asked herself at the next turn (both orders)
chatgpt 4: her own row in a table that waited behind her newer D leaves the D's price (both orders)
chatgpt 9: a saved name of unknown version gets a plain question first; a 2.6.5 driver's D gets her table asked at once, a 2.6.4 driver's none
chatgpt 9: an opening answered through a probe asks no third driver
close prices: 50s is a step: 75s shares, a copper more does not
close prices: 50s with 2g and 3g: those two share, 50s after them
close prices: 51s counts as 60s: 90s shares, a copper more does not
close prices: 91s does not count as 1g: 1g50s and a copper more share, 91s after them
community: old peers are unaffected (round-one rider and driver, with or without communities)
counts 296: the driver heard on the wire: every reader gets the believed number and he stays listed
counts 296: the wire is as in 2.9.5: an old rider reads a new driver's count, a new rider an old driver's
danger words: the driver card says Danger beside the shield, amber then red, and its tooltip has no PvP
dec h: the flight map tag's tooltip reads the wait, then costing and the gold price; the flying sentence keeps about
dec m: Skip the bird waits for a cinematic, says why, and shows for the same open once it is over
dest filter: places, aliases and the driver's zone pass; free text becomes the place there or Unknown
driver list A two windows: an older driver (no field 23) is listed without a note
driver list A: FreeOnly: open, nobody waiting, seats left; Sorted takes a filter
driver list A: RecentPlaces: 48 hours, 2 or more drivers a place, no unlisted, no entries without a place, at most 3
driver list A: Sorted(price) is W.DriversSorted exactly
driver list A: Sorted(ready): open first, then busy by queue, then paused; price breaks ties
driver list A: a spammy note is refused on the driver side and dropped on the rider side; non-ASCII is cut whole
driver list A: an older D (16 or 22 fields) is listed with no note; field 23 is read; a later D without it clears it
driver list D: a rider keeps passing a closed driver's name on, and the privacy words say so
es home hint: English Home is as before (one-line heading, no clipped hint line)
es home hint: the heading stays clear of the list (the language-rounds fix keeps its room)
es home hint: the list hint line lies fully inside the list's view on the folded Spanish Home
fable M12: one 'driver' whose tables name 40 drivers nobody else has heard of fills no more than 12 of the rider's told rows
fable M5: a returning rider whose saved drivers are online but not driving finds the Helper's drivers who open a minute after she looked
fable M8: a rider whose opening asked a saved name that never answered asks the first 2.6.5 driver who lands for her table at once
fable M8: a window closed while nobody was listed and opened again asks two drivers, the third not before 5 s
fair order: 'from' and 'up to' name what the button would really ask
fair order: a busy driver many riders ask at once is no worse off for any of them once open again
fair order: a late answer is slow, not silent
fair order: a ride they invite for clears it
fair order: at most three more are asked
fair order: at one price nothing a driver says of themselves decides, only the rider's own steady number
fair order: known only from others' tables stays last, before the VIG rule and before who let us down in the lists
fair order: one refusal lasts until they say open again a minute later; the second time it is 15 minutes
fair order: the rider's own trouble is nobody's fault
fair order: the row's title is never the name of another driver on the list
fair order: three who never answer: the others open at that price are asked too, a dearer one is not
fair order: who did not answer goes behind the others for 15 minutes, stays listed and can be picked
fair order: with nobody else open the booking ends when it did before, with no more requests
find-without-channel (d): whisper-only driver stays listed across 300 s rounds; channel expires at 151 s, whisper at 661 s, X removes at once, channel does not cut whisper short
find-without-channel (f): unhiding a whisper-only driver between 150 s and 360 s restores them
fit handbuilt: English keeps every hand-built button's width (its words fit it) and shows its words whole
fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: deDE
fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: esES
fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: esMX
fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: frFR
fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: koKR
fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: ptBR
fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: ruRU
fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: zhCN
fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: zhTW
fixbird: message starts Skip the bird, names the driver and place; longest case grows the card
flicker 2.6.5: guard - an ordinary rider with the window closed asks nothing extra
flight places old peer: a 2.6.4 rider filtering Ashenvale gets the list of a 2.7.0 driver in Astranaar
flight places old peer: the same when her ring has narrowed to the new town
fr m1 HUNT-127: the Skip the bird card is in a strata above the window, so a click in the window cannot cover it
fx.hearthstone_tip: adds driver line on cooldown, once per build, skips non-hearth/ready/no-driver
fx.nameplates: the tooltip line - founder, driver with price and destination, Pioneer, nothing
gaps 300: a 2.6.4 driver whose own row came is not asked again after 30 seconds
gaps 300: a 2.6.4 driver whose own row was lost is asked again by herself 30 seconds on
gemini 10a: a cold rider with nobody to ask when her window opens asks the first 2.6.5 driver who answers her for the table at once, not 45 s later
gemini 6: two drivers' tables that both say 'gone' never take away a driver the rider just heard herself
glow rider: badges on the driver rows and the request card; the list's order is the same with and without glows
glow up goal 6: SUPERNOVA collapses 5 stars into 1 mega star; calm and first-seen skip collapse; downgrade restores 5 stars
glow up goal 6: other players brightness, halo alpha/size and shimmer strictly grow LIT < GLOWING < BLAZING
glow up goal 6: other players show zero body/floor parts at tiers 1-4 and during tier-up
glow up goal 6: other players sizes are strictly capped and never reach below GL.GAP above plate top
glow up speed: one sweep with eight glows up allocates nothing
glow up speed: the shared driver's steps with three moving heads make no frame; a step with nothing active puts it to sleep
glow up: a calm tier-up keeps the stars and what stays; only the new parts fade in
glow up: a release in the middle of a burst or collapse, then the holder for another driver: nothing is left
glow up: a reused holder (plate pool or your own head) fades in every part of a 0 -> tier rise, calm and normal
glow up: calm: five stars in a row at T2/T3, still mega star at T4, no OnUpdate, no collapse
glow up: every tier shows exactly five stars, never fewer, also at 1 and 9 bars and for a driver's own head
glow up: never in combat, in an instance, with badges or other players' glows off, or for a hidden driver
glow up: one holder per lit plate, eight at most, three moving at most, released at tier 0
glow up: readable: the stars never leave the holder, the halo never reaches under the plate's top + GAP, the self body parts sit as the v4 pack says
glow up: self BLAZING and SUPERNOVA bigger round the body; moving stars never overlap
glow up: the burst plays on a rise, not on the first beacon or a fall, done by BURST_DONE, calm is a fade only, never in combat
glow up: the one shared driver: OnUpdate only while something moves, off when all are still, calm or released
glow up: the parts of each tier (v4): self keeps full body/floor layers; other players show halo + stars/mega only
glow up: the paying rider sees the driver's head go up at once from RIDE_GLOW
glow up: the stack: glow above shades above mark, small stars with both, the backdrop under every mark, sparkle rests
h24 bk d: Wuber changing page moves a tag the window now covers
h24 bk d: Wuber folding or unfolding moves a tag the window now covers
h24 bk d: Wuber's window shown over a tag moves the tag at once
h24 bk d: a window that appears after the map opened is hooked by the next refresh
h24 bk d: a window that appears after the map opened is hooked by the one-second check
h24 bk d: a window that grows over a tag moves it within a moment, each time it grows
h24 bk d: dropping Wuber by its header over a price tag clears the tag at once
h24 bk d: the phone's bezel counts as Wuber's window, not only the screen inside it
h24 bk g5: Skip the bird goes at once when the flight map closes, not a second later
h24 bk g6: Skip the bird shows at a 90 s flight and not at 89 s (the summon takes 30 s, at least a minute back)
hide names: on, the rider's Home list and the driver page draw Rider and Driver numbers, never the names
hide names: on, the rider's gifted-ride toasts and the Stowaways card draw Driver numbers, never the names
hotfix 03 (2): whisper listing lasts 660s while PriceOk stays 360s
hotfix 03 (3): whisper listing survives channel D; channel-only 150s; state changes keep table
hotfix 03 (6): opening round skips driver heard on channel 30s ago, asks one heard 100s ago
hotfix flight spread: cap stops further channel timers while uncounted allows sending
hotfix flight spread: channel D waits at least 10 s and sends one F by 181 s
hotfix flight spread: delay bounds are 10 s to 180 s
hotfix flight spread: guard - pending price ask answers channel D at once and is not counted
hotfix flight spread: incoming F whisper never sends K, while Q still does and offline/peer clear
hotfix flight spread: later and chanSent rows are forgotten after 1800 s
hotfix flight spread: only a queued F counts toward chanSent
hotfix flight spread: second channel D while timer pending does not add a second timer
hotfix flight spread: ten channel beacons with new prices send at most one F per session
i87: after the window moves over a price tag, half a second later no tag is under the window
issue 158: with the Skip the bird card up the topmost frame at the milestone's line is the line, and a click on it opens Trips
issue 82 bird: no spot is clear of the weekly recap card, the Skip the bird card rises above it and a click opens the booking screen
issue 82 bird: the weekly recap card is up, you click the Skip the bird card and the booking screen opens
lab 263 tidy: 263-03b dispatches PARTY_INVITE_REQUEST via W.frame and proves lateInvite rejection
lab 263 tidy: a_263_rider, a_263_driver, and a_263_settings pass in Auto check without sending or mutating WuberDB
lab auto coverage: a real Auto check over the ported rows ends, shoots every one in its views, with no Lua error and no error string (part 2 of 4)
lab auto coverage: a real Auto check over the ported rows ends, shoots every one in its views, with no Lua error and no error string (part 3 of 4)
lab gated: /lab tour bird with FlightMapFrame open: Mia summons to the longest flight a summon beats, the card is in the shot
lab gated: the bird with TaxiFrame; a flight master whose flights are all short says so
lab gated: the full video tour at a flight master: the bird first, the flight map closed after it, every other shot taken
lab language round: a German client answers every question, then switches to English and back over two reloads
lab photo: a rider's window (not a Warlock) tours every screen too (including the gated bird shot when the flight map is open)
lab photo: the tour shoots every screen, folded and unfolded (720 wide), nothing sent, WuberDB byte-identical, the shot list logged
lab: fake drivers stay inside the rider's window and answer locally
language round offline: deDE answers the 13 questions (a failing one is a known failure, a passing one stays passing)
language round offline: esES answers the 13 questions (a failing one is a known failure, a passing one stays passing)
language round offline: esMX answers the 13 questions (a failing one is a known failure, a passing one stays passing)
language round offline: frFR answers the 13 questions (a failing one is a known failure, a passing one stays passing)
language round offline: koKR answers the 13 questions (a failing one is a known failure, a passing one stays passing)
language round offline: ptBR answers the 13 questions (a failing one is a known failure, a passing one stays passing)
language round offline: ruRU answers the 13 questions (a failing one is a known failure, a passing one stays passing)
language round offline: zhCN answers the 13 questions (a failing one is a known failure, a passing one stays passing)
language round offline: zhTW answers the 13 questions (a failing one is a known failure, a passing one stays passing)
layout bird: the 9-size sweep takes the bird card (and a text half over a pill is a kind)
list first 2920: the opening's two are asked for their table as they answer, whatever else has left; the cap stays for the others
lists 2.6.5: a known driver named in a whispered list as seen 4 min ago is asked at once and listed within 20 s
lists 2.6.5: a known driver the list saw long ago (72 min) is not asked again for it; a name is never listed on a list's word
lists 2.6.5: the 2.6.3/2.6.4 list (names without an age) works the same
lists 300: a driver one table calls closed is asked, and stays as heard while the answer is on its way; without one the row goes
lists 300: a driver two tables name stays shown when a third calls them closed, and is asked
lists 300: a driver whose own word named another type or faction stays out until a word of theirs names mine
lists 300: heard before the driver, that player keeps the driver off the list no longer than the driver's own next word
macro injection: a hostile dest never reaches a macro
marks asks: six questions at most to a driver whose proof never comes, three to one who never answers
marks kept: a driver known from a table only, whose proof is saved, is asked in the same turn as without it; gold only on their own word, and at once then
marks kept: a driver whose proof is saved waits like the others when the opening's questions have used up the minute
marks kept: a saved text that fails means nothing: no gold, nobody left out, and the driver is asked as if nothing were saved
marks kept: after a login the gold is back within ten seconds of their claim, and nobody is asked
marks kept: after a reload the gold is back within ten seconds of their claim, and nobody is asked
marks kept: the saved text is never believed: another sender, no claim, another world, a revoked number
marks kept: there is no room of its own for drivers whose proof is saved, however many are saved
marks kept: while the window is open a favourite is asked before their channel row lapses, and stays listed by their own answer; one with the mark lapses like the others
marks reach: a driver with a mark is asked for a table as often as the same driver without one
marks reach: after an update from 2.9.5 with /reload alone, without Net/Vig.lua, the opening, the names of a table and the next turns are asked as ever
marks releases: riders of 2.9.18 and 2.9.6 beside a new driver, a new rider beside a driver of 2.9.18: gold both ways
minimap drawing: what it shows comes from its data half
minimap hover: 0, 1, 3 open drivers, usual first, watched place, and while riding
minimap hover: count badge for usual or watched open drivers, hidden at 0 and while driving, dot unchanged
minimum fare 50s: a 1c cheater is invisible, a listed driver's fare never shows below it, low R refused
minute 2921: K.OWN_ROOM table questions in 70 s go when plain questions have used the room up, and no more
minute 2921: a driver answers with the D alone: while no table has come the next is asked at once, K.ALONE_MAX times at most
minute 2921: a driver heard on WuberNet is not preferred in the first K.FAR_ASK s, and is after them
minute 2921: a lone driver who answers with the D alone is asked again only K.SAME_GAP s later
minute 2921: a rider with one place and few drivers visits WuberNet too: one stray row does not keep her from the drivers there
minute 2921: after two minutes a D alone brings no extra question, whether tables come or not
minute 2921: when several drivers asked stay silent at once, each of them is seen to in the same second, and one other is asked
money 265: a delayed earlier stage does not put the old cashier back as the one to pay
mutation b14 flight FlightPins hides ring when pins are too close or under Wuber window
mutation b14 flight FlightPins ignores zero positions and deduplicates same place
mutation b14 flight FlightPins picks cheapest open driver and skips closed or own beacon
mutation b16 bird Pick skips drivers when summon saves under 60 seconds
mutation b3 map DriversTo matches place aliases via W.SamePlace
mutation b3 map DriversTo prefers cheapest open fare over cheaper busy fare
mutation b5 ui rider home: Your usual card tooltip shows its description
mutation b5 ui rider home: mousewheel scrolls and clamps scrollTarget
mutation b5 ui rider home: place chip tag does not intercept mouse and chip tooltip names destination
nameplates: drivers' badges while their beacon is fresh; at most 10 frames
net.explore: a driver only heard about from another driver is not offered
net.explore: a second-hand driver is not offered as a driver to the flight master's town
net.findlog: driver silent for 150s is dropped, then heard again logs back with gap
net.findlog: login, channel join, and heard via channel at s=40, whisper, guild K, and helper
net.for_you: W.ForYou groups hand-ins by place, puts handin first, respects 10s throttle
net.for_you: never in combat, 10s cache throttle, event invalidation, 3-item cap and order
net.for_you: quest counts per zone (headers present/absent, unknown dropped, Tanaris -> Gadgetzan, no titles stored)
never worse 265 C: D before Z: her D lists her, the tagged table adds the others
never worse 265 C: Z before D: the tagged table's rows come first, her D then lists her
nothing unasked 265: a list subscriber still gets the change of a driver in the ring, and no push of my own row
offer card: a player who switched the offers off keeps them off; Settings, Riding turns them back on
offer card: in deDE the Book pill stands alone and the card is whole (no link, no second row)
offer card: in esES the Book pill stands alone and the card is whole (no link, no second row)
offer card: in esMX the Book pill stands alone and the card is whole (no link, no second row)
offer card: in frFR the Book pill stands alone and the card is whole (no link, no second row)
offer card: in koKR the Book pill stands alone and the card is whole (no link, no second row)
offer card: in ptBR the Book pill stands alone and the card is whole (no link, no second row)
offer card: in ruRU the Book pill stands alone and the card is whole (no link, no second row)
offer card: in zhCN the Book pill stands alone and the card is whole (no link, no second row)
offer card: in zhTW the Book pill stands alone and the card is whole (no link, no second row)
offer card: the Book pill stands alone, inside the card, clear of the words and the x, at every UI scale
offer card: the big button dragged over the card from each side: the card moves clear of it
offer card: the flight card has no Don't show again link; the x closes this card only and the offers stay on
offer card: the x is never under the big button (the maintainer's game: 22 x 7 of its 22 x 22 were covered)
offer card: the x's tooltip says where to switch the offers off
offer card: wherever the big button and its console sit when the flight map opens, the card is clear of them
offers_missing: a RestedXP fly step offers only when the one zone it ends in is on the step
offers_missing: a RestedXP hearthstone step offers home only while the hearthstone is not ready; a death skip never
offers_missing: a RestedXP zone step offers the zone's one town, never where its arrow points
offers_missing: a guide's step in the player's own zone gives the suggestion when the summon saves two minutes, else nothing
old peers: a round-one driver at a custom spot still gets a ride (destWire in R and the whisper)
old peers: a round-two rider rides with a round-one driver (installed 1.0 code)
openmap card: hidden drivers, drivers switched off on the map, unknown dungeons and odd input show nothing
openmap card: the nearest open driver, where they are and their price
openmap card: wings and another language's names, through the game's own instance names
order ahead: a driver whose saved number runs a day ahead is heard at every word, in a burst out of order too
order ahead: a number a little ahead of the clock counts as before
order ahead: a number far ahead leaves the order of the others as it was
order ahead: after a closing numbered far ahead of the clock the driver's next word is read
order ahead: an opening numbered far ahead of the clock holds no later word back
order ahead: messages without a number are read as they come, also among numbers far ahead
out of reach 2914: right after the login the opening round's questions leave room for the ones that check a driver
own word 296 hour: a WUBER HOUR mark counts in the hour by the realm's clock, a minute at both ends, and at 67s or less
own word 296 hour: the marks go when the hour is over, with no word from the driver
own word 296 order: a told fare names no price while an open driver heard first-hand goes there
own word 296 order: the dungeon card names a driver heard first-hand before a nearer told one
own word 296 order: the flight map's tag and the card beside it name the driver heard first-hand
own word 296 realm: a guessed realm type leaves no driver out; a known one does
own word 296 realm: a guessed type leaves no saved driver, contact or passed-on name out; a known one does
own word 296 realm: with a type guessed from the Helper's one list, a driver of another type is listed by their own beacon
own word 296 state: a busy driver a table calls open again shows so at once, at her own price; no question of its own, she is asked at a turn
own word 296 state: a driver a table says otherwise of is asked at once, at most a few in 45 s, nobody twice in 45 s
own word 296 state: a table never makes her busy, dearer or cheaper, and old news frees nobody
own word 296 state: she answers that she is busy: busy it is, and no table opens her again for 150 s
own word 296 state: tables that say otherwise change nothing; each driver is asked herself and told rows keep their turns
own word 296 summoner: a founder or a VIG is named by themselves alone
own word 296 summoner: only a text that W.SaidName takes for a name is shown
p242 F AU24-25 guard: a place search still hides drivers to other places
p242 F AU24-25: a typed driver name that starts a place name lists that driver and the place's drivers
perf cards: a refresh of a list of 20 that changes nothing leaves every row alone; one new fare paints one row
perf home: a steady refresh of 20 drivers, and one where only time has passed, make fewer game calls and less garbage
perf home: drivers come and go, pause and open, a place is searched and cleared: the page is the one a fresh page makes
pitrickle PriceRange excludes hidden drivers
player outcomes: ring-told driver appears under Open now without Group full and Request button is active
price floor: a version 3 rider books a 2.9 driver at 50s and pays 50s
price floor: an older Wuber's 50s driver and 50s offer are heard as they are, less is not
price offer: a place request asks a very low driver after the others, and always when fewer than three others are open
probes2 b20 ListBar: Open now chip hides non-free drivers and Show button restores them
probes2 b20 ListBar: Open now with only a busy driver shows 1 busy driver hidden and toggles back
probes2 b20 ListBar: Sort chip goes Best, Price, Ready now via topmost click and reorders rows
probes2 b20 ListBar: a place chip above the list keeps only its drivers, and All brings the others back
probes2 b20 ListBar: recent place chip on filtered home_list toggles watch for Ratchet
probes2 b20 Settings Riding: listButtons (Sort and Open now buttons) is off by default and a click brings the chips back
probes2 b20 Settings Riding: showDriverNotes switch hides and restores driver notes on Home and Confirm
quiet price: Best has the fare last, and a very low one behind everybody who can take the rider
quiet price: a free driver under 1g is before a dearer one who has riders ahead or waiting, and last again beside one who is free
quiet price: a place's lowest fare is never a very low one
quiet price: a very low fare neither sets the fare that others are close to nor shares with them
quiet price: asking for every row makes no garbage
quiet price: every page's list of drivers follows the rider's sort: last under Best, in price order under Price
quiet price: from 1g on a cheap driver is picked like anyone else, however much the others ask; under 1g they are not
quiet price: in WUBER HOUR its drivers at 67s are first, before a cheap one, and an older Wuber's 50s stays last
quiet price: never a favourite, WUBER HOUR, or a guild ride on the house
quiet price: no strong glow, and none taken from the others
quiet price: not in For you, and not the driver a toast names
quiet price: under 1g is quiet when somebody else drives there, whatever they ask
r13 c: I21 - world map: a busy driver's pin shows (above a bounty coin there); the legend names zeppelins; the art band
r13 c: I22 - Home's chips: every place a driver goes, most drivers first (your own advert counts)
r24 B1: clear of the minimap cluster: other side of the map, then below
r24 B1: placement stays on screen at several UI scales and never overlaps the map
r24 B1: the Book pill sits alone on its row and inside the card, whatever its word's width
r25 B1: shows on every flight-map open
r25 d: M1 - bigger pins; price tags never overlap a pin, another tag or a continent's name, and stay inside
r26b bird: TAXIMAP_CLOSED, a hidden map without the event, and a taken flight hide it; a reopen shows it
r26b bird: still shown 11 s, 60 s and 10 minutes after the map opened
r26b bird: x hides it, and the offers stay on (no Don't show again link)
r28 REC-01: /wuber why says why Your usual is not on Home, rule by rule, and nothing while it shows
r28 REC-01: /wuber why says why no bounty is offered on Home, rule by rule, and nothing while one shows
r28 REC-01: Skip the bird shows and Why says nothing; closed, already shown for this flight map
r28 REC-01: Skip the bird with no open driver, an unknown flight, a short flight: no card, Why names each
r28 REC-01: Skip the bird with no room beside the map: no card, Why says no room
r3 d2 guard: well-spaced pins keep their full ring
r30 d: the Skip the bird card is above the Wuber window when no spot is clear of it
r31.i: World view pins at Ratchet and the Crossroads do not overlap; each click books its own driver
r31.i: the spread pins are stable (the same drivers give the same picture on every redraw)
r31.o: with Ratchet in focus its pin stays on the place under the ring; the Crossroads pin moves clear
r31.o: with the Crossroads in focus its pin stays on the place under the ring; the Ratchet pin moves clear
r32 g2: Enter on a driver's name does not say there is no such place
r33 f3 (REV-r28-5): Why in the 0.1 s after the flight map opens must not say no room
r33 f5: HUNT-100: the open-as-driver chip shows the whole line at the highest price and a long place
r33 p2: Home's own row with an ordinary place and price says both whole, and is as tall as its words
r37 b: a rider reads field 21; older beacons and bad values give nil; a later beacon without it clears it
r37 b: the Fly or summon numbers use W.SUMMON_SECS for every driver, whatever average they send
r46 f: WhyUsual, usual driver not listed while another is open at the usual place
r46 f: WhyUsual, usual driver paused: names them as paused
r46 f: WhyUsual, usual driver serves another place while another is open at the usual place
r46 l: a driver's row in the list is the same whatever usual summon they send
r46 o: HUNT-51: Home zone map pin of a busy driver says Click to see this driver
r46 o: HUNT-51: Home zone map pin of a open driver says Click to request
r46 o: HUNT-51: Home zone map pin of a paused driver says Click to see this driver
r46 o: HUNT-51: World view calls a paused driver paused and a busy one busy
r47 k: a long driver list draws ONE scroll bar on its right edge, not two
r49 d: after a window move the marker and tag are clear at 1 s and at 5 s steps
r49 d: marker rings and tags step aside from Wuber's window at every offset over the flight point
r49 d: pins step aside from the drive mini card and every other shown Wuber frame, at 1 s and 5 s steps
r49 d: with Wuber closed the marker sits on the flight point and the tag shows beside it
r49-f: F033, F037-F042 the layout promise passes where the hunt found the splash and the radar-corner boxes
r5 ui: scenario 7: the driver card on Home says who summons (the beacon's summoner)
r50 E H24-04 G13: with the status bar missing, a drag by the pill still re-checks the tags
r50 E H24-04 guard: a drag by the header still re-checks the tags
r50 E H24-04: a drag by the pill leaves no price tag under Wuber
r50 E H24-04: a drag by the status bar leaves no price tag under Wuber
r51 P F006 guard: a lone pin's tag sits on the right of its flight point
r52 c: with no route map, the marker sits in the map art (InsetBg), not the outer frame
r52 c: with the route map there but hidden (the real client always has it), the marker sits in the map art
r52 r: a price tag steps aside within 0.5 s of a Wuber frame moving over it (guard for F012)
r6 engine: redraws (#10): 20 beacons at once fire DRIVERS once, not 20
r6 flights: a rider with prices passes them to a busy 2.2.1 driver it hears; never to an older client
r7 ui: home (01 v2) - the destination chips filter the rows; All brings them back
r8 E: D field 18: a hot drop reaches the rider (level, when); none or garbled -> 0; a quiet beacon is unchanged
r8 c: 2.3.2 B4 - Home while open as a driver: the line, what riders see, a chip with others, a tap to Drive
r8 c: I29 - '10th ride with Mia' under the driver folded and unfolded; About this driver in the booking column, never over the map
r8 c: unfolded confirm - the map and About this driver right, Request left; the big dial with the pill; Finding keeps the map
reorder: A6 a channel X and a whispered D of one driver end closed in both orders; a channel D after a whispered X ends open
reorder: A6 v3 a burst of four and a /reload one second later: her numbers still rise
reorder: A6 v3 an X, her row gone, then her older D 60 s late: still closed
reorder: A6 v3 her PC clock put back an hour and a /reload: her next D and X are read by a client that held her row
reorder: A6 v4 a lower number read after her old one lapsed is her newest: her next D is read
reorder: a D with a long note that follows an X keeps its number: the note gives way, and it is shown
reorder: a M 'gone' that overtook the older 'open' row never brings the driver back
reorder: a Z 'gone' that overtook the older 'open' row never brings the driver back
reorder: a code whose definition never arrives is never shown wrong: the token ends and she asks again
reorder: a driver's D, D, X in one burst never leaves her listed, and D, X, D never leaves her gone or old
reorder: a first list in two Z parts ends the same in either order, and one part alone lists only whole rows
reorder: a ride's 'invited' step that overtook the accept leaves the ride invited
reorder: an I that overtook the one before it waits for it: read by code, in order, and the token holds
reorder: an older M row that arrives after a newer one of the same driver does not win
reorder: an older Z row that arrives after a newer one of the same driver does not win
reorder: an unnumbered D is not taken as older than a numbered X: read as it arrives, short or long
rest 2.6.5 T1: once she lists a driver, a round asks at most 2 starter names, the founders among them
rest 2.6.5 T2: the cold round's starter names not sent yet when a driver answers stay unasked
riders looking (12 Dec places): BusyZones + Bounty merged busiest first, deduplicated per rider, open driver's place left out, and N more at 5 in the hover
rings 2.6.5 ring64: a home who hid three open drivers at her own place that the second holds first-hand is still marked
rings 2.6.5 ring64: a home who hid three open drivers at her own place that the second holds first-hand is still marked, also while Wuber still asks whether a whisper gets to them (2.9.15)
rings 2.6.5 ring64: a lying home whose invented rows the second driver (at another place) cannot judge is still marked and left within two minutes
rings 2.6.5 ring64: a rider of every place asks her second opinion within 5 s of the home's first list, from a driver at another place than the home's
rings 2.6.5 ring64: a rider of one place keeps the second opinion as before: a driver of her place, 20 to 30 s after the first list
rings 2.6.5 ring64: an honest home is not marked when the second driver (at another place) does not hold her rows
rings 2.6.5 ring64: drivers the second holds at her own place, or as hearsay, are no proof that the home hid them
rings c review: a 2.6.4 home (subscription kept 150 s) is seen to drop me: renewed every 100 s, asked once with no codes, and a driver who left in the lapse goes
rings c review: a 2.6.4 home whose M comes a few seconds after her D (a tick takes the D as the answer): the lapse still brings the resync and the driver who left goes
rings c review: a 2.6.5 home (subscription kept 260 s) never lapses: no resync and renewals stay about 200 s
rings c review: the rider's own check picks only rows the home gave as heard within 60 s
rings c trust: a home the second opinion caught loses the rows only she vouches for at once; a row another informant also vouches for stays
rings c trust: a home whose checked names never answer is checked once only, however many renewals pass
rings c trust: a lighthouse does not give pulled (provisional) rows to a rider in a list answer or a second opinion, but still checks them
rings c trust: an honest home whose checked drivers answer is kept, and a driver is self-checked once a session however many renewals
rings c trust: nobody else at the place: a few of her rows are asked by my own plain whisper, unseen names first; two bounces mark the home, the rider leaves and her rows go
rings codes lighthouse: a renewal in step keeps the table; a new token, or a number she never sent, starts it empty and the next rows go by name
rings codes lighthouse: a rider who comes back after her subscription ended gets the drivers she holds as codes, not names; a table kept too long is gone
rings codes lighthouse: an I the outbox refuses uses no number and empties the table; past K.SEQ_AHEAD unconfirmed numbers she sends Z until the rider renews
rings codes lighthouse: changes wait and go together as codes in one whisper; a newly open driver does not wait, a driver who closed does
rings codes lighthouse: in her first 90 s a rider gets every change at once, as before; after that they wait; a full table starts anew
rings codes lighthouse: only a list question with field 8 from 2.6.5 gets an I; everybody else gets byte for byte what they got without it
rings codes rider: a Z from her home between two I changes no table; a bad I counts as malformed as a bad M does
rings codes rider: a driver logs off and another takes her code: never the first driver under it, whatever was lost on the way
rings codes rider: a lost message: the next one is not read by code, her rows stay as they were, and she asks again within seconds with a new token
rings codes rider: a rider who reloads starts with no table and reads no code of the lighthouse's old numbers; a foreign token and a repeated number are not read
rings codes rider: a table past K.TAB_MAX drivers ends her token: the rows are kept, the next question has a new token
rings codes rider: an error while an I is being read ends her token: the half-read table is never used
rings codes rider: her list question carries field 8 after her version; a 2.6.4 home gets the 2.6.4 question byte for byte; below 2.6.5 or switched off there is no field 8 and an I is ignored
rings codes rider: rows told by code end as the rows told by Z or M: the same drivers, states, prices; the change whisper has no name in it
rings codes trust: the same rows by M and by I end in the same verdicts: the same rows held, strikes, marked home and questions
rings fix protocol: a g row the home passes on as hearsay (mark 0) is no voice that a first-hand driver is gone; with mark 1 it is
rings fix protocol: a place ring answers 'everything' with her other first-hand rows too, not only the ring's
rings fix protocol: a place ring gives no rider any provisional (pulled) row, of its place or of others (2.6.5)
rings fix protocol: a row the home gave only as hearsay (mark 0) is not kept alive by her answering renewals; a first-hand row of hers is
rings fix protocol: a told row with an empty place is hashed with the empty place in her next question, as the driver hashes it
rings fix protocol: the simple 'Where to?' screen asks her home for every place, whatever tile it shows picked
rings list budget: 20 subscribers and a ring that never stops changing fill the budget with list work; a plain asker still gets my D within 30 s
rings list budget: 30 drivers over 15 places, 20 riders ask for everything in the same minute: all of them hold all 30 rows in time, never more than 30 whispers in a minute
rings list budget: a lighthouse with 20 subscribers and a ring of 40 where a member changes every 10 s stays within the 30 whispers a minute, and every subscriber gets a turn
rings list budget: a ring of 39 (more rows than the 30 codes a rider can send), 20 riders: never more than 30 a minute, every rider holds all 39, rows beyond her 30 codes come again only every other renewal
rings list budget: at the cap with list work waiting, plain answers do not take every slot that frees (only the real last slot of a minute)
rings list budget: one M to a rider is lost in a ring of 39 (the driver noted the rows as told): she holds all 39 again within two renewals
rings list check codes: the check carries the codes of my ring rows and of my provisional rows
rings list check: I answer a member's check with my D and up to 6 first-hand rows she lacks; a pulled row is never passed on; a stranger's check is only today's question
rings list check: with lists on the ring check asks with fields 4-6 (place, d, codes); with the first switch only it is today's plain Q
rings list lighthouse: a g row for a driver who moved away goes only to a rider I told about her (or whose codes show her)
rings list lighthouse: a member changes her price: each subscriber gets one c row; a closed member goes as a g row; another place is not pushed
rings list lighthouse: a member who only moves to another place is news: told gone at the old place, with her new place at the new one and to everything; a renewal after a lost push repairs it
rings list lighthouse: a question with EMPTY codes means she holds nothing: what I noted is forgotten and everything is sent again
rings list lighthouse: a renewal 120 s and 132 s after the question still finds the subscription, and the rider gets the g for a member who closed in between
rings list lighthouse: a renewal sends only the rows she lacks; with every code matching nothing but my D
rings list lighthouse: a renewal's answer sends a row she was told that has changed since before the rows never told to her
rings list lighthouse: a rider asking over and over with stale codes gets at most one list answer per 10 s; the question still renews her subscription
rings list lighthouse: a rider asks for the list: my D, and up to 12 rows she lacks in at most 2 messages, freshest first
rings list lighthouse: a rider whose ride with me ended asks for the list: served and kept; during the booking before the end, not
rings list lighthouse: a second opinion: the rows she lacks and her codes that match nothing; one a minute per sender; no subscription
rings list lighthouse: another place than my ring's is a K of first-hand drivers there, never a list
rings list lighthouse: f3 of a list is the place of its rows, on an everybody ring and on a place ring
rings list lighthouse: subscriptions end after 150 s, and when the rider books or I stop driving
rings list lighthouse: the 21st rider gets my D and a K with three names, no list and no subscription; a rider already served still renews
rings list owed rows: a pulled row that bounced before its turn is not sent to a rider
rings list owed rows: what is owed is rebuilt when its message is built: a row that changed while the push waited is sent with its new price only
rings list places: a change at place X goes to subscribers of X and of everything, with X in f3, and to nobody else
rings list places: a driver with an empty destination and a pulled row with an empty place go out with an empty place in f3
rings list places: a rider with no place picked gets 12 rows in two messages at once whatever their places; the rest follows as c, six a message
rings list places: a second opinion is one message (two with no place asked), a driver's check one message of six rows, any places
rings list pull: a pulled row is provisional (mark 0 in my lists, not in my ring, my K or my answers to drivers), checked by my own Q not before 45 s, and becomes first-hand when she answers
rings list pull: the provisional rows are capped per informant and in all
rings list rider: a driver she holds moves from one place to another at the home: her row shows the new place after the next push or renewal
rings list rider: a driver's own D replaces a told row at once and for good; a told row never changes a first-hand row that is alive
rings list rider: a driver's own advert heard in chat replaces the told row: she is asked and answers with her own D
rings list rider: a lying home: the second opinion flags the invented names, they are gone 20 s later, and she never whispered them
rings list rider: a place this client cannot validate is kept as received: the codes use it and a renewal does not send the row again
rings list rider: a rider who opens as a driver keeps the told rows for their own time, sends none of them in an M or a K and whispers none of them
rings list rider: a row from an M with an empty f3 is shown as an ordinary driver with no set destination
rings list rider: a told open row at her bounty's place does not end the bounty; the driver's own beacon does, as today
rings list rider: a told row has the fields of a first-hand row, and every sort of the driver list puts it below the open ones heard first-hand
rings list rider: a told row is not 'a driver is listed': with only told rows in the list a silent round still counts as a failure
rings list rider: a told row is tracked or dead: hide the driver, the home dies, unhide: the row is gone, not a day later
rings list rider: a told row's crew is unknown: no helpers line on her row or in About, and her own D gives the crew
rings list rider: a told row's seats are unknown: no Group full, it passes FreeOnly, and her own D gives the real seats
rings list rider: a watched place with a told open row there: another driver's own D still rings the watch, once
rings list rider: an older-version driver who answers stays listed but is not home, and the search moves on at once
rings list rider: hearsay does not look fresh: heard is the time told minus the age; a bare renewal does not refresh it; a newer row does; via is as for a whisper
rings list rider: hearsay gives no toast: a favourite told is silent and her own D gives exactly one; so a watched place
rings list rider: nothing new on screen: the window with told rows shows no text that the same drivers first-hand would not show
rings list rider: one hand-built M with three places and an empty one: every told row has its own place; the empty one has no set destination
rings list rider: the API for other addons does not give out a told row
rings list rider: the audit can say rehome: the home is left, another is chosen, the old one is not chosen again meanwhile
rings list rider: the booking plan for a place never takes a told row
rings list rider: the first question to a home never has a full field of codes (at most 29), so the driver sends what she dropped
rings list rider: the home dies: a failure, a new home, and the rows she told live at most 150 s unless the new home lists them
rings list rider: the home's g row removes a row she told, once nobody else vouches for it; a g from another driver does not
rings list rider: the second opinion is asked only of a driver held first-hand at the place; with none she waits for the next renewal and never whispers a told name
rings list rider: the trust part can end the second opinion's home (rehome), refuse a row, and switch lists off for the session
rings list rider: the watch's 'open driver already there' is the same with the switch on as with it off, for each condition of today's loop
rings list rider: the window opening, lists on: closing the window ends the home; at the next opening her last home is asked first and, as she answers, the burst does not go
rings list rider: told rows do not count as 'by whisper' in the network health numbers
rings list rider: with a home she asks favourites directly and nobody else; 40 seen names and a home: a handful of whispers a minute; a told row outlives today's time-to-live while the home answers
rings list rider: with the lists switch off at run time a told row has a life of 0 (it cannot linger a day)
rings list rider: with the window closed no list question is ever sent; closing the window forgets the home and its rows go after 150 s
rings names: a name that came in a K is never put in a K, also after she answered once she is first-hand like any driver
rings names: a rider's K names only drivers heard first-hand in the last 150 s, freshest first; with the switch off the K is today's (30 minutes and the 24-hour tail)
rings names: an open driver's K names only ring members at her place heard first-hand, freshest first: no hearsay, no old-version driver, no other place, no 24-hour tail
rings packed lighthouse: a 2.6.4 rider gets the list as M exactly as before, a 2.6.5 rider as Z: the same 20 rows in 2 whispers instead of 4
rings packed lighthouse: a second opinion follows the asker's version; a driver's check is always answered with an M; switched off, everybody gets M
rings packed rider: a driver whose version she does not know yet gets field 7 (2.6.4 does not read it); a 2.6.5 home answers with Z and the rows are listed
rings packed rider: a home of 2.6.4 gets the question byte for byte as 2.6.4 sends it, answers with M, and the rider still lists her rows
rings packed rider: a rider below 2.6.5, or with the packed list switched off, never adds field 7 and ignores a Z
rings packed trust: the same rows by M and by Z end in the same verdicts: the same rows held, strikes, marked home and questions
rings packed: a realm of 2.6.4 and 2.6.5 clients: both find each other, the 2.6.5 clients send each other the packed list, and no Z ever goes to a 2.6.4 client
rings simple mode: a first-hand row is offered as 'Summon me' and the booking finds her
rings simple mode: with the switches off a told row is counted as today
rings trust gone (rider): one teller about a driver she heard herself starts a check of her own and no removal; two tellers remove at once; her own D wins
rings trust gone: a suspicion older than 150 s is forgotten: a second voice after that is a first voice again; a g row about a driver I do not hold is nothing
rings trust gone: one voice only makes a suspicion: she stays listed everywhere, one checking whisper of my own, and the false report is a strike of its own kind
rings trust gone: the same voice twice is one voice, and the voice of a driver who was ignored meanwhile counts for nothing
rings trust gone: two different drivers say it before the check finished: removed at once; her own D brings her back; a liar who repeats is distrusted after two false reports
rings trust gone: when my own whisper to her bounces she is gone, and the informant was right: no strike; the queue of checks is at most 8, one every few seconds
rings trust hearsay (rider): a told row is never in anything this rider sends but her own plain check, once: no list or round whisper to the name, no name in a question, never an M
rings trust hearsay: three drivers: a row a driver was told is not in an M to another driver, a K, her ring, and removes no first-hand row
rings trust honest home (rider): a home whose rows the second driver does not know, because she hears other drivers, is left but is not distrusted: she loses her rows at once and is never punished
rings trust honest home (rider): rows an honest home marks as told (her own hearsay, from a liar) are not hers to answer for: the second driver does not know them, the rider asks none, no strike
rings trust lying home: a home who lists drivers that are not there is found by the second opinion, distrusted, and the rider goes to another home; her own beacon still shows and books
rings trust strikes: a driver who answers every check of hers with invented names is distrusted after six, each name checked once by the asker's own whisper, nobody else asked
rings trust strikes: an honest informant whose row closed between her word and my check gets one strike and is not distrusted; what the strikes mean for honest drivers is in the note
rings upkeep: a ring member heard by whisper who stays silent is gone after the ring's window (2520 s with 35 members), not at today's 660 s; with the switch off the same rows go at 660 s
rings upkeep: a ring member's row heard on the channel outlives today's 150 s and goes only after the silence window (2520 s with 35 members), never on anybody's say-so
rings upkeep: with the switch off a row without a whisper time goes at 150 s (the rule the ring module's copy is pinned to)
rings where: the questions to told drivers stay few: at most two in any half minute, each driver at most once in five minutes, none once one answered
rings where: with only told rows, 'Where to?' whispers a told open driver, who answers and is offered and booked; one who does not answer never is
rings where: with the home's self-check on too, each told driver is asked at most once
rings: 2.6.4 and newer clients discover each other with Leylines on
rounds l 6: the Home list starts under its heading, and the heading says its words whole (English, Spanish)
run1 e pins: Daylight resizes the map and moves its buttons after the open: the tag follows, inside the map
run1 e pins: FlightMapFrame only gets the price tag too
run1 e pins: FlightMapFrame opened by OnShow alone, made late by Blizzard_FlightMap, gets the tag
run1 e pins: the map opened by OnShow alone (no TAXIMAP_OPENED) gets its price tag, above the map
run1 f: FlightMapFrame shown with no TAXIMAP_OPENED still shows the Bird card, once
run1 f: TaxiFrame shown with no TAXIMAP_OPENED still shows the Bird card, once
scenario 9: an old (1.0) rider rides with a 2.0 crew; the away guard pauses an idle driver
script runs: a shown window's text refresh sets the strings on screen again at once, the hidden ones in their turn
script runs: the costliest single run of every player path is inside its budget (tests/speed/runs.lua)
settings refresh cost: UI.Drivers(1) lists someone exactly when UI.Drivers() does, and never more than one
spam filter: W.SPAM_WORDS, and gold-sellers' services become the driver's name
spec A2 v2: 20 riders open in the same 10 s while a channel is live: no driver is sent more than twice her even share of the opening questions
spec A2 v2: the opening's order is favourites, then drivers who answered her by whisper (the latest first), then the rest; with no channel it asks as today
spec A4 v2: 30 open drivers on one live channel and a rider who hears no channel: within 10 table answers she has been told every one of them
spec A4 v3: a table question's one name is a driver the rider holds by whisper only, when she has one
spec A5 v2 (closing): a closing driver whispers 'closed' to a driver whose own D reached her, also one last heard 400 s ago by whisper; never to a row merely staged on screen
spec A5 v3: a whispered D 400 s ago, her channel 'still here' 30 s ago, then a liar's 'closed': she stays bookable
spec A5 v3: a whispered D, her channel 'still here' 30 s later, then a liar's 'closed': she stays bookable
spec A6: a D and its table swapped on the ask-in-turn path end as in order
spec A6: an X overtaken by another driver's older table: the closed driver is not listed again
spec A6: two tables of one question swapped: the newer word of a told row stands
spec B6 v2 / A5: a table's 'closed' never touches a row the driver whispered herself
spec B6 v2: a closed driver whose channel X was lost stops being bookable at the first table that says so; gone 150 s later when she never answers
spec B6 v2: a liar's 'closed' about an open channel driver costs her one question and under 60 s unbookable, never the row
speed feel R: with no channel for anybody, no figure is worse than the guard
speed: a driver's new price and place still reach Home's card on the next redraw
stow row: a nearly full page keeps its list where it was: the row goes to the end of the page
swarm liars: a share of the drivers answer list questions with lies; with rings and lists the clients take them for fakes and the metrics say how many
swarm places: a light client says through UI.RiderPlaces what its "Where to?" would show
taxi A best: a usual time and a count of summons decide nothing: the lower price, then the player's own steady order
taxi A best: ready now comes first, then the lower price, then the shorter queue
taxi A best: the Sort chip goes Price, Ready now, Best and back; Best orders Home's rows and is kept over a reload
taxi A best: the other orders and the filter are untouched
the same place under another name, a zone and a text that is no place ask nothing
told 2915: a driver left out by their version who comes back into the list is asked like any other
told 2915: a driver told in a beacon for the other channel name whom no whisper gets to never stands in the list, and is left alone after it
told 2915: a driver told in a table I asked for whom no whisper gets to never stands in the list, and is left alone after it
told 2915: a driver whose own word comes meanwhile stands there at once as heard first-hand
told 2915: a name that bounced is not listed again for want of a question, nor because most others can be reached: only a whisper that got there lists it
told 2915: a player who cannot whisper at all, or stops being able to, sees them at once
told 2915: a told driver listed unasked who is hidden and shown again at once is back at once, asked, and holds up nobody
told 2915: a word that fails when it is taken holds up nobody else, and that driver can be listed by the next one
told 2915: after a /reload whoever was out of reach stays out, and whoever can be reached is there within 6 s
told 2915: an empty list says that Wuber is searching, never that nobody is there, until the questions are through
told 2915: nobody stays off the list for want of a question: listed after half a minute below the others, asked when there is room
told 2915: once whispers got to three of them and nobody bounced, the next ones stand there at once, below the checked ones, and are asked all the same
told 2915: whoever a whisper gets to is listed within 5 s at 15, 40 and 60 (as many as Wuber keeps), whatever their Wuber answers, with one question each
told 2915: whoever is heard first-hand is asked as if there were no told ones
told 2918: a question that waits in the outbox counts once, and who speaks up on the channel meanwhile is not asked
told 2921: such a question goes ahead of nobody but drivers of other days: not of a favourite, or anybody I heard
told 2921: the first drivers I am told of are asked ahead of those of other days, so all of them are listed 6 s after the word
ui.bird.next_stop setting: the single Ride home Summon me row obeys Suggestions
ui.bird.next_stop: Ride home with guide step shows zero quest/guide clutter (no drivers = nothing; open driver = one button)
ui.bird.next_stop: Ride home's row names the final stop, never the dock or an unresolved boat, zeppelin or flight
ui.bird.next_stop: a guide's steps to far places, with an open driver there before or later, bring nothing on the screen; Ride home has the row
ui.bird: not with the setting off, in combat, during a ride, with no match; left of the map near the edge
ui.bird: once per open beside the map, still there after 10 s, gone on close; the click opens Confirm
ui.rider.done: Next best driver is the cheapest other open or busy driver to the same place, and a click books them
ui.rider.homemap: docked by the real ride and confirm pages, the map's dot, zone pill and pins sit above its art; undocked too
ui.rider.scroll_hop_card: Home scroll re-syncs WuberScrollHopButton and hides when scrolled out of view
ui.rider.worldmap: 2.3.2 - a price tag stays inside its continent; the ring centres on the coin; your own 'You' pin
ui.rider.worldmap: inside the real Fold: ride and confirm unfold with the map drawn and routes shown; folding undocks cleanly
ui.rider.worldmap: pins for the drivers the rider list shows (busy and paused muted since round 13, hidden none); the rider's own bounty coin
v24 aura: flight map marker of an open driver wears the ring with mouse off and TAXIMAP_CLOSED stops it
v24 flightwire: /wuber why prints Flight map prices only in its three cases and is quiet when nothing is hidden
v24 flightwire: Settings Flight offers row toggles flightOffers, and hides pins on refresh
v24 inflightmap: in the air no pin is chosen by itself; Show on map chooses one
v24 pins: TAXIMAP_CLOSED hides pins and reopening reuses the same frames
v24 pins: clicking the tag opens Wuber on that driver and keeps the flight map open
v24 pins: e3b-07 tags step aside from Wuber's window on open, move, fold, and close
v24 pins: geometry keeps tags clear of every flight button and mouse off holder and markers
v24 pins: none for my own beacon; none when flightOffers is false and Why mentions Settings
v24 pins: north is up: the marker of a northern flight point is drawn above a southern one's
v24 pins: open drivers on the map get a price tag; closed or off-map drivers get none
v24 pins: the tag never takes a click meant for a flight point
v24 pins: tooltip shows driver label, summon to place, price, about wait, and flight time when known
v24 pins: two open drivers to one place show one tag with the cheaper price
v24 words: Skip the bird card shows two short lines, Book pill, and old sentence in tooltip
v24 words: Skip the bird card writes a 75 s summon wait as Summon about 1 min.
v292 pi FlightPins windowRects skips ui.phone when ui.win is nil
v292 pi FlightPins windowRects skips ui.top when ui.phone is nil
v292 top ranks: rider row and Confirm card gold boundary (4999 white/muted vs 5000/99999 gold) and founder precedence
v3 bird: Book and the card itself open that driver's page, say so first, and ask nobody
v3 bird: a card that can't be built says why once; the look a second later adds no error of its own
v3 bird: a flight map that goes without a word takes the card along, and it never jumps first, also when Wuber opens or turns a page then
v3 bird: the flight map closed with the interface hidden: the next flight map has its card
v3 bird: the x puts the card away for that flight map; the next one has its card
v3 bird: who and where on one line while it fits; else a line each, without the dot
v3 bird: with Wuber's window open the card is clear of it and of the flight map, also in the gap between the two
v3 done data: a very low fare is offered as the next one only when there is no other
v3 drivers click: the same for the heart, for the right button's menu and for a place chip
v3 drivers data: a VIG in the list goes by the rules for everybody: who is open, who was heard first-hand, who did not let this player down, the price
v3 drivers data: the list: best first, Open now hides who cannot take a rider, a search keeps who matches
v3 drivers kept: the mouse on the founder's sign says what it is, and a click there is the row's
v3 drivers rows: a very cheap driver is last of those as ready as they are, and lower, readable, and opens like any other
v3 engine: UI.RiderPlaces, a tile's place is a table: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, a tile's place is empty: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, it answers nothing: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, it raises an error: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, its first tile was taken away: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, its tiles are kept by name, not in a row: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, its tiles are no list: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, its tiles are only names: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, its tiles call the place something else: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, the picked place is a table: the told driver is asked the old way and an error says why
v3 engine: UI.RiderPlaces, there is no such call: the told driver is asked the old way and an error says why
v3 engine: W.DriversSorted has the order it had, with VIG drivers and without, and never asks who is one
v3 engine: a place group of the screens' own rows (UI.Drivers) names the driver a booking asks first
v3 engine: a told driver is left alone when every tile has a driver and somebody is open
v3 engine: an empty list of tiles is an answer like any other: only the count of open drivers decides, and nothing is reported
v3 engine: ring discovery goes by what UI.RiderPlaces answers, not by the fields of the page
v3 engine: the old way finds the page moved: that is an error too, never silence
v3 engine: when UI.RiderPlaces says "Where to?" is not up, no told driver is whispered, whatever the page's fields hold
v3 fare seen: a pin of the world map: dearer than it said: the page says so, and no quick press on Request asks
v3 fare seen: a pin of the world map: unchanged: no word of it
v3 fare seen: the Skip the bird card: dearer than it said: the page says so, and no quick press on Request asks
v3 fare seen: the Skip the bird card: unchanged: no word of it
v3 home data: a searched place, a word, and the bell for that place
v3 home data: a very low fare gets the big button only from the rider's own usual driver (two rides or more), and nobody says the place is empty
v3 home data: drivers are listed, the page says how many and where, and no window was built
v3 maps mouse: a driver's card stands clear of the ring round the pin, and only the pin itself takes the mouse
v3 maps mouse: a flight price that rises just before the click opens nothing, drawn or not, with the mouse on it or just arriving
v3 maps mouse: a new theme wakes no pin that is put away
v3 maps mouse: a pin that came to a still mouse opens nothing until it can be read; one the mouse came to does at once
v3 maps mouse: every driver keeps their pin, and the pin of one who has gone is not handed on under the mouse
v3 maps mouse: in a stack of drivers with random changes a click opens what the card says, or nothing
v3 maps mouse: no place card over the pin under the mouse, and it is back beside it
v3 maps mouse: open, busy, paused and very cheap are told apart without colour
v3 maps mouse: the card of a flight price names the driver and the price a click opens
v3 maps mouse: the creator's glow and the soft ring stand still with effects off, with Reduce motion and in a fight
v3 maps mouse: the flight map gives the prices new places only when something changed
v3 maps mouse: the open card of a pin takes a new theme's colours at once
v3 maps tip: a font that comes a moment late still widens the card
v3 maps tip: a pin's card has four lines at the most: who, where to, how much, and what matters most now
v3 maps tip: a pin's card is measured a few times, not at every picture
v3 maps tip: drivers' rows that move nobody give no pin its place again; who moves, comes or changes size gets theirs
v3 maps tip: from one pin to the next the card is there at once; after a pause it fades in
v3 maps tip: the card by the cursor goes with the mouse at every picture, and never stands beside a pin's card
v3 maps tip: the mouse at a pin's edge, or between two that overlap, does not go in and out by itself
v3 maps: the map's data keeps a driver's table from redraw to redraw, whatever the order
v3 names: Cyrillic, Korean and Chinese names on the screens, 6 of 7: every letter is drawn
v3 request words: Where to?: a 50s driver beside one at 1g 1s does not lead the place's card, and the button keeps its price
v3 request words: a place's page: the range beside the drivers does not start at a very low fare
v3 request words: a very low fare that is the only one at its place is shown as usual, and books
v3.world data: a pin for every place that has a driver, and at most 40 coins
v3.world data: a pin keeps its table by place when others come and go
v3.world data: a very low fare neither speaks for its place nor gets a price tag; its true price stays in the tooltip
v3.world data: busy
v3.world data: creator
v3.world data: drivers at an unknown place share a pin by how near they stand, and a walk never changes its id
v3.world data: focus_searched
v3.world data: in German every word is German
v3.world data: many_places
v3.world data: names_hidden
v3.world data: open
v3.world data: paused
v3.world data: queue
v3.world data: queue_unknown
v3.world data: shared_place
v3.world data: unlisted_place
v3.world data: vig
v300 g2 glow: a rise that a fight cut off is finished after it
v300 g2 glow: the stars over a driver move again after a fight (10)
v300 g2 glow: the stars over a driver move again after a fight (6)
v300 middle: the paying rider sees one burst over the driver whose glow has just begun, not two
v300 rare: the card beside the flight map goes when a fight begins
v300 ring: a 'closed' older than a driver's own word costs neither that driver nor the one who says it anything; a newer one counts
v300 ring: a driver whom a table calls closed keeps their place while the question still waits to leave, and has time to answer after that
v300 ring: a table says how long ago a driver closed
v300 ring: whoever was proven wrong about others closes, hides and doubts nobody
vig false: list, map, suggestions, favourites, places, adverts and the big button's booking offer them as before
vig false: somebody else's proof is worth nothing to who sends it, whatever name the message holds
vig honest: a name that can be read in more than one way: never left out, and gold only from the proof of its own key
vig honest: a proof cut short, garbled or in a newer format says nothing against its sender
vig honest: a table or a K from a third person neither gives nor takes a mark
vig honest: an older Wuber's mark or one of an unknown version: no gold, by its price, never asked, never left out
vig honest: somebody of the same name in another world, over the community channel, is not held against ours
vig only a look: a question for a proof goes behind the others, vouches for nobody, and its answer makes no newer row
vig only a look: a question to a told driver goes ahead of one to a proven driver of another day as of any other
vig only a look: a whispered offer after a newer question of mine to everybody is an answer to that one, and lists the driver
vig only a look: among the drivers to be checked a proven mark goes with the others, only a favourite goes first
vig only a look: an answer to a question for a proof lists nobody whose row has gone, an answer to any other question does
vig only a look: four checks that wait in the outbox hold back a driver whose proof is saved too
vig only a look: nobody is asked for a proof while a check of theirs is still to go or to settle
vig only a look: of two told drivers the favourite is asked first, also when the other one's proof is saved
vig only a look: the same scene with marks and saved proofs and without gives the same questions in the same order, and the same lists
vig proof: a driver's proof reaches a rider, who then shows the gold and lists them by the price; every message is under 250 bytes
vig proof: a moment in which my world is not known forgets nothing; another world does, also after such a moment
vig releases: a new VIG driver with an old rider, an old VIG driver with a new rider: each lists and books the other
vig seen: a driver I asked for the proof is not one met on another channel name; one who whispers unasked still is
vig seen: a question that goes anyway asks for the proof as well and says the same otherwise; never twice at once, never of others
vig seen: also when the questions of the minute are used up, and then a few at most
vig seen: nobody is asked for a proof during a ride of mine, nor with the window closed
vig seen: questions for proofs take no room of the others: the minute's list is untouched, and places in the outbox stay free
vig_first: a claim without a proof is listed by its price, not first
weak guess 296: a wrong pick put right: every driver is heard again at once, and what was saved counts
weak guess 296: the answer counts at once: VIG gold, the channel's memory, the Helper's list, the drivers listed
weak guess 296: two wrong picks put right: every driver is heard again at once, and what was saved counts
weak guess 296: with only the Helper's one list to go by the question is asked, also with drivers listed
where to drive now: a driver heard open or busy there, or going open myself, takes it away
wuberhour: beacon field 33 emitted only when active, list ranking never puts paused above open
]==]):gmatch("[^\r\n]+") do on[name] = true end
return on
