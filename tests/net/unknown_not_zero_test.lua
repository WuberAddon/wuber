-- (2.7.3 hunt) Unknown is not zero: a value the client never heard must not read as a real one.
--   A driver's own D whose seats field (9) is empty or garbled: seats unknown (nil), never 0 = "Group full"; "0" stays 0.
--   A driver addon on WuberAPI whose beacon gives no seats: its D carries an empty field 9 and riders read it as unknown.
-- lua5.1 tests/run.lua "unknown not zero"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function fields(overrides)
	local f = { "Ratchet", "1413", "620", "380", "10000", "", "open", "1", "3", "A", "2.7.3", "", "0", "0", "", "1" }
	for k, v in pairs(overrides or {}) do f[k] = v end
	return f
end

test("unknown not zero: a D with an empty or garbled seats field leaves seats unknown, never Group full; 0 stays full", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance" })
	local W = r.W
	local Beacons = W.Mod("Net.Beacons")
	local cases = { { "Ann Blank", "" }, { "Bea Garbled", "x" }, { "Cid Full", "0" }, { "Dee Room", "2" } }
	for _, c in ipairs(cases) do
		Beacons.heardBeacon(c[1], c[1], W.Key(c[1]), fields({ [9] = c[2] }), "2", "CHANNEL", false)
	end
	local function d(name) return W.drivers[W.Key(name)] end
	ok(d("Ann Blank") and d("Bea Garbled") and d("Cid Full") and d("Dee Room"), "control: all four are listed")
	eq(d("Ann Blank") and d("Ann Blank").seats, nil, "an empty seats field is unknown, not 0")
	eq(d("Bea Garbled") and d("Bea Garbled").seats, nil, "a garbled seats field is unknown, not 0")
	eq(d("Cid Full") and d("Cid Full").seats, 0, "the driver's own 0 is a full group")
	eq(d("Dee Room") and d("Dee Room").seats, 2, "the driver's own 2")
	ok(W.DriverList.FreeOnly(d("Ann Blank")), "unknown seats pass Open now")
	ok(not W.DriverList.FreeOnly(d("Cid Full")), "a full group does not")
	eq(W.UI.Driver(W.Key("Ann Blank")).seats, nil, "the screens' view keeps the seats unknown")
	T.clean(w)
end)

test("unknown not zero: a WuberAPI driver addon that gives no seats is not Group full for riders", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	local nm = "Oth Addon"
	local dc = w:addClient(nm, { spot = "Ratchet", class = "WARLOCK", shards = 10 })
	dc.env.WuberAPI.SetDriver({ name = "Other Rides", beacon = function() return { dest = "Ratchet", price = 7000, state = "open" } end,
		onRequest = function() end, onCancel = function() end, onRating = function() end })
	local b = dc.W.DriverBeacon()
	ok(b ~= nil, "control: the addon's beacon is read")
	eq(b and b.seats, nil, "no seats given: unknown, not 0")
	local args = { dc.W.Mod("Net.Beacons").beaconArgs(b) }
	eq(args[9] == nil and "" or tostring(args[9]), "", "field 9 of its D is empty")
	local seats = 3
	dc.env.WuberAPI.SetDriver({ name = "Other Rides", beacon = function() return { dest = "Ratchet", price = 7000, state = "open", seats = seats } end,
		onRequest = function() end, onCancel = function() end, onRating = function() end })
	eq(dc.W.DriverBeacon().seats, 3, "control: seats the addon gives still go out")
	seats = 0
	eq(dc.W.DriverBeacon().seats, 0, "and its 0 is a full group")
	-- a rider hearing the D with field 9 empty
	dc.env.WuberAPI.SetDriver({ name = "Other Rides", beacon = function() return { dest = "Ratchet", price = 7000, state = "open" } end,
		onRequest = function() end, onCancel = function() end, onRating = function() end })
	local f = { dc.W.Mod("Net.Beacons").beaconArgs(dc.W.DriverBeacon()) }
	for i = 1, 16 do if f[i] == nil then f[i] = "" else f[i] = tostring(f[i]) end end
	r.W.Mod("Net.Beacons").heardBeacon(nm, nm, r.W.Key(nm), f, "2", "CHANNEL", false)
	local d = r.W.drivers[r.W.Key(nm)]
	ok(d ~= nil, "control: the rider lists the addon's driver")
	eq(d and d.seats, nil, "the rider reads its seats as unknown")
	ok(d and r.W.DriverList.FreeOnly(d), "and it is in Open now")
	T.clean(w)
end)
