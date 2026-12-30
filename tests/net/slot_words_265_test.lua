-- 2.6.5: the chat channel slot words (the maintainer's approved English): a tip in chat, once per character, when fewer
-- than 3 channel slots are free, after the login has settled and never in a fight; and the row of "Check my game".
-- Loaded by tests/run.lua with its helper table T. (Named channel_slots_265_test.lua on its own branch; renamed when it
-- met the channel power branch's file of that name.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local TIP = "Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates."
local ROW = "Chat channel slots free: %d of 3 wanted"
local LANGS = { "enGB", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

-- the game's limit is 20 and Wuber's own channels never count: 18 others leave 2 free
local function world(channels, lang)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", channels = channels,
		locale = lang ~= "enGB" and lang or nil, languageOn = lang ~= nil and lang ~= "enGB" or nil })
	return w, r
end

local function tips(r, text)
	local n = 0
	for _, line in ipairs(r.chatLines) do
		if line:find(text, 1, true) then n = n + 1 end
	end
	return n
end

local function row(r, free)
	local want = r.W.Lf(ROW, free)
	for _, c in ipairs(r.W.SelfTest()) do
		if c.name == want then return c end
	end
end

-- a channel list as the game returns it: id, name, disabled for each name
local function listOf(names)
	local out = {}
	for i, name in ipairs(names) do
		out[#out + 1], out[#out + 2], out[#out + 3] = i, name, false
	end
	return function() return unpack(out) end
end

test("channel slots 265: free is 20 less the channels that are not Wuber's own", function()
	local w, r = world(7)
	eq(r.W.Mod("Net.Slots").SLOTS.TOTAL, 20, "one constant")
	w:advance(200)
	eq(r.W.FreeChannelSlots(), 13, "7 game channels; Wuber's own does not count")
	local names = { "General - Orgrimmar", "Trade - City", "WuberNet", "WuberNet2", "WuberNet3", "WuberRideH", "Friends" }
	r.env.GetChannelList = listOf(names)
	eq(r.W.FreeChannelSlots(), 17, "3 others; none of Wuber's four counts")
	T.clean(w)
end)

test("channel slots 265: the game's own limit line replaces 20, read through the client's string", function()
	for _, case in ipairs({
		{ "You can only be in %d channels at a time.", "You can only be in 10 channels at a time." },
		{ "Ihr k\195\182nnt nur in %1$d Kan\195\164len (gleichzeitig) sein.",
			"Ihr k\195\182nnt nur in 10 Kan\195\164len (gleichzeitig) sein." },
		-- the number written into the client's string, not %d
		{ "You can only be in 20 channels at a time.", "You can only be in 10 channels at a time." },
		-- no such global: the English line
		{ nil, "You can only be in 10 channels at a time." },
	}) do
		local w, r = world(7)
		w:advance(30)
		r.env.ERR_TOO_MANY_CHAT_CHANNELS = case[1]
		r:fire("CHAT_MSG_SYSTEM", "You have joined 10 channels.")
		eq(r.W.FreeChannelSlots(), 13, "another line changes nothing")
		r:fire("CHAT_MSG_SYSTEM", case[2])
		eq(r.W.FreeChannelSlots(), 3, "10 less 7")
		T.clean(w)
	end
end)

test("channel slots 265: with 2 free the tip comes once after the login settles, never again for this character", function()
	local w, r = world(18)
	w:advance(60)
	eq(tips(r, "Wuber works best"), 0, "not before the login has settled")
	w:advance(60)
	eq(r.W.FreeChannelSlots(), 2, "18 other channels")
	eq(tips(r, TIP:format(2)), 1, "the approved words with the count")
	eq(r.W.Char().slotTipShown, true, "remembered for this character")
	w:advance(600)
	eq(tips(r, "Wuber works best"), 1, "once a session")
	local saved = w:logout(r)
	local again = T.newWorld()
	local r2 = T.rider(again, T.TESTCHAR, { spot = "Orgrimmar", channels = 18, saved = saved })
	again:advance(200)
	eq(r2.W.FreeChannelSlots(), 2, "still 2 free")
	eq(tips(r2, "Wuber works best"), 0, "not at the next login")
	T.clean(w)
	T.clean(again)
end)

test("channel slots 265: no tip with 3 or more free, or without a channel list", function()
	for _, case in ipairs({ { 17, 3 }, { 16, 4 } }) do
		local w, r = world(case[1])
		w:advance(200)
		eq(r.W.FreeChannelSlots(), case[2], "free")
		eq(tips(r, "Wuber works best"), 0, "no tip with " .. case[2] .. " free")
		eq(r.W.Char().slotTipShown, nil, "not used up")
		T.clean(w)
	end
	local w, r = world(18)
	r.env.GetChannelList = function() error("no list") end
	w:advance(200)
	eq(tips(r, "Wuber works best"), 0, "no list: no tip")
	eq(r.W.FreeChannelSlots(), nil, "no list: no count")
	ok(row(r, 2) == nil and row(r, 3) == nil, "no list: no row")
	T.clean(w)
end)

-- 2.9.10 wrote "tips off" for everyone, and version 3 has no switch for it: the line is for them too, once
test("channel slots 300: a player from 2.9.10 gets the line, once, in chat and as nothing else", function()
	for _, case in ipairs({ { nil, 1 }, { true, 0 } }) do -- (told before the update or not)
		local saved = { Wuber = { coach = true, popupsOff = true, tipsOn = false, weeklyRecap = false, newsCard = false, midFlight = false, mageTip = false, eatsOffers = false } }
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", channels = 18, saved = saved })
		eq(r.W.db.tipsOn, false, "as 2.9.10 left it")
		r.W.Char().slotTipShown = case[1]
		w:advance(200)
		eq(tips(r, "Wuber works best"), case[2], case[1] and "told already" or "the line")
		eq(r.env.WuberTipCard, nil, "no card")
		w:advance(600)
		eq(tips(r, "Wuber works best"), case[2], "never twice")
		T.clean(w)
	end
end)

test("channel slots 265: never in a fight: the tip waits for the fight to end", function()
	local w, r = world(18)
	w:advance(30)
	w:enterCombat(r)
	w:advance(200)
	eq(tips(r, "Wuber works best"), 0, "nothing in a fight")
	w:leaveCombat(r)
	w:advance(1)
	eq(tips(r, TIP:format(2)), 1, "after the fight")
	T.clean(w)
end)

test("channel slots 265: Check my game shows the free slots, counted up to the 3 wanted, as information", function()
	for _, case in ipairs({ { 20, 0 }, { 19, 1 }, { 18, 2 }, { 17, 3 }, { 3, 3 } }) do
		local w, r = world(case[1])
		w:advance(30)
		local c = row(r, case[2])
		ok(c ~= nil, case[1] .. " game channels: the row reads " .. case[2])
		eq(c.ok, true, "never a failed check")
		T.clean(w)
	end
end)

for _, lang in ipairs(LANGS) do
	test("channel slots 265: " .. lang .. ": both lines are in the language, fit, and name no channel", function()
		local w, r = world(18, lang)
		w:advance(200)
		local L = r.W.L
		local tip, line = r.W.Lf(TIP, 2), r.W.Lf(ROW, 2)
		if lang ~= "enGB" then
			ok(L[TIP] ~= TIP and L[ROW] ~= ROW, "translated")
		end
		eq(tips(r, tip), 1, "the tip reads in the language")
		ok(tip:find("/leave", 1, true) and tip:find("2", 1, true), "the command and the count are kept: " .. tip)
		for _, name in ipairs({ r.W.CHANNEL, "WuberNet", "General", "Trade", "LocalDefense", "LookingForGroup", "Services" }) do
			ok(not tip:find(name, 1, true), "names no channel (" .. name .. "): " .. tip)
		end
		ok(not tip:find("\n", 1, true), "one chat line, which wraps by itself")
		-- the row wraps to at most 3 lines of the results card (INNER - 52 wide)
		local T2 = r.W.Theme
		local wide = T2.MeasureText(line, "caption", "medium")
		ok(wide <= 3 * 280, "the row fits its 3 lines: " .. tostring(wide))
		ok(row(r, 2) ~= nil, "the row reads in the language")
		T.clean(w)
	end)
end