-- Rider: Ride home, the first page of Wuber, in every state it has. All on made-up data.
-- g.data: drivers (how many are listed), simple (the plain page of today's setting), list (Simple: the list, not "Where to?"), find
-- (what is typed into the search), usual, history (the rider's past rides), seen (places drivers were heard at today), own (the player
-- drives), over ("all", or which driver is a dear one), nonet (Wuber hears and cannot send), listen (its messages reach nobody), group (the player is in one), to (where the first drivers go), offline, raid, bounty, ride (one under way), zone; eats (how many Mages deliver: nothing here says so), order (one on its way); foryou, finder, heard (the blocks of other parts); say (g -> anything)
local PEOPLE = {
	{ "Ola Reed", "Undercity", 10000, "open", 0, 59 }, { "Kit Marsh", "Ratchet", 12000, "open", 0, 90 }, { "Tal Venn", "Orgrimmar", 15000, "open", 0, 120 }, { "Una Fell", "Undercity", 12500, "open", 1, 75 },
	{ "Sam Oak", "Booty Bay", 20000, "open", 0 }, { "Ada Finch", "Gadgetzan", 25000, "open", 0, 60 }, { "Rex Barrow", "Kargath", 16000, "open", 0, 90 },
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

local function setUp(g)
	g.W.HelperStatus = function() return "mac" end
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
	if d.note then W.ChannelNote = function() return W.L["Wuber isn't on its channel. It keeps trying; whispers still work."], "kept" end end
	if d.refused then W.ChannelNote, W.OnNetwork = function() return nil, "refused" end, function() return false end end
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
	id = "web_here",
	title = "Ride home",
	side = "rider",
	files = { "UI/Rider/Home.lua", "UI/Rider/HomeMap.lua", "UI/Rider/ListBar.lua", "UI/Rider/Cards.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab("Ride") end,
	frame = function(g) return g.UI.state.screens.home.frame end,
	data = setUp,
	words = { folded = 125, unfolded = 150 }, -- (a list of drivers is words: names, places, prices)
	states = {
		{ id = "here", views = { "folded" }, data = { drivers = 7, simple = true, tap = 1, stow = { "The Barrens" }, stowHere = true }, after = look, shows = { "A Stowaway is here!" } },
	},
}
