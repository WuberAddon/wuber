-- Rider: Ride home, the first page of Wuber, in every state it has. All on made-up data.
-- g.data: drivers (how many are listed), simple (the plain page of today's setting), list (Simple: the list, not "Where to?"), find
-- (what is typed into the search), usual, history (the rider's past rides), seen (places drivers were heard at today), own (the player
-- drives), over ("all", or which driver is a dear one), nonet (Wuber hears and cannot send), listen (its messages reach nobody), group (the player is in one), to (where the first drivers go), offline, raid, bounty, ride (one under way), zone; eats (how many Mages deliver: nothing here says so), order (one on its way); foryou, finder, heard (the blocks of other parts); say (g -> anything)
local PEOPLE = {
	{ "Mia Runner", "Undercity", 10000, "open", 0, 59 }, { "Bob Stone", "Ratchet", 12000, "open", 1, 900 }, { "Nia Walker", "Undercity", 11000, "open", 0, 75 },
	{ "Tal Venn", "Thunder Bluff", 15000, "busy", 3, 120 }, { "Vex Hollow", "Booty Bay", 20000, "open", 0 }, { "Ola Reed", "Gadgetzan", 12500, "open", 2, 240 },
	{ "Kit Marsh", "Undercity", 10000, "paused", 0 }, { "Una Fell", "Everlook", 20000, "open", 0, 90 }, { "Sam Oak", "Stranglethorn Vale", 18000, "open", 0 },
	{ "Ada Finch", "Light's Hope Chapel", 25000, "open", 0, 60 }, { "Rex Barrow", "Kargath", 16000, "open", 4, 300 }, { "Ivy Dusk", "Feathermoon Stronghold", 15000, "open", 0 },
}

local MAGES = { -- (the first ones are heard)
	{ key = "ida", name = "Ida Frost", map = 1454, sameZone = true, water = 20, food = 20, fee = 1500, rank = 12, maxWater = 7, maxFood = 7, readyWater = 64, readyFood = 20, age = 2 },
	{ key = "tal", name = "Talvenorith", map = 1453, sameZone = false, water = "r", food = 0, fee = 25000, rank = 3, age = 9 },
	{ key = "bram", name = "Bramwell", map = 1454, sameZone = true, water = 0, food = 20, fee = 1000, rank = 1, maxWater = 0, maxFood = 4, readyWater = 0, readyFood = 20, age = 5 },
}
local ORDER = { id = "demo", role = "buyer", state = "accepted", mage = "ida", mageName = "Ida Frost", rows = { { item = 8078, stacks = 2 } }, fee = 1500, at = 0, acceptedAt = 0 }

-- (again when the page is open: Wuber asks a rider's usual driver whether they are there, and nobody answers here)
local function drivers(g)
	local W = g.W
	W.drivers = {}
	for i = 1, g.data and g.data.drivers or 0 do
		local p = PEOPLE[i]
		local key = p[1]:lower()
		W.drivers[key] = { name = p[1], key = key, dest = g.data.to and g.data.to[i] or p[2], price = p[3] * ((g.data.over == "all" or g.data.over == i) and 12 or 1), state = p[4], queue = p[5], avgSummon = p[6], team = 3, crew = 3,
			service = p[1] .. "'s Rides", heard = g.env.GetTime() }
	end
	W.Fire("DRIVERS")
end

local REFUSED = "The game won't let you into Wuber's channels. Log out to the character screen and back in."
local function setUp(g)
	local W, d, today = g.W, g.data or {}, g.env.GetServerTime()
	W.SetAdvanced(d.simple ~= true)
	W.db.suggestions, W.db.groupFinder, W.db.heardSellers = d.foryou == true, d.finder == true, d.heard ~= nil
	W.db.eatsOff = false -- (as for every player: the Eats tab is there)
	W.db.flightMapCard, W.db.stowOff = false, d.stow == nil
	if d.stow then -- (today's Stowaways: d.stow places, "here": one is where the player stands)
		W.Stow.IsOn = function() return true end
		W.Stow.Spots = function(day, side)
			local out = {}
			for i, place in ipairs(d.stow) do out[i] = { id = "g" .. i, creature = "s2", rarity = "common", place = place, kind = "zone", from = day * 86400, to = (day + 1) * 86400 } end
			return { day = day, side = side, slots = out }
		end
		W.Stow.Got = function() return d.stowGot == true end
		W.Stow.Here = function(spot) return { here = d.stowHere and spot.id == "g1", bars = 5 } end
	end
	W.db.rides, W.db.seenDrivers, W.db.watch = {}, {}, {}
	if d.tell then W.ToggleWatch(W.WATCH_ANY) end -- (the big button of a page with nobody on it, pressed)
	drivers(g)
	for i = 1, d.usual and 3 or 0 do
		W.db.rides[i] = { driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 10000, at = today - i * 86400 }
	end
	W.ForYou = function() return d.foryou and { { kind = "home", place = "Undercity", why = "home", reason = "Your home", key = "mia runner" } } or {} end
	if d.nonet then W.net.cantSend = true end
	if d.yet then W.NotListenedYet = function() return true end end
	if d.listen then W.ListenOnly = function() return true end end
	if d.group then W.InGroup = function() return true end end -- (a group that is not a ride's)
	if d.offline then W.OnNetwork, W.net.cantSend = function() return false end, true end
	if d.restart then W.RestartWords = function() return W.L["Restart the game to finish updating Wuber."] end end -- (parts of an update wait for the next start of the game)
	if d.purse then g.env.GetMoney = function() return d.purse end end -- (what the rider has, copper)
	if d.guild then g.env.IsInGuild = function() return true end end
	if d.own then W.DriverBeacon = function() return { place = "Undercity", dest = "Undercity", price = 10000, state = "open", crew = 3, team = 3, queue = 0 } end end
	if d.seen then W.DriverList.SeenToday = function() return d.seen end end
	for i = 1, d.hours and 6 or 0 do W.db.rides[i] = { driver = "Kit Marsh", driverKey = "kit marsh", dest = "Orgrimmar", price = 10000, at = today - (7 - i) * 86400 } end
	if d.raid then W.Drive.RaidHere = function() return d.raid end end
	if d.bounty then W.Bounty.Mine = function() return { place = d.bounty, copper = 5000, at = g.env.time() - 240, sends = 1 } end end
	if d.note then W.ChannelNote = function() return W.L[d.note == true and "Wuber isn't on its channel. It keeps trying; whispers still work." or d.note], d.note == REFUSED and "refused" or "off" end end
	if d.heard then
		local list = {}
		for i = 1, d.heard do list[i] = { key = "seller" .. i, name = PEOPLE[i][1], place = PEOPLE[i][2], price = i % 2 == 1 and PEOPLE[i][3] or nil,
			at = W.Now() - i * 40, where = "Trade", text = "WTS summons" } end
		W.Heard.List = function() return list end
	end
	if d.finder then
		W.GroupFinder.On = function() return true end
		W.GroupFinder.SearchCategory = function() return 10 end
		W.GroupFinder.ExtraCount = function() return 2 end
	end
	do
		local mages = {}
		for i = 1, d.eats or 0 do mages[i] = MAGES[i] end
		local says = { CardState = "on", IsOn = true, Couriers = mages, IsMage = false, AskMages = false, MyOrder = d.order }
		for _, name in ipairs({ "CardState", "IsOn", "Couriers", "IsMage", "AskMages", "MyOrder" }) do W.Eats[name] = function() return says[name] end end
	end
	g.UI.state.homeList = d.list or nil
end

local function look(g)
	local d = g.data or {}
	if d.ride then
		g.W.ride = { id = "home-ride", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 10000, state = "accepted", at = g.env.GetTime() }
	end
	drivers(g)
	g.UI.HomeView(d.list and "list" or nil)
	g.UI.Show("home")
	if d.find then g.UI.SetSearch(d.find) end
	if d.more then g.UI.state.screens.home.empty.moreOpen = true end
	if d.tap then g.wait(1) g.click(g.UI.state.screens.home.where.tiles[d.tap]) end -- (a town on Where to? is picked)
	if d.say then d.say(g) end
	g.UI.Refresh(true)
	g.wait(d.offline and 95 or 2) -- (without its channel Wuber still says Searching for a minute and a half: W.NotListenedYet)
	if d.toEnd then
		local scroll = g.UI.state.screens.home.column.scroll
		scroll:ScrollTo(scroll.max, true)
		g.wait(2)
	end
end

local SEEN = { { place = "Undercity", count = 3, ago = 1500 }, { place = "Ratchet", count = 1, ago = 9000 }, { place = "Feathermoon Stronghold", count = 2, ago = 30000 } }
local ONE = { { place = "Undercity", count = 1, ago = 4000 } }
local ONLINE, NOBODY, TELL = "Drivers online", "No drivers online", "Tell me when a driver opens"

return {
	id = "home",
	title = "Ride home",
	side = "rider",
	files = { "UI/Rider/Home.lua", "UI/Rider/HomeMap.lua", "UI/Rider/ListBar.lua", "UI/Rider/Cards.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab("Ride") end,
	frame = function(g) return g.UI.state.screens.home.frame end,
	data = setUp,
	words = { folded = 125, unfolded = 150 }, -- (a list of drivers is words: names, places, prices)
	states = {
		{ id = "few", title = "two drivers", data = { drivers = 2 }, after = look, shows = { ONLINE, "Undercity", "Ratchet" } },
		{ id = "many", title = "twelve drivers: as many rows as the window holds", data = { drivers = 12 }, after = look, shows = { ONLINE, "Undercity", "Light's Hope Chapel" } },
		{ id = "scrolled", title = "twelve drivers, scrolled to the end", data = { drivers = 12, toEnd = true }, after = look, shows = { ONLINE } },
		{ id = "usual", title = "drivers, one of them the rider's usual", data = { drivers = 6, usual = true }, after = look, shows = { ONLINE, { "Ride again · %s · %s", part = true } } },
		{ id = "poor", title = "drivers, and too little gold for any of them, the usual one too", data = { drivers = 6, usual = true, purse = 500 }, after = look, shows = { ONLINE, "You need %s" } },
		{ id = "place", title = "a searched place with drivers", data = { drivers = 6, find = "Undercity" }, after = look,
			shows = { { "Drivers to %s", part = true } } },
		{ id = "twoplaces", title = "a searched word that is two places", data = { drivers = 4, to = { "Dire Maul", "The Deadmines", "Dire Maul" }, find = "dm" }, after = look,
			shows = { "Matching drivers", { "Dire Maul", part = true }, { "The Deadmines", part = true } } },
		{ id = "nobodyplace", title = "a searched place nobody serves: what a bounty is", data = { drivers = 2, find = "Gadgetzan" }, after = look,
			shows = { { "Ask for a summon", part = true }, "Nobody goes there yet. Drivers see what you'd like to pay." } },
		{ id = "nomatch", title = "a word nothing matches", data = { drivers = 3, find = "zzzz" }, after = look, shows = { "No drivers match that", "See all drivers" } },
		{ id = "onetown", title = "a searched zone with one town nobody serves", data = { drivers = 2, find = "Winterspring" }, after = look,
			shows = { { "Ask for a summon", part = true }, { "Everlook", part = true } } },
		{ id = "listening", title = "just logged in: Wuber has not listened yet", data = { yet = true }, after = look, shows = { "Searching..." } },
		{ id = "empty", title = "nobody online", data = {}, after = look, shows = { NOBODY, TELL } },
		{ id = "empty_told", title = "nobody online, and the button pressed", data = { tell = true }, after = look, shows = { NOBODY, "We'll tell you when one's online" } },
		{ id = "guild", title = "nobody online, and a guild to tell", data = { guild = true }, after = look, shows = { NOBODY, "Tell a Warlock" } },
		{ id = "more", title = "nobody online, More open", data = { more = true }, after = look, shows = { NOBODY, "Ask for a summon", "Ping drivers", "Why can't I see anyone?" } },
		{ id = "hours", title = "nobody online, but it is known when", data = { hours = true }, after = look, shows = { NOBODY, { "Usually here %s", part = true } } },
		{ id = "seen", title = "drivers were here today", data = { seen = SEEN }, after = look, shows = { "No driver is open right now.", "Seen earlier today" } },
		{ id = "seenone", title = "one driver was here today", data = { seen = ONE }, after = look, shows = { "No driver is open right now." } },
		{ id = "offline", title = "Wuber cannot reach its network", data = { offline = true }, after = look, shows = { NOBODY, "Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show." } },
		{ id = "own", title = "the player drives, others too", data = { drivers = 3, own = true }, after = look, shows = { ONLINE, { "You're open as a driver", part = true } } },
		{ id = "ownalone", title = "the player is the only driver", data = { own = true }, after = look, shows = { "You're open as a driver" } },
		{ id = "bounty", title = "drivers, and the player's bounty", data = { drivers = 3, bounty = "Gadgetzan" }, after = look, shows = { ONLINE, { "Gadgetzan", part = true }, "Remove" } },
		{ id = "bountyempty", title = "nobody online, and the player's bounty", data = { bounty = "Gadgetzan" }, after = look, shows = { NOBODY, "Remove" } },
		{ id = "raid", title = "the raid leader runs summons", data = { drivers = 3, usual = true, raid = { runner = "Rae Holt", place = "Molten Core" } }, after = look,
			shows = { { "%s runs summons", part = true } } },
		{ id = "raidqueued", title = "asked the raid leader, second in line", data = { drivers = 3, raid = { runner = "Rae Holt", place = "Molten Core", queued = true, position = 2, pos = 2 } },
			after = look, shows = { "Cancel request" } },
		{ id = "raidcoming", title = "asked the raid leader, and it is the player's turn", data = { drivers = 3, raid = { runner = "Rae Holt", place = "Molten Core", queued = true, state = "summoning", position = 1, pos = 1 } },
			after = look, shows = { "Your summon is coming", "Cancel request" } },
		{ id = "note", title = "the chat channels are in the way", data = { drivers = 3, note = true }, after = look, shows = { ONLINE } },
		{ id = "refused", title = "every chat channel refused the player", data = { note = REFUSED }, after = look, shows = { REFUSED } },
		{ id = "restart", title = "an update waits for a new start of the game", data = { drivers = 3, restart = true }, after = look, shows = { ONLINE, "Restart the game to finish updating Wuber." } },
		{ id = "restartempty", title = "nobody online, and an update waits", data = { restart = true }, after = look, shows = { NOBODY, "Restart the game to finish updating Wuber." } },
		{ id = "whereto_restart", views = { "folded" }, title = "Where to? while an update waits, with a Mage and Stowaways", data = { drivers = 4, simple = true, eats = 1, restart = true, stow = { "Feralas", "Durotar", "Mulgore" } },
			after = look, shows = { "Where to?", "Restart the game to finish updating Wuber." } },
		{ id = "whereto_restart_none", views = { "folded" }, title = "Where to? while an update waits, no Mage", data = { drivers = 4, simple = true, eats = 0, restart = true }, after = look, shows = { "Where to?", "Restart the game to finish updating Wuber." } },
		{ id = "riding", title = "a ride is under way, the player looks at the list", data = { drivers = 4, ride = true }, after = look, shows = { { "Undercity", part = true, anywhere = true } } },
		{ id = "guests", title = "drivers, a Mage somewhere, the Group Finder and names heard in chat", data = { drivers = 3, eats = 1, finder = true, heard = 3 }, after = look, shows = { ONLINE } },
		{ id = "guestsempty", title = "nobody online: the Group Finder and names heard in chat", data = { finder = true, heard = 3 }, after = look, shows = { NOBODY } },
		{ id = "foryou", title = "a place Wuber proposes", data = { drivers = 6, foryou = true }, after = look, shows = { ONLINE } },
		{ id = "simple", views = { "folded" }, title = "the plain page: the list, with a way back", data = { drivers = 4, simple = true, list = true }, after = look, shows = { ONLINE } },
		{ id = "whereto", views = { "folded" }, title = "the plain page: Where to?", data = { drivers = 4, simple = true }, after = look, shows = { "Where to?", "Choose a place" } },
		{ id = "whereto_tapped", views = { "folded" }, title = "Where to? with a town picked", data = { drivers = 4, simple = true, tap = 1 }, after = look, shows = { "Where to?", "Summon me" } },
		{ id = "whereto_usual", views = { "folded" }, title = "Where to? of a player who has a usual place", data = { drivers = 4, simple = true, usual = true }, after = look, shows = { "Where to?", "Summon me" } },
		{ id = "whereto_single", views = { "folded" }, title = "Where to? with a driver to one place only", data = { drivers = 1, simple = true }, after = look, shows = { "Where to?", "Summon me" } },
		{ id = "whereto_over", views = { "folded" }, title = "Where to? where every driver is dear", data = { drivers = 4, simple = true, over = "all" }, after = look, shows = { "Where to?", "Choose a place", "See all drivers" } },
		{ id = "whereto_over_one", views = { "folded" }, title = "Where to? with a town picked whose only driver is dear, and the gold for it", data = { drivers = 4, simple = true, over = 2, tap = 2, purse = 200000 }, after = look, shows = { "Where to?", "Summon me", "See all drivers" } },
		{ id = "whereto_group", views = { "folded" }, title = "Where to? of a player in a group", data = { drivers = 4, simple = true, tap = 1, group = true }, after = look, shows = { "Where to?", "Leave group", "You're in a group. Leave it so the driver can invite you." } },
		{ id = "whereto_listen", views = { "folded" }, title = "Where to? where Wuber can only listen", data = { drivers = 4, simple = true, eats = 1, listen = true }, after = look, shows = { "Where to?", "See all drivers", "You may not see every driver here. Try asking a driver by whisper." } },
		{ id = "list_listen", views = { "folded" }, title = "the list where Wuber can only listen", data = { drivers = 4, simple = true, list = true, listen = true }, after = look, shows = { "You may not see every driver here. Try asking a driver by whisper." } },
		{ id = "whereto_nonet", views = { "folded" }, title = "Where to? while Wuber cannot send", data = { drivers = 4, simple = true, eats = 1, nonet = true }, after = look, shows = { "Where to?", "See all drivers" } },
		{ id = "whereto_alert", views = { "folded" }, title = "Where to? with drivers, and an alert is on: its switch", data = { drivers = 6, simple = true, tell = true }, after = look,
			shows = { "Turn alert off" } },
		{ id = "alert", title = "drivers, and an alert is on: its switch", data = { drivers = 6, tell = true }, after = look, shows = { ONLINE, "Turn alert off" } },
		{ id = "whereto_told", views = { "folded" }, title = "Where to? with no driver, and the button pressed", data = { drivers = 0, simple = true, eats = 1, tell = true }, after = look,
			shows = { "Where to?", "We'll tell you when one's online" } },
		{ id = "whereto_order", views = { "folded" }, title = "Where to? with an order on its way", data = { drivers = 4, simple = true, eats = 1, order = ORDER }, after = look, shows = { "Where to?", "%s accepted. Your Mage is on the way." } },
		{ id = "whereto_stow", views = { "folded" }, title = "Where to? with three Stowaways out", data = { drivers = 4, simple = true, eats = 1, stow = { "Feralas", "Durotar", "Mulgore" } },
			after = look, shows = { "Where to?", "STOWAWAYS" } },
		{ id = "whereto_stowhere", views = { "folded" }, title = "Where to? with a Stowaway where the player stands", data = { drivers = 4, simple = true, stow = { "Feralas" }, stowHere = true },
			after = look, shows = { "Where to?", "A Stowaway is here!" } },
		{ id = "whereto_stowgot", views = { "folded" }, title = "Where to? with all of today's Stowaways picked up", data = { drivers = 4, simple = true, eats = 1, stow = { "Feralas" }, stowGot = true },
			after = look, shows = { "Where to?", "All of today's Stowaways picked up." } },
		{ id = "stowhere", title = "a Stowaway where the player stands: under four drivers, all still in sight", data = { drivers = 4, stow = { "Feralas" }, stowHere = true }, after = look, shows = { ONLINE, "A Stowaway is here!" } },
		{ id = "stow", title = "a few drivers and three Stowaways out", data = { drivers = 3, stow = { "Feralas", "Durotar", "Mulgore" } }, after = look, shows = { ONLINE, "STOWAWAYS" } },
		-- (everything about a summon first, then Stowaways and the flight map, at the bottom; Wuber Eats has its own tab)
		{ id = "allfew", title = "three drivers and everything else there is", data = { drivers = 3, eats = 1, finder = true, heard = 3, stow = { "Feralas" }, stowHere = true }, after = look, shows = { ONLINE, "Undercity" } },
		{ id = "allfew_end", title = "the same, scrolled to the end", data = { drivers = 3, eats = 1, finder = true, heard = 3, stow = { "Feralas" }, stowHere = true, toEnd = true }, after = look,
			shows = { "A Stowaway is here!" } },
		{ id = "allnone", title = "nobody online, and everything else there is", data = { seen = SEEN, eats = 1, finder = true, heard = 3, stow = { "Feralas" }, stowHere = true }, after = look, shows = { "No driver is open right now." } },
		{ id = "allnone_end", title = "the same, scrolled to the end", data = { seen = SEEN, eats = 1, finder = true, heard = 3, stow = { "Feralas" }, stowHere = true, toEnd = true }, after = look,
			shows = { "A Stowaway is here!" } },
		{ id = "placeopen", title = "a searched place with one open driver: no offer to tell when one opens", data = { drivers = 4, to = { "Undercity", "Ratchet", "Ratchet" }, find = "Undercity", eats = 1, stow = { "Feralas" }, stowHere = true },
			after = look, shows = { { "Drivers to %s", part = true } } },
		{ id = "placebusy", title = "a searched place with one busy driver", data = { drivers = 4, find = "Thunder Bluff", eats = 1, stow = { "Feralas" }, stowHere = true },
			after = look, shows = { { "Drivers to %s", part = true }, "Tell me when one opens" } },
		{ id = "placenone", title = "a searched place nobody serves, with a Mage and a Stowaway", data = { drivers = 2, find = "Gadgetzan", eats = 1, stow = { "Feralas" }, stowHere = true },
			after = look, shows = { { "Ask for a summon", part = true } } },
	},
}
