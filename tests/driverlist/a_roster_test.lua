-- Driver list, Build A: the rider's sorted and filtered roster, the places a driver was last heard at, and the 48-hour place counts.
-- Loaded by tests/run.lua with its helper table T (tests/driverlist/ is found by name, no line needed there).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

local BASE = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.3.4-dev", "", "0", "1", "", "1" }
-- a D from name; o: dest, price, state, queue, seats, starter ("0" = not on the starter list)
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	return w, r
end

test("driver list A: Sorted(price) is W.DriversSorted exactly", function()
	local w, r = rider()
	beacon(w, "Cee Three", { price = 9000 })
	beacon(w, "Aye One", { price = 5000 })
	beacon(w, "Bee Two", { price = 7000, state = "busy", queue = 2 })
	beacon(w, "Dee Four", { price = 5000, state = "paused" })
	local want = r.W.DriversSorted()
	local got = r.W.DriverList.Sorted("price")
	eq(#got, 4, "four drivers")
	eq(names(got), names(want), "the same order")
	eq(names(r.W.DriverList.Sorted(nil)), names(want), "no order given: the same")
	for i = 1, 4 do ok(got[i] == want[i], "the very same table " .. i) end
	T.clean(w)
end)

test("driver list A: Sorted(ready): open first, then busy by queue, then paused; price breaks ties", function()
	local w, r = rider()
	beacon(w, "Pau Cheap", { price = 5000, state = "paused" })
	beacon(w, "Busy Long", { price = 5000, state = "busy", queue = 5 })
	beacon(w, "Busy Short", { price = 9000, state = "busy", queue = 1 })
	beacon(w, "Open Dear", { price = 9000 })
	beacon(w, "Open Cheap", { price = 5000 })
	beacon(w, "Pau Dear", { price = 8000, state = "paused" })
	eq(names(r.W.DriverList.Sorted("ready")), "Open Cheap,Open Dear,Busy Short,Busy Long,Pau Cheap,Pau Dear", "ready order")
	-- (4.2.1: among equal fares each rider has an order of their own, W.TieRank)
	local function turns(...)
		local l = { ... }
		table.sort(l, function(a, b) return r.W.TieRank(r.W.Key(a)) < r.W.TieRank(r.W.Key(b)) end)
		return table.concat(l, ",")
	end
	eq(names(r.W.DriverList.Sorted("price")), turns("Busy Long", "Open Cheap", "Pau Cheap") .. ",Pau Dear," .. turns("Busy Short", "Open Dear"), "price order is untouched")
	T.clean(w)
end)

test("driver list A: FreeOnly: open, nobody waiting, seats left; Sorted takes a filter", function()
	local w, r = rider()
	beacon(w, "Free One", { price = 5000 })
	beacon(w, "Busy One", { price = 5000, state = "busy", queue = 2 })
	beacon(w, "Wait One", { price = 5000, queue = 3 })
	beacon(w, "Full One", { price = 5000, seats = 0 })
	beacon(w, "Pause One", { price = 5000, state = "paused" })
	local DL = r.W.DriverList
	eq(DL.FreeOnly(r.W.drivers["free one"]), true, "free")
	for _, k in ipairs({ "busy one", "wait one", "full one", "pause one" }) do eq(DL.FreeOnly(r.W.drivers[k]), false, k) end
	eq(DL.FreeOnly(nil), false, "nothing")
	eq(names(DL.Sorted("price", { free = true })), "Free One", "free only")
	eq(names(DL.Sorted("ready", function(d) return d.state == "busy" end)), "Busy One", "a function filter")
	eq(#DL.Sorted("price", {}), 5, "an empty filter keeps all")
	eq(#DL.Sorted("ready"), 5, "no filter keeps all")
	T.clean(w)
end)

test("driver list A: seenDrivers keeps the known place a driver was last heard at", function()
	local w, r = rider()
	beacon(w, "Place One", { dest = "Orgrimmar" })
	local s = r.W.db.seenDrivers["place one"]
	ok(s, "control: remembered")
	eq(s.place, "Orgrimmar", "the place")
	beacon(w, "Place One", { dest = "Nowhere Land Xyz" })
	eq(r.W.db.seenDrivers["place one"].place, nil, "an unknown place is not kept")
	T.clean(w)
end)

-- age an entry: seconds ago
local function seenAgo(r, key, secs)
	r.W.db.seenDrivers[key].at = r.env.time() - secs
end

test("driver list A: RecentPlaces: 48 hours, 2 or more drivers a place, no unlisted, no entries without a place, at most 3", function()
	local w, r = rider()
	local DL = r.W.DriverList
	eq(#DL.RecentPlaces(r.env.time()), 0, "nobody seen: nothing")
	beacon(w, "Org One", { dest = "Orgrimmar" })
	eq(#DL.RecentPlaces(r.env.time()), 0, "one driver at a place: not shown")
	beacon(w, "Org Two", { dest = "Orgrimmar" })
	beacon(w, "Org Three", { dest = "Orgrimmar" })
	beacon(w, "Und One", { dest = "Undercity" })
	beacon(w, "Und Two", { dest = "Undercity" })
	local list = DL.RecentPlaces(r.env.time())
	eq(#list, 2, "two places")
	eq(list[1].place, "Orgrimmar", "most first")
	eq(list[1].count, 3, "three drivers")
	eq(list[2].place, "Undercity", "then the next")
	eq(list[2].count, 2)
	-- older than 48 hours: not counted
	seenAgo(r, "und two", 49 * 3600)
	list = DL.RecentPlaces(r.env.time())
	eq(#list, 1, "Undercity falls to one driver")
	seenAgo(r, "und two", 47 * 3600)
	eq(#DL.RecentPlaces(r.env.time()), 2, "47 hours: counted again")
	-- opted out of the starter list (field 16 "0"): not counted
	beacon(w, "Und Two", { dest = "Undercity", starter = "0" })
	seenAgo(r, "und two", 60)
	eq(#DL.RecentPlaces(r.env.time()), 1, "an opted-out driver is not counted")
	beacon(w, "Und Two", { dest = "Undercity" })
	eq(#DL.RecentPlaces(r.env.time()), 2, "listed again: counted")
	-- an old entry with no place: not counted
	r.W.db.seenDrivers["und one"].place = nil
	eq(#DL.RecentPlaces(r.env.time()), 1, "no place: not counted")
	-- at most 3 places
	for _, p in ipairs({ "Stormwind City", "Ironforge", "Thunder Bluff", "Booty Bay" }) do
		beacon(w, p .. " A", { dest = p })
		beacon(w, p .. " B", { dest = p })
	end
	local many = DL.RecentPlaces(r.env.time())
	eq(#many, 3, "never more than 3")
	eq(many[1].place, "Orgrimmar", "the biggest first")
	for _, e in ipairs(many) do ok(e.count >= 2, "a count of 2 or more") end
	-- no names or times in what it returns
	for _, e in ipairs(many) do for k in pairs(e) do ok(k == "place" or k == "count", "only place and count: " .. k) end end
	T.clean(w)
end)

test("driver list A: sending nothing: the roster and counts send no message and save nothing new", function()
	local w, r = rider()
	beacon(w, "Org One", { dest = "Orgrimmar" })
	beacon(w, "Org Two", { dest = "Orgrimmar" })
	local sent = #w.addonLog
	r.W.DriverList.Sorted("ready", { free = true })
	r.W.DriverList.RecentPlaces(r.env.time())
	eq(#w.addonLog, sent, "no addon message")
	T.clean(w)
end)
