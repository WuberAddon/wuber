-- Gemini's code review of the 2.6.5 network (13 Dec 2026), the items proven here with a test that failed on the code it read:
--   2   a player who updates to 2.6.5 and only types /reload: the game keeps the old file list, so the four new files
--       (Net.Channels, Net.HelperChannels, Net.RingTurn, Net.Slots) are not loaded; no Lua error, a driver still found, the
--       restart asked for (W.MissingParts names them).
--   3   strangers' unasked broken lists never pause a rider's lists; and while a driver's lists are off she still gives a
--       2.6.5 asker names (K), not her D alone.
--   6   two drivers' tables that both say "gone" never take away a driver the rider heard herself (a voice, never a removal).
--   10a a cold rider whose window opened with nobody to ask asks the first 2.6.5 driver who lands for her table at once.
--   12  a numbered D (field 26) stays within 250 bytes (AGENTS.md).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR, ANITA = T.TESTCHAR, T.ANITA

local SPOT = "Ratchet"

local function tRider(w, known, opts)
	opts = opts or {}
	local r = R.rider(w, opts.name or TESTCHAR, { rewrite = R.onLists, packed = true, turn = true, codes = opts.codes })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	local stamp = r.env.time()
	for i, name in ipairs(known or {}) do
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i, place = SPOT }
	end
	return r
end

local function now(c) return c.W.Mod("Net.Base").now() end

local function qsFrom(w, from)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", from, "WHISPER")) do
		local _, _, f = w.clients[1].W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f or {}, ask = f and f[5] or nil }
	end
	return out
end

local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

local function dFrom(w, r, name, ver, price)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. SPOT .. "~1413~500~500~" .. (price or 6000) .. "~~open~1~0~~" .. ver .. "~~~~Stormrage", "WHISPER", r)
end

local function zFrom(w, r, from, rows)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	local fields = r.W.Mod("Net.RingList").buildZ("f", rows, nil, SPOT)
	w:inject(from, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
end

local function row(name, state, price, age, mark)
	return { name = name, state = state or "o", price = price or 6000, age = age or 3, mark = mark or 1 }
end

local function names(W)
	local s = ","
	for _, n in ipairs(W.MissingParts()) do s = s .. n .. "," end
	return s
end

---------------------------------------------------------------------------
-- 2. /reload after the update: the old file list
---------------------------------------------------------------------------

local NEW_265 = { ["Net/Channels.lua"] = true, ["Net/HelperChannels.lua"] = true, ["Net/RingTurn.lua"] = true, ["Net/Slots.lua"] = true,
	["Net/ChannelSlots.lua"] = true, ["Net/ChannelScale.lua"] = true, ["Net/ChannelSpread.lua"] = true } -- (the last: 2.9.8)
local function oldFileList(addon, file, text)
	text = R.onAll(addon, file, text)
	if addon == "Wuber" and NEW_265[(file:gsub("\\", "/"))] then return "" end
	return text
end

test("gemini 2: a player who updates to 2.6.5 and only types /reload (the new files not loaded) gets no Lua error, still finds a driver, and is asked to restart", function()
	local w = T.newWorld({ seed = 41 })
	local co = { rewrite = oldFileList, packed = true, turn = true, codes = true }
	local d = R.driver(w, ANITA, co)
	local r = R.rider(w, TESTCHAR, co)
	T.settle(w)
	T.goOnline(d)
	w:advance(30)
	r.W.UI.Toggle(true)
	r.W.Ping()
	w:advance(90)
	for label, c in pairs({ driver = d, rider = r }) do
		eq(c.W.lastError, nil, label .. ": no Lua error")
		local list = names(c.W)
		for _, n in ipairs({ "Net_Channels", "Net_RingTurn", "Net_HelperChannels", "Net_Slots" }) do
			ok(list:find("," .. n .. ",", 1, true), label .. ": " .. n .. " is named: " .. list)
		end
	end
	ok(listed(r, ANITA) ~= nil, "the rider still sees the driver")
	eq(#w.errors, 0, "no error in the world")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. strangers cannot pause the lists; names stay on while lists are off
---------------------------------------------------------------------------

test("gemini 3: three strangers whispering a rider broken lists she never asked for do not switch her lists off", function()
	for _, kind in ipairs({ "Z", "M", "I" }) do
		local w = T.newWorld({ seed = 42 })
		local r = tRider(w, {}, { codes = true })
		T.settle(w)
		local RL, TR = r.W.Mod("Net.RingList"), r.W.Mod("Net.RingTrust")
		ok(RL.on(), kind .. ": her lists are on to start with")
		for i = 1, 3 do
			local troll = "Trol" .. string.char(96 + i) .. " Wisp"
			w:addBot(troll, { spot = SPOT })
			w:inject(troll, kind .. "~1~bad", "WHISPER", r)
			w:advance(2)
		end
		ok(TR.listsOk(), kind .. ": her lists are not paused by three unasked broken lists")
		ok(RL.on(), kind .. ": and still on")
		T.clean(w)
	end
end)

test("gemini 3: with a driver's lists paused, a 2.6.5 rider who asks her still gets names (K), not her D alone", function()
	local w = T.newWorld({ seed = 43 })
	local co = { rewrite = R.onLists, packed = true, turn = true, netOnly = true }
	local a = R.driver(w, "Ann Lister", co)
	local b = R.driver(w, "Bob Lister", co)
	T.settle(w)
	T.goOnline(a)
	T.goOnline(b)
	w:advance(30)
	ok(a.W.drivers[a.W.Key("Bob Lister")] ~= nil, "Ann hears Bob")
	local TR = a.W.Mod("Net.RingTrust")
	for i = 1, 3 do TR.malformed("faulty" .. i) end
	ok(not a.W.Mod("Net.RingList").on(), "Ann's lists are paused for the session")
	local r = tRider(w, { "Ann Lister" })
	w:advance(2)
	r.W.UI.Toggle(true)
	w:advance(20)
	local asked, versioned = 0, 0
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		if q.to == "Ann Lister" then
			asked = asked + 1
			if (q.fields[7] or "") ~= "" then versioned = versioned + 1 end
		end
	end
	ok(versioned >= 1, "the rider asked Ann with her version (" .. asked .. " questions)")
	local k = 0
	for _, m in ipairs(T.msgs(w, "K", "Ann Lister", "WHISPER")) do
		if m.target == TESTCHAR then k = k + 1 end
	end
	ok(k >= 1, "Ann whispered the rider names")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 6. two tables that say "gone"
---------------------------------------------------------------------------

test("gemini 6: two drivers' tables that both say 'gone' never take away a driver the rider just heard herself", function()
	local w = T.newWorld({ seed = 44 })
	local r = tRider(w, { "Lig Teller", "Tro Teller" })
	w:addBot("Lig Teller", { spot = SPOT })
	w:addBot("Tro Teller", { spot = SPOT })
	w:addBot("Ann Firsthand", { spot = SPOT })
	T.settle(w)
	local ver = r.W.VERSION
	dFrom(w, r, "Lig Teller", ver)
	dFrom(w, r, "Tro Teller", ver)
	dFrom(w, r, "Ann Firsthand", ver)
	w:advance(1)
	r.W.UI.Toggle(true)
	local seen, told, missing = #qsFrom(w, TESTCHAR), {}, 0
	for _ = 1, 200 do
		w:advance(1)
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			local to = qs[i].to
			if (to == "Lig Teller" or to == "Tro Teller") and qs[i].ask == "l" then
				dFrom(w, r, to, ver)
				zFrom(w, r, to, { row("Ann Firsthand", "g", 0, 0, 1) })
				told[to] = true
			end
			if to == "Ann Firsthand" then dFrom(w, r, "Ann Firsthand", ver) end
		end
		seen = #qs
		if not (listed(r, "Ann Firsthand") and not listed(r, "Ann Firsthand").told) then missing = missing + 1 end
	end
	ok(told["Lig Teller"] and told["Tro Teller"], "both tellers were asked and said 'gone'")
	eq(missing, 0, "Ann, heard first-hand, was listed every second")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 10a. a cold opening
---------------------------------------------------------------------------

test("gemini 10a: a cold rider with nobody to ask when her window opens asks the first 2.6.5 driver who answers her for the table at once, not 45 s later", function()
	local w = T.newWorld({ seed = 45 })
	local r = tRider(w, {})
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(3)
	dFrom(w, r, "Sed Driver", r.W.VERSION)
	local at, after = now(r), nil
	for _ = 1, 40 do
		w:advance(1)
		for _, q in ipairs(qsFrom(w, TESTCHAR)) do
			if q.to == "Sed Driver" and q.ask == "l" and not after then after = now(r) - at end
		end
		if after then break end
	end
	ok(listed(r, "Sed Driver") ~= nil, "she is listed from her D")
	ok(after ~= nil and after <= 5, "her table asked within 5 s (" .. tostring(after) .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 12. 250 bytes with the order number
---------------------------------------------------------------------------

test("gemini 12: a driver's second D to the same rider within 10 s, with its order number (field 26), stays within 250 bytes", function()
	local w = T.newWorld({ seed = 46 })
	local d = R.driver(w, ANITA, { rewrite = R.onLists, packed = true, turn = true })
	w:addBot("Lon Rider", { spot = SPOT })
	T.settle(w)
	local f = { SPOT, "1413", "500", "500", "6000", "", "open", "1", "0", "", d.W.VERSION, "", "", "", "Stormrage" }
	for i = 16, 22 do f[i] = "" end
	f[23] = ""
	-- (a text field goes at most 60 bytes: the note, the summoner, the place and two more fill the D to 250 bytes)
	for _, i in ipairs({ 23, 17, 1, 16, 18, 19 }) do
		local size = #d.W.Encode("D", unpack(f, 1, 23))
		local add = math.min(60 - #f[i], 250 - size)
		if add > 0 then f[i] = f[i] .. ("n"):rep(add) end
	end
	eq(#d.W.Encode("D", unpack(f, 1, 23)), 250, "a D of 250 bytes, its text fields filling it")
	local TR = d.W.Mod("Net.Transport")
	local from = #w.addonLog
	TR.whisperKind("Lon Rider", "D", unpack(f, 1, 23))
	w:advance(2)
	f[5] = "6100" -- (a new price: her next D, four seconds before the 10 s are over)
	TR.whisperKind("Lon Rider", "D", unpack(f, 1, 23))
	w:advance(3)
	local sent = {}
	for i = from + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.prefix == "WUBER" and e.chatType == "WHISPER" and e.target == "Lon Rider" and tostring(e.text):find("^D~") then sent[#sent + 1] = e.text end
	end
	eq(#sent, 2, "two D went")
	for i, text in ipairs(sent) do ok(#text <= 250, "D " .. i .. " is " .. #text .. " bytes") end
	local function number(text) local _, _, g = d.W.Decode(text or ""); return tonumber(g and g[26]) end
	ok(number(sent[1]) and number(sent[2]) and number(sent[2]) > number(sent[1]), "each carries its number, the second the higher")
	T.clean(w)
end)
