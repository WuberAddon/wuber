-- Messages changed on purpose, for the scripts of this folder (tests/lib/twin.lua, X.allow). Empty when this tree sends what
-- main sends. A line makes ONE script accept ONE change; everything else in that script must still be the same bytes:
--
--   { script = "the script's name, as X.same has it", side = "old", road = "addon messages",
--     words = "a Lua pattern", to = "what it becomes", why = "the change, in one sentence" },
--
-- side "old": main's message, rewritten to what this tree sends. side "new" without `to`: a message only this tree sends, taken
-- out before the comparison; side "old" without `to`: one that only main sends. road: a part of "<player>, <road>" (addon messages,
-- whispers, chat lines, clicked macros, invites, summons, trades). To see a record's words: WUBER_TWIN_SHOW=1.
-- behind = "a Lua pattern": the message is only moved, behind the first one with these words that this side sends after it in the same moment.
-- ended = { { "a Lua pattern", "what it becomes" }, ... }: what follows from the change in how the game ended (X.record).
-- A line that finds nothing to change is a failure. So once main has the change and the baseline names that commit, the line goes.
-- Old and new Wuber must still ride together (m_mixed_test.lua): there is no list for that.
-- (3.0.0) the last page asks for no stars, so the message with them is not sent any more; an old player still sends it, and it still counts
local function rated(script)
	return { script = script, side = "old", road = "addon messages", words = "^.*| T~1~%w+~%d$",
		ended = { { "; %d+ ratings$", "; 0 ratings" }, { ", %d stars", "" }, { ", stars %d$", ", stars -" } }, why = "the last page of a ride asks for no stars any more" }
end
-- (3.0.0) a crew member who takes the fare in another town, before the summon: their window no longer calls the rider beside them
-- landed, so a ride that never came is not in their books (the gold is). The ride that comes: tests/v300/captain_elsewhere_test.lua
local early = rated("paid early to a crew member in town, the summon never came, the rider gave up and has the gold back; the next ride is paid for itself")
early.ended[#early.ended + 1] = { "^(Gus Helper's books: driven) 1 (for 10000 copper, tips 0; this session) 2 ", "%1 0 %2 1 " }
-- main's clicker window took the next ride for paid with that gold, and for a ride of its own; here the gold was handed back
early.ended[#early.ended + 1] = { "^(%a+ Helper's books: driven) 1 (for 0 copper, tips 0; this session 1 for 20000, )", "%1 0 %2" }
-- gold a crew member handed back is no earning of the shift either: main still counts it there
early.ended[#early.ended + 1] = { "^(Anita Lift's books: driven 1 for 10000 copper, tips 0; this session 1 for )20000,", "%110000," }
early.ended[#early.ended + 1] = { "^(%a+ Helper's books: driven 0 for 0 copper, tips 0; this session 1 for )20000,", "%110000," }
early.ended[#early.ended + 1] = { "^(Gus Helper's books: driven 0 for )10000( copper, tips 0; this session 1 for )20000,", "%10%210000," }
-- (3.0.0) a captain's SVC says "whoever clicks" (its field 3), for every Warlock of a crew may summon. script, captain, whom main's SVC names
local function crewed(list, script, captain, casts)
	list[#list + 1] = { script = script, side = "old", road = captain .. ", addon messages", words = "(SVC~1~[^~]*~[^~]*~)" .. casts, to = "%1-",
		why = "no main caster: every Warlock of the crew may summon" }
end
local PAID_EARLY = "captain elsewhere: a crew member in town takes the fare early, then the rider is summoned"
-- (3.0.0) with the summon box up the rider's way out is Decline in it, and the driver hears that it was a no ("n": tests/nopay/said_no_test.lua; an
-- older driver reads a cancel). The ride is over on the driver's side in the same moment: their crew is told, nobody is told again that the
-- summon was sent, and the driver's row goes out for that and for the seat that is free later. The rest of the ride is the same bytes.
local BOX = "the rider wants out with the summon box up"
local function atBox(list, side, road, words, why, to)
	list[#list + 1] = { script = BOX, side = side, road = road .. ", addon messages", words = words, to = to, why = why }
end
local allowed = {
	{ script = "rings: eight drivers at three places and two riders find each other; one driver logs off, one crashes", side = "new", road = "addon messages",
		words = "~73%w%wBo Lock", to = "~7300Bo Lock", why = "a table says how long ago a driver closed, not always 0 seconds" },
	{ script = early.script, side = "new", road = "Gus Helper, addon messages", words = "BACK~1~wuber testcharacter~10000~t$",
		why = "gold paid early counts for the next ride, so whoever hands it back tells the crew" },
	{ script = "a raider asks for a summon and takes it back by the buttons of Ride home", side = "old", road = "addon messages",
		words = "CFG~1~0~5000~", to = "CFG~1~0~10000~", why = "1g is the lowest fare: a raid's settings carry the price a new driver starts with" },
	{ script = "Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", side = "old", road = "Bea Jones, addon messages",
		words = "^.*E~1~e1~a~H$", why = "Ride home does not ask when a Mage was heard first; the press on Order asks at once (the script counts it)" },
	{ script = "Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", side = "new", road = "Bea Jones, addon messages",
		words = "^.*E~1~e1~a~H$", why = "the ask of the press, left out on both sides" },
	{ script = "Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", side = "old", road = "Bea Jones, addon messages",
		words = "~5350x1~", to = "~5350x2~", why = "an order starts with one stack, so the script's one press on + makes two" },
	{ script = "Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", side = "old", road = "Bea Jones, addon messages",
		words = "^.*WHISPER | to Ana Smith |.*Q~1~1~.*$", why = "main asks a Mage it heard whether whispers reach her before its card comes up by itself; there is no such card here" },
	{ script = "Wuber Eats: ordered, accepted, handed over; a no; one taken back; the Mage stops", side = "old", road = "Bea Jones, addon messages",
		words = "^.*E~1~e1~a~H$", why = "a Mage was listed before the ask found its quiet moment, so it had no purpose; the order still goes out in the same second" },
	{ script = "Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", side = "new", road = "Ana Smith, addon messages",
		words = "^.*WHISPER | to Bea Jones |.*E~1~e1~1~H~.*$", why = "a buyer who opens Wuber Eats also asks the Mages she knows by whisper, and the Mage answers her that way" },
	{ script = "Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", side = "new", road = "Ana Smith, addon messages",
		words = "^(.*CHANNEL | .*E~1~e1~1~H~.*)~%-$", to = "%1", why = "a Mage says on which type of realm she is (E field 12; \"-\": her game has not told yet), so that nobody of another type orders from her" },
	{ script = "Wuber Eats: ordered, accepted, handed over; a no; one taken back; the Mage stops", side = "new", road = "Ana Smith, addon messages",
		words = "^(.*CHANNEL | .*E~1~e1~%d~H~.*)~%-$", to = "%1", why = "the same news of the Mage as with the buttons" },
	{ script = "free rides: a crew member's, a guild ride on the house", side = "old", road = "Anita Lift, addon messages",
		words = "ASK~1~Dan Miller~(%l+)~Ratchet~10000", to = "ASK~1~Dan Miller~%1~Ratchet~0", why = "a guild ride is free from the moment it is taken, so the crew hears no fare" },
	{ script = "free rides: a crew member's, a guild ride on the house", side = "old", road = "Anita Lift, addon messages",
		words = "^.*ST~1~Dan Miller~invited~~0~~Gn~.*$", why = "the crew hears that the ride is a gift when it is taken, not only with the invite" },
	{ script = "free rides: a crew member's, a guild ride on the house", side = "new", road = "Anita Lift, addon messages",
		words = "^.*ST~1~Dan Miller~queued~~0~~Gh?~.*$", why = "the same news, as the ride is taken" },
	{ script = "free rides: a crew member's, a guild ride on the house", side = "new", road = "Anita Lift, addon messages",
		words = "(ST~1~Dan Miller~.*~~G)h", to = "%1", why = "the crew hears that the gift is a guild ride (h), so that the window the rider asked tells them so" },
	{ script = "free rides: a crew member's, a guild ride on the house", side = "old", road = "Dan Miller, whispers",
		words = "WTB summon to Ratchet for 1g$", to = "WTB summon to Ratchet for 0g", why = "a guild member's own whisper names no fare for a ride that is on the house" },
	{ script = "free rides: a crew member's, a guild ride on the house", side = "old", road = "Dan Miller, clicked macros",
		words = "WTB summon to Ratchet for 1g$", to = "WTB summon to Ratchet for 0g", why = "the button's click that sends that whisper" },
	{ script = "free rides: a crew member's, a guild ride on the house", side = "old", road = "Anita Lift, whispers",
		words = "(Dan.Miller[ |%(%)%a]- )Anita Lift: summoning you to Ratchet now %- please accept the summon! The ride is free; please open a trade with me when you land%.",
		to = "%1On the house (guild): nothing to pay, no trade. Summon coming from Anita Lift - accept it when it pops", why = "the greeting to a guild member whose ride is on the house asks for no trade" },
	{ script = "free rides: a crew member's, a guild ride on the house", side = "old", road = "Anita Lift, clicked macros",
		words = "(Dan.Miller[ |%(%)%a]- )Anita Lift: summoning you to Ratchet now %- please accept the summon! The ride is free; please open a trade with me when you land%.",
		to = "%1On the house (guild): nothing to pay, no trade. Summon coming from Anita Lift - accept it when it pops", why = "the click that sends that greeting" },
	{ script = "a ride made a gift on the way, and one made a gift after landing", side = "new", road = "Anita Lift, addon messages",
		words = "^.*to Dan Miller | .*S~1~%w+~gift$", behind = "CHANNEL | .*D~1~Ratchet~", why = "a rider hears of the gift at the click, just ahead of the driver's row" },
	rated("one driver asked by the Request click, invited, summoned, paid, rated"),
	rated("the same ride with today's version"),
	rated("a place asked by the Request click: a no, 20 s of silence, the third driver drives"),
	rated("three riders ask at once and are served one after another; the second leaves the queue and asks again"),
	rated("two riders in the group at once, the next one taken while one is on the way, then the last ride: busy"),
	rated("a crew ride with clickers: a summon that never came (FAIL), cast again, a second rider by the second Warlock"),
	rated("a crew in WUBER HOUR: the settings carry field 17, the rider pays 67s, a crew window reloads during the ride"),
	rated("a ride made a gift on the way, and one made a gift after landing"),
	rated("a landed rider gives the fare to a stranger: the ride is not paid; then the driver gets it"),
	rated("a fare in two parts, then too much, then BALLER"),
	early,
	rated("a bounty pinned until a driver serves the place, booked, and one taken back"),
	rated("Where to?: a driver known only from another driver's list is asked, then booked by Summon me"),
	rated("Where to?: the same, and the driver's first answer is lost: the page asks again"),
	rated("a crew whose Warlock has no Wuber: the leader's button asks, the cast and its end are told to the crew"),
	rated("the rider reloads just after asking, in the group and with the portal up"),
	rated("the driver reloads with a rider in the group and one in the queue, and again before the fare"),
	rated("a ride by the buttons only: Open, Pause, Resume, Accept invite, Accept summon, BALLER MODE, the stars, Close"),
	rated("Summon me on Ride home: a no, then the second driver drives"),
	rated("a place with a price limit: a driver above it is not asked, a yes above it is not taken"),
	rated("the rider asks in a fight, is invited in it, and in a second fight takes the summon"),
	rated("the driver's big button in a fight: three clicks do nothing, after it the ride goes on"),
	rated("a paid ride and a cancelled one in German"),
	rated("a paid ride and a cancelled one in Russian"),
	rated("the driver's window open on Drive, with room to unfold: Open and the ride by the docked button, then a ride from another tab"),
}
atBox(allowed, "new", "Wuber TestCharacter", "^(.* C~1~%w+)~n$", "a cancel at the summon box is a no to the summon, and says so", "%1")
atBox(allowed, "old", "Anita Lift", "^.*END~1~Wuber TestCharacter~1~~r$", "the summon's end is said again two seconds later only while its rider is on the list")
for _, side in ipairs({ "old", "new" }) do
	atBox(allowed, side, "Anita Lift", "^.*DROP~1~Wuber TestCharacter$", "the no takes the rider off the crew's lists at once, main's a second later")
	atBox(allowed, side, "Anita Lift", "^.*CHANNEL .*~open~3~[67]~.*~%d%d%d+~1$", "the driver's rows after it, a second sooner as well: one place free, then the next")
end
atBox(allowed, "old", "Anita Lift", "^.*ST~1~Wuber TestCharacter~waiting~anita lift~0~~%a-x%a*~.*$", "called off with the box up: here the no takes the rider off the lists instead (DROP)")
crewed(allowed, "a crew in WUBER HOUR: the settings carry field 17, the rider pays 67s, a crew window reloads during the ride", "Anita Lift", "Anita Lift")
crewed(allowed, "a crew whose Warlock has no Wuber: the leader's button asks, the cast and its end are told to the crew", "Mia Stone", "Pat Lock~Pat Lock")
crewed(allowed, early.script, "Anita Lift", "Anita Lift")
crewed(allowed, "captain elsewhere: a captain without the spell who stands with the crew, the Warlock with Wuber", "Bob Stone", "Anita Lift~Anita Lift")
crewed(allowed, "captain elsewhere: two crews in two towns, the captain at one of them", "Bob Stone", "Anita Lift~Anita Lift,Bea Jones")
crewed(allowed, PAID_EARLY, "Anita Lift", "Anita Lift")
-- (3.0.0) in a crew with another Warlock's window the settings end with whose they are and when Open or Close and the price were last
-- clicked (CFG fields 18 to 20: tests/crew/one_sign_300_test.lua). An older window reads fields 1 to 17, and those are the same bytes
for _, script in ipairs({
	"a crew ride with clickers: a summon that never came (FAIL), cast again, a second rider by the second Warlock",
	"a crew in WUBER HOUR: the settings carry field 17, the rider pays 67s, a crew window reloads during the ride",
	"raid summons: asked in chat and by the click, moved to the top, two Warlocks cast, cancelled, paused, ended",
	"captain elsewhere: a captain without the spell who stands with the crew, the Warlock with Wuber",
	"captain elsewhere: two crews in two towns, the captain at one of them",
}) do
	allowed[#allowed + 1] = { script = script, side = "new", road = "addon messages", words = "(CFG~1~.-)~*1?~%d+~%d+$", to = "%1",
		why = "the newest click on Open or Close counts in every Warlock's window of a crew" }
end
-- (3.0.0) who helped at a portal is told to the crew's other windows; with none of them in the group nobody is there to read it, so it is
-- not sent (tests/v300/crew_clicks_test.lua). Main sends it all the same.
for _, script in ipairs({
	"one driver asked by the Request click, invited, summoned, paid, rated",
	"the same ride with today's version",
	"a place asked by the Request click: a no, 20 s of silence, the third driver drives",
	"the rider wants out with the summon box up",
	"an invite said no to and asked again too soon, a rider who walks out, a summon box that ran out and asked again, a driver who closes",
	"three riders ask at once and are served one after another; the second leaves the queue and asks again",
	"two riders in the group at once, the next one taken while one is on the way, then the last ride: busy",
	"free rides: a crew member's, a guild ride on the house",
	"a ride made a gift on the way, and one made a gift after landing",
	"30s of a 1g fare in the trade: the driver's button does not take it; with 1g in it does",
	"a landed rider gives the fare to a stranger: the ride is not paid; then the driver gets it",
	"a fare in two parts, then too much, then BALLER",
	"a rider who shuts the trade window without paying: the driver's Wuber opens it again by itself, then the fare",
	"a bounty pinned until a driver serves the place, booked, and one taken back",
	"Where to?: a driver known only from another driver's list is asked, then booked by Summon me",
	"Where to?: the same, and the driver's first answer is lost: the page asks again",
	"a driver's own hand: a rider dropped from the queue, one marked as paid, the queue place and the yes said again",
	"the rider reloads just after asking, in the group and with the portal up",
	"the driver reloads with a rider in the group and one in the queue, and again before the fare",
	"a ride by the buttons only: Open, Pause, Resume, Accept invite, Accept summon, BALLER MODE, the stars, Close",
	"Summon me on Ride home: a no, then the second driver drives",
	"a place with a price limit: a driver above it is not asked, a yes above it is not taken",
	"the rider asks in a fight, is invited in it, and in a second fight takes the summon",
	"the driver's big button in a fight: three clicks do nothing, after it the ride goes on",
	"a paid ride and a cancelled one in German",
	"a paid ride and a cancelled one in Russian",
	"both windows shut from the request to the fare",
	"the driver's window open on Drive, with room to unfold: Open and the ride by the docked button, then a ride from another tab",
	"a driver who only uses the button's key",
	"captain elsewhere: a captain without the spell who stands with the crew, the Warlock without Wuber",
}) do
	allowed[#allowed + 1] = { script = script, side = "old", road = "addon messages", words = "^.*HELP~1~.*$", why = "no other window of the crew is there to hear who helped" }
end
allowed[#allowed + 1] = { script = "raid summons: asked in chat and by the click, moved to the top, two Warlocks cast, cancelled, paused, ended", side = "new",
	road = "Dru Moss, addon messages", words = "^.*SVC~1~[^~]*~[^~]*~%-$", why = "after the raid's list of who summons the crew hears that everybody may again" }
-- (3.0.0) who has just joined a crew is answered by its other windows too, so the two Warlocks know each other at once and not at the
-- next hello up to 20 s later (tests/v300/crew_link_test.lua). That one moves with it: their hellos are left out on both sides here
for _, who in ipairs({ "Cal Brown", "Bea Jones" }) do
	for _, side in ipairs({ "old", "new" }) do
		allowed[#allowed + 1] = { script = "raid summons: asked in chat and by the click, moved to the top, two Warlocks cast, cancelled, paused, ended", side = side,
			road = who .. ", addon messages", words = "^.*| HI~1~.*$", why = "whoever just joined the crew hears of the others at once" }
	end
end
-- (3.0.0) The greeting to a rider who owes nothing asks for no trade: a crew member, and one
-- whose ride is made a gift in the group. The whisper, and the click that sends it
for _, road in ipairs({ "Anita Lift, whispers", "Anita Lift, clicked macros" }) do
	for script, words in pairs({
		["free rides: a crew member's, a guild ride on the house"] = "(please accept the summon! The ride is )free; please open a trade with me when you land%.",
		["a ride made a gift on the way, and one made a gift after landing"] = "(Wuber.TestCharacter.-please accept the summon! The ride is )1g; please open a trade with me when you land%.",
	}) do
		allowed[#allowed + 1] = { script = script, side = "old", road = road, words = words, to = "%1free.", why = "who owes nothing is asked for no trade" }
	end
end
-- (3.0.0) The time beside a place in the queue counts the riders in the group too. The place itself stays the one in the queue, and as
-- many are sent. In these scripts one rider is inside each time: a minute more. The second is not in every script (tests/v300/place_and_trade_test.lua)
for script, both in pairs({
	["three riders ask at once and are served one after another; the second leaves the queue and asks again"] = true,
	["a driver's own hand: a rider dropped from the queue, one marked as paid, the queue place and the yes said again"] = true,
	["the driver reloads with a rider in the group and one in the queue, and again before the fare"] = false,
}) do
	for i = 1, both and 2 or 1 do
		allowed[#allowed + 1] = { script = script, side = "old", road = "Anita Lift, addon messages", words = ("(P~1~%%w+~%d~)%d$"):format(i, 60 * (i - 1)),
			to = "%1" .. 60 * i, why = "the summon of the rider in the group comes before theirs too" }
	end
end
-- (3.0.0) A name of the network is kept over a /reload, so whoever reloads in the middle of a ride is in it at once and asks there 0.3 s
-- sooner: the same words, as often. Left out on both sides here (the times: tests/net/channel_stuck_300_test.lua)
for _, side in ipairs({ "old", "new" }) do
	allowed[#allowed + 1] = { script = "the rider reloads just after asking, in the group and with the portal up", side = side, road = "Wuber TestCharacter, addon messages",
		words = "^.*CHANNEL | .*channel WuberRideH | .*Q~1~~~.*$", why = "still in the name after the /reload, so the question goes a moment sooner" }
end
-- (3.0.0) A summon taken in the game's own box is told to the driver, as one taken with Wuber's button always was (tests/v3_google/ride_test.lua).
-- In these scripts the riders click in the game's box
for _, script in ipairs({
	"a crew ride with clickers: a summon that never came (FAIL), cast again, a second rider by the second Warlock",
	"a crew in WUBER HOUR: the settings carry field 17, the rider pays 67s, a crew window reloads during the ride",
	"30s of a 1g fare in the trade: the driver's button does not take it; with 1g in it does",
	"a landed rider gives the fare to a stranger: the ride is not paid; then the driver gets it",
	"the driver reloads with a rider in the group and one in the queue, and again before the fare",
	"Summon me on Ride home: a no, then the second driver drives",
	"a place with a price limit: a driver above it is not asked, a yes above it is not taken",
	"both windows shut from the request to the fare",
	"the driver's window open on Drive, with room to unfold: Open and the ride by the docked button, then a ride from another tab",
	"a driver who only uses the button's key",
	"a fare in two parts, then too much, then BALLER",
	"paid early to a crew member in town, the summon never came, the rider gave up and has the gold back; the next ride is paid for itself",
	"a rider who shuts the trade window without paying: the driver's Wuber opens it again by itself, then the fare",
	"Where to?: a driver known only from another driver's list is asked, then booked by Summon me",
	"Where to?: the same, and the driver's first answer is lost: the page asks again",
	"the driver's big button in a fight: three clicks do nothing, after it the ride goes on",
	"a place asked by the Request click: a no, 20 s of silence, the third driver drives",
	"three riders ask at once and are served one after another; the second leaves the queue and asks again",
	"two riders in the group at once, the next one taken while one is on the way, then the last ride: busy",
	"free rides: a crew member's, a guild ride on the house",
	"a ride made a gift on the way, and one made a gift after landing",
	"a bounty pinned until a driver serves the place, booked, and one taken back",
	"a driver's own hand: a rider dropped from the queue, one marked as paid, the queue place and the yes said again",
	"a crew whose Warlock has no Wuber: the leader's button asks, the cast and its end are told to the crew",
	"a reload in a summon that still runs",
	"captain elsewhere: a captain without the spell who stands with the crew, the Warlock with Wuber",
	"captain elsewhere: a captain without the spell who stands with the crew, the Warlock without Wuber",
	"captain elsewhere: two crews in two towns, the captain at one of them",
	PAID_EARLY,
}) do
	allowed[#allowed + 1] = { script = script, side = "new", road = "addon messages", words = "^.*| Y~1~%w+$", why = "the driver hears that the summon was accepted" }
end
-- the outbox has just sent that word, so in one script the second ride's "landed" leaves 0.3 s sooner: left out on both sides (that it
-- arrives is in the script's own list: S:arrived 2)
for _, side in ipairs({ "old", "new" }) do
	allowed[#allowed + 1] = { script = "the driver's window open on Drive, with room to unfold: Open and the ride by the docked button, then a ride from another tab",
		side = side, road = "Wuber TestCharacter, addon messages", words = "^.*| L~1~bKTQqk$", why = "the same word a moment sooner" }
end
-- (3.0.3) A driver who takes nobody for now, or does again, says so by whisper too: once to the riders who asked them by whisper, and behind
-- the "closed" a request gets (tests/net/paused_303_test.lua). It is the D that the channel hears anyway; nothing else in these scripts changes.
local GOES_ON = "a driver opens, changes the price, moves, pauses, goes on, closes, opens again, logs out"
for _, l in ipairs({
	{ "one driver says no: closed, blocked, paused", "Anita Lift", "Wuber TestCharacter", "~paused~.*" },
	{ GOES_ON, "Anita Lift", "Wuber TestCharacter", "~paused~.*" },
	{ GOES_ON, "Anita Lift", "Wuber TestCharacter", "Ratchet~[^|]*~open~.*~14519%d+~1" }, -- (the end of the pause: not the D's before it)
	{ "rings: eight drivers at three places and two riders find each other; one driver logs off, one crashes", "Cy Lock", "Dan Miller", "~paused~.*" },
	{ "rings: eight drivers at three places and two riders find each other; one driver logs off, one crashes", "Cy Lock", "Wuber TestCharacter", "~paused~.*" },
}) do
	allowed[#allowed + 1] = { script = l[1], side = "new", road = l[2] .. ", addon messages", words = "^.*WHISPER | to " .. l[3] .. " |.*| D~1~[^|]*" .. l[4] .. "$",
		why = "a rider who asked by whisper hears of the driver's pause, and of its end, by whisper" }
end
allowed[#allowed + 1] = { script = GOES_ON, side = "new", road = "Anita Lift, addon messages", words = "^(.*WHISPER | .*| D~1~Crossroads~[^|]*~)1451924(~1)$",
	to = "%11451923%2", why = "the word of the pause's end took an order number, so the next D of that second has the one after it" }
return allowed
