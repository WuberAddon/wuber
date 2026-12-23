-- 2.9.9, the stops (Net.ChannelSpread) and the first names each have limits of their own: what goes on on a stop takes nothing
-- from the first name, and the other way round. And a rider whose list holds only drivers of no use to her looks on.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 share"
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
local function driver(w, i)
	local d = T.driver(w, "Dri" .. string.char(96 + (i or 1)) .. " Ashvale")
	T.goOnline(d, { price = 20000 + (i or 1) * 100, wait = 1 })
	return d
end
local function mine(c)
	local out = {}
	for _, e in ipairs(c.player.channels) do if spread(c).isName(e.name) then out[#out + 1] = e.name end end
	return out
end
local function idle(w) -- a driver open for long without a ride, on her three stops
	local d = driver(w)
	ok(until_(w, 1500, function() return spread(d).status().posts == 3 end), "setup: three stops")
	return d
end
-- a question of that player on this name, heard by the driver
local function question(w, d, who, name, id)
	w:inject(who, d.W.Encode("Q", "", "", "", "", "", "", d.W.VERSION, id), "CHANNEL", d, nil, name)
end
local function answersTo(w, from, who, mark)
	local n = 0
	for i = mark + 1, #w.addonLog do
		local m = w.addonLog[i]
		if m.from == from.player.name and m.chatType == "WHISPER" and m.target == who then n = n + 1 end
	end
	return n
end

test("297 share: many questions on her stops: a new rider on the first name still gets the driver's answer, and nothing more goes out there", function()
	local publicD = {}
	for run, many in ipairs({ true, false }) do
		local w = world(5)
		local d = idle(w)
		local stop, given = mine(d)[1], 0
		d.W.Mod("Net.ChannelSpread").K.ANSWERS_STOP = 12 -- (all twelve on one stop: its own limit is spread_used_test's)
		publicD[run] = 0
		for i = 1, 14 do w:addBot("Asker" .. string.char(96 + i) .. " Reed", { spot = "Orgrimmar", class = "MAGE" }) end
		local mark = #w.addonLog
		for i = 1, 12 do
			if many then question(w, d, "Asker" .. string.char(96 + i) .. " Reed", stop, "ab" .. string.char(96 + i) .. "1") end
			w:advance(1)
		end
		question(w, d, "Askern Reed", d.W.CHANNEL, "zz91")
		w:advance(12)
		for i = 1, 12 do given = given + math.min(1, answersTo(w, d, "Asker" .. string.char(96 + i) .. " Reed", mark)) end
		for i = mark + 1, #w.addonLog do
			local m = w.addonLog[i]
			if m.from == d.player.name and m.chatType == "CHANNEL" and m.text:find("^D~") then publicD[run] = publicD[run] + 1 end
		end
		if many then eq(given, 6, "answers for questions on a stop") end
		eq(answersTo(w, d, "Askern Reed", mark), 1, "answers for the rider on the first name")
		T.clean(w)
	end
	eq(publicD[1], publicD[2], "beacons on the first name: as many as without those questions")
end)

test("297 share: a rider whose question on a stop found the answers used up gets hers the next time she asks", function()
	local w = world(5)
	local d = idle(w)
	local stop = mine(d)[1]
	for i = 1, 7 do w:addBot("Asker" .. string.char(96 + i) .. " Reed", { spot = "Orgrimmar", class = "MAGE" }) end
	for i = 1, 6 do question(w, d, "Asker" .. string.char(96 + i) .. " Reed", stop, "ab" .. string.char(96 + i) .. "1") end
	w:advance(30)
	local mark = #w.addonLog
	question(w, d, "Askerg Reed", stop, "zz91")
	w:advance(5)
	eq(answersTo(w, d, "Askerg Reed", mark), 0, "setup: used up")
	w:advance(27)
	question(w, d, "Askerg Reed", stop, "zz92")
	w:advance(8)
	eq(answersTo(w, d, "Askerg Reed", mark), 1, "35 s later")
	T.clean(w)
end)

test("297 share: the game's channels come and go all day: the stops make way, and the first name still can", function()
	local w = world(5)
	local d = idle(w)
	local p = d.player
	local function number(name) for _, e in ipairs(p.channels) do if e.name == name then return e.index end end end
	local CI, swaps = d.env.C_ChatInfo, 0
	local swap = CI.SwapChatChannelsByChannelIndex
	CI.SwapChatChannelsByChannelIndex = function(...) swaps = swaps + 1 return swap(...) end
	local GAME = { "Services", "LookingForGroup", "WorldDefense" }
	for i = 1, 20 do
		local top = 0
		for _, e in ipairs(p.channels) do top = math.max(top, e.index) end
		for k, name in ipairs(GAME) do w:gameChannelArrives(d, name, top + k) end
		w:advance(3)
		for _, name in ipairs(GAME) do ok(number(d.W.CHANNEL) > number(name), "time " .. i .. ": " .. name .. " is before the first name") end
		for k = #p.channels, 1, -1 do
			local n = p.channels[k].name
			if n == GAME[1] or n == GAME[2] or n == GAME[3] then table.remove(p.channels, k) end
		end
		d:fire("CHANNEL_UI_UPDATE")
		w:advance(3)
	end
	ok(swaps > 45, "setup: more swaps than one budget (" .. swaps .. ")")
	T.clean(w)
end)

test("297 share: some stops take no message at all: they are left, and nobody takes the account for one that cannot send", function()
	local w = world(5)
	local first = T.driver(w, "Zed Quiet")
	for i = 1, 18 do w.channels[chan(first).Name(i):lower()] = { name = chan(first).Name(i), members = {}, password = "x" } end
	w.channels["wubernet"] = { name = "WuberNet", members = {}, password = "x" }
	local r = T.rider(w, RIDER)
	local CI, n, seen = r.env.C_ChatInfo, 0, {}
	local real = CI.SendAddonMessage
	CI.SendAddonMessage = function(prefix, text, how, target)
		if how == "CHANNEL" then
			for _, e in ipairs(r.player.channels) do
				if e.index == target and spread(r).isName(e.name) and (n < 4 or seen[e.name]) then
					n = n + 1
					ok(not seen[e.name], "no second message on " .. e.name)
					seen[e.name] = true
					return 9
				end
			end
		end
		return real(prefix, text, how, target)
	end
	r.W.UI.Show("home")
	ok(until_(w, 60, function() return n >= 4 end), "setup: four stops took nothing")
	local asks = stats(r).asks
	w:advance(30)
	ok(not r.W.net.cantSend, "the account can send")
	ok(stats(r).asks > asks, "and she looks on")
	T.clean(w)
end)

test("297 share: a password is asked for while she is in a fight: that name is a locked one, not a join the game did not take", function()
	local w = world(5)
	local d = driver(w)
	w:advance(20)
	for i = 1, 100 do w.channels[spread(d).Name(i):lower()] = { name = spread(d).Name(i), members = {}, password = "x" } end
	-- the fight begins in the moment of the join: the answer to it comes in the fight
	for _, fn in ipairs({ "JoinTemporaryChannel", "JoinChannelByName" }) do
		local real = d.env[fn]
		if real then
			d.env[fn] = function(name, ...)
				local out = real(name, ...)
				if spread(d).isName(name) and not d.player.combat then w:enterCombat(d) end
				return out
			end
		end
	end
	ok(until_(w, 1500, function() return stats(d).joins > 0 end), "setup: her first stop is joined")
	local before = stats(d).locked + stats(d).nojoin
	w:advance(20)
	d.player.combat = false
	d:fire("PLAYER_REGEN_ENABLED")
	w:advance(2.5)
	ok(stats(d).locked + stats(d).nojoin > before, "setup: judged after the fight")
	eq(stats(d).nojoin, 0, "joins the game did not take")
	T.clean(w)
end)

-- She asks a driver she heard herself, whose Wuber never hears of it: no answer.
local function letDown(w, r, ds)
	for _, d in ipairs(ds) do
		local fire = d.fire
		d.fire = function(self, event, prefix, text, ...)
			if event == "CHAT_MSG_ADDON" and type(text) == "string" and text:find("^R~") then return end
			return fire(self, event, prefix, text, ...)
		end
	end
	local key
	ok(until_(w, 60, function()
		for k, row in pairs(r.W.drivers) do if not row.told and row.state == "open" then key = k return true end end
	end), "setup: listed")
	ok(r.W.RequestRide(key), "setup: asked for")
	ok(until_(w, 60, function() return not r.W.RideActive() end), "setup: it is over")
	eq(r.W.ride.state, "timeout", "setup: no answer")
	return key
end

test("297 share: she lists one driver, who leaves her request without a ride: she looks as if she listed nobody", function()
	local w = world(5)
	local d = driver(w)
	w:advance(30)
	local r = T.rider(w, RIDER)
	r.W.UI.Show("home")
	w:advance(60)
	eq(stats(r).joins, 0, "a driver she lists and has not asked: no look yet")
	local key = letDown(w, r, { d })
	ok(until_(w, 60, function() return r.W.LetDown(key) end), "setup: stands behind the others")
	ok(until_(w, 60, function() return stats(r).joins >= 5 end), "she looks within a minute")
	-- another one, of whom she knows nothing bad: the search is over
	driver(w, 2)
	ok(until_(w, 90, function() return r.W.drivers[r.W.Key("Drib Ashvale")] end), "setup: the second is listed")
	w:advance(20)
	local joins = stats(r).joins
	w:advance(60)
	eq(stats(r).joins, joins, "no further look")
	T.clean(w)
end)

test("297 share: she has asked for a ride and nobody accepted: twenty looks in the first round, ten in the next; without asking always ten", function()
	for _, asked in ipairs({ false, true }) do
		local w = world(5)
		local ds = {}
		for i = 1, 6 do ds[i] = driver(w, i) end
		w:advance(60)
		local r = T.rider(w, RIDER)
		r.W.UI.Show("home")
		w:advance(20)
		if asked then letDown(w, r, ds) end
		w:advance(400)
		eq(stats(r).joins, asked and 20 or 10, asked and "asked: the first round" or "not asked: the first round")
		w:advance(500)
		eq(stats(r).joins, asked and 30 or 20, "the next round")
		T.clean(w)
	end
end)
