-- The Fable sweep of the 2.6.5 whisper floor (13 Dec 2026), the findings proven here with a test that failed on the code it read:
--   M5  a returning rider whose saved drivers are online but not driving: with nobody listed the turn "waited" on those names,
--       so the rounds stopped asking the Helper's drivers, founders and starter names; and the turn's own opening question to a
--       saved name held the starter names back from the round one second later (OWN_WAIT).
--   M8  an asker whose lists are off still gets an open driver's names (K) when her question is not a table question; and a
--       rider whose opening asked a saved name that never answered asks the first 2.6.5 driver who lands for her table at once.
--   M9  one asker whose name bounced does not stop a driver's answers to everybody behind her.
--   M10 a driver who just opened answers a table question with her table, not her D alone, while open-notices wait.
--   M12 one teller cannot fill a rider's told rows with invented names on the turn path: at most K.TOLD_PER_TELLER of hers.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR, ANITA = T.TESTCHAR, T.ANITA

local SPOT = "Ratchet"

local function tRider(w, known, opts)
	opts = opts or {}
	local r = R.rider(w, opts.name or TESTCHAR, { rewrite = R.onLists, packed = true, turn = true })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	local stamp = r.env.time()
	for i, name in ipairs(known or {}) do
		if not w:player(name) then w:addBot(name, { spot = SPOT }) end
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i, place = SPOT }
	end
	return r
end

local function now(c) return c.W.Mod("Net.Base").now() end
local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

local function qsFrom(w, from, since)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", from, "WHISPER")) do
		local _, _, f = w.clients[1].W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f or {}, ask = f and f[5] or nil }
	end
	return out
end

local function sentTo(w, from, target, kind, since)
	local n = 0
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and e.target == target
			and (e.text == kind or e.text:find("^" .. kind .. "~")) then
			n = n + 1
		end
	end
	return n
end

local function dText(ver, price)
	return "D~1~" .. SPOT .. "~1413~500~500~" .. (price or 6000) .. "~~open~1~0~~" .. ver .. "~~~~Stormrage"
end

local function dFrom(w, r, name, ver, price)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, dText(ver, price), "WHISPER", r)
end

local function helperData(r, names)
	local rs = r.W.Ruleset() or "EU-PvE"
	local fac = (type(r.W.Faction) == "function" and r.W.Faction()) or "H"
	local list = {}
	for i, n in ipairs(names) do list[#list + 1] = n .. "|d|" .. (100 - i) .. "|1" end
	return { v = 1, made = r.env.time() - 60, checked = r.env.time() - 60, [rs] = { [fac] = list } }
end

---------------------------------------------------------------------------
-- M5. saved drivers online but not driving, nobody listed
---------------------------------------------------------------------------

test("fable M5: a returning rider whose saved drivers are online but not driving finds the Helper's drivers who open a minute after she looked", function()
	local w = T.newWorld({ seed = 51, realm = T.H.FOUNDER_REALM })
	local saved = {}
	for i = 1, 6 do saved[i] = "Sav" .. string.char(96 + i) .. " Silent" end
	local r = tRider(w, saved)
	local helpers = { "Helo Driver", "Helt Driver", "Heth Driver" }
	for _, n in ipairs(helpers) do w:addBot(n, { spot = SPOT }) end
	T.settle(w)
	r.env.WuberHelperData = helperData(r, helpers)
	r.W.Mod("Net.Discovery").loadHelperList()
	local isHelper = {}
	for _, n in ipairs(helpers) do isHelper[n] = true end
	local seen = #qsFrom(w, TESTCHAR)
	r.W.UI.Toggle(true)
	local at0, listedAt = now(r), nil
	for s = 1, 400 do
		w:advance(1)
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			-- (the Helper's drivers go online as drivers 60 s after she opened her window; until then a question gets nothing)
			if isHelper[qs[i].to] and s > 60 then dFrom(w, r, qs[i].to, r.W.VERSION) end
		end
		seen = #qs
		for _, n in ipairs(helpers) do
			if not listedAt and listed(r, n) then listedAt = now(r) - at0 end
		end
		if listedAt then break end
	end
	ok(listedAt ~= nil and listedAt <= 330, "a Helper's driver is listed in the same look (" .. tostring(listedAt) .. " s; was: never while the saved names stay silent)")
	T.clean(w)
end)

test("fable M5: a returning rider whose one saved driver is online but not driving asks the starter names at once, not a minute later", function()
	local w = T.newWorld({ seed = 52, realm = T.H.FOUNDER_REALM })
	local r = tRider(w, { "Sava Silent" })
	w:addBot("Sta Rter", { spot = SPOT })
	T.settle(w)
	r.W.SEEDS[r.W.FOUNDER_RULESET] = { "Sta Rter" }
	local seen = #qsFrom(w, TESTCHAR)
	r.W.UI.Toggle(true)
	local at0, askedAt = now(r), nil
	for _ = 1, 70 do
		w:advance(1)
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			if qs[i].to == "Sta Rter" and not askedAt then askedAt = now(r) - at0 end
		end
		seen = #qs
		if askedAt then break end
	end
	ok(askedAt ~= nil and askedAt <= 5, "the starter name was asked within 5 s (" .. tostring(askedAt) .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- M8. names for askers whose lists are off; the first driver's table at once
---------------------------------------------------------------------------

test("fable M8: a 2.6.5 rider whose lists are off asks an open driver a plain question and still gets the other open drivers' names", function()
	local w = T.newWorld({ seed = 53 })
	local co = { rewrite = R.onLists, packed = true, turn = true, netOnly = true }
	local a = R.driver(w, "Ann Lister", co)
	local b = R.driver(w, "Bob Lister", co)
	T.settle(w)
	T.goOnline(a)
	T.goOnline(b)
	w:advance(30)
	ok(a.W.drivers[a.W.Key("Bob Lister")] ~= nil, "Ann hears Bob")
	ok(a.W.Mod("Net.RingList").on(), "Ann's own lists are on")
	w:addBot("Off Rider", { spot = SPOT })
	local mark = #w.addonLog
	-- (a 2.6.5 client says its version in field 7 of every question; with its lists off it never asks for a table)
	w:inject("Off Rider", a.W.Encode("Q", "0", "", "", "", "", "", a.W.VERSION), "WHISPER", a)
	w:advance(15)
	ok(sentTo(w, "Ann Lister", "Off Rider", "D", mark) >= 1, "Ann answered with her D")
	ok(sentTo(w, "Ann Lister", "Off Rider", "K", mark) >= 1, "and whispered her the names she holds (K)")
	T.clean(w)
end)

test("fable M8: a rider whose opening asked a saved name that never answered asks the first 2.6.5 driver who lands for her table at once", function()
	local w = T.newWorld({ seed = 54 })
	local r = tRider(w, { "Sava Silent" })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(5)
	local asked = false
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		if q.to == "Sava Silent" then asked = true end
	end
	ok(asked, "the opening asked her saved name")
	dFrom(w, r, "Sed Driver", r.W.VERSION)
	local at, after = now(r), nil
	for _ = 1, 50 do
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

test("fable M8: a window closed while nobody was listed and opened again asks two drivers, the third not before 5 s", function()
	local w = T.newWorld({ seed = 58 })
	local r = tRider(w)
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(5)
	r.W.UI.Toggle(false)
	w:advance(5)
	-- (four 2.6.5 drivers open while her window is closed: she lists them all when she looks again)
	for _, n in ipairs({ "Ada Driver", "Bea Driver", "Cyn Driver", "Dee Driver" }) do dFrom(w, r, n, r.W.VERSION) end
	w:advance(2)
	local seen = #qsFrom(w, TESTCHAR)
	r.W.UI.Toggle(true)
	w:advance(3)
	local qs, n = qsFrom(w, TESTCHAR), 0
	for i = seen + 1, #qs do
		if qs[i].ask == "l" then n = n + 1 end
	end
	eq(n, 2, "table questions in the first 3 s of the second look")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- M9. a bounced asker does not stall the answer queue
---------------------------------------------------------------------------

test("fable M9: a driver who opens tells the riders who asked her lately, even when one of them logged off and her name bounced", function()
	local w = T.newWorld({ seed = 55 })
	local d = R.driver(w, ANITA, { rewrite = R.onLists, packed = true, turn = true, netOnly = true })
	T.settle(w)
	for _, n in ipairs({ "Old Rider", "Gone Rider" }) do w:addBot(n, { spot = SPOT }) end
	-- (two riders asked her while she was closed: each is owed her open-notice; the later one logged off and her name bounced)
	w:inject("Old Rider", "Q~0", "WHISPER", d)
	w:advance(5)
	w:inject("Gone Rider", "Q~0", "WHISPER", d)
	w:advance(5)
	d.W.fallback.offlineUntil[d.W.Key("Gone Rider")] = now(d) + 300
	w:player("Gone Rider").online = false
	local mark = #w.addonLog
	T.goOnline(d)
	w:advance(10)
	eq(sentTo(w, ANITA, "Gone Rider", "D", mark), 0, "nothing went to the bounced name")
	ok(sentTo(w, ANITA, "Old Rider", "D", mark) >= 1, "the other rider got her open-notice within 10 s")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- M10. table questions while open-notices wait
---------------------------------------------------------------------------

test("fable M10: a driver who just opened, with many riders waiting for her open-notice, answers a table question with her table", function()
	local w = T.newWorld({ seed = 56 })
	local co = { rewrite = R.onLists, packed = true, turn = true, netOnly = true }
	local d = R.driver(w, ANITA, co)
	local b = R.driver(w, "Bob Lister", co)
	T.settle(w)
	T.goOnline(b)
	w:advance(30)
	ok(d.W.drivers[d.W.Key("Bob Lister")] ~= nil, "she hears another open driver (her table names somebody)")
	-- eight riders asked her while she was closed: each is owed her open-notice when she opens
	for i = 1, 8 do
		local n = "Wai" .. string.char(96 + i) .. " Rider"
		w:addBot(n, { spot = SPOT })
		w:inject(n, "Q~0", "WHISPER", d)
	end
	w:advance(2)
	T.goOnline(d)
	w:advance(1)
	w:addBot("Tab Rider", { spot = SPOT })
	local mark = #w.addonLog
	w:inject("Tab Rider", d.W.Encode("Q", "0", "", "", "", "l", "", d.W.VERSION), "WHISPER", d)
	w:advance(10)
	local tables = sentTo(w, ANITA, "Tab Rider", "Z", mark) + sentTo(w, ANITA, "Tab Rider", "M", mark)
	ok(tables >= 1, "the table asker got the driver's table, not her D alone (" .. tables .. " tables, "
		.. sentTo(w, ANITA, "Tab Rider", "D", mark) .. " D)")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- M12. invented second-hand rows
---------------------------------------------------------------------------

test("fable M12: one 'driver' whose tables name 40 drivers nobody else has heard of fills no more than 12 of the rider's told rows", function()
	local w = T.newWorld({ seed = 57 })
	local lia = R.driver(w, "Lia Teller", { rewrite = R.onLists, packed = true, turn = true, netOnly = true })
	local r = tRider(w, { "Lia Teller" })
	T.settle(w)
	T.goOnline(lia)
	-- (her table names forty "drivers": real players who run no Wuber never bounce, so nothing ever catches them)
	local fakes = {}
	for i = 1, 40 do
		fakes[i] = "Fak" .. string.char(97 + (i % 26)) .. string.char(97 + math.floor(i / 26)) .. " Name"
		w:addBot(fakes[i], { spot = SPOT })
	end
	local function feed()
		for _, n in ipairs(fakes) do w:inject(n, dText(lia.W.VERSION), "WHISPER", lia) end
	end
	feed()
	w:advance(5)
	r.W.UI.Toggle(true)
	local tellerKey, most = r.W.Key("Lia Teller"), 0
	for s = 1, 200 do
		w:advance(1)
		if s % 30 == 0 then feed() end
		local n = 0
		for key, d in pairs(r.W.drivers) do
			if d.told and key ~= tellerKey then n = n + 1 end
		end
		if n > most then most = n end
	end
	ok(most >= 1, "her table was read (" .. most .. " told rows at most)")
	ok(most <= 12, "at most 12 told rows on her word at any time (" .. most .. ")")
	T.clean(w)
end)
