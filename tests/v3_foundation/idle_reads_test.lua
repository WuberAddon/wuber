-- tests/v3_foundation/idle_reads_test.lua: what a waiting driver's Wuber asks again and again costs little, and says the same
-- (Core/Places.lua W.DestHere, Net/Channels.lua status(brief) and atLimit; the cost itself: tests/speed/longrun_mem_driver_test.lua).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("idle reads: the kept spot follows the player: another town, another map and back", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	local reads = 0
	local real = W.WorldPos
	W.WorldPos = function(...) reads = reads + 1 return real(...) end
	local names = {}
	for name in pairs(T.H.SPOTS) do names[#names + 1] = name end
	table.sort(names)
	local first, places = {}, {}
	for _, spot in ipairs(names) do
		w:move(T.TESTCHAR, spot)
		first[spot] = W.DestHere()
		places[first[spot]] = true
	end
	local n = 0
	for _ in pairs(places) do n = n + 1 end
	ok(n >= 5, "control: the spots are different places: " .. n)
	for i = #names, 1, -1 do -- (the other way round: another spot was kept before each)
		w:move(T.TESTCHAR, names[i])
		eq(W.DestHere(), first[names[i]], "the same place as the first time at " .. names[i])
		local before = reads
		for _ = 1, 20 do eq(W.DestHere(), first[names[i]], "standing still at " .. names[i]) end
		eq(reads, before, "the position is not worked out again while standing still at " .. names[i])
	end
	ok(reads > 0, "control: some of the spots needed the world position")
	W.WorldPos = real
	T.clean(w)
end)

test("idle reads: the short channel status says what the whole one says", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(30)
	local W = d.W
	local C = W.Mod("Net.Channels")
	local function same(when)
		local all, short = W.ChannelStatus(), W.ChannelStatus(true)
		for _, k in ipairs({ "live", "inDoubt", "resting", "paused", "pausedUntil" }) do eq(short[k], all[k], when .. ": " .. k) end
		eq(W.ChannelStatus(true), short, "one table, used again")
	end
	same("open")
	local n = 0
	local list = { d.env.GetChannelList() }
	for i = 2, #list, 3 do if type(list[i]) == "string" then n = n + 1 end end
	ok(n > 0, "control: the driver is in channels")
	local limit = C.limit
	C.limit = function() return n end
	eq(C.atLimit(), true, "as many channels as may be")
	C.limit = function() return n + 1 end
	eq(C.atLimit(), false, "room for one more")
	C.limit = limit
	T.clean(w)
end)
