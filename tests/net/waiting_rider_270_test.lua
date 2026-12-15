-- A rider who opens her window on a realm with NO driver online stays on her faction's first name, where a driver who
-- then starts her shift is heard at once. She used to leave it about 30 s after her window opened and cycle through
-- places 2 to 4 (a driver was then listed 44 to 119 s late). Now she looks at those places from her second slot and
-- never leaves the first; drivers kicked off places 1 and 2 are still found (never_worse_kick_265_test.lua).
local T = ...
local test, ok = T.test, T.ok
local TESTCHAR = T.TESTCHAR

local function chan(c) return c.W.Mod("Net.Channels") end
local function slots(c) return c.W.Mod("Net.ChannelSlots") end
local function names(c)
	local out = {}
	for _, ch in ipairs(c.player.channels) do
		if chan(c).isName(ch.name) or ch.name:lower() == "wubernet" then out[#out + 1] = ch.index .. "." .. ch.name .. (ch.pending and "?" or "") end
	end
	return table.concat(out, " ")
end
local function stats(c)
	local x = slots(c).status().stats
	return string.format("joins %d leaves %d coldAsks %d steps %d riderOldQ %d", x.joins or -1, x.leaves or -1, x.coldAsks or -1, x.steps or -1, x.riderOldQ or -1)
end
local function slotWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end
local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

for _, wait in ipairs({ 25, 60, 100, 120, 140, 185 }) do
	test("waiting rider 2.7.0: " .. wait .. " s alone on an empty realm, then a driver opens on place 1: listed within 15 s", function()
		local w = slotWorld(7)
		local d = T.driver(w, "Bran Ashvale", { netOnly = true })
		local r = T.rider(w, TESTCHAR)
		T.settle(w, 40)
		r.W.UI.Show("home")
		w:advance(wait)
		local before, st = names(r), stats(r)
		d.W.SetDriving(true)
		local at = until_(w, 240, function() return r.W.drivers[r.W.Key(d.player.name)] ~= nil end)
		ok(at ~= nil and at <= 15, "listed " .. tostring(at) .. " s after the driver opened (rider was in: " .. before .. "; " .. st
			.. "; driver in: " .. names(d) .. ")")
		T.clean(w)
	end)
end

test("waiting rider 2.7.0: 10 minutes alone on an empty realm: on place 1 throughout, one look ahead, 13 questions and 4 leaves at most", function()
	local w = slotWorld(9)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	r.W.UI.Show("home")
	local away = 0
	for _ = 1, 600 do
		w:advance(1)
		if r.W.CHANNEL ~= chan(r).Name(1) then away = away + 1 end
	end
	local x = slots(r).status().stats
	-- (before the walk: 10 cold asks, 0 leaves; the look ahead adds 3 questions, and leaving WuberNet and the 3 names)
	ok(away == 0, "seconds off place 1: " .. away .. " (rider in: " .. names(r) .. ")")
	ok((x.coldAsks or 0) + (x.lookAsks or 0) <= 13 and (x.lookAsks or 0) <= 3 and (x.leaves or 0) <= 4,
		stats(r) .. " lookAsks " .. tostring(x.lookAsks) .. " in 600 s (rider in: " .. names(r) .. ")")
	T.clean(w)
end)
