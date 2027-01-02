-- Version 3, UI.Rider.Home: Mod.Data for every state of Ride home, and its named acts. The page is never built here.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MIA, VEX = "mia-test", "vex-test"

local function driver(r, key, name, dest, price, state)
	r.W.drivers[key] = { name = name, key = key, dest = dest, price = price, state = state or "open", team = 3, crew = 3, queue = 0,
		service = name, heard = r.env.GetTime() }
	return r.W.drivers[key]
end

-- a rider in Orgrimmar whose window was never opened. o.drivers: Mia to Undercity 50s, Vex to Booty Bay 1g
local function rider(o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1365, screenH = 768,
		saved = { Wuber = { coach = true, advanced = o.simple ~= true, suggestions = true, groupFinder = false } } })
	T.settle(w)
	w:advance(20)
	local W = r.W
	W.SetAdvanced(o.simple ~= true)
	W.drivers, W.db.rides = {}, {}
	W.Usual = function() return o.usual and { dest = "Undercity", driverKey = MIA, count = 3 } or nil end
	W.ForYou = function() return {} end
	if o.drivers then
		driver(r, MIA, "Mia", "Undercity", 5000)
		driver(r, VEX, "Vex", "Booty Bay", 10000)
	end
	W.UI.state.homeList = true
	return w, r, W, W.Mod("UI.Rider.Home")
end

local function dump(v, seen)
	if type(v) == "function" then return "function" end
	if type(v) ~= "table" then return type(v) .. ":" .. tostring(v) end
	seen = seen or {}
	if seen[v] then return "again" end
	seen[v] = true
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k], seen) end
	seen[v] = nil
	return "{" .. table.concat(out, ",") .. "}"
end
local function has(list, id) for i, it in ipairs(list) do if it == id then return i end end end
local function search(W, place, text) W.UI.state.filter = (place or text) and { place = place, text = text or place } or nil end

test("v3 home data: drivers are listed, the page says how many and where, and no window was built", function()
	local w, r, W, Mod = rider({ drivers = true })
	local d = Mod.Data()
	eq(d.view, "list")
	eq(#d.list, 2)
	eq(d.title, "Drivers online")
	eq(d.line, "2 open · 2 online")
	eq(d.lineTone, "quiet")
	eq(d.main, nil, "no usual ride: no gold button over the list")
	eq(d.empty, nil)
	eq(d.bell, nil, "no place searched: no bell")
	ok(has(d.order, "rows"), "the rows are on the page")
	driver(r, VEX, "Vex", "Booty Bay", 10000, "busy")
	eq(Mod.Data({}, d).line, "1 open · 2 online", "the same table again")
	W.SetAdvanced(false)
	W.UI.state.homeList = true
	eq(Mod.Data({}, d).line, "1 driver open right now", "the plain words outside Advanced")
	eq(d.back.act, "back", "Simple: a way back to Where to?")
	eq(W.UI.state.screens and W.UI.state.screens.home, nil, "the page was not needed")
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: a searched place, a word, and the bell for that place", function()
	local w, _, W, Mod = rider({ drivers = true })
	search(W, "Undercity")
	local d = Mod.Data()
	eq(d.title, "Drivers to Undercity")
	eq(#d.list, 1)
	eq(#d.all, 2)
	eq(d.place, "Undercity", "the blocks get the place")
	eq(d.bell, nil, "the one there is open: nothing to wait for") -- (24 Dec; until then the bell was there with an open driver too)
	W.drivers[MIA].state = "busy"
	d = Mod.Data({}, d)
	eq(d.bell.label, "Tell me when one opens")
	eq(d.bell.arg, "Undercity")
	eq(d.bell.on, false)
	Mod.Acts.watch("Undercity")
	d = Mod.Data({}, d)
	eq(d.bell.on, true, "the bell is on")
	eq(d.bell.label, "We'll tell you when one's online")
	W.drivers[MIA].state = "open"
	d = Mod.Data({}, d)
	eq(d.bell and d.bell.on, true, "and can be switched off while one is open")
	search(W, nil, "vex")
	d = Mod.Data({}, d)
	eq(d.title, "Matching drivers")
	eq(d.bell, nil, "no place, no bell")
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: the usual ride is the page's one button; a raid's summons go first", function()
	local w, _, W, Mod = rider({ drivers = true, usual = true })
	local d = Mod.Data()
	eq(d.main.mode, "usual")
	eq(d.main.label, "Ride again · Undercity · 50s")
	eq(d.main.arg, MIA)
	eq(d.usual.key, MIA)
	eq(d.usual.sub, "with Mia")
	W.RaidPull = W.RaidPull or {}
	W.UI.RaidHere = function() return { runner = "Rae", place = "Molten Core", summoners = { "A", "B" } } end
	d = Mod.Data({}, d)
	eq(d.main.mode, "raid", "asking the raid comes first")
	eq(d.main.label, "Summon me to Molten Core", "(3.0.0) the button says where to")
	eq(d.raid.title, "Get summoned to Molten Core")
	eq(d.raid.sub, "Rae runs summons · 2 Warlocks")
	eq(d.raid.cancel, nil)
	ok(d.usual, "the usual ride is still offered, as a card")
	W.UI.RaidHere = function() return { runner = "Rae", queued = true, position = 1 } end
	d = Mod.Data({}, d)
	eq(d.raid.title, "You're on the summon list")
	eq(d.raid.sub, "You're next")
	eq(d.raid.cancel.label, "Cancel request")
	eq(d.main.mode, "usual", "on the list already: the button is the usual ride's again")
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: a very low fare gets the big button only from the rider's own usual driver (two rides or more), and nobody says the place is empty", function()
	local w, _, W, Mod = rider({ drivers = true, usual = true })
	local rides = 1
	W.Usual = function() return { dest = "Undercity", driverKey = MIA, count = rides } end
	local was = W.DriverList.Quiet
	W.DriverList.Quiet = function(d) return d.key == MIA end
	local d = Mod.Data()
	eq(d.usual, nil, "no Ride again")
	eq(d.main, nil, "no gold button")
	eq(d.miss, nil, "somebody does drive there")
	local listed = false
	for _, x in ipairs(d.list) do listed = listed or x.key == MIA end
	ok(listed, "still in the list")
	eq(Mod.Acts.usual(MIA), false, "an old button opens nothing")
	rides = 2
	d = Mod.Data({}, d)
	eq(d.main and d.main.mode, "usual", "the rider's own driver: Ride again, with the fare as it is")
	eq(d.main.arg, MIA)
	W.DriverList.Quiet = was
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: nobody online has one clear button, a reason and a way to help", function()
	local w, _, W, Mod = rider()
	local d = Mod.Data()
	eq(d.title, "Ride")
	eq(d.nobody, true)
	eq(d.empty.title, "No drivers online")
	ok(d.empty.line:find("the moment they go online", 1, true), d.empty.line)
	eq(d.main.mode, "tell")
	eq(d.main.label, "Tell me when a driver opens")
	eq(d.main.arg, W.WATCH_ANY, "any driver") -- (24 Dec: until then the first capital that is not the one the rider stands in)
	eq(#d.more.items, 3, "pin a bounty, ping, why")
	eq(d.more.items[1].arg, "Undercity")
	eq(d.recruit, nil, "(3.0.0) nobody to tell, and so no line about it")
	W.UI.Share.Hears = function() return "GUILD" end
	d = Mod.Data({}, d)
	ok(d.recruit.line:find("Got a Warlock", 1, true) and d.recruit.tellTip, "a guild: the question with its button")
	Mod.Acts.watch(d.main.arg)
	d = Mod.Data({}, d)
	eq(d.main.on, true)
	eq(d.main.label, "We'll tell you when one's online")
	W.UI.RaidHere = function() return { runner = "Rae", place = "Molten Core" } end
	d = Mod.Data({}, d)
	eq(d.empty, nil, "with the raid's card the page is not empty")
	eq(d.main.mode, "raid")
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: a searched place nobody serves asks for a bounty, never for the place the rider stands in", function()
	local w, _, W, Mod = rider({ drivers = true })
	search(W, "Ratchet")
	local d = Mod.Data()
	eq(d.title, "Drivers to Ratchet")
	eq(d.empty.title, "Ask for a summon · Ratchet")
	eq(d.ask.place, "Ratchet")
	eq(d.main, nil, "the bounty has the page's button")
	eq(d.bell, nil, "(3.0.0) and no bell beside it: who asks is told too")
	eq(d.more, nil)
	eq(d.nobody, false, "there are drivers, only not there")
	eq(d.recruit, nil)
	search(W, "Orgrimmar")
	d = Mod.Data({}, d)
	eq(d.ask, nil, "no bounty for the place the rider is in")
	eq(d.empty.title, "No drivers to Orgrimmar yet")
	search(W, nil, "zzzz")
	d = Mod.Data({}, d)
	eq(d.empty.title, "No drivers match that")
	-- (3.0.0: the words are the trouble, not the drivers: nothing about waiting for one, and the button takes the words away)
	eq(d.empty.line, nil, "drivers are online")
	eq(d.main.label, "See all drivers")
	local text
	W.UI.SetSearch = function(t) text = t end
	eq(W.UI.Act(Mod, d.main.act, d.main.arg), true)
	eq(text, "")
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: what is true now stands over the drivers, the rest under them", function()
	local w, _, W, Mod = rider({ drivers = true })
	local d = Mod.Data()
	local o = d.order
	ok(has(o, "note") < has(o, "rows") and has(o, "raid") < has(o, "rows"), "news first")
	ok(has(o, "rows") < has(o, "foryou") and has(o, "rows") < has(o, "heard"), "extras last")
	-- (24 Dec: summons first throughout; until then Eats stood over the rows on a quiet page, and Explore while it had news)
	eq(has(o, "eats"), #o - 1, "Eats after everything about a summon")
	eq(has(o, "explore"), #o, "and Explore")
	search(W, "Undercity")
	d = Mod.Data({}, d)
	eq(has(d.order, "eats"), #d.order - 1, "during a search too")
	local n = 0
	for _, id in ipairs(d.order) do if id == "eats" then n = n + 1 end end
	eq(n, 1, "once")
	search(W, "Ratchet")
	d = Mod.Data({}, d)
	ok(has(d.order, "empty") < has(d.order, "ask") and has(d.order, "ask") < has(d.order, "heard"), "nobody there: what can still get a ride")
	eq(has(d.order, "rows"), nil, "no list without drivers")
	eq(has(d.order, "eats"), #d.order - 1, "and Eats last")
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: the player's own drive, and a usual place nobody drives to now", function()
	local w, r, W, Mod = rider({ drivers = true })
	W.Usual = function() return { dest = "Ratchet" } end
	local d = Mod.Data()
	eq(d.miss, "Your usual: Ratchet - nobody's there right now")
	search(W, "Undercity")
	eq(Mod.Data({}, d).miss, nil, "not during a search")
	search(W)
	W.DriverBeacon = function() return { state = "open", dest = "Undercity", price = 4000 } end
	d = Mod.Data({}, d)
	eq(d.own.title, "You're open as a driver")
	ok(d.own.sub:find("Undercity", 1, true), d.own.sub)
	eq(d.miss, nil, "a driver is not told about a missing ride")
	W.drivers = {}
	d = Mod.Data({}, d)
	eq(d.empty.title, "You're open as a driver", "alone on the network")
	eq(d.empty.own.act, "drive")
	eq(d.empty.more, nil)
	eq(d.main, nil, "no bell for a driver")
	eq(d.own, nil, "it is said once")
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: the raid's, the note's and the bounty's words, and nothing left over when they go", function()
	local w, _, W, Mod = rider({ drivers = true })
	W.ChannelNote = function() return "Another addon uses the channel." end
	W.UI.BountyMine = function() return { place = "Undercity", copper = 20000, untilAt = 1e12 } end
	local d = Mod.Data()
	eq(d.note, "Another addon uses the channel.")
	eq(d.bounty.title, "You asked for Undercity · 2g")
	ok(has(d.order, "eats") > has(d.order, "rows"), "with a bounty up Eats waits under the rows")
	W.ChannelNote, W.UI.BountyMine = function() return nil end, function() return nil end
	d = Mod.Data({}, d)
	eq(d.note, nil)
	eq(d.bounty, nil)
	eq(d.raid, nil)
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: twice in a row it is the same, and it hands out data only", function()
	for _, o in ipairs({ { drivers = true, usual = true }, {} }) do
		local w, _, _, Mod = rider(o)
		local a = Mod.Data()
		local once = dump(a)
		eq(dump(Mod.Data({}, a)), once, "asked again, nothing changed")
		local function look(v, path, seen)
			if type(v) ~= "table" or seen[v] then return end
			seen[v] = true
			ok(type(v.GetObjectType) ~= "function", path .. " is no frame")
			for k, x in pairs(v) do look(x, path .. "." .. tostring(k), seen) end
		end
		look(a, "data", {})
		T.clean(w)
	end
end)

test("v3 home acts: a driver who moved on opens nothing, and one bounty at a time", function()
	local w, _, W, Mod = rider({ drivers = true, usual = true })
	local shown, picked, said = {}, 0, {}
	W.UI.Show = function(screen, arg) shown[#shown + 1] = screen .. ":" .. tostring(arg) end
	W.UI.Refresh = function() end
	W.UI.Toast = function(text) said[#said + 1] = text end
	local wasPicked = W.UI.Picked
	W.UI.Picked = function(what) picked = picked + 1 eq(what, "request") end
	eq(Mod.Acts.usual(MIA), true)
	eq(shown[1], "confirm:" .. MIA)
	eq(picked, 1, "the player's click counts for the button on that page")
	W.drivers[MIA].dest = "Ratchet"
	eq(Mod.Acts.usual(MIA), false, "moved")
	eq(#shown, 1, "nothing opens")
	eq(picked, 1)
	W.UI.BountyMine = function() return { place = "Undercity", copper = 20000 } end
	eq(Mod.Acts.pin("Ratchet"), false)
	eq(said[1], "Ask for a summon: you already did.")
	W.UI.Picked = wasPicked
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 home data: no line about the OpenMap addon on the page, in either mode", function()
	local w, _, W, Mod = rider({ drivers = true })
	W.UI.HasOpenMap = function() return false end
	W.db.openMapHint = nil
	for _, advanced in ipairs({ true, false }) do
		W.SetAdvanced(advanced)
		for _, some in ipairs({ true, false }) do
			local was = W.drivers
			if not some then W.drivers = {} end
			local d = Mod.Data({})
			eq(d.openmap, nil)
			eq(has(d.order, "openmap"), nil)
			W.drivers = was
		end
	end
	T.clean(w)
end)

-- (3.0.4) Every channel refused the player: Wuber still looks for drivers in other ways, so the page says that, and nothing about channels. A wish
-- would reach nobody, so none is offered; the bell rings when a driver is found.
test("v3 home data: no channel lets Wuber in: the page is searching, says nothing of it and offers nothing that cannot work", function()
	local w, _, W, Mod = rider()
	local onNet = W.OnNetwork
	W.ChannelNote, W.OnNetwork = function() return nil, "refused" end, function() return false end
	W.UI.Share.Hears = function() return "GUILD" end
	for _, find in ipairs({ false, "Ratchet" }) do
		search(W, find or nil)
		local d = Mod.Data()
		eq(d.empty.title, "Searching...")
		eq(d.note, nil, "nothing is said of it")
		for _, k in ipairs({ "bell", "ask", "more", "recruit" }) do eq(d[k], nil, k) end
		eq(d.main and d.main.mode, "tell", "the bell")
	end
	W.ChannelNote, W.OnNetwork = function() return "It keeps trying.", "full" end, onNet
	search(W)
	local d = Mod.Data()
	eq(d.note, "It keeps trying.", "another trouble: a line over the page, as before")
	eq(d.empty.title, "No drivers online")
	T.clean(w)
end)

-- (3.0.0) A few seconds after the login nobody has been heard yet: that is not "nobody is online".
test("v3 home data: until Wuber has listened the page says Searching, never that nobody is there", function()
	local w, _, W, Mod = rider()
	local yet = true
	W.NotListenedYet = function() return yet end
	eq(Mod.Data().empty.title, "Searching...")
	yet = false
	eq(Mod.Data().empty.title, "No drivers online")
	T.clean(w)
end)

-- (3.0.0) A zone with one town in it: the page asked "Which town?" with one answer.
test("v3 home data: a zone with one town is that town, one with more asks which", function()
	local w, _, W, Mod = rider({ drivers = true })
	search(W, "Winterspring")
	local d = Mod.Data()
	eq(d.empty.title, "Ask for a summon · Everlook")
	W.UI.BountyMine = function() return { place = "Everlook", copper = 20000, untilAt = 1e12 } end
	eq(Mod.Data().empty.title, "Nobody summons to Everlook right now", "and what was asked for it is found again")
	T.clean(w)
end)
