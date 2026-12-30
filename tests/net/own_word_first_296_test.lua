-- 2.9.6: a driver's own word counts before others'.
--   hour      WUBER HOUR marks count in that hour by the realm's clock and at its price, and go when it is over
--   state     another driver's table never changes the state or price a driver gave herself; she is asked, her answer does
--   order     a driver known only from others' tables stands below every open one heard first-hand, in every list, and names
--             no price and wins no suggestion before them; with told rows alone everything is as it was
--   version   a newer version is believed up to one above ours in its first number, once a third of the players who say a
--             newer one say it; they may lower a saved one; the founder's word goes before theirs; a saved one that cannot be
--             is cleared at login
--   realm     a guessed realm type leaves nobody out: no beacon, saved driver, contact or passed-on name
--   summoner  a founder or a VIG is named as the one who summons by themselves alone; only a player's name is shown
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ME, SPOT = T.TESTCHAR, "Ratchet"

local function beacon(r, o)
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[7] = o.dest or SPOT, "1413", "500", "500", tostring(o.price or 6000), o.state or "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", o.ver or r.W.VERSION, "0", "1", "1"
	for k, v in pairs(o.f or {}) do f[k] = v end
	return "D~1~" .. table.concat(f, "~")
end
local function say(w, r, name, o)
	o = o or {}
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, beacon(r, o), o.chat or "WHISPER", r)
end
local function row(r, name) return r.W.drivers[r.W.Key(name)] end
local function setClock(r, h, m) r.env.GetGameTime = function() return h, m end end

---------------------------------------------------------------------------
-- WUBER HOUR
---------------------------------------------------------------------------

test("own word 296 hour: a WUBER HOUR mark counts in the hour by the realm's clock, a minute at both ends, and at 67s or less", function()
	local w = T.newWorld({ seed = 11 })
	local r = T.rider(w, ME)
	T.settle(w)
	local function mark(h, m, price)
		setClock(r, h, m)
		say(w, r, "Hour Driver", { price = price or 6700, f = { [33] = "1" } })
		return row(r, "Hour Driver").wuberHour
	end
	eq(mark(12, 0), nil, "noon")
	eq(mark(16, 18), nil, "16:18, two minutes before")
	eq(mark(16, 19), true, "16:19, the minute before")
	eq(mark(16, 20), true, "16:20")
	eq(mark(16, 50, 5000), true, "a lower fare is fine")
	eq(mark(16, 50, 6701), nil, "a fare above the hour's")
	eq(mark(17, 19), true, "17:19")
	eq(mark(17, 20), true, "17:20, the minute after")
	eq(mark(17, 21), nil, "17:21")
	r.env.GetGameTime = function() return nil end
	say(w, r, "Hour Driver", { price = 6700, f = { [33] = "1" } })
	eq(row(r, "Hour Driver").wuberHour, nil, "no clock yet")
	setClock(r, 12, 0)
	say(w, r, "Hour Driver", { price = 9000, f = { [33] = "1" } })
	say(w, r, "Plain Driver", { price = 5000 })
	for _, o in ipairs({ "price", "ready", "best" }) do
		eq(r.W.DriverList.Sorted(o)[1].name, "Plain Driver", "outside the hour the lower fare is first: " .. o)
	end
	T.clean(w)
end)

test("own word 296 hour: the marks go when the hour is over, with no word from the driver", function()
	local w = T.newWorld({ seed = 12 })
	local r = T.rider(w, ME)
	T.settle(w)
	setClock(r, 17, 19)
	say(w, r, "Hour Driver", { price = 6700, f = { [33] = "1" } })
	say(w, r, "Plain Driver", { price = 5000 })
	w:advance(15)
	eq(row(r, "Hour Driver").wuberHour, true, "still the hour")
	eq(r.W.DriversSorted()[1].name, "Hour Driver", "first in the hour")
	setClock(r, 17, 21)
	w:advance(12)
	eq(row(r, "Hour Driver").wuberHour, nil, "over")
	eq(r.W.DriversSorted()[1].name, "Plain Driver", "the lower fare is first again")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Her own state and price
---------------------------------------------------------------------------

local function tableFrom(w, r, from, rows)
	local fields = r.W.Mod("Net.RingList").buildZ("f", rows, nil, SPOT)
	w:inject(from, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
end

test("own word 296 state: tables that say otherwise change nothing; each driver is asked herself and told rows keep their turns", function()
	local w = T.newWorld({ seed = 13 })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	local known, extra = { "Ann Known", "Ben Known", "Cat Known", "Dan Known" }, { "Eve Listed", "Fay Listed", "Gus Listed" }
	for _, n in ipairs(known) do say(w, r, n, { chat = "CHANNEL", price = 6000 }) end
	for _, n in ipairs(extra) do w:addBot(n, { spot = SPOT }) end
	say(w, r, "Tia Teller", { price = 9000 })
	w:advance(8)
	r.W.UI.Toggle(true)
	local seen, asked, wrong, at = 0, {}, 0, 0
	for s = 1, 420 do
		w:advance(1)
		if s % 100 == 0 then for _, n in ipairs(known) do say(w, r, n, { chat = "CHANNEL", price = 6000 }) end end
		local qs = T.msgs(w, "Q", ME, "WHISPER")
		for i = seen + 1, #qs do
			local to = qs[i].target
			if to == "Tia Teller" then
				say(w, r, to, { price = 9000 })
				local rows = { }
				for _, n in ipairs(known) do rows[#rows + 1] = { name = n, state = "b", price = 90000, age = 0, mark = 1 } end
				for _, n in ipairs(extra) do rows[#rows + 1] = { name = n, state = "o", price = 7000, age = 0, mark = 1 } end
				tableFrom(w, r, to, rows)
			elseif w:player(to) then
				asked[to] = (asked[to] or 0) + 1
				say(w, r, to, { price = to:find("Known") and 6000 or 7000 })
			end
		end
		seen = #qs
		for _, n in ipairs(known) do
			local d = row(r, n)
			if d and not d.told and (d.state ~= "open" or d.price ~= 6000) then wrong = wrong + 1 at = s end
		end
	end
	eq(wrong, 0, "seconds a driver showed another's word (last at " .. at .. " s)")
	local k, e = 0, 0
	for _, n in ipairs(known) do if asked[n] then k = k + 1 end end
	for _, n in ipairs(extra) do if asked[n] then e = e + 1 end end
	ok(k >= 2, "drivers a table spoke of were asked themselves: " .. k)
	ok(e >= 2, "and the ones known only from it got their question too: " .. e)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The order, the prices, the suggestions
test("own word 296 state: a driver a table says otherwise of is asked at once, at most a few in 45 s, nobody twice in 45 s", function()
	local w = T.newWorld({ seed = 14 })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	local K = r.W.Mod("Net.RingRider").K
	local known = { "Ann Known", "Ben Known", "Cat Known", "Dan Known", "Eve Known", "Fay Known" }
	for _, n in ipairs(known) do say(w, r, n, { chat = "CHANNEL", price = 6000 }) end
	say(w, r, "Tia Teller", { price = 9000 })
	w:advance(8)
	r.W.UI.Toggle(true)
	local seen, plain, last, toldAt, newAt = 0, {}, {}, nil, nil
	for s = 1, 240 do
		w:advance(1)
		local changed = s >= 70 -- (from here on their price is 5000; the beacons that said so were lost)
		if toldAt and not newAt then
			for _, n in ipairs(known) do if row(r, n) and row(r, n).price == 5000 then newAt = s end end
		end
		local qs = T.msgs(w, "Q", ME, "WHISPER")
		for i = seen + 1, #qs do
			local to = qs[i].target
			local _, _, f = r.W.Decode(qs[i].text)
			local list = f and f[5] == "l"
			if changed and not list and to:find("Known") then
				plain[#plain + 1] = s
				ok(not last[to] or s - last[to] >= K.OPEN_SKIP - 1, to .. " asked twice within 45 s: " .. s .. " after " .. tostring(last[to]))
			end
			last[to] = s
			say(w, r, to, { price = to == "Tia Teller" and 9000 or changed and 5000 or 6000 })
			if list then
				local rows = {}
				for _, n in ipairs(known) do
					if n ~= to then rows[#rows + 1] = { name = n, state = "o", price = changed and 5000 or 6000, age = 0, mark = 1 } end
				end
				tableFrom(w, r, to, rows)
				if changed then toldAt = toldAt or s end
			end
		end
		seen = #qs
	end
	ok(toldAt, "a table told of the change")
	ok(newAt and newAt - toldAt <= 10, "the first own answer: " .. tostring(newAt and newAt - toldAt) .. " s after it")
	for i = 1, #plain do
		local n = 0
		for j = i, #plain do if plain[j] - plain[i] < K.POLL - 1 then n = n + 1 end end
		ok(n <= K.RECHECK_MAX, n .. " questions within 45 s from " .. plain[i])
	end
	for _, n in ipairs(known) do eq(row(r, n) and row(r, n).price, 5000, n .. " at the end") end
	T.clean(w)
end)

test("own word 296 state: with more changed drivers than questions the one whose own word is oldest is asked first, and nobody is left waiting for minutes", function()
	local w = T.newWorld({ seed = 15 })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	local known, price, own, longest, who = {}, 6000, {}, 0, nil
	for i = 1, 14 do known[i] = ("Dr%s Known"):format(string.char(96 + i)) end
	for _, n in ipairs(known) do say(w, r, n, { chat = "CHANNEL", price = price }) own[n] = 0 end
	w:advance(8)
	r.W.UI.Toggle(true)
	local seen = 0
	for s = 1, 900 do
		w:advance(1)
		if s % 60 == 0 then price = price + 100 end -- (every fare changes each minute, and no beacon reaches the rider)
		local qs = T.msgs(w, "Q", ME, "WHISPER")
		for i = seen + 1, #qs do
			local to = qs[i].target
			local _, _, f = r.W.Decode(qs[i].text)
			own[to] = s
			say(w, r, to, { price = price })
			if f and f[5] == "l" then
				local rows = {}
				for k = 1, #known do -- (one message does not hold them all: another one first each time)
					local n = known[(s + k) % #known + 1]
					if n ~= to then rows[#rows + 1] = { name = n, state = "o", price = price, age = 0, mark = 1 } end
				end
				tableFrom(w, r, to, rows)
			end
		end
		seen = #qs
		for _, n in ipairs(known) do
			local d = row(r, n)
			if d and not d.told and s - own[n] > longest then longest, who = s - own[n], n end
		end
	end
	ok(longest <= 240, "the longest a driver waited to be asked: " .. longest .. " s (" .. tostring(who) .. ")")
	T.clean(w)
end)

-- A busy driver, a teller whose table speaks of her whenever it is asked for, and what the driver answers when she is asked.
-- o: said (the state in the table), price (there), age (of that news, s), answer (her own state when asked)
local function busyScene(seed, o)
	local w = T.newWorld({ seed = seed })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	say(w, r, "Bea Busy", { chat = "CHANNEL", price = 6000, state = "busy" })
	say(w, r, "Tia Teller", { price = 9000 })
	w:advance(20)
	r.W.UI.Toggle(true)
	local s = { w = w, r = r, told = {}, asked = {}, states = {}, prices = {} }
	local seen = 0
	function s.play(secs)
		for _ = 1, secs do
			w:advance(1)
			local d = row(r, "Bea Busy")
			s.states[#s.states + 1], s.prices[d and d.price or 0] = d and d.state or "none", true
			local qs = T.msgs(w, "Q", ME, "WHISPER")
			for i = seen + 1, #qs do
				local _, _, f = r.W.Decode(qs[i].text)
				if qs[i].target == "Bea Busy" then
					s.asked[#s.asked + 1] = { at = #s.states, list = f and f[5] == "l" }
					say(w, r, "Bea Busy", { price = 6000, state = o.answer })
				elseif qs[i].target == "Tia Teller" then
					say(w, r, "Tia Teller", { price = 9000 })
					if f and f[5] == "l" and not s.mute then
						s.told[#s.told + 1] = #s.states
						tableFrom(w, r, "Tia Teller", { { name = "Bea Busy", state = o.said or "o", price = o.price or 6000, age = o.age or 0, mark = 1 } })
					end
				end
			end
			seen = #qs
		end
	end
	return s
end

test("own word 296 state: a busy driver a table calls open again shows so at once, at her own price; no question of its own, she is asked at a turn", function()
	local s = busyScene(15, { answer = "open" })
	local K = s.r.W.Mod("Net.RingRider").K
	local TT = s.r.W.Mod("Net.RingTurn").TT
	s.mute = true -- (the opening asks both; the table that counts is a later one)
	s.play(10)
	say(s.w, s.r, "Bea Busy", { price = 6000, state = "busy" })
	s.mute = false
	local from
	for _ = 1, 160 do
		s.play(1)
		if TT.st.freed and not from then
			from = #s.states
			eq(row(s.r, "Bea Busy").state, "open", "open at once")
			eq(row(s.r, "Bea Busy").told, nil, "still the row of her own word")
		end
	end
	ok(from, "a table freed her")
	ok(s.told[1] and from - s.told[1] <= 1, "as soon as it came")
	local first
	for _, q in ipairs(s.asked) do if q.at > from and not first then first = q end end
	ok(first, "she is asked herself")
	eq(first.list, true, "at a turn: a question for her table, not one more")
	ok(first.at - from >= 20 and first.at - from <= K.POLL * 2 + 10, "at the next turn: " .. (first.at - from) .. " s later")
	s.prices[0] = nil
	local n = 0
	for _ in pairs(s.prices) do n = n + 1 end
	eq(n, 1, "one price all along: her own")
	T.clean(s.w)
end)

test("own word 296 state: she answers that she is busy: busy it is, and no table opens her again for 150 s", function()
	local s = busyScene(16, { answer = "busy" })
	local TT, K = s.r.W.Mod("Net.RingTurn").TT, s.r.W.Mod("Net.RingRider").K
	s.play(400)
	ok((TT.st.freed or 0) >= 1, "a table called her open")
	local spans, open = {}, 0
	for i, st in ipairs(s.states) do
		if st == "open" then
			open = open + 1
			if s.states[i - 1] ~= "open" then spans[#spans + 1] = i end -- (each time it starts)
		end
	end
	for i = 2, #spans do ok(spans[i] - spans[i - 1] >= K.ROW_LIFE, "open again after " .. (spans[i] - spans[i - 1]) .. " s") end
	ok(open <= 200, "seconds shown open against her word: " .. open)
	T.clean(s.w)
end)

test("own word 296 state: a table never makes her busy, dearer or cheaper, and old news frees nobody", function()
	for i, o in ipairs({ { said = "o", price = 5000 }, { said = "o", price = 9000 }, { said = "b", price = 5000 }, { said = "o", age = 200 } }) do
		o.answer = "busy"
		local s = busyScene(16 + i, o)
		s.play(150)
		ok(#s.told > 0, "a table spoke of her")
		eq(s.r.W.Mod("Net.RingTurn").TT.st.freed, nil, "case " .. i .. ": not taken")
		for _, st in ipairs(s.states) do eq(st, "busy", "case " .. i) end
		for p in pairs(s.prices) do eq(p, 6000, "case " .. i .. ": her own price") end
		T.clean(s.w)
	end
end)

---------------------------------------------------------------------------

local function put(r, name, dest, price, o)
	o = o or {}
	local W = r.W
	local p = W.ExactPlace(dest)
	local d = { key = W.Key(name), name = name, addr = name, dest = dest, price = price, state = o.state or "open", team = 3, heard = W.Now(),
		mapID = p and p.mapID, x = p and p.x, y = p and p.y, told = o.told, rank = o.rank, creator = o.creator, avgSummon = o.avg }
	W.drivers[d.key] = d
	return d
end
local function names(list)
	local out = {}
	for _, d in ipairs(list) do out[#out + 1] = d.name end
	return table.concat(out, ",")
end

-- (from here on fares of 1g and more, as version 3's drivers ask: a very low one has rules of its own, tests/net/quiet_price_test.lua)
test("own word 296 order: a driver known only from others' tables stands below every open one heard first-hand, in every order", function()
	local w = T.newWorld({ seed = 14, realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, ME)
	T.settle(w)
	put(r, "Ann Own", SPOT, 19000)
	put(r, "Ben Own", SPOT, 18000)
	put(r, "Cat Own", SPOT, 15500, { state = "busy" })
	put(r, "Tod Told", SPOT, 15000, { told = true, avg = 10, rank = 900 })
	put(r, "Una Told", SPOT, 15100, { told = true })
	put(r, T.ANITA, SPOT, 15200, { told = true, creator = true })
	for _, o in ipairs({ "price", "ready", "best" }) do
		local list = r.W.DriverList.Sorted(o)
		local at = {}
		for i, d in ipairs(list) do at[d.name] = i end
		for _, told in ipairs({ "Tod Told", "Una Told", T.ANITA }) do
			ok(at[told] > at["Ann Own"] and at[told] > at["Ben Own"], o .. ": " .. told .. " is below the open ones: " .. names(list))
		end
		eq(#list, 6, o .. ": nobody is lost")
	end
	eq(names(r.W.UI.Drivers()), "Ben Own,Ann Own,Tod Told,Una Told," .. T.ANITA .. ",Cat Own", "the screen's list: open, then told, then busy")
	-- how strongly a pin and a card glow: what the suggestions choose by
	local own = r.W.Prominence(row(r, "Ann Own"))
	for _, told in ipairs({ "Tod Told", "Una Told", T.ANITA }) do
		ok(r.W.Prominence(row(r, told)) < own, told .. " glows less than the dearest open driver heard first-hand")
	end
	eq(r.W.Prominence(row(r, "Ben Own")), 0.7, "the lowest fare heard first-hand is the strongest: told fares do not count against it")
	T.clean(w)
end)

test("own word 296 order: with told rows alone the order, the glow and the prices are as they were", function()
	local w = T.newWorld({ seed = 15 })
	local r = T.rider(w, ME)
	T.settle(w)
	local function fill(told)
		for k in pairs(r.W.drivers) do r.W.drivers[k] = nil end
		put(r, "Ann One", SPOT, 19000, { told = told })
		put(r, "Ben Two", SPOT, 15000, { told = told })
		put(r, "Cat Three", SPOT, 14000 + 1500, { told = told, state = "busy" })
		put(r, "Dan Four", "Orgrimmar", 17000, { told = told })
		local out = {}
		for _, o in ipairs({ "price", "ready", "best" }) do out[#out + 1] = names(r.W.DriverList.Sorted(o)) end
		out[#out + 1] = names(r.W.UI.Drivers())
		for _, n in ipairs({ "Ann One", "Ben Two", "Cat Three", "Dan Four" }) do out[#out + 1] = tostring(r.W.Prominence(row(r, n))) end
		out[#out + 1] = table.concat({ r.W.DriverList.PriceRange(SPOT) }, "/")
		out[#out + 1] = table.concat({ r.W.Map.DriversTo({ name = SPOT }) }, "/")
		return table.concat(out, " | ")
	end
	local own = fill(nil)
	eq(fill(true), own, "told rows alone against the same drivers heard first-hand")
	T.clean(w)
end)

test("own word 296 order: a told fare names no price while an open driver heard first-hand goes there", function()
	local w = T.newWorld({ seed = 16 })
	local r = T.rider(w, ME)
	T.settle(w)
	put(r, "Ann Own", SPOT, 9000)
	put(r, "Tod Told", SPOT, 5000, { told = true })
	put(r, "Una Told", SPOT, 5000, { told = true })
	put(r, "Vic Told", SPOT, 5000, { told = true })
	local W = r.W
	local n, price = W.Map.DriversTo({ name = SPOT })
	eq(n, 4, "the map counts them all")
	eq(price, 9000, "the map's price at the place")
	local lo, mid, hi, count = W.DriverList.PriceRange(SPOT)
	eq(table.concat({ lo, mid, hi, count }, "/"), "9000/9000/9000/1", "what open drivers ask there")
	for _, e in ipairs(W.DriverList.PlaceSummary()) do
		if e.place == SPOT then eq(e.lo, 9000, "the place's lowest fare") eq(e.hi, 9000, "and its highest") end
	end
	local about = table.concat(W.Mod("UI.Rider.Confirm").aboutLines(W.UI.Driver(W.Key("Ann Own"))), " | ")
	ok(not about:find(W.Money(5000), 1, true) and not about:find(W.Money(4000), 1, true), "no usual fare made of told ones: " .. about)
	-- the minimap button's tip
	local b = r.env.WuberMinimapButton
	b:GetScript("OnEnter")(b)
	local tip = {}
	for _, fs in ipairs(r.env.WuberTip.lines or {}) do if fs:IsShown() then tip[#tip + 1] = tostring(fs:GetText()) end end
	b:GetScript("OnLeave")(b)
	tip = table.concat(tip, " | ")
	ok(tip:find(SPOT .. " " .. W.Money(9000), 1, true), "the minimap tip's fare: " .. tip)
	T.clean(w)
end)

test("own word 296 order: the flight map's tag and the card beside it name the driver heard first-hand", function()
	local w = T.newWorld({ seed = 17 })
	local r = T.rider(w, ME, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	put(r, "Tod Told", "Orgrimmar", 5000, { told = true })
	put(r, "Ann Own", "Orgrimmar", 9000)
	put(r, "Una Told", "Crossroads", 5000, { told = true })
	eq(W.Mod("UI.Bird").Pick().name, "Ann Own", "the driver suggested")
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar", "Crossroads" } }))
	w:advance(0.5)
	local tags = {}
	for _, p in ipairs(W.Mod("UI.FlightPins").Pins()) do tags[#tags + 1] = tostring(p.driver) .. " " .. tostring(p.price) end
	tags = table.concat(tags, ",")
	ok(tags:lower():find("ann own", 1, true), "Orgrimmar's tag is the one heard first-hand: " .. tags)
	ok(not tags:lower():find("tod told", 1, true), "not the told one: " .. tags)
	T.clean(w)
end)

test("own word 296 order: the dungeon card names a driver heard first-hand before a nearer told one", function()
	local w = T.newWorld({ seed = 18 })
	local r = T.rider(w, ME, { openMap = { stitched = true } })
	T.settle(w)
	local card = { instances = { { name = "Wailing Caverns", raid = false, bosses = {} } } }
	put(r, "Tod Told", "Crossroads", 5000, { told = true })
	local _, lines = r.openMap.sections.Wuber(card)
	ok(lines and lines[1]:find("Tod Told", 1, true), "told alone: as before")
	put(r, "Ann Own", "Gadgetzan", 9000)
	_, lines = r.openMap.sections.Wuber(card)
	ok(lines[1]:find("Ann Own", 1, true), "heard first-hand goes first: " .. lines[1])
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The version notice
---------------------------------------------------------------------------

local function versionRider(saved, seed)
	local w = T.newWorld({ seed = seed, realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, ME, { version = "2.9.6", saved = saved })
	T.settle(w)
	return w, r
end

test("own word 296 version: up to one above ours in the first number, whoever says it", function()
	local w, r = versionRider(nil, 19)
	local W = r.W
	for _, n in ipairs({ "one player", "two player", "three player" }) do eq(W.HeardVersion(n, "99.99.99"), false, "99.99.99 is no news") end
	eq(W.HeardVersion("one player", "4.0.0"), false, "nor 4.0.0 to a 2.x copy")
	eq(W.HeardVersion(W.Key(T.ANITA), "9.0.0"), false, "nor from the founder")
	eq(W.NewerVersion(), nil, "nothing is saved")
	W.HeardVersion("one player", "3.0.0") W.HeardVersion("two player", "3.0.0")
	eq(W.NewerVersion(), "3.0.0", "3.0.0 is")
	T.clean(w)
end)

test("own word 296 version: the founder's word stands in for a higher one others said", function()
	local w, r = versionRider(nil, 20)
	local W = r.W
	W.HeardVersion("one player", "3.5.0") W.HeardVersion("two player", "3.5.0")
	eq(W.NewerVersion(), "3.5.0", "two players' word")
	W.HeardVersion(W.Key(T.ANITA), "2.9.7")
	eq(W.NewerVersion(), "2.9.7", "the founder's")
	W.HeardVersion("three player", "2.9.7")
	eq(W.NewerVersion(), "2.9.7", "the earlier reports do not bring the higher one back")
	W.HeardVersion("one player", "3.5.0") W.HeardVersion("two player", "3.5.0")
	W.HeardVersion(W.Key(T.ANITA), "2.9.6")
	eq(W.NewerVersion(), nil, "the founder has what this copy has: nothing newer is out")
	W.HeardVersion("one player", "2.9.8") W.HeardVersion("two player", "2.9.8")
	eq(W.NewerVersion(), "2.9.8", "a later release is heard as ever")
	T.clean(w)
end)

test("own word 296 version: a third of the players who say a newer one decide, and they may lower a saved one", function()
	local w, r = versionRider({ Wuber = { newer = { ver = "3.9.9", at = H.EPOCH - 3600 } } }, 30)
	local W = r.W
	eq(W.NewerVersion(), "3.9.9", "saved before")
	for i, n in ipairs({ "ea", "eb" }) do W.HeardVersion(n, "3.9.9") end
	for i = 1, 4 do W.HeardVersion("good" .. i, "2.9.7") end
	eq(W.NewerVersion(), "3.9.9", "two of six: a third")
	W.HeardVersion("good5", "2.9.7")
	eq(W.NewerVersion(), "2.9.7", "two of seven: the version the others have")
	eq(W.db.newer.ver, "2.9.7", "and that is saved")
	W.HeardVersion("ea", "3.9.9") W.HeardVersion("eb", "3.9.9")
	eq(W.NewerVersion(), "2.9.7", "said again: still two of seven")
	for i = 1, 3 do W.HeardVersion("good" .. i, "2.9.8") end
	eq(W.NewerVersion(), "2.9.8", "the next release is told once a third of them have it")
	T.clean(w)
end)

test("own word 296 version: others never lower the founder's word, nor raise it for a day", function()
	local w, r = versionRider(nil, 31)
	local W = r.W
	W.HeardVersion(W.Key(T.ANITA), "2.9.8")
	for i = 1, 9 do W.HeardVersion("low" .. i, "2.9.7") end
	eq(W.NewerVersion(), "2.9.8", "nine say 2.9.7")
	for i = 1, 9 do W.HeardVersion("high" .. i, "3.5.0") end
	eq(W.NewerVersion(), "2.9.8", "nine say 3.5.0 the same day")
	w:advance(86400 + 60)
	for i = 1, 9 do W.HeardVersion("low" .. i, "2.9.7") end
	eq(W.NewerVersion(), "2.9.8", "a day later: still not lowered")
	for i = 1, 9 do W.HeardVersion("high" .. i, "2.9.9") end
	eq(W.NewerVersion(), "2.9.9", "a later release is told")
	T.clean(w)
end)

test("own word 296 version: 3.0.0 is announced to a 2.9.x copy, by two drivers' beacons or by the founder's alone", function()
	for i, who in ipairs({ { "Ann Own", "Bob Own" }, { T.ANITA } }) do
		local w, r = versionRider(nil, 31 + i)
		local told = r:toldOfNewer()
		for _, n in ipairs(who) do say(w, r, n, { ver = "3.0.0" }) end
		w:advance(30)
		eq(r.W.NewerVersion(), "3.0.0", "heard from " .. #who)
		eq(told[1] and told[1].text, "Wuber 3.0.0 is out. Get it on CurseForge.", "the line")
		eq(told[1] and told[1].kind, "chat", "in the own chat window")
		eq(#told, 1, "once")
		T.clean(w)
	end
end)

test("own word 296 version: a saved one that cannot be is cleared at login, one that can stays", function()
	for i, c in ipairs({ { "99.99.99", nil }, { "4.0.0", nil }, { "3.0.0", "3.0.0" }, { "2.9.7", "2.9.7" } }) do
		local w, r = versionRider({ Wuber = { newer = { ver = c[1], at = H.EPOCH - 86400 } } }, 20 + i)
		eq(r.W.db.newer and r.W.db.newer.ver, c[2], "saved " .. c[1])
		eq(r.W.NewerVersion(), c[2], "the notice for " .. c[1])
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- The realm type, the summoner's name
---------------------------------------------------------------------------

test("own word 296 realm: a guessed realm type leaves no driver out; a known one does", function()
	local w = T.newWorld({ seed = 25, realm = "" })
	local r = w:addClient(ME, { spot = "Orgrimmar", class = "MAGE", money = 100000, realm = "", allowMissing = true })
	T.settle(w)
	local W = r.W
	local known, guess = nil, "EU-PvE"
	W.RulesetKnown = function() return known end
	W.Ruleset = function() return known or guess end
	say(w, r, "Pvp Driver", { f = { [29] = "B" } })
	ok(row(r, "Pvp Driver"), "listed: my own type is only a guess")
	eq(#W.DriversSorted(), 1, "and in the list")
	known = "EU-PvE"
	eq(#W.DriversSorted(), 0, "known: not in the list")
	say(w, r, "Pvp Driver", { f = { [29] = "B" } })
	eq(row(r, "Pvp Driver"), nil, "and no longer kept")
	T.clean(w)
end)

-- A character on a server nobody knows the type of: the game names no realm, the Helper holds one list (EU-PvE) and a
-- servers table without this server, so W.Ruleset() is a guess from the list.
local function unknownServer(seed, saved)
	local w = T.newWorld({ seed = seed, realm = "" })
	local r = w:addClient(ME, { spot = "Orgrimmar", class = "MAGE", money = 100000, realm = "", saved = saved, allowMissing = true })
	local guid = r.env.UnitGUID
	r.env.UnitGUID = function(unit) if unit == "player" then return "Player-" .. 7150 .. "-0A1B2C3D" end return guid(unit) end
	local at = r.env.time() - 60
	r.env.WuberHelperData = { v = 1, made = at, checked = at, helper = "1.1.4", servers = { [6945] = "EU-PvE", [7138] = "EU-PvP" },
		["EU-PvE"] = { H = { "Moxie Gearspark|d|0|0" }, A = { "Moxie Gearspark|d|0|0" } } }
	r.W.Mod("Net.Discovery").loadHelperList()
	T.settle(w)
	eq(r.W.Ruleset(), "EU-PvE", "the guess")
	eq(r.W.RulesetSource(), "helperlist", "from the one list")
	eq(r.W.RulesetKnown(), nil, "not known")
	return w, r
end
local PVP = { [15] = "", [21] = "35", [22] = "40", [23] = "Quick and friendly", [29] = "B", [32] = "B7138" }

test("own word 296 realm: with a type guessed from the Helper's one list, a driver of another type is listed by their own beacon", function()
	local w, r = unknownServer(41)
	local W = r.W
	-- (heard of first in another driver's table)
	r.W.drivers[W.Key("Pvp Driver")] = { key = W.Key("Pvp Driver"), name = "Pvp Driver", state = "open", price = 5000, dest = SPOT, told = true, heard = W.Now() }
	for _, chat in ipairs({ "WHISPER", "CHANNEL" }) do
		local n = chat == "WHISPER" and "Pvp Driver" or "Pvp Second"
		say(w, r, n, { chat = chat, price = 6000, f = PVP })
		local d = row(r, n)
		ok(d, n .. " is listed")
		eq(d.told, nil, "heard first-hand")
		eq(d.price, 6000, "the price")
		eq(d.rank, 40, "confirmed summons")
		eq(d.note, "Quick and friendly", "the note")
		eq(d.avgSummon, 35, "the usual time")
		eq(d.ruleset, "EU-PvP", "the driver's own word on the type")
	end
	eq(#W.DriversSorted(), 2, "both in the list")
	for _, o in ipairs({ "price", "ready", "best" }) do eq(#W.DriverList.Sorted(o), 2, "in the order " .. o) end
	T.clean(w)
end)

test("own word 296 realm: a guessed type leaves no saved driver, contact or passed-on name out; a known one does", function()
	local w, r = unknownServer(42)
	local W = r.W
	local function known(name)
		for _, e in ipairs(W.KnownDrivers()) do if e.key == W.Key(name) and not e.unconfirmed then return true end end
		return false
	end
	say(w, r, "Pvp Driver", { f = PVP })
	local s = W.db.seenDrivers[W.Key("Pvp Driver")]
	eq(s and s.ruleset, "EU-PvP", "saved with the driver's own type")
	ok(W.SeenHere(s) and known("Pvp Driver"), "asked again after a relog")
	local contact = W.db.peers[W.Key("Pvp Driver")]
	ok(contact and W.SeenHere(contact), "a contact")
	-- the guess goes (another list is loaded): what was saved here still counts here
	r.env.WuberHelperData = nil
	ok(W.SeenHere(s) and W.SeenHere(contact), "with no type at all")
	eq(W.SeenHere({ ruleset = "EU-PvP", heardOn = 7138 }), false, "one saved on another server does not")
	r.env.WuberHelperData = { v = 1, ["EU-PvE"] = { H = {}, A = {} } }
	-- the names in a K
	ok(table.concat(W.Mod("Net.Rings").names("somebody else"), ","):find("Pvp Driver", 1, true), "passed on to others")
	W.db.seenDrivers[W.Key("Saved Driver")] = { name = "Saved Driver", at = r.env.time() - 60, ruleset = "EU-PvP" }
	W.Mod("Net.Discovery").heardGossip("some peer", { "Saved Driver" })
	ok(W.Mod("Net.Base").fb.unconfirmed[W.Key("Saved Driver")], "a name passed on to me is asked")
	-- known (the player picks it): only then the other type is left out
	ok(W.SetRuleset("EU-PvE"), "picked")
	say(w, r, "Pvp Driver", { f = PVP })
	eq(row(r, "Pvp Driver"), nil, "not listed")
	eq(W.SeenHere(s), false, "nor asked")
	T.clean(w)
end)

test("own word 296 summoner: a founder or a VIG is named by themselves alone", function()
	local w = T.newWorld({ seed = 26, realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, ME)
	T.settle(w)
	local W = r.W
	local isVig = W.IsVig
	W.IsVig = function(k) return W.Key(k) == W.Key("Vera Gold") or isVig(k) end
	W.SaidName = W.CleanName
	local function named(summoner)
		say(w, r, "Runa Runner", { f = { [17] = summoner } })
		return row(r, "Runa Runner").summoner
	end
	eq(named("Bea Warlock"), "Bea Warlock", "a crew's Warlock is named as before")
	eq(named(T.ANITA), nil, "a founder")
	eq(named("Vera Gold"), nil, "a VIG")
	ok(row(r, "Runa Runner"), "the driver stays listed")
	T.clean(w)
end)

test("own word 296 summoner: only a text that W.SaidName takes for a name is shown", function()
	local w = T.newWorld({ seed = 34 })
	local r = T.rider(w, ME)
	T.settle(w)
	local W = r.W
	local function named(summoner)
		say(w, r, "Runa Runner", { f = { [17] = summoner } })
		return row(r, "Runa Runner").summoner
	end
	W.SaidName = function(text) return text == "Bea Warlock" and text or nil end
	eq(named("Bea Warlock"), "Bea Warlock", "a name")
	eq(named("not a name 123"), nil, "no name")
	W.SaidName = nil
	eq(named("Bea Warlock"), nil, "nobody to ask: nothing shown")
	ok(row(r, "Runa Runner"), "the driver stays listed")
	T.clean(w)
end)
