-- Rider: the driver list on Home: search, place chips, sort, the rows, For you, and what stands under them.
-- g.data: { purse = what the rider has (copper), drivers = { { "Name", "Place", copper, { fields } }, ... }, or many = n; search, note, bar, order, free, simple }
local PLACES = { "Undercity", "Ratchet", "Booty Bay", "Thunder Bluff", "Gadgetzan", "Orgrimmar", "Light's Hope Chapel", "Feathermoon Stronghold", "Everlook", "Kargath" }
local NAMES = { "Mia", "Bob", "Nia", "Ivy", "Kip", "Zoe", "Tom", "Ada", "Lou", "Max", "Eva", "Sam" }
local LAST = { "Runner", "Stone", "Walker", "Moss", "Fern", "Quill", "Reed", "Vale" }

local function data(g)
	local W, d, now = g.W, g.data or {}, g.env.GetTime()
	W.SetAdvanced(d.simple ~= true)
	W.db.suggestions, W.db.openMapHint = d.foryou == true, true
	W.ForYou = function() return d.foryou and { { kind = "next", place = "Undercity", key = "nia walker", driver = { state = "open", price = 10000 } } } or {} end
	W.DriverList.RecentPlaces = function() return d.seen or {} end
	W.GuildRideWith = function(v) return d.guild == true and type(v) == "table" and v.name == "Mia Runner" end
	if d.purse then g.env.GetMoney = function() return d.purse end end
	W.db.listButtons, W.db.ui = d.bar and true or nil, { driverSort = d.order }
	W.db.rides, W.db.favs = {}, {}
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	local list = d.drivers or {}
	for i = 1, d.many or 0 do
		local name = NAMES[(i - 1) % #NAMES + 1] .. " " .. LAST[(i - 1) % #LAST + 1]
		if i > 24 then name = name .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26)) end -- (nobody twice)
		list[i] = { name, PLACES[(i * 7) % #PLACES + 1], 10000 + (i * 37 % 11) * 2500, { state = i % 4 == 0 and "busy" or "open", queue = i % 4 == 0 and i % 3 + 1 or 0, team = i % 5 == 0 and 2 or 3 } }
	end
	local low, listed = {}, {} -- (who counts as very cheap is the engine's to say, and who is in the Group Finder: here it is said for them)
	W.DriverList.Quiet = function(v) return low[v.key] == true end
	W.GroupFinder.ListedZone = function(key) return listed[key] end
	local glow = {}
	W.GlowOf = function(key) return glow[key] or 0 end
	for _, one in ipairs(list) do
		local name = one[1]
		local key = W.Key(name)
		local v = { name = name, key = key, dest = one[2], price = one[3], state = "open", team = 3, crew = 3, queue = 0, service = name:match("^%S+") .. "'s Rides", heard = now }
		for k, x in pairs(one[4] or {}) do v[k] = x end
		if v.own then v.service = name end
		if v.ago then v.heard = now - v.ago end
		if v.gold then -- (2.9.6: the word alone is no mark; here it is one that was checked)
			W.VigHeard(name, "1")
			local mark = W.Mod("Net.Vig").marks()[key]
			mark.serial, mark.by = 1, name
		end
		if v.low then low[key] = true end
		listed[key], glow[key] = v.listed, v.glow
		if v.fight then v.danger, v.dangerAt = v.fight, now - 120 end
		W.drivers[key] = v
	end
end

local function show(g)
	local d = g.data or {}
	g.UI.HomeView("list")
	g.W.Mod("UI.Rider.ListBar").SetFreeOnly(d.free)
	if d.search then g.UI.SetSearch(d.search) end
	g.W.Fire("DRIVERS")
	g.wait(1)
	for _, one in ipairs(d.drivers or {}) do -- (last: a favourite is asked whether they are still there, and nobody answers here)
		if one[4] and one[4].fav then g.W.db.favs[g.W.Key(one[1])] = true end
	end
	g.UI.Refresh(true)
	if d.menu then
		g.wait(0.5)
		g.UI.state.cards[d.menu]:Click("RightButton") -- direct-click: a picture of the open menu, not a test of the click
		g.wait(0.5)
	end
end

local FEW = {
	{ "Nia Walker", "Undercity", 10000, { badge = "skull", avgSummon = 45 } },
	{ "Mia Runner", "Thunder Bluff", 12500, { rank = 120, fav = true } },
	{ "Bob Stone", "Ratchet", 15000, { team = 1 } },
}
local SEEN = { { place = "Undercity", count = 4 }, { place = "Booty Bay", count = 3 }, { place = "Light's Hope Chapel", count = 2 } }
local STATES = {
	{ "Mia Runner", "Undercity", 10000, { avgSummon = 45 } },
	{ "Bob Stone", "Ratchet", 12000, { state = "busy", queue = 3 } },
	{ "Ivy Moss", "Booty Bay", 12500, { ahead = 2 } },
	{ "Kip Fern", "Thunder Bluff", 14000, { seats = 0 } },
	{ "Nia Walker", "Gadgetzan", 15000, { fight = 2 } },
	{ "Tom Reed", "Orgrimmar", 15500, { fight = 1, team = 2 } },
	{ "Ada Vale", "Everlook", 16000, { ago = 200 } },
	{ "Lou Quill", "Kargath", 17000, { state = "busy", queue = 1, onCall = true, team = 1 } },
	{ "Zoe Quill", "Undercity", 18000, { state = "paused" } },
}
local BUSY = {
	{ "Mia Runner", "Undercity", 10000, { avgSummon = 45 } }, { "Tom Reed", "Orgrimmar", 11000 }, { "Bob Stone", "Ratchet", 12000, { state = "busy", queue = 3 } },
	{ "Kip Fern", "Thunder Bluff", 14000, { seats = 0 } },
}
local MARKS = {
	{ "Eva Stone", "Undercity", 15000, { gold = true, rank = 640 } },
	{ "Max Fern", "Ratchet", 15000, { gold = true, badge = "bolt" } },
	{ "Sam Moss", "Booty Bay", 12000, { wuberHour = true } },
	{ "Mia Runner", "Thunder Bluff", 14000, { rank = 5400, fav = true } },
	{ "Bob Stone", "Gadgetzan", 14500, { rank = 33, badge = "star" } },
	{ "Nia Walker", "Orgrimmar", 16000, { note = "Free cookies on board!" } },
	{ "Tom Reed", "Everlook", 16500, { summoner = "Ivy Moss" } },
}
local CHEAP = {
	{ "Nia Walker", "Undercity", 15000 }, { "Mia Runner", "Ratchet", 16000 }, { "Tom Reed", "Undercity", 17500 },
	{ "Bob Stone", "Undercity", 5000, { low = true, state = "busy", queue = 1 } }, { "Lou Quill", "Light's Hope Chapel", 6000, { low = true, fight = 1, state = "busy", queue = 2 } },
}
local LONG = {
	{ "Zebediah Wolfeschlegelsteinhausen", "Feathermoon Stronghold", 1234567, { service = "Zebediah's Overnight Portals", rank = 5400, fight = 2, fav = true } },
	{ "Maximiliana Featherstonehaugh", "Light's Hope Chapel", 100000, { service = "Maximiliana's Finest Summons", gold = true, state = "busy", queue = 12 } },
	{ "Bob Stone", "Feathermoon Stronghold", 1205050, { team = 1, state = "busy", queue = 2 } },
}
-- an evening's list: ten drivers, all of them in view on Home
local TEN = {
	{ "Nia Walker", "Undercity", 10000, { avgSummon = 45, rank = 120 } }, { "Mia Runner", "Thunder Bluff", 12500 },
	{ "Tom Reed", "Orgrimmar", 14000 }, { "Eva Stone", "Undercity", 15000, { gold = true, rank = 640 } }, { "Ivy Moss", "Booty Bay", 15000, { ahead = 2 } },
	{ "Kip Fern", "Gadgetzan", 17500, { team = 2 } }, { "Ada Vale", "Ratchet", 17500, { fight = 1 } }, { "Lou Quill", "Light's Hope Chapel", 20000 },
	{ "Zoe Quill", "Everlook", 22500, { state = "busy", queue = 1 } }, { "Bob Stone", "Undercity", 25000, { state = "busy", queue = 3, team = 1 } },
	{ "Max Fern", "Ratchet", 27500 }, { "Sam Moss", "Kargath", 30000, { state = "paused" } },
}
-- the same evening, and everybody wrote a note: a note costs no line, so as many are in view
local NOTES = {}
for i, d in ipairs(TEN) do
	local more = { note = ({ "Back at eight", "Whisper me when you are ready", "Free cookies on board!" })[(i - 1) % 3 + 1] }
	for k, v in pairs(d[4] or {}) do more[k] = v end
	NOTES[i] = { d[1], d[2], d[3], more }
end
-- long names, places and fares beside waits, notes and dangers: where a row has the least room
local TIGHT = {
	{ "Lou Quill", "Thunder Bluff", 17500 }, { "Mia Runner", "Feathermoon Stronghold", 17500, { team = 1 } },
	{ "Tom Reed", "Orgrimmar", 17500, { team = 1, note = "Whisper me when you are ready" } }, { "Ada Vale", "Thunder Bluff", 1205050, { fight = 2, listed = "Ashenvale" } },
	{ "Eva Stone", "Undercity", 20050, { summoner = "Ivy Moss" } }, { "Bob Stone", "Light's Hope Chapel", 125000, { state = "busy", queue = 3 } },
	{ "Nia Walker", "Feathermoon Stronghold", 1234567, { state = "busy", queue = 12, service = "Nia's Overnight Portals", rank = 5400 } },
	{ "Kip Fern", "Light's Hope Chapel", 5000, { low = true, state = "busy", queue = 2 } },
}
-- drivers under their own names, up to the longest the game takes (twelve letters and twelve), with every mark a row can have: the title,
-- GLOW UP, danger, the special row's word and the heart; then without the danger, busy, and very cheap
local WHOLE = {
	{ "Nerethis Shadowvale", "Gadgetzan", 30000, { own = true, rank = 12, glow = 2, fight = 2, avgSummon = 28 } },
	{ "Tamm Forrest", "Gadgetzan", 30000, { own = true, rank = 264, glow = 3, avgSummon = 25 } },
	{ "Wolfgangster Shadowmender", "Gadgetzan", 1250000, { own = true, gold = true, rank = 5400, glow = 4, fight = 2, avgSummon = 28, fav = true } },
	{ "Wolfgangster Shadowmended", "Gadgetzan", 125000, { own = true, gold = true, rank = 5400, glow = 4, avgSummon = 28, fav = true } },
	{ "Bartholomewx Strongarmers", "Gadgetzan", 32500, { own = true, rank = 640, glow = 1, fight = 1, avgSummon = 95, fav = true } },
	{ "Maximilianus Thunderhoove", "Gadgetzan", 35000, { own = true, rank = 33, glow = 1, fight = 2, state = "busy", queue = 3, team = 1, fav = true } },
	{ "Wilhelminiam Featherstone", "Gadgetzan", 5000, { own = true, low = true, rank = 33, glow = 1, fight = 2, state = "busy", queue = 2, fav = true } },
}

return {
	id = "drivers",
	title = "The driver list",
	side = "rider",
	files = { "UI/Rider/Cards.lua", "UI/Rider/ListBar.lua" },
	parent = "window",
	data = data,
	open = function(g) g.UI.SelectTab("Ride") show(g) end,
	frame = function(g) return g.UI.GetTab("Ride") end,
	allow = {
		{ kind = "windows", state = "menu", key = "^Cards%.lua:%d+ Frame", reason = "the menu lies over the page until it is used or the mouse clicks elsewhere" },
		{ kind = "covered", state = "menu", key = "^FlightMap%.lua:%d+ Button", reason = "the menu lies over the page until it is used or the mouse clicks elsewhere" },
	},
	words = { folded = 120, unfolded = 140 }, -- (a list: each driver is a name, a place, what matters most, a fare and Ride)
	states = {
		{ id = "few", title = "three drivers", data = { drivers = FEW }, shows = { "Ride" } },
		{ id = "many", title = "thirty drivers", data = { many = 30 }, shows = { "Ride" } },
		{ id = "states", title = "open, busy, someone ahead, full, danger, a helper to bring, long not heard, paused", data = { drivers = STATES }, shows = { "Ride" } },
		{ id = "marks", title = "a VIG, WUBER HOUR, titles, a favourite, a note, someone who summons for them", data = { drivers = MARKS }, shows = { "Ride", "VIG" } },
		{ id = "cheap", title = "two very cheap drivers: last and quiet", data = { drivers = CHEAP }, shows = { "Ride" } },
		{ id = "ten", title = "an evening's list", data = { drivers = TEN }, shows = { "Ride" } },
		{ id = "notes", title = "the same evening, a note from every driver", data = { drivers = NOTES }, shows = { "Ride" } },
		{ id = "tight", title = "long places and fares beside waits, notes and dangers", data = { drivers = TIGHT }, shows = { "Ride" } },
		{ id = "poor", title = "an evening's list, and enough gold for the first four only", data = { drivers = TEN, purse = 15000 }, shows = { "Ride" } },
		{ id = "poortight", title = "too little gold for any of them, where a row has the least room", data = { drivers = TIGHT, purse = 100 }, shows = { "Ride" } },
		{ id = "long", title = "the longest names, places and fares", data = { drivers = LONG }, shows = { "Ride" } },
		{ id = "whole", title = "the longest names there are, and every mark at once", data = { drivers = WHOLE }, shows = { "Ride" } },
		{ id = "whole_place", title = "the same, in the list for one place", data = { drivers = WHOLE, search = "Gadgetzan" }, shows = { "Ride", "Drivers to %s" } },
		{ id = "place", title = "a place searched for", data = { many = 30, search = "Undercity" }, shows = { "Ride", "Drivers to %s" } },
		{ id = "typed", title = "a name searched for", data = { many = 30, search = "Mia" }, shows = { "Ride", "Matching drivers" } },
		{ id = "chips", title = "Sort and Open now, with busy drivers left out", data = { drivers = BUSY, bar = true, free = true, order = "price" },
			shows = { "Ride", "Sort: Price", "Open now", { " busy drivers hidden · Show", part = true } } },
		{ id = "simple", title = "the simple view", data = { drivers = FEW, simple = true }, views = { "folded" }, shows = { "Ride" } },
		{ id = "menu", title = "a right click on the last of three drivers", data = { drivers = FEW, menu = "bob stone" }, shows = { "Ride", { "Favourite", anywhere = true }, { "Block driver", anywhere = true } } },
		{ id = "foryou", title = "three drivers, and For you", data = { drivers = FEW, foryou = true }, shows = { "Ride", "Summon me to %s" } },
		{ id = "seen", title = "few drivers, a guild member among them, and places seen in the last 48 hours", data = { drivers = FEW, guild = true, seen = SEEN }, shows = { "Ride", "Seen in the last 48 hours:" } },
	},
}
