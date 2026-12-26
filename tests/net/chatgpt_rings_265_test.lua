-- ChatGPT's review of the 2.6.5 network (13 Dec 2026), the items proven here with a test that failed on the code it read:
--   4   a table never undoes a newer direct word: her own row in a table that waited behind her D, or another driver's row of
--       her, leaves the price and state her D gave; a table that says otherwise gets her asked herself, 45 s after her last question
--       (2.9.6: however new its news is: only her own word changes what I show of her).
--   6   a table's header names a place (a voice for the channel walk) only once the table is taken as an answer to my question:
--       a late or unasked one names nothing.
--   9   a saved name of unknown version gets a plain question first (a 2.6.4 driver would read a table question as a list
--       request and keep a subscription 260 s); a 2.6.5 driver whose D answers it is asked for her table at once.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR = T.TESTCHAR

local SPOT = "Ratchet"

local function tRider(w, known)
	local r = R.rider(w, TESTCHAR, { rewrite = R.onLists, packed = true, turn = true })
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

---------------------------------------------------------------------------
-- 4. direct state stays authoritative
---------------------------------------------------------------------------

-- Ann's price went from 5000 to 8000: her table (built at 5000) and her D (8000) answer the rider's table question, in the
-- order given; every plain question gets her D at 8000.
local function selfRowScene(seed, tableFirst)
	local w = T.newWorld({ seed = seed })
	local r = tRider(w, { "Ann Pricer" })
	w:addBot("Ann Pricer", { spot = SPOT })
	T.settle(w)
	local ver = r.W.VERSION
	r.W.UI.Toggle(true)
	local seen, tables = 0, 0
	for _ = 1, 20 do
		w:advance(1)
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			if qs[i].to == "Ann Pricer" then
				if qs[i].ask == "l" then
					tables = tables + 1
					if tableFirst then
						zFrom(w, r, "Ann Pricer", { row("Ann Pricer", "o", 5000, 0, 1) })
						dFrom(w, r, "Ann Pricer", ver, 8000)
					else
						dFrom(w, r, "Ann Pricer", ver, 8000)
						zFrom(w, r, "Ann Pricer", { row("Ann Pricer", "o", 5000, 0, 1) })
					end
				else
					dFrom(w, r, "Ann Pricer", ver, 8000)
				end
			end
		end
		seen = #qs
	end
	local d = listed(r, "Ann Pricer")
	return w, d, tables
end

test("chatgpt 4: her own row in a table that waited behind her newer D leaves the D's price (both orders)", function()
	for _, tableFirst in ipairs({ false, true }) do
		local label = tableFirst and "table, then D" or "D, then table"
		local w, d, tables = selfRowScene(51, tableFirst)
		ok(tables >= 1, label .. ": her table was asked")
		ok(d ~= nil and not d.told, label .. ": listed first-hand")
		eq(d and d.price, 8000, label .. ": her D's price stands")
		T.clean(w)
	end
end)

test("chatgpt 4: another driver's row of her never changes the price her own D gave; she is asked herself at the next turn (both orders)", function()
	for _, tellerFirst in ipairs({ false, true }) do
		local label = tellerFirst and "teller first" or "her D first"
		local w = T.newWorld({ seed = 52 })
		local r = tRider(w, { "Bob Teller" })
		w:addBot("Bob Teller", { spot = SPOT })
		w:addBot("Ann Pricer", { spot = SPOT })
		T.settle(w)
		local ver = r.W.VERSION
		if not tellerFirst then dFrom(w, r, "Ann Pricer", ver, 8000) w:advance(1) end
		r.W.UI.Toggle(true)
		local seen, toldAt, annAsked = 0, nil, nil
		for _ = 1, 90 do
			w:advance(1)
			local qs = qsFrom(w, TESTCHAR)
			for i = seen + 1, #qs do
				local to = qs[i].to
				if to == "Bob Teller" then
					dFrom(w, r, "Bob Teller", ver, 6000)
					if qs[i].ask == "l" and not toldAt then
						zFrom(w, r, "Bob Teller", { row("Bob Teller", "o", 6000, 0, 1), row("Ann Pricer", "o", 5000, 0, 1) })
						toldAt = now(r)
						if tellerFirst then w:advance(1) dFrom(w, r, "Ann Pricer", ver, 8000) end
					end
				elseif to == "Ann Pricer" then
					-- (she answers nothing more: what the rider shows of her is her first D, or a table's word)
					if toldAt and qs[i].ask == "l" and not annAsked then annAsked = now(r) - toldAt end
				end
			end
			seen = #qs
		end
		local d = listed(r, "Ann Pricer")
		ok(toldAt ~= nil, label .. ": Bob's table came")
		ok(d ~= nil and not d.told, label .. ": Ann listed first-hand")
		eq(d and d.price, 8000, label .. ": her own D's price stands")
		if not tellerFirst then
			ok(annAsked ~= nil and annAsked <= 60, label .. ": Ann asked herself for her table within a turn (" .. tostring(annAsked) .. ")")
		end
		T.clean(w)
	end
end)

-- (2.9.6) turned round: before, news surely newer than her D was taken from another driver's table. Now it only gets her asked
-- herself: the true change (her price is 5000 now, her own beacon about it was lost) comes with her own answer, at the latest
-- when 45 s have passed since the last question to her (here the window's opening asked her).
test("chatgpt 4: another driver's newer row of her, long after her own D, changes nothing; her own answer brings the change within a turn", function()
	for _, seed in ipairs({ 56, 57, 58 }) do
		local w = T.newWorld({ seed = seed })
		local r = tRider(w, { "Bob Teller" })
		w:addBot("Bob Teller", { spot = SPOT })
		w:addBot("Ann Pricer", { spot = SPOT })
		T.settle(w)
		local ver = r.W.VERSION
		dFrom(w, r, "Ann Pricer", ver, 8000)
		w:advance(10)
		r.W.UI.Toggle(true)
		local seen, toldAt, before, newAt = 0, nil, nil, nil
		for _ = 1, 100 do
			w:advance(1)
			local qs = qsFrom(w, TESTCHAR)
			local d = listed(r, "Ann Pricer")
			if toldAt and not newAt then
				if d and d.price == 5000 then newAt = now(r) else before = d and d.price end
			end
			for i = seen + 1, #qs do
				if qs[i].to == "Bob Teller" then
					dFrom(w, r, "Bob Teller", ver, 6000)
					if qs[i].ask == "l" and not toldAt then
						zFrom(w, r, "Bob Teller", { row("Bob Teller", "o", 6000, 0, 1), row("Ann Pricer", "o", 5000, 0, 1) })
						w:advance(0.5)
						toldAt = now(r)
						eq(listed(r, "Ann Pricer").price, 8000, "his table came: her own word stands")
					end
				elseif qs[i].to == "Ann Pricer" and toldAt then
					eq(before or 8000, 8000, "until she speaks")
					dFrom(w, r, "Ann Pricer", ver, 5000)
				end
			end
			seen = #qs
		end
		ok(toldAt, "Bob's table came")
		local d = listed(r, "Ann Pricer")
		ok(d ~= nil and not d.told, "Ann listed first-hand")
		ok(newAt ~= nil and newAt - toldAt <= 60, "seed " .. seed .. ": her own answer brought 5000 within a turn: " .. tostring(newAt and newAt - toldAt) .. " s")
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- 6. a table names a place only as an answer
---------------------------------------------------------------------------

test("chatgpt 6: a late or unasked table's header names no place; an answer's does", function()
	local w = T.newWorld({ seed = 53 })
	local r = tRider(w, {})
	w:addBot("Hdr Teller", { spot = SPOT })
	T.settle(w)
	dFrom(w, r, "Hdr Teller", r.W.VERSION)
	w:advance(1)
	local RL, key = r.W.Mod("Net.RingList"), r.W.Key("Hdr Teller")
	r.W.ChannelPlaceFlag = function() return "3" end
	local z = RL.buildZ("f", { row("Hdr Teller", "o", 6000, 0, 1) }, nil, SPOT)
	r.W.ChannelPlaceFlag = nil
	local got
	r.W.modules["Net.ChannelSlots"] = r.W.modules["Net.ChannelSlots"] or { seq = 0, deps = {}, opts = {} }
	r.W.Mod("Net.ChannelSlots").noteNamed = function(k, i) got = k .. "=" .. tostring(i) end
	local TT = r.W.Mod("Net.RingTurn").TT
	TT.asked[key] = nil
	RL.heardZ("Hdr Teller", "Hdr Teller", key, z, "WHISPER")
	eq(got, nil, "unasked: no place noted")
	local K = r.W.Mod("Net.RingRider").K
	TT.asked[key] = { at = now(r) - K.TURN_KEEP - 1, rec = {}, why = "poll" }
	RL.heardZ("Hdr Teller", "Hdr Teller", key, z, "WHISPER")
	eq(got, nil, "late (her question over): no place noted")
	TT.asked[key] = { at = now(r), rec = { sentAt = now(r) }, why = "poll" }
	RL.heardZ("Hdr Teller", "Hdr Teller", key, z, "WHISPER")
	eq(got, key .. "=3", "an answer: her place noted")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 9. unknown versions get a plain question first
---------------------------------------------------------------------------

test("chatgpt 9: a saved name of unknown version gets a plain question first; a 2.6.5 driver's D gets her table asked at once, a 2.6.4 driver's none", function()
	for _, ver in ipairs({ "2.6.4", "new" }) do
		local w = T.newWorld({ seed = 54 })
		local r = tRider(w, { "Sav Driver" })
		w:addBot("Sav Driver", { spot = SPOT })
		T.settle(w)
		local v = ver == "new" and r.W.VERSION or ver
		r.W.UI.Toggle(true)
		local seen, first, dAt, tableAfter, lists = 0, nil, nil, nil, 0
		for _ = 1, 30 do
			w:advance(1)
			local qs = qsFrom(w, TESTCHAR)
			for i = seen + 1, #qs do
				if qs[i].to == "Sav Driver" then
					if not first then first = qs[i] end
					if qs[i].ask == "l" and (qs[i].fields[7] or "") ~= "" then
						lists = lists + 1
						if dAt and not tableAfter then tableAfter = now(r) - dAt end
					end
					if not dAt then dFrom(w, r, "Sav Driver", v) dAt = now(r) end
				end
			end
			seen = #qs
		end
		ok(first ~= nil, ver .. ": she was asked")
		eq(first and (first.fields[5] or ""), "", ver .. ": the first question is a plain one (no list asked)")
		ok(listed(r, "Sav Driver") ~= nil, ver .. ": listed from her D")
		if ver == "new" then
			ok(tableAfter ~= nil and tableAfter <= 3, ver .. ": her table asked within 3 s of her D (" .. tostring(tableAfter) .. ")")
		else
			eq(lists, 0, ver .. ": no table question to a 2.6.4 driver")
		end
		T.clean(w)
	end
end)

test("chatgpt 9: an opening answered through a probe asks no third driver", function()
	local w = T.newWorld({ seed = 55 })
	local names = {}
	for i = 1, 30 do names[i] = ("Sav %02d"):format(i) end
	local r = tRider(w, names)
	for _, name in ipairs(names) do w:addBot(name, { spot = SPOT }) end
	T.settle(w)
	local ver = r.W.VERSION
	r.W.UI.Toggle(true)
	local seen, answering, n = 0, {}, 0
	for _ = 1, 12 do
		w:advance(1)
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			local to = qs[i].to
			if answering[to] == nil and n < 2 then answering[to], n = true, n + 1 end
			if answering[to] then
				dFrom(w, r, to, ver)
				if qs[i].ask == "l" then zFrom(w, r, to, { row(to, "o", 6000, 0, 1) }) end
			end
		end
		seen = #qs
	end
	local TT = r.W.Mod("Net.RingTurn").TT
	eq(n, 2, "the opening asked two drivers, and both answered")
	eq(TT.st.landed, 2, "each was asked for her table as her D landed")
	eq(TT.st.third, 0, "no third question of the opening")
	T.clean(w)
end)

-- 2.9.20: plain questions to drivers of other days leave with the opening, one a second; they counted against K.LANDED_CAP, and the
-- first driver who answered was not asked for a table
test("list first 2920: the opening's two are asked for their table as they answer, whatever else has left; the cap stays for the others", function()
	for _, why in ipairs({ "opening", "third" }) do
		local w = T.newWorld({ seed = 56 })
		local names = {}
		for i = 1, 30 do names[i] = ("Sav %02d"):format(i) end
		local r = tRider(w, names)
		for _, name in ipairs(names) do w:addBot(name, { spot = SPOT }) end
		T.settle(w)
		r.W.UI.Toggle(true)
		w:advance(3)
		local TT, K, fb = r.W.Mod("Net.RingTurn").TT, r.W.Mod("Net.RingRider").K, r.W.Mod("Net.Base").fb
		local first = {}
		for key, a in pairs(TT.asked) do
			if a.probe and a.why == "opening" then first[#first + 1] = key a.why = why end
		end
		eq(#first, 2, "control: the opening asked two drivers a plain question")
		while #fb.qSent < K.LANDED_CAP + 2 do fb.qSent[#fb.qSent + 1] = now(r) end
		ok(#fb.qSent < r.W.Mod("Net.Base").NETK.Q_CAP - 2, "control: there is room for two more questions: " .. #fb.qSent)
		for _, name in ipairs(names) do
			for _, key in ipairs(first) do if r.W.Key(name) == key then dFrom(w, r, name, r.W.VERSION) end end
		end
		w:advance(3)
		eq(TT.st.landed or 0, why == "opening" and 2 or 0, why .. ": asked for their table as their D landed")
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- 2.9.21: the first minute does not hang on one busy driver
---------------------------------------------------------------------------

-- A rider who has heard n updated drivers herself, her window still closed
local function heardWorld(seed, n)
	local w = T.newWorld({ seed = seed })
	local r, names = tRider(w), {}
	for i = 1, n do
		names[i] = ("Near %02d"):format(i)
		w:addBot(names[i], { spot = SPOT })
	end
	T.settle(w)
	for _, name in ipairs(names) do dFrom(w, r, name, r.W.VERSION) end
	w:advance(2)
	return w, r, names
end

-- The table questions she sent, those after the first `from` messages
local function tableQs(w, from)
	local out, qs = {}, qsFrom(w, TESTCHAR)
	for i = (from or 0) + 1, #qs do
		if qs[i].ask == "l" then out[#out + 1] = qs[i] end
	end
	return out
end

-- A driver with many askers waiting answers a table question with the D alone (Net.Beacons NETK.TURN_BUSY). Every table question of
-- the first 35 s is answered so, but the table-th (nil: all of them); returns how many table questions left in that time.
local function askedWith(seed, tableNo)
	local w, r = heardWorld(seed, 12)
	r.W.UI.Toggle(true)
	local seen, n = 0, 0
	for _ = 1, 35 do
		w:advance(1)
		local qs = tableQs(w)
		for i = seen + 1, #qs do
			n = n + 1
			dFrom(w, r, qs[i].to, r.W.VERSION)
			if n == tableNo then zFrom(w, r, qs[i].to, { row(qs[i].to, "o", 6000, 0, 1), row("Far One", "o", 6000, 3, 2) }) end
		end
		seen = #qs
	end
	local K, to = r.W.Mod("Net.RingRider").K, {}
	for _, q in ipairs(tableQs(w)) do
		ok(not to[q.to], "nobody is asked twice: " .. q.to)
		to[q.to] = true
	end
	T.clean(w)
	return n, K
end

test("minute 2921: a driver answers with the D alone: while no table has come the next is asked at once, K.ALONE_MAX times at most", function()
	local n, K = askedWith(57, nil)
	ok(n > K.OPEN_ASK, "more were asked than the opening's two (" .. n .. ")")
	ok(n <= K.OPEN_ASK + K.ALONE_MAX + 1, "and no storm of questions (" .. n .. ")")
end)

test("minute 2921: where nobody gives a table the extra questions end with the first minute: later the turns alone go on", function()
	local w, r = heardWorld(57, 12)
	local TT, K = r.W.Mod("Net.RingTurn").TT, r.W.Mod("Net.RingRider").K
	r.W.UI.Toggle(true)
	local seen, late = 0, 0
	for t = 1, 300 do
		w:advance(1)
		local qs = tableQs(w)
		for i = seen + 1, #qs do
			if t > 65 then late = late + 1 end
			dFrom(w, r, qs[i].to, r.W.VERSION)
		end
		seen = #qs
	end
	ok(late <= 300 / K.POLL + 1, "one question a turn at most: " .. late .. " in 235 s, a turn is " .. K.POLL .. " s")
	T.clean(w)
end)

-- (A window may stand open for hours. The drivers answer, but only the first question, or every fourth one, brings a table.)
test("minute 2921: after two minutes a D alone brings no extra question, whether tables come or not", function()
	for _, every in ipairs({ 1000, 4 }) do
		local w, r = heardWorld(57, 12)
		local K = r.W.Mod("Net.RingRider").K
		r.W.UI.Toggle(true)
		local seen, late = 0, 0
		for t = 1, 1020 do
			w:advance(1)
			local qs = tableQs(w)
			for i = seen + 1, #qs do
				if t > 120 then late = late + 1 end
				dFrom(w, r, qs[i].to, r.W.VERSION)
				if i % every == 1 then zFrom(w, r, qs[i].to, { row(qs[i].to, "o", 6000, 0, 1), row("Far One", "o", 6000, 3, 2) }) end
			end
			seen = #qs
		end
		ok(late >= 10 and late <= 900 / K.POLL, "a table with one question in " .. every .. ": " .. late .. " questions in 15 minutes, a turn is " .. K.POLL .. " s")
		T.clean(w)
	end
end)

test("minute 2921: a lone driver who answers with the D alone is asked again only K.SAME_GAP s later", function()
	local w, r = heardWorld(57, 1)
	local K = r.W.Mod("Net.RingRider").K
	r.W.UI.Toggle(true)
	local seen, last, least = 0, nil, 1000
	for t = 1, 300 do
		w:advance(1)
		local qs = tableQs(w)
		for i = seen + 1, #qs do
			if last then least = math.min(least, t - last) end
			last = t
			dFrom(w, r, qs[i].to, r.W.VERSION)
		end
		seen = #qs
	end
	ok(seen >= 4 and least >= K.SAME_GAP, seen .. " questions, the closest two " .. least .. " s apart")
	T.clean(w)
end)

test("minute 2921: once a table has come a D alone brings one other driver at most", function()
	local n, K = askedWith(57, 1)
	ok(n <= K.OPEN_ASK + 1, "the opening's two and one more at most (" .. n .. ")")
end)

test("minute 2921: K.OWN_ROOM table questions in 70 s go when plain questions have used the room up, and no more", function()
	for _, spent in ipairs({ false, true }) do
		local w, r = heardWorld(58, 12)
		local TT, K, base = r.W.Mod("Net.RingTurn").TT, r.W.Mod("Net.RingRider").K, r.W.Mod("Net.Base")
		r.W.UI.Toggle(true)
		w:advance(3)
		local before = #qsFrom(w, TESTCHAR)
		for _ = 1, base.NETK.Q_CAP do base.fb.qSent[#base.fb.qSent + 1] = now(r) end
		TT.tableQ = {}
		if spent then for i = 1, K.OWN_ROOM or 5 do TT.tableQ[i] = now(r) end end
		TT.turns, TT.nextAt = 0, now(r) + 1
		w:advance(5)
		eq(#tableQs(w, before) > 0, not spent, (spent and "its own room is used up too" or "its own room is free") .. ": the turn's table question")
		T.clean(w)
	end
end)

test("minute 2921: a driver heard on WuberNet is not preferred in the first K.FAR_ASK s, and is after them", function()
	for _, ago in ipairs({ 5, 100 }) do
		local w, r, names = heardWorld(59, 12)
		local TT, slots = r.W.Mod("Net.RingTurn").TT, r.W.Mod("Net.ChannelSlots")
		local far = r.W.Key(names[7])
		local was = slots.farDriver
		-- (as if heard there `ago` s ago)
		slots.farDriver = function(key, since) return key == far and ago >= (since or 0) end
		r.W.UI.Toggle(true)
		w:advance(2)
		local hits = 0
		for _ = 1, 8 do
			TT.farAt, TT.asked, TT.last = nil, {}, nil
			r.W.Mod("Net.Base").fb.qSent, r.W.Mod("Net.Base").fb.qAt = {}, {}
			local before = #qsFrom(w, TESTCHAR)
			TT.turns, TT.nextAt = 0, now(r)
			w:advance(2)
			local q = tableQs(w, before)[1]
			if q and r.W.Key(q.to) == far then hits = hits + 1 end
		end
		slots.farDriver = was
		if ago == 5 then ok(hits < 8, "heard 5 s ago: one of twelve like the others (" .. hits .. " of 8)")
		else eq(hits, 8, "heard 100 s ago: asked first, every time") end
		T.clean(w)
	end
end)

-- (Asking another driver writes a new row into the table of those asked. Done while that table is gone through, Lua may leave out
-- some of its rows, or end with an error.)
test("minute 2921: when several drivers asked stay silent at once, each of them is seen to in the same second, and one other is asked", function()
	for _, n in ipairs({ 4, 8 }) do
		local w, r, names = heardWorld(60 + n, 12)
		local TT, K = r.W.Mod("Net.RingTurn").TT, r.W.Mod("Net.RingRider").K
		r.W.UI.Toggle(true)
		w:advance(3)
		local t, recs, fb = now(r), {}, r.W.Mod("Net.Base").fb
		for key in pairs(TT.asked) do TT.asked[key] = nil end
		fb.qSent, fb.qAt = {}, {}
		for i = 1, n do
			fb.answeredAt[r.W.Key(names[i])] = nil
			recs[i] = { at = t - K.FAILOVER, rec = { sentAt = t - K.FAILOVER }, why = "turn", told = false }
			TT.asked[r.W.Key(names[i])] = recs[i]
		end
		TT.failAt, TT.pollAt, TT.nextAt, TT.st.failover = -1000, t, t + 60, 0
		local errors = #w.errors
		w:advance(1)
		local open = 0
		for i = 1, n do if not recs[i].done then open = open + 1 end end
		eq(open, 0, "left out of " .. n .. " asked")
		eq(TT.st.failover, 1, "one other driver asked")
		eq(#w.errors, errors, "no error")
		T.clean(w)
	end
end)
