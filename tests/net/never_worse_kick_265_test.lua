-- 2.6.5, the never-worse grid's kickdriver cell: drivers kicked from the faction's place 1 and place 2 lock-skip both
-- (Net.Channels' lock ladder) and settle on 3 and 4. A new rider with no voice and no saved name falls back to place 1
-- (ChannelSlots riderPlaces), where only her own echo comes back. Her cold Q, back on both tries with no driver's D on that
-- name, has her look ahead at the next names from her second slot (coldNod, lookStart), where she hears them. Bar: one
-- listed within 45 s (2.6.4: 3 s).
local T = ...
local test, ok = T.test, T.ok
local TESTCHAR = T.TESTCHAR

local function chan(c) return c.W.Mod("Net.Channels") end
local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end
local function names(c)
	local out = {}
	for _, ch in ipairs(c.player.channels) do out[#out + 1] = ch.index .. "." .. ch.name .. (ch.pending and "?" or "") end
	return table.concat(out, " ")
end
local function listed(r, list)
	local n = 0
	for _, d in ipairs(list) do if r.W.drivers[r.W.Key(d.player.name)] then n = n + 1 end end
	return n
end
local function slotWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

-- A returning rider has a saved place 1 (she last heard a driver there, an hour ago): she looks ahead as a new rider does.
local function findKicked(savedPlace1)
	local w = slotWorld(1)
	local drivers = {}
	for i, n in ipairs({ "Bran Ashvale", "Corv Ashvale", "Dusk Ashvale" }) do
		drivers[i] = T.driver(w, n)
		T.goOnline(drivers[i])
	end
	local C = chan(drivers[1])
	ok(until_(w, 60, function() return drivers[1].W.CHANNEL == C.Name(1) end) ~= nil, "setup: drivers on place 1 (" .. names(drivers[1]) .. ")")
	-- (as the grid's kickdriver cell: each driver is kicked, with the notice, from the first name of ours she holds, twice)
	for _ = 1, 2 do
		for _, d in ipairs(drivers) do
			for _, ch in ipairs(d.player.channels) do
				if chan(d).isName(ch.name) and not ch.pending then w:kickFromChannel(ch.name, d, { notice = true, by = "Squat Troll" }) break end
			end
		end
		w:advance(5)
	end
	ok(until_(w, 120, function() local l = drivers[1].W.CHANNEL return l ~= C.Name(1) and l ~= C.Name(2) and drivers[1].W.OnNetwork() end) ~= nil,
		"setup: drivers walked past places 1 and 2 (" .. names(drivers[1]) .. ")")
	local r = T.rider(w, TESTCHAR)
	if savedPlace1 then
		local s = chan(r).state()
		s.heardLive, s.heardAt = chan(r).Name(1), chan(r).clock() - 3600
	end
	r.W.UI.Show("home")
	local at = until_(w, 45, function() return listed(r, drivers) > 0 end)
	ok(at ~= nil, "a driver listed within 45 s (" .. tostring(at) .. " s; rider: " .. names(r) .. "; driver: " .. names(drivers[1]) .. ")")
	T.clean(w)
	return at
end

test("never worse 265: drivers kicked off place 1 and 2; a new rider still lists one within 45 s (2.6.4: 3 s)", function()
	findKicked(false)
end)

-- (one test for both: the suite runs tests in shards, so one test cannot read another's time)
test("never worse 270: drivers kicked off place 1 and 2; a returning rider with a saved place 1 lists one as soon as a new rider", function()
	local new, back = findKicked(false), findKicked(true)
	ok(new ~= nil and back ~= nil and back <= new + 2, "returning rider " .. tostring(back) .. " s, new rider " .. tostring(new) .. " s")
end)
