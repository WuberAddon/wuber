-- 2.9.6, the look round (Net.ChannelSlots K.FEW). A game channel belongs to whoever made it: on a realm where one driver holds the
-- channel's first name and lets nobody else stay, the others drive on the next names. A new rider who lists only that driver looks
-- at three names more, one short question on each, and finds them. With drivers enough on her own name she never does.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 first name"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local RIDER, HOLDER = T.TESTCHAR, "Max Holder"

local function chan(c) return c.W.Mod("Net.Channels") end
local function slots(c) return c.W.Mod("Net.ChannelSlots") end
local function stops(c) return c.W.Mod("Net.ChannelSpread") end -- (2.9.9: tests/v297/spread_test.lua)
local function lists(r, list)
	local n = 0
	for _, d in ipairs(list) do if r.W.drivers[r.W.Key(d.player.name)] then n = n + 1 end end
	return n
end
local function until_(w, limit, fn)
	for s = 1, limit do
		w:advance(1)
		if fn() then return s end
	end
end
-- the rider's own questions on the channels, and the joins she made
local function watch(w, r)
	local seen = { from = #w.addonLog, joins = 0 }
	for _, fn in ipairs({ "JoinChannelByName", "JoinTemporaryChannel", "JoinPermanentChannel" }) do
		local real = r.env[fn]
		if real then r.env[fn] = function(...) seen.joins = seen.joins + 1 return real(...) end end
	end
	function seen.asks()
		local n = 0
		for i = seen.from + 1, #w.addonLog do
			local m = w.addonLog[i]
			if m.from == RIDER and m.chatType ~= "WHISPER" then n = n + 1 end
		end
		return n
	end
	return seen
end

-- a driver's open sign that names place i of the walk as theirs
local function sign(r, i)
	local f = {}
	for k = 1, 34 do f[k] = "" end
	f[1], f[2], f[3], f[4], f[5], f[7] = "Ratchet", "1413", "500", "500", "90000", "open"
	f[8], f[9], f[11], f[13], f[14], f[16], f[27] = "1", "4", r.W.VERSION, "0", "1", "1", tostring(i)
	return "D~1~" .. table.concat(f, "~")
end

-- count drivers who opened; held: how many names from the first on the holder keeps to himself (0: none, and no holder);
-- with: how many more stay with him there
local function realm(seed, count, held, with)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local out, drivers, his = {}, {}, {}
	local holder
	if held > 0 then
		holder = T.driver(w, HOLDER)
		his[1] = holder
		for i = 1, with or 0 do his[#his + 1] = T.driver(w, "With" .. string.char(96 + i) .. " Holder") end
		local quiet, send = {}, w.sendAddon
		for _, c in ipairs(his) do
			T.goOnline(c, { price = 90000 })
			quiet[c] = true
		end
		w.sendAddon = function(self, c, prefix, text, ...) -- (they say their own open sign and name no other driver to anybody)
			if quiet[c] and prefix == "WUBER" and not tostring(text):find("^D~") then return 0 end
			return send(self, c, prefix, text, ...)
		end
		w:advance(30)
		for i = 1, held do w:disableChannel(chan(holder).Name(i), function(c) return out[c] == true end) end
	end
	for i = 1, count do
		drivers[i] = T.driver(w, "Dri" .. string.char(96 + i) .. " Ashvale")
		T.goOnline(drivers[i], { price = 20000 + i * 100, wait = 0.5 })
	end
	local function keep() -- (whoever is on one of his names is put out of it)
		for _, d in ipairs(drivers) do
			if d.W.OnNetwork() then out[d] = true end
			for i = 1, out[d] and held or 0 do
				local name = chan(holder).Name(i)
				for _, ch in ipairs(d.player.channels) do
					if ch.name:lower() == name:lower() and not ch.pending and not ch.deaf then w:kickFromChannel(name, d, { stuck = 30 }) break end
				end
			end
		end
	end
	if held > 0 then -- (from now on, every 10 s)
		local real, since = w.advance, 0
		w.advance = function(self, seconds)
			while seconds > 0 do
				local step = math.min(seconds, 10 - since)
				real(self, step)
				seconds, since = seconds - step, since + step
				if since >= 10 then since = 0 keep() end
			end
		end
	end
	w:advance(held > 0 and 480 or 200) -- (drivers kept off a name need a few minutes to settle on the next)
	return w, drivers, his
end

local function newRider(w)
	local r = T.rider(w, RIDER)
	local seen = watch(w, r)
	r.W.UI.Show("home")
	return r, seen
end

test("296 first name: one driver keeps it to himself: a new rider lists the others within a minute, and keeps them", function()
	local w, drivers = realm(5, 8, 1)
	local r = newRider(w)
	local s = until_(w, 60, function() return lists(r, drivers) == 8 end)
	ok(s, "all eight within 60 s, not " .. lists(r, drivers) .. " (she is on " .. tostring(r.W.CHANNEL) .. ")")
	w:advance(300)
	eq(lists(r, drivers), 8, "and they stay listed")
	T.clean(w)
end)

test("296 first name: the same with three more of his there, and with the first five names his", function()
	for _, c in ipairs({ { 1, 3 }, { 5, 0 } }) do
		local w, drivers = realm(5, 8, c[1], c[2])
		local r = newRider(w)
		local s = until_(w, 90, function() return lists(r, drivers) == 8 end)
		ok(s, c[1] .. " names, " .. c[2] .. " more: all eight within 90 s, not " .. lists(r, drivers) .. " (they are on " .. drivers[1].W.CHANNEL .. ")")
		T.clean(w)
	end
end)

test("296 first name: nine names are his: her next look round goes on where the last one ended", function()
	local w, drivers = realm(5, 6, 9)
	local r = newRider(w)
	stops(r).on = function() return false end -- (the look rounds alone: with 2.9.9's stops she has all six before her second round)
	local s = until_(w, 270, function() return lists(r, drivers) == 6 end)
	ok(s, "all six within 270 s, not " .. lists(r, drivers) .. " (they are on " .. drivers[1].W.CHANNEL .. ")")
	eq(slots(r).status().stats.looks, 2, "in her second round")
	T.clean(w)
end)

test("296 first name: a driver who names a far place does not keep a new rider off the first name's drivers", function()
	local w, drivers = realm(5, 8, 0)
	w:addBot(HOLDER, { spot = "Orgrimmar", class = "WARLOCK" })
	local r = newRider(w)
	r.W.Mod("Net.Base").fb.qAt[r.W.Key(HOLDER)] = w.time -- (she asked him: his is the first word she hears)
	w:inject(HOLDER, sign(r, 40), "WHISPER", r)
	eq(slots(r).liveFrom(), 40, "setup: he sends her to place 40")
	local s = until_(w, 90, function() return lists(r, drivers) == 8 end)
	ok(s, "all eight within 90 s, not " .. lists(r, drivers) .. " (she is on " .. tostring(r.W.CHANNEL) .. ")")
	T.clean(w)
end)

test("296 first name: with drivers enough on her own name she looks nowhere else", function()
	-- (with just K.FEW of them the last one can be heard after the first look: one round then, and no more once she has heard all;
	-- which of the two depends on the machine's random numbers)
	for n, rounds in pairs({ [5] = 1, [8] = 0, [12] = 0 }) do
		local w, drivers = realm(5, n, 0)
		local r, seen = newRider(w)
		w:advance(300)
		eq(lists(r, drivers), n, "setup: all listed")
		local looks = slots(r).status().stats.looks
		ok(looks <= rounds, n .. " drivers: at most " .. rounds .. " look rounds, not " .. looks)
		-- (2.9.9: and with no ride after 90 s ten questions on stops, once in ten minutes; counted apart)
		local there = stops(r).status().stats.asks
		ok(there <= 10, n .. " drivers: at most ten questions on stops, not " .. there)
		ok(seen.asks() - there <= 3 + 4 * looks, n .. " drivers: at most her first questions and the round's, not " .. (seen.asks() - there))
		T.clean(w)
	end
end)

test("296 first name: a quiet realm: three short questions a round, on names nobody is on, and she keeps her one driver", function()
	local asks, joins = {}, {}
	for i, few in ipairs({ 0, 5 }) do
		local w, drivers = realm(5, 1, 0)
		local r, seen = newRider(w)
		slots(r).K.FEW = few == 0 and 0 or slots(r).K.FEW
		w:advance(170)
		eq(slots(r).status().stats.looks, few == 0 and 0 or 1, "rounds in three minutes")
		eq(lists(r, drivers), 1, "her driver is listed")
		asks[i], joins[i] = seen.asks(), seen.joins
		w:advance(1800)
		ok(slots(r).status().stats.looks <= 3, "nine names in all, then no more for an hour")
		eq(lists(r, drivers), 1, "her driver is still listed")
		eq(r.W.CHANNEL:lower(), chan(r).Name(1):lower(), "and she is on the first name")
		T.clean(w)
	end
	ok(asks[2] - asks[1] <= 4, "three questions, and one more as she is back on WuberNet, not " .. (asks[2] - asks[1]))
	ok(joins[2] - joins[1] <= 4, "and four joins, not " .. (joins[2] - joins[1]))
end)

test("296 first name: no look round on a ride, nor with room for one Wuber name only", function()
	local w, drivers = realm(5, 1, 0)
	local r = newRider(w)
	ok(until_(w, 12, function() return lists(r, drivers) == 1 end), "setup: her driver is listed")
	ok(r.W.RequestRide(r.W.Key(drivers[1].player.name)), "setup: requested")
	w:advance(20)
	ok(r.W.RideActive(), "setup: the ride is on")
	eq(slots(r).status().stats.looks, 0, "she has her driver")
	T.clean(w)
	w = realm(5, 1, 0)
	r = newRider(w)
	slots(r).riderFree = function() return 1 end
	w:advance(60)
	eq(slots(r).status().stats.looks, 0, "her one name stays")
	T.clean(w)
end)

test("296 first name: voices on the second name do not cost her the first name's driver", function()
	local w, drivers = realm(5, 1, 0)
	local r = T.rider(w, RIDER)
	local theirs = {}
	for i = 1, 3 do theirs[i] = "With" .. string.char(96 + i) .. " Holder" w:addBot(theirs[i], { spot = "Orgrimmar", class = "WARLOCK" }) end
	r.W.UI.Show("home")
	for s = 1, 1500 do
		w:advance(1)
		if s >= 25 and s % 60 == 25 then for _, n in ipairs(theirs) do w:inject(n, sign(r, 2), "WHISPER", r) end end
		if s % 100 == 0 then eq(lists(r, drivers), 1, "her driver is listed after " .. s .. " s (she is on " .. tostring(r.W.CHANNEL) .. ")") end
	end
	T.clean(w)
end)
