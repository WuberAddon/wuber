-- Guard tests for Net.Clickers (2.5.0): lines no older clickers test protected (issue 238, the mutation audit).
-- Each test names the lines it guards. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- A Warlock driver ANA whose crew is short (2 of 3 in the group) and a Wuber player DAN (a Mage) elsewhere.
local function setup()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	return w, a, d
end

-- ANA's H messages over the channel as field lists, and how many were asks (A) and ends (E)
local function hs(w)
	local out, asks, ends = {}, 0, 0
	for _, e in ipairs(T.msgs(w, "H", ANA, "CHANNEL")) do
		if e.target == nil or type(e.target) == "number" then
			local f = T.fields(e)
			out[#out + 1] = f
			if f[3] == "A" then asks = asks + 1 elseif f[3] == "E" then ends = ends + 1 end
		end
	end
	return out, asks, ends
end

-- runs body with DR[name] (or W[name]) replaced by fn, then puts it back
local function with(tbl, name, fn, body)
	local real = tbl[name]
	tbl[name] = fn
	local okB, r = pcall(body)
	tbl[name] = real
	if not okB then error(r, 0) end
	return r
end

-- hear an H on client c as from name (the event's sender)
local function hear(c, name, f, chan)
	c.W.Mod("Net.Clickers").heard(name .. "-Realm", name, key(name), f, chan or "CHANNEL")
end
local function ask(place, need, fac, mins) return { "A", place or "Stratholme", "0", need or "2", fac or "H", mins or "30" } end
local function keys(list)
	local out = {}
	for i, r in ipairs(list) do out[i] = r.key end
	return table.concat(out, ",")
end

-- guards Wuber/Net/Clickers.lua:97, :98, :99, :100, :101, :102, :343
test("guards3 238 net 1: every reason not to ask; the tick ends an ask for off, class and captain, not for a ride", function()
	local w, a = setup()
	local DR, CL = a.W.Drive, a.W.Clickers
	local function why() return select(2, CL.CanAsk()) end
	eq(why(), nil, "a short-crewed captain Warlock in sell mode may ask")
	eq(with(DR, "Mode", function() return "raid" end, why), "off", "raid mode: off")
	eq(with(DR, "IsWarlock", function() return nil end, why), "class", "not known to be a Warlock")
	eq(with(DR, "IsCaptain", function() return false end, why), "captain", "not the captain")
	eq(with(DR, "CrewShort", function() return nil end, why), "crew", "not known to be short")
	eq(with(DR, "Busy", function() return true end, why), "ride", "a ride is going on")
	eq(with(DR, "NetBeacon", function() return {} end, why), "listed", "a beacon goes out")
	-- the tick: a ride only holds the ask; off, class and captain end it
	for _, c in ipairs({ { "Busy", true } }) do
		eq(CL.Ask(true), true, "asking")
		with(DR, c[1], function() return c[2] end, function() w:advance(3) end)
		eq(CL.Asking(), true, c[1] .. ": the ask is held, not ended")
		CL.Ask(false)
	end
	for _, c in ipairs({ { "IsWarlock", nil }, { "IsCaptain", false } }) do
		eq(CL.Ask(true), true, "asking")
		with(DR, c[1], function() return c[2] end, function() w:advance(3) end)
		eq(CL.Asking(), false, c[1] .. ": the tick ended the ask")
	end
	eq(CL.Ask(true), true, "asking")
	with(DR, "Mode", function() return "raid" end, function() w:advance(3) end)
	eq(CL.Asking(), false, "raid mode: the tick ended the ask")
	T.clean(w)
end)

-- guards Wuber/Net/Clickers.lua:122 (the 32-byte cut), :126, :133, :135
test("guards3 238 net 2: the ask carries a cleaned 32-byte place, a capped map id, need 1-2, and never goes with no faction", function()
	local w, a = setup()
	local DR, CL = a.W.Drive, a.W.Clickers
	with(a.W, "Faction", function() return "" end, function()
		eq(CL.Ask(true), true, "asking")
		w:advance(3)
		CL.Ask(false)
	end)
	local _, asks = hs(w)
	eq(asks, 0, "no faction: no ask goes out")
	local p = w:player(ANA)
	p.zone = "Under|city~" .. string.rep("z", 40)
	p.mapID = 12345678
	local here, need = DR.CrewHere, DR.CREW_NEED
	DR.CrewHere = function() return -5 end
	eq(CL.Ask(true), true, "asking")
	w:advance(3)
	local sent = hs(w)
	local f = sent[#sent]
	ok(f and f[3] == "A", "an ask went out")
	local place = f and f[4] or ""
	ok(not place:find("[|~]"), "no | or ~ in the place: " .. place)
	ok(#place <= 32 and #place > 0, "the place is 1-32 bytes: " .. #place)
	ok(tonumber(f and f[5]) and tonumber(f[5]) <= 999999, "the map id is capped: " .. tostring(f and f[5]))
	eq(f and f[6], "2", "need is at most 2")
	DR.CrewHere = function() return nil end
	DR.CREW_NEED = 2
	local short = DR.CrewShort
	DR.CrewShort = function() return true end
	w:advance(301)
	DR.CrewHere, DR.CREW_NEED, DR.CrewShort = here, need, short
	sent = hs(w)
	f = sent[#sent]
	eq(f and f[3], "A", "the second ask")
	eq(f and f[6], "1", "CrewHere unknown counts the Warlock alone: 2 - 1")
	T.clean(w)
end)

-- guards Wuber/Net/Clickers.lua:139, :146, :147, :149, :155, :172, :185, :340
test("guards3 238 net 3: the end message waits for an empty queue at most a minute; asks and ends keep a minute apart", function()
	local w, a = setup()
	local CL = a.W.Clickers
	local real = a.W.QueueLength
	local function queue(n) a.W.QueueLength = n == 0 and real or function() return n end end
	-- an ask that never went out sends no end
	queue(1)
	CL.Ask(true)
	w:advance(3)
	CL.Ask(false)
	queue(0)
	w:advance(70)
	local _, asks, ends = hs(w)
	eq(asks + ends, 0, "no ask went out: no end either")
	-- an ask, then off and on again while the queue is full: no end, and the next ask a minute after the first
	CL.Ask(true)
	w:advance(2)
	queue(1)
	CL.Ask(false)
	CL.Ask(true)
	queue(0)
	w:advance(30)
	_, asks, ends = hs(w)
	eq(asks, 1, "the second ask waits a minute after the first")
	eq(ends, 0, "asking again dropped the end that was waiting")
	w:advance(40)
	_, asks = hs(w)
	eq(asks, 2, "the second ask after the minute")
	-- the end waits while the queue holds anything, and goes once it is empty
	queue(1)
	CL.Ask(false)
	w:advance(10)
	_, _, ends = hs(w)
	eq(ends, 0, "no end while the queue is not empty")
	queue(0)
	w:advance(2)
	_, _, ends = hs(w)
	eq(ends, 1, "the end goes once the queue is empty")
	-- the end counts as a send: the next ask waits a minute after it
	CL.Ask(true)
	w:advance(55)
	_, asks = hs(w)
	eq(asks, 2, "no ask within a minute of the end")
	w:advance(10)
	_, asks = hs(w)
	eq(asks, 3, "the ask after the minute")
	-- an end that waits more than a minute is given up
	queue(1)
	CL.Ask(false)
	w:advance(70)
	queue(0)
	w:advance(5)
	_, _, ends = hs(w)
	eq(ends, 1, "an end that waited over a minute never goes")
	T.clean(w)
end)

-- guards Wuber/Net/Clickers.lua:173, :182
test("guards3 238 net 4: at most 6 asks even when sent more often; asking twice does not start the 30 minutes again", function()
	local w, a = setup()
	local CL = a.W.Clickers
	CL.LIMITS.EVERY = 120
	CL.Ask(true)
	w:advance(29 * 60)
	local _, asks = hs(w)
	eq(asks, 6, "six asks, never a seventh")
	CL.LIMITS.EVERY = 300
	CL.Ask(false)
	w:advance(70)
	eq(CL.Ask(true), true, "asking")
	w:advance(20 * 60)
	eq(CL.Ask(true), true, "asking again keeps the same ask")
	w:advance(11 * 60)
	eq(CL.Asking(), false, "the ask ended 30 minutes after it began")
	T.clean(w)
end)

-- guards Wuber/Net/Clickers.lua:200, :216, :229, :230, :231, :232, :244, :263, :266, :269, :283, :289, :290, :339, :361
test("guards3 238 net 5: board rules: clean place, need 1-2, row life, own and blocked senders, whispers, order, settings", function()
	local w, a, d = setup()
	local CL = d.W.Clickers
	local events = 0
	d.W.Listen("CLICKERS", function(what) if what == "board" then events = events + 1 end end)
	hear(d, "Ola One", ask("Strat|h~olme" .. string.rep("x", 40)))
	local r = CL.List()[1]
	ok(r and not r.place:find("[|~]") and #r.place <= 32, "the place is cleaned and cut: " .. tostring(r and r.place))
	hear(d, "Pat Two", ask("Stratholme", "3"))
	hear(d, "Pat Three", ask("Stratholme", "x"))
	hear(d, "Pat Four", ask(""))
	hear(d, "Pat Five", ask(), "WHISPER")
	d.W.db.drive = d.W.db.drive or {}
	d.W.db.drive.blocklist = { [key("Pat Six")] = true }
	hear(d, "Pat Six", ask())
	hear(a, ANA, ask())
	eq(#a.W.Clickers.List(), 0, "the player's own ask is not on its board")
	eq(keys(CL.List()), key("Ola One") .. "," .. key("Pat Two"), "need x, no place, a whisper and a blocked sender are dropped")
	eq(CL.List()[2].need, 2, "need 3 counts as 2")
	with(d.W, "Faction", function() return "" end, function() hear(d, "Pat Seven", ask()) end)
	eq(#CL.List(), 3, "own faction unknown: an ask of either faction counts")
	-- a row lives its minutes, at most 6
	hear(d, "Quick Row", ask("Stratholme", "1", "H", "2"))
	w:advance(5)
	hear(d, "Zed Late", ask())
	hear(d, "Abe Late", ask())
	local list = CL.List()
	eq(list[1].key, key("Abe Late"), "newest first; the same age by name")
	eq(list[2].key, key("Zed Late"), "then the other of the same age")
	eq(list[#list].key, key("Quick Row"), "the oldest last (the same age by name)")
	d.W.drivers[key("Zed Late")] = { state = "open" }
	eq(#CL.List(), 5, "a Warlock listed as an open driver is left out")
	d.W.drivers[key("Zed Late")] = nil
	d.W.Fire("SETTINGS", "clickersBoard")
	eq(#CL.List(), 6, "a settings event with the board on keeps the rows")
	events = 0
	w:advance(125)
	ok(events > 0, "the tick drops an expired row and says so")
	ok(not keys(CL.List()):find(key("Quick Row"), 1, true), "a 2-minute ask is gone after 2 minutes")
	w:advance(200)
	eq(#CL.List(), 5, "the other rows stay under 6 minutes")
	w:advance(40)
	eq(#CL.List(), 0, "every row goes 6 minutes after its last message")
	T.clean(w)
end)

-- guards Wuber/Net/Clickers.lua:157, :238, :242, :251, :254, :256, :271, :309, :310, :326
test("guards3 238 net 6: caps: the oldest row goes first, a sender counts once; 10 offers, one per sender a minute", function()
	local w, a, d = setup()
	local CL = d.W.Clickers
	hear(d, "Xan Repeat", ask())
	w:advance(61)
	hear(d, "Xan Repeat", ask())
	for i = 1, 19 do
		w:advance(1)
		hear(d, "Lock" .. string.char(64 + i), ask())
	end
	eq(#CL.List(), 20, "20 rows: a sender heard twice is one row")
	ok(keys(CL.List()):find(key("Xan Repeat"), 1, true), "the repeated sender is still there")
	w:advance(1)
	hear(d, "Yan New", ask())
	local all = keys(CL.List())
	eq(#CL.List(), 20, "still 20")
	ok(not all:find(key("Xan Repeat"), 1, true), "the oldest row made room")
	ok(all:find(key("LockS"), 1, true) and all:find(key("Yan New"), 1, true), "the newest rows stay")
	-- an offer that cannot be sent is not counted
	local calls = 0
	with(d.W, "SendTo", function() calls = calls + 1 return nil end, function()
		local okO, why = CL.Offer(key("Yan New"))
		eq(okO, false, "the whisper did not go")
		eq(why, "send", "why")
	end)
	eq(CL.Offered(key("Yan New")), false, "not offered")
	with(d.W, "Faction", function() return "" end, function()
		eq((CL.Offer(key("Yan New"))), false, "no faction: no offer")
	end)
	eq(calls, 1, "no whisper with no faction")
	-- the Warlock's offers
	local W = a.W
	W.Clickers.Ask(true)
	local offer = { "O", "H" }
	hear(a, "Xan Repeat", offer, "WHISPER")
	w:advance(1)
	hear(a, "Yan New", offer, "WHISPER")
	w:advance(1)
	hear(a, "Xan Repeat", offer, "WHISPER")
	local function okeys() return keys(W.Clickers.Offers()) end
	eq(okeys(), key("Xan Repeat") .. "," .. key("Yan New"), "a second offer within the minute is not counted")
	w:advance(61)
	hear(a, "Xan Repeat", offer, "WHISPER")
	eq(okeys(), key("Yan New") .. "," .. key("Xan Repeat"), "after the minute it moves to the end, once")
	hear(a, "Zoe Channel", offer, "CHANNEL")
	eq(#W.Clickers.Offers(), 2, "an offer over the channel is not counted")
	for i = 1, 10 do hear(a, "Off" .. string.char(64 + i), offer, "WHISPER") end
	local list = W.Clickers.Offers()
	eq(#list, 10, "10 offers at most")
	eq(list[1].key, key("OffA"), "the oldest went first")
	eq(W.Clickers.DropOffer(key("OffA")), true, "dropped")
	eq(#W.Clickers.Offers(), 9, "one fewer")
	W.Clickers.Ask(false)
	eq(#W.Clickers.Offers(), 0, "the ask ended: no offers kept")
	T.clean(w)
end)
