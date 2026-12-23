-- 2.9.8, the stops (Net.ChannelSpread), second look: a stop that goes quiet is left, a question the game holds back slows the
-- stops only, a round is ten questions, every draw is a fresh one, and the game's own channels keep their numbers.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 mend"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local RIDER = T.TESTCHAR

local function chan(c) return c.W.Mod("Net.Channels") end
local function spread(c) return c.W.Mod("Net.ChannelSpread") end
local function stats(c) return spread(c).status().stats end
local function world(seed)
	local w = T.newWorld({ seed = seed or 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end
local function until_(w, limit, fn)
	for s = 1, limit do
		w:advance(1)
		if fn() then return s end
	end
end
-- the first eighteen names and the bridge's cannot be used: the game asks for a password
local function shutFirst(w, c)
	for i = 1, 18 do w.channels[chan(c).Name(i):lower()] = { name = chan(c).Name(i), members = {}, password = "x" } end
	w.channels["wubernet"] = { name = "WuberNet", members = {}, password = "x" }
end
local function driver(w, i)
	local d = T.driver(w, "Dri" .. string.char(96 + (i or 1)) .. " Ashvale")
	T.goOnline(d, { price = 20000 + (i or 1) * 100, wait = 1 })
	return d
end
local function troubled(w) -- a driver whose first names do not work, on her stops
	shutFirst(w, T.driver(w, "Zed Quiet"))
	local d = driver(w)
	ok(until_(w, 120, function() return spread(d).status().posts == spread(d).K.POSTS end), "setup: six stops")
	return d
end
local function mine(c)
	local out = {}
	for _, e in ipairs(c.player.channels) do if spread(c).isName(e.name) then out[#out + 1] = e.name end end
	return out
end

test("297 mend: a stop that has gone quiet for a driver is left for another one, and the questions stay few", function()
	local w = world(5)
	local d = troubled(w)
	local old, mark = mine(d), #w.addonLog
	-- nothing she says there arrives any more, and nobody tells her
	for _, n in ipairs(old) do w:kickFromChannel(n, d, { stuck = 40 }) end
	local s = until_(w, 420, function()
		if spread(d).status().posts < spread(d).K.POSTS then return false end
		local now_ = {}
		for _, n in ipairs(mine(d)) do now_[n] = true end
		for _, n in ipairs(old) do if now_[n] then return false end end
		return true
	end)
	ok(s, "within seven minutes she waits on six others")
	ok(stats(d).silent >= #old, "each of the old ones judged by her own question (" .. stats(d).silent .. ")")
	w:advance(420 - (s or 0))
	local n = 0
	for i = mark + 1, #w.addonLog do local m = w.addonLog[i] if m.from == d.player.name and m.chatType == "CHANNEL" and spread(d).isName(m.channel) then n = n + 1 end end
	ok(n <= 60, "questions on stops in seven minutes: " .. n)
	T.clean(w)
end)

test("297 mend: the game holds a question on a stop back: the stops rest a minute, the first name goes on as always", function()
	local w = world(5)
	local d = driver(w)
	ok(until_(w, 1400, function() return spread(d).status().posts == 3 end), "setup: an hour without a ride, three stops")
	local CI, held, at = d.env.C_ChatInfo, 0, nil
	local real = CI.SendAddonMessage
	CI.SendAddonMessage = function(prefix, text, how, target)
		if how == "CHANNEL" then
			for _, e in ipairs(d.player.channels) do
				if e.index == target and spread(d).isName(e.name) then
					if at then ok(w.time - at >= spread(d).K.REST - 1, "no question on a stop inside the rest: " .. (w.time - at) .. " s") end
					held, at = held + 1, w.time
					return 8
				end
			end
		end
		return real(prefix, text, how, target)
	end
	ok(until_(w, 700, function() return held > 0 end), "setup: one was held back")
	ok(chan(d).room(), "the first name is not held back for it")
	for i = 1, 3 do
		d.W.Char().price = 30000 + i * 1000
		local mark, seen = #w.addonLog, false
		w:advance(20)
		for j = mark + 1, #w.addonLog do
			local m = w.addonLog[j]
			if m.from == d.player.name and m.channel == d.W.CHANNEL and m.text:find("^D~") and m.text:find("~" .. (30000 + i * 1000) .. "~", 1, true) then seen = true end
		end
		ok(seen, "her new price is on the first name within 20 s")
		w:advance(20)
	end
	T.clean(w)
end)

test("297 mend: a rider's round of ten looks is ten questions", function()
	local w = world(5)
	for i = 1, 6 do driver(w, i) end
	w:advance(60)
	local r = T.rider(w, RIDER)
	r.W.UI.Show("home")
	w:advance(300)
	eq(stats(r).joins, 10, "ten looks")
	eq(stats(r).asks, 10, "each asked its question")
	eq(#mine(r), 0, "and she is in none")
	T.clean(w)
end)

test("297 mend: every draw of a stop is a fresh one", function()
	local w = world(5)
	w:advance(33.337)
	local d = troubled(w)
	local sp, seq = spread(d), {}
	for _, m in ipairs(w.addonLog) do
		if m.from == d.player.name and m.chatType == "CHANNEL" and sp.isName(m.channel) then seq[#seq + 1] = { place = sp.placeOf(m.channel), id = d.W.Split(m.text)[10] } end
	end
	ok(#seq >= 6, "setup: six questions")
	-- the draws are no plain chain: none that fits the first one gives the next two
	local M, A, D = 2147483647, 16807, "0123456789abcdefghijklmnopqrstuvwxyz"
	local top, first, fits, follow = sp.K.RINGS[1], seq[1], 0, 0
	local function digit(s) local k = math.floor(s / M * 36) + 1 return D:sub(k, k) end
	for s = math.floor((first.place - 1) / top * M), math.ceil(first.place / top * M) do
		local x, good = s, true
		for i = 1, 4 do
			x = x * A % M
			if digit(x) ~= first.id:sub(i, i) then good = false break end
		end
		if good then
			fits = fits + 1
			x = x * A % M
			if math.floor(x / M * top) + 1 == seq[2].place then
				for _ = 1, 5 do x = x * A % M end
				if math.floor(x / M * top) + 1 == seq[3].place then follow = follow + 1 end
			end
		end
	end
	ok(fits > 0, "setup: some chain fits one stop")
	eq(follow, 0, "but none gives her next two stops")
	T.clean(w)
end)

test("297 mend: one of the game's own channels comes while she is in stops only: it gets the number it has without them", function()
	local ids = {}
	for i, on in ipairs({ false, true }) do
		local w = world(5)
		local r = T.rider(w, RIDER)
		if not on then spread(r).on = function() return false end end
		w:advance(40)
		shutFirst(w, r)
		r.W.UI.Show("home")
		w:advance(14)
		eq(#mine(r) > 0, on, "setup: in stops")
		w:gameChannelArrives(r, "Services")
		w:advance(5)
		for _, e in ipairs(r.player.channels) do if e.name == "Services" then ids[i] = e.index end end
		T.clean(w)
	end
	eq(ids[2], ids[1], "the same number")
end)
