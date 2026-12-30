-- tests/v3_slots_request/states.lua: every state of the pages that ask for a summon (UI/Rider/Confirm.lua), as made-up data. The gallery
-- draws them (tests/gallery/screens/slots_request*.lua), states_test.lua presses their button, data_test.lua reads their data half.
--
-- A page is a list of states: { id, title, data, after, button, asks | why, shows, views, words }
--   data     what World.setUp makes of the game and of Wuber's lists (below). A function `after` changes it when the page is up
--   shows    words a player must see (English keys, "%s" for anything), as the gallery reads them
--   button   the words of the main button. asks { to, place, price, says }: one click asks this driver, at this price (says: setup.lua, X.one)
--   why      the code of the reason the button asks nobody: one of BLOCK_TEXT's in UI/Secure.lua, or one of this page's own
--            ("nobody", "watch", "pinned", ...). dead = true: today it is grey and says so by its words, a click says nothing more
--   waits    today the page breaks this state: what turns it green (tests/lib/known_red.lua)
--   later    today's drawing has no room for it: the gallery draws it from the new page on (slots-request, commit 4); the tests read it now
--   unseen   the window shows the ride's page in its place: this state exists in the data half only
local MIN = 60
local KEY, NAME = "mia runner", "Mia Runner"
local World = { KEY = KEY, NAME = NAME }

-- one made-up driver. The fields are the ones a heard driver has (W.drivers)
local function row(g, name, dest, price, more)
	local d = { name = name, key = name:lower(), dest = dest, price = price, state = "open", team = 3, crew = 3, queue = 0,
		service = name:match("^%S+") .. "'s Rides", heard = g.env.GetTime() }
	for k, v in pairs(more or {}) do d[k] = v end
	g.W.drivers[d.key] = d
	return d
end

-- (again when the page is open: Wuber asks a rider's usual driver whether they are there, and nobody answers here)
function World.drivers(g)
	local W, d = g.W, g.data or {}
	for k in pairs(W.drivers) do W.drivers[k] = nil end
	if d.driver then row(g, NAME, d.place or "Ratchet", d.price or 15000, d.driver) end
	for _, r in ipairs(d.drivers or {}) do row(g, r[1], r[2], r[3], r[4]) end
	if d.me then
		local key = W.myKey or W.Key(g.env.UnitName("player"))
		W.drivers[key] = { name = g.env.UnitName("player"), key = key, dest = "Ratchet", price = 15000, state = "open", team = 3, crew = 3, queue = 0, heard = g.env.GetTime() }
	end
	W.Fire("DRIVERS")
end

-- g.data: driver (fields of Mia, the page's driver; {} for a plain one), place, price, drivers (others: { name, place, copper, fields }),
-- me (the player drives too); simple, simpleList; find (typed into the search), pick (a tile), copper (the wish's price);
-- fight, group, inside, ride, offline, note; fly, how, measured, coins, gold, unread; rides, fav, note, guild, danger; bounty, raid;
-- purse (what the rider has, copper; nil: more than any fare)
function World.setUp(g)
	local W, d, env = g.W, g.data or {}, g.env
	local today = env.GetServerTime()
	local yes = function() return true end
	W.SetAdvanced(d.simple ~= true)
	W.db.suggestions, W.db.groupFinder, W.db.heardSellers = false, false, false
	W.db.eatsCard, W.db.eatsOff = false, true
	W.db.dangerMarks = type(d.driver) == "table" and d.driver.danger ~= nil -- (3.0.2: "Danger warnings" are off until switched on)
	W.db.flightMapCard, W.db.stowOff, W.db.openMapHint = false, true, true
	W.db.rides, W.db.seenDrivers = {}, {}
	W.ForYou = function() return {} end
	W.TIMEGOLD_ON, W.db.timeValue = d.gold == true, d.worth or 100000
	W.TravelSaved = function() if d.fly then return d.fly, d.how or "same continent", d.measured == true end end
	W.FlightTime = function() return d.fly or nil, d.measured and "own" or "est" end
	W.FlightCost = function() if d.coins then return d.coins, true, 1 end end
	W.FlightRoute = function() return nil end
	W.OwnWay = function() return d.gold and { state = d.unread and "unchecked" or "known" } or nil end
	if d.fight then W.InCombat = yes end
	if d.group then W.InGroup = yes end
	if d.inside then W.InInstance = yes end
	if d.offline then W.net.cantSend = true end
	if d.note then W.ChannelNote = function() return W.L["Wuber isn't on its channel. It keeps trying; whispers still work."] end end
	if d.guild then W.GuildRideWith = d.guild == true and yes or function(v) return type(v) == "table" and v.name == d.guild end end -- (a name: only them)
	env.GetMoney = function() return d.purse or 100000000 end
	if d.vig then W.IsVig = function(k) return k == KEY end end
	if d.founder then W.IsCreator = function(k) return k == KEY end end
	for i = 1, d.rides or 0 do
		W.db.rides[i] = { driver = NAME, driverKey = KEY, dest = d.place or "Ratchet", price = 15000, at = today - i * 86400 }
	end
	World.drivers(g)
	if d.fav and not W.IsFav(KEY) then W.ToggleFav(KEY) end
	if d.bounty then W.Bounty.Mine = function() return { place = d.bounty, copper = d.copper or 10000, at = env.time() - 240, sends = 1, left = 1560 } end end
	if d.raid then W.Drive.RaidHere = function() return d.raid end end
	if d.ride then W.ride = { id = "made-up", driver = "Bob Stone", driverKey = "bob stone", dest = "Undercity", price = 15000, state = "accepted", at = env.GetTime() } end
end

-- the page as the player reaches it, with the made-up drivers heard a moment ago
function World.open(g, page)
	local UI, d = g.UI, g.data or {}
	UI.SelectTab("Ride")
	if page == "driver" then UI.Show("confirm", d.me and (g.W.myKey or g.W.Key(g.env.UnitName("player"))) or KEY)
	elseif page == "place" then UI.Show("place", d.place or "Ratchet")
	else
		UI.HomeView(d.simpleList and "list" or nil)
		if d.pick then UI.state.wherePlace = d.pick end
		UI.Show("home")
	end
	World.drivers(g)
	if d.find then UI.SetSearch(d.find) end
	UI.Refresh(true)
	g.wait(3)
	World.drivers(g)
	UI.Refresh(true)
	g.wait(1)
end

local ASK, UPTO, TRADE = "Summon me · %s", "Summon me · up to %s", "Pay %s when you land"
local SUMMON = "Summon to %s"
local MIA = { to = NAME, place = "Ratchet", price = 15000 }
local FREE = { to = NAME, place = "Ratchet", price = 15000, says = "for 0g" }
local function gone(g) g.W.drivers[KEY] = nil g.W.Fire("DRIVERS") g.UI.Refresh(true) g.wait(1) end
local function blocked(g) g.W.Mod("UI.Rider.Confirm").Acts.block(KEY) g.wait(1) end

World.driver = {
	{ id = "open", title = "an open driver", data = { driver = {} }, button = ASK, asks = MIA, shows = { SUMMON, TRADE, "Mia's Rides" } },
	{ id = "simple", title = "the plain page", views = { "folded" }, data = { driver = {}, simple = true }, button = ASK, asks = MIA, shows = { SUMMON, "Pay %s when you land" } },
	{ id = "busy", title = "a busy driver, three wait", data = { driver = { state = "busy", queue = 3 } }, button = "Summon me · %s (busy)", asks = MIA, shows = { SUMMON, TRADE } },
	{ id = "bring", title = "a driver without a crew", data = { driver = { team = 1, crew = 1 } }, button = ASK, asks = MIA, shows = { { "Bring %d clickers", part = true } } },
	{ id = "bringone", title = "one friend short", data = { driver = { team = 2, crew = 2 } }, button = ASK, asks = MIA, shows = { { "Bring %d clicker", part = true } } },
	{ id = "oncall", title = "crew on call: nothing to bring", data = { driver = { team = 2, crew = 2, onCall = true } }, button = ASK, asks = MIA, shows = { TRADE } },
	{ id = "usual", title = "a driver who sends their usual time, and a note", data = { driver = { avgSummon = 45, note = "Portal by the bank, two clickers here" } }, button = ASK, asks = MIA,
		shows = { SUMMON, "Portal by the bank, two clickers here" } },
	{ id = "rank", title = "a top rank", data = { driver = { rank = 1240 } }, button = ASK, asks = MIA, shows = { SUMMON } },
	{ id = "founder", title = "the founder", data = { driver = {}, founder = true }, button = ASK, asks = MIA, shows = { { "Founder", part = true } } },
	{ id = "vig", title = "the gold card", data = { driver = { rank = 420 }, vig = true }, button = ASK, asks = MIA, shows = { SUMMON } },
	{ id = "again", title = "the third ride with a favourite", data = { driver = {}, rides = 2, fav = true }, button = ASK, asks = MIA, shows = { { "%s ride with %s", part = true } } },
	{ id = "fly", title = "a summon against flying", data = { driver = {}, fly = 9 * MIN, measured = true, coins = 2300 }, button = ASK, asks = MIA, shows = { "Fly", "Summon", TRADE } },
	{ id = "gold", title = "time is gold, and a dear summon", data = { driver = {}, price = 90000, fly = 9 * MIN, coins = 2300, gold = true }, button = ASK,
		asks = { to = NAME, place = "Ratchet", price = 90000 }, shows = { TRADE } },
	{ id = "hour", title = "WUBER HOUR", data = { driver = { wuberHour = true }, price = 6700 }, button = ASK, asks = { to = NAME, place = "Ratchet", price = 6700 }, shows = { "WUBER HOUR" } },
	{ id = "seen", title = "enemies seen near the summon spot", data = { driver = { danger = 1 } }, button = ASK, asks = MIA, shows = { "Danger at the landing spot", "Enemy players were seen near the summon spot." } },
	{ id = "danger", title = "a fight at the summon spot two minutes ago", data = { driver = { danger = 2, dangerSecs = 130 } }, button = ASK, asks = MIA, shows = { "Danger at the landing spot" } },
	{ id = "house", title = "on the house for the guild", data = { driver = { guildHouse = true }, guild = true }, button = ASK, asks = FREE, shows = { "On the house (guild): nothing to pay, no trade." } },
	{ id = "inside", title = "the rider is in a dungeon", data = { driver = {}, inside = true }, button = ASK, asks = MIA, shows = { "Pay %s when you land" } },
	{ id = "full", title = "the driver's group is full", data = { driver = { seats = 0 } }, button = ASK, asks = MIA, shows = { { " · group full", part = true } } },
	{ id = "fight", title = "the rider is in a fight", data = { driver = {}, fight = true }, button = "Summon me · %s (in combat: no whisper)", asks = MIA, shows = { TRADE } },
	{ id = "fares", title = "wide: the fare against others, a first ride", views = { "unfolded" },
		data = { driver = {}, price = 25000, drivers = { { "Nia Walker", "Ratchet", 12500 }, { "Dan Seller", "Ratchet", 15000 }, { "Tal Venn", "Ratchet", 17500 } } }, button = ASK,
		asks = { to = NAME, place = "Ratchet", price = 25000 }, shows = { "About this driver", { "Your first ride with %s", part = true }, { "%s over the usual %s to %s", part = true } } },
	{ id = "long", title = "long names, a price to the copper", data = { driver = { service = "Mia and Friends Overland Summoning Company", note = "Two clickers, a mage for water and a warm welcome at the bank" }, place = "Feathermoon Stronghold", price = 123456 },
		button = ASK, asks = { to = NAME, place = "Feathermoon Stronghold", price = 123456 }, shows = { SUMMON } },
	{ id = "all", title = "everything at once", data = { driver = { rank = 420, note = "Portal by the bank", danger = 2, dangerSecs = 130, wuberHour = true, avgSummon = 45 }, rides = 9, fav = true, group = true, fly = 9 * MIN, coins = 2300, gold = true },
		button = "Leave group", why = "group", shows = { SUMMON, "Leave group" } },
	{ id = "group", title = "the rider is in a group", data = { driver = {}, group = true }, button = "Leave group", why = "group",
		shows = { "You're in a group. Leave it so the driver can invite you.", "Leave group" } },
	{ id = "poor", title = "too little gold for the fare", data = { driver = {}, purse = 500 }, button = "You need %s", why = "purse", dead = true, shows = { SUMMON, TRADE } },
	{ id = "poorlong", title = "too little gold for a fare to the copper", views = { "folded" }, data = { driver = {}, price = 123456, purse = 500, simple = true }, button = "You need %s", why = "purse", dead = true, shows = { SUMMON } },
	{ id = "here", title = "the rider is there already", data = { driver = {}, place = "Orgrimmar" }, button = "You're already in %s.", why = "here", dead = true,
		shows = { "This driver summons to %s, where you are now. Go back and pick a driver going somewhere else." } },
	{ id = "paused", title = "a paused driver", data = { driver = { state = "paused" } }, button = "That driver has paused for now", why = "paused", dead = true, shows = { SUMMON } },
	{ id = "self", title = "the player's own card", data = { me = true }, button = "That's you!", why = "self", dead = true, shows = { SUMMON } },
	{ id = "active", title = "another ride is under way", data = { driver = {}, ride = true }, unseen = true, button = "You already have a ride under way", why = "active", dead = true, shows = {} },
	{ id = "gone", title = "the driver left while the page was up", data = { driver = {} }, after = gone, button = "That driver has gone offline", why = "gone", dead = true, shows = { SUMMON } },
	{ id = "blocked", title = "blocked by the player on this page: the same button takes it back", data = { driver = {}, rides = 5 }, after = blocked, button = "See all drivers", why = "blocked", shows = { SUMMON, "%s is blocked", "Undo" } },
	{ id = "never", title = "a driver who was never heard", data = {}, button = "See all drivers", why = "gone", shows = { "This driver went offline" } },
}

local TWO = { { "Mia Runner", "Ratchet", 15000 }, { "Nia Walker", "Ratchet", 25000 } }
World.place = {
	{ id = "one", title = "one open driver", data = { drivers = { TWO[1] } }, button = "Summon me · %s", asks = MIA, shows = { SUMMON } },
	{ id = "range", title = "two open drivers", data = { drivers = TWO }, button = UPTO, asks = MIA, counts = "%d open drivers", shows = { SUMMON, "1g 50s - 2g 50s", "Pay by trade after you arrive" } },
	{ id = "fight", title = "two drivers, in a fight", data = { drivers = TWO, fight = true }, button = UPTO, asks = MIA, shows = { SUMMON } },
	{ id = "house", title = "everybody who goes there is in the guild: on the house, and the button names the driver it asks first", data = { drivers = TWO, guild = true }, button = ASK, asks = FREE,
		shows = { SUMMON, "On the house", "On the house (guild): nothing to pay, no trade." } },
	{ id = "housefirst", title = "one is in the guild, another charges: free, or up to the other's fare", data = { drivers = { TWO[1], { "Nia Walker", "Ratchet", 93456 } }, guild = NAME }, button = ASK, asks = FREE,
		shows = { SUMMON, "Free, or up to %s" } },
	{ id = "gold", title = "time is gold", data = { drivers = { { "Mia Runner", "Ratchet", 90000 } }, gold = true, fly = 9 * MIN, measured = true, coins = 2300 }, button = ASK,
		asks = { to = NAME, place = "Ratchet", price = 90000 }, shows = { { "Summon is %s faster", part = true } } },
	{ id = "unread", title = "the flight map was never opened", data = { drivers = { TWO[1] }, gold = true, unread = true }, button = ASK, asks = MIA,
		shows = { "Open a flight map here once and Wuber can compare flying with a summon." } },
	{ id = "long", title = "a long name, a price to the copper", data = { drivers = { { "Mia Runner", "Light's Hope Chapel", 123456 } }, place = "Light's Hope Chapel" }, button = ASK,
		asks = { to = NAME, place = "Light's Hope Chapel", price = 123456 }, shows = { SUMMON } },
	{ id = "dear", title = "the only driver asks 19g: the page says it, and asks like any other", data = { drivers = { { "Mia Runner", "Ratchet", 190000 } } }, button = ASK, asks = { to = NAME, place = "Ratchet", price = 190000 }, shows = { SUMMON, "Pay by trade after you arrive" } },
	{ id = "none", title = "nobody at all", data = { drivers = {} }, after = function(g) g.wait(30) end, button = "Tell me when a driver opens", why = "nobody", shows = { SUMMON, "Nobody summons there right now", "Drivers show up here the moment they go online." } },
	{ id = "taken", title = "the one who goes there is busy", data = { drivers = { { "Mia Runner", "Ratchet", 15000, { state = "busy" } } } }, button = "Tell me when a driver opens", why = "nobody", shows = { SUMMON, "No driver is open to %s right now." } },
	{ id = "listening", title = "nobody yet, and Wuber is off its channel", data = { drivers = {}, note = true }, button = "Tell me when a driver opens", why = "nobody", shows = { SUMMON, "Searching...", "Wuber isn't on its channel. It keeps trying; whispers still work." } },
	{ id = "poor", title = "too little gold for both", data = { drivers = TWO, purse = 500 }, button = "You need %s", why = "purse", dead = true, shows = { SUMMON, "Pay by trade after you arrive" } },
	{ id = "poorone", title = "enough gold for one of the two", data = { drivers = TWO, purse = 20000 }, button = ASK, asks = MIA, shows = { SUMMON, "Pay by trade after you arrive" } },
	{ id = "here", title = "the rider is there already", data = { drivers = { { "Mia Runner", "Orgrimmar", 15000 } }, place = "Orgrimmar" }, button = "You're already in %s.", why = "here", dead = true, shows = { SUMMON } },
	{ id = "group", title = "the rider is in a group", data = { drivers = TWO, group = true }, button = "Leave group", why = "group", shows = { SUMMON } },
	{ id = "active", title = "another ride is under way", data = { drivers = TWO, ride = true }, unseen = true, button = "You already have a ride under way", why = "active", dead = true, shows = {} },
	{ id = "offline", title = "Wuber cannot send", data = { drivers = TWO, offline = true }, button = "The network is unavailable", why = "nonet", dead = true, shows = { SUMMON } },
}

local MANY = { { "Mia Runner", "Ratchet", 15000 }, { "Nia Walker", "Undercity", 10000 }, { "Tal Venn", "Undercity", 25000 }, { "Dan Seller", "Gadgetzan", 32500 } }
local LONG = { { "Mia Runner", "Light's Hope Chapel", 15000 }, { "Nia Walker", "Brackenwall Village", 123456 }, { "Dan Seller", "Grom'gol Base Camp", 32500 } }
local WHERE, ME = "Where to?", "Summon me"
World.where = {
	{ id = "one", title = "a place with one price", data = { simple = true, drivers = MANY, pick = "Ratchet" }, button = ME, asks = MIA,
		counts = "%d drivers open right now", shows = { WHERE, "Somewhere else", "to %s · %s", "Wuber picks the best open driver.", "See all drivers" } },
	{ id = "upto", title = "a place with two prices", data = { simple = true, drivers = MANY, pick = "Undercity" }, button = ME, asks = { to = "Nia Walker", place = "Undercity", price = 10000 },
		shows = { WHERE, "Pay %s when you land" } },
	{ id = "poor", title = "too little gold for anybody there", data = { simple = true, drivers = MANY, pick = "Undercity", purse = 500 }, button = "You need %s", why = "purse", dead = true, shows = { WHERE, "to %s · %s" } },
	{ id = "poorone", title = "enough gold for one of the two", data = { simple = true, drivers = MANY, pick = "Undercity", purse = 20000 }, button = ME, asks = { to = "Nia Walker", place = "Undercity", price = 10000 }, shows = { WHERE } },
	{ id = "long", title = "long names", data = { simple = true, drivers = LONG, pick = "Light's Hope Chapel" }, button = ME, asks = { to = NAME, place = "Light's Hope Chapel", price = 15000 }, shows = { WHERE, "Light's Hope Chapel", "Brackenwall Village" } },
	{ id = "house", title = "long names, all on the house for the guild", data = { simple = true, drivers = LONG, pick = "Light's Hope Chapel", guild = true }, button = ME, asks = { to = NAME, place = "Light's Hope Chapel", price = 15000, says = "for 0g" },
		shows = { WHERE, "On the house", "On the house (guild): nothing to pay, no trade." } },
	{ id = "housefirst", title = "long names, one in the guild, another charges", data = { simple = true, drivers = { LONG[1], { "Nia Walker", "Light's Hope Chapel", 93456 } }, pick = "Light's Hope Chapel", guild = NAME }, button = ME,
		asks = { to = NAME, place = "Light's Hope Chapel", price = 15000, says = "for 0g" }, shows = { WHERE, "On the house", { "Free, or up to %s", part = true } } },
	{ id = "fight", title = "in a fight", data = { simple = true, drivers = MANY, pick = "Ratchet", fight = true }, button = ME, asks = MIA, shows = { WHERE } },
	{ id = "grey", title = "a place without a driver", data = { simple = true, drivers = { MANY[1] }, pick = "Undercity" }, button = "Tell me when a driver opens", why = "watch", shows = { WHERE, "no driver yet" } },
	{ id = "none", title = "nobody is open", data = { simple = true, drivers = {} }, button = "Tell me when a driver opens", why = "watch", shows = { WHERE, "No driver is open right now." } },
	{ id = "note", title = "the chat channels are in the way", data = { simple = true, drivers = MANY, pick = "Ratchet", note = true }, button = ME, asks = MIA, shows = { WHERE, "Wuber isn't on its channel. It keeps trying; whispers still work." } },
	{ id = "offline", title = "Wuber cannot send: the list opens", data = { simple = true, drivers = MANY, pick = "Ratchet", offline = true }, button = "See all drivers", why = "nonet", shows = { WHERE } },
	{ id = "group", title = "the rider is in a group", data = { simple = true, drivers = MANY, pick = "Ratchet", group = true }, button = "Leave group", why = "group",
		shows = { WHERE, "You're in a group. Leave it so the driver can invite you." } },
}

local WISH = "Nobody summons to %s right now" -- (while a wish of the player's own is up)
local ASK = { "Ask for a summon", part = true } -- (the title, with the place; and the button, with the sum)
local LINE = "Nobody goes there yet. Drivers see what you'd like to pay."
World.ask = {
	{ id = "nobody", title = "nobody goes to the place that was typed", data = { drivers = MANY, find = "Everlook" }, why = "wish", shows = { ASK, LINE } },
	{ id = "asked", title = "asked, four minutes ago", data = { drivers = MANY, find = "Everlook", bounty = "Everlook" }, why = "wish", shows = { WISH, "Remove" } },
	{ id = "elsewhere", title = "asked for another place", data = { drivers = MANY, find = "Everlook", bounty = "Kargath" }, why = "wish", shows = { ASK, "Remove" } },
	{ id = "plain", title = "the plain page: the same place", views = { "folded" }, data = { simple = true, simpleList = true, drivers = MANY, find = "Everlook" }, why = "wish", shows = { { "Everlook", part = true } } },
	{ id = "zone", title = "a zone was typed", data = { drivers = { MANY[2] }, find = "The Barrens" }, why = "wish", shows = { { "The Barrens", part = true, place = true }, "Which town?" } },
	{ id = "onetown", title = "a zone with one town was typed: that town", data = { drivers = MANY, find = "Winterspring" }, why = "wish", shows = { ASK, { "Everlook", part = true, place = true }, LINE } },
	{ id = "served", title = "somebody goes there: the driver, and no wish", data = { drivers = MANY, find = "Gadgetzan" }, why = "wish", shows = { { "Drivers to %s", part = true } } },
}

local RAE = { runner = "Rae Holt", place = "Molten Core", summoners = { "Lok One", "Lok Two" } }
local function raid(more) local r = {} for k, v in pairs(RAE) do r[k] = v end for k, v in pairs(more or {}) do r[k] = v end return r end
World.raid = {
	{ id = "here", title = "the raid leader runs summons", data = { drivers = TWO, raid = raid() }, why = "raid", shows = { "Get summoned to %s", { "%s runs summons", part = true } } },
	{ id = "queued", title = "asked, second in line", data = { drivers = TWO, raid = raid({ queued = true, position = 2 }) }, why = "raid", shows = { "You're on the summon list", "You're %s in line", "Cancel request" } },
	{ id = "next", title = "asked, and next", data = { drivers = TWO, raid = raid({ queued = true, position = 1 }) }, why = "raid", shows = { "You're next", "Cancel request" } },
	{ id = "coming", title = "the summon is coming", data = { drivers = TWO, raid = raid({ queued = true, state = "summoning" }) }, why = "raid", shows = { "Your summon is coming", "Cancel request" } },
}

-- a page's states as a gallery file wants them (tests/gallery/README.md): the button's words are among those a player must see
function World.gallery(page)
	local out = {}
	for _, s in ipairs(World[page]) do
		local shows = {}
		for j, x in ipairs(s.shows) do shows[j] = x end
		if s.button then shows[#shows + 1] = s.button end
		if not (s.unseen or s.later) then out[#out + 1] = { id = s.id, title = s.title, data = s.data, after = s.after, shows = shows, views = s.views, words = s.words } end
	end
	return out
end

return World
