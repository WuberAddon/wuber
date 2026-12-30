-- 3.0.3: a driver's "closed" as the answer to a request takes that driver off the rider's list until something newer is heard of them, and
-- the driver sends their X with it. What others heard before that answer lists nobody; the driver's own next word, or a table's newer one,
-- does. A driver who is open after all (summoning somewhere else, or back at once) is on the list again within seconds.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local SPOT, TELLER, WHO, THIRD = "Ratchet", "Teller Test", "Reo Driver", "Third Person"

---------------------------------------------------------------------------
-- One rider; the drivers' words are put in by the test
---------------------------------------------------------------------------
local function says(w, r, name, text) w:inject(name, text, "WHISPER", r) end
local function opens(w, r, name, price)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	says(w, r, name, "D~1~" .. SPOT .. "~1413~500~500~" .. (price or 16000) .. "~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage")
end
local function rider()
	local w = T.newWorld({ seed = 5 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists, packed = true, turn = true })
	w:splitChannel(r, "lonely")
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	r.W.UI.Show("home")
	w:advance(2)
	for _, n in ipairs({ TELLER, WHO, THIRD }) do opens(w, r, n) end
	w:advance(1)
	return w, r, r.W.Key(WHO)
end
-- a table that says WHO is open, heard `age` seconds ago
local function tells(r, age)
	local W, RT = r.W, r.W.Mod("Net.RingTurn")
	local key, t = W.Key(TELLER), W.Now()
	RT.TT.asked[key] = { at = t, rec = { sentAt = t }, why = "poll" }
	ok(RT.heard(key, { what = "f", form = "Z", place = SPOT, rows = { { key = W.Key(WHO), name = WHO, state = "o", age = age, price = 16000, mark = 1, place = SPOT } } }),
		"control: the table is read")
end
local function asks(w, r, key)
	ok(r.W.RequestRide(key), "control: asked")
	w:advance(2)
	return r.W.ride.id
end
local function refused(w, r, key)
	says(w, r, WHO, "N~1~" .. asks(w, r, key) .. "~closed")
	w:advance(0.5)
	eq(r.W.ride.state, "declined", "control: refused")
	eq(r.W.ride.reason, "closed", "control: why")
end
-- the rider's plain questions to WHO (not those for a table, which every listed driver gets in turn)
local function questions(w, from)
	local n = 0
	for i = from + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == T.TESTCHAR and e.chatType == "WHISPER" and e.text:match("^Q~") and not e.text:find("~l~", 1, true) and tostring(e.target):gsub("%-", " "):find(WHO, 1, true) then n = n + 1 end
	end
	return n
end

test("closed 303: a driver who answers a request with closed is not offered or asked again", function()
	local w, r, key = rider()
	ok(r.W.drivers[key], "control: listed")
	refused(w, r, key)
	eq(r.W.drivers[key], nil, "off the list")
	for _, d in ipairs(r.W.DriverList.OpenFor(SPOT)) do ok(d.key ~= key, "not offered for the place") end
	r.W.ClearRide()
	eq(r.W.RequestRide(key), nil, "and not asked")
	T.clean(w)
end)

test("closed 303: what others heard before that answer does not bring the driver back, however late it is told", function()
	for _, x in ipairs({ { 5, 60 }, { 200, 250 }, { 320, 400 }, { 600, 640 } }) do
		local w, r, key = rider()
		refused(w, r, key)
		r.W.ClearRide()
		w:advance(x[1])
		opens(w, r, TELLER)
		w:advance(1)
		tells(r, x[2])
		w:advance(40)
		eq(r.W.drivers[key], nil, x[1] .. " s after the answer, a word " .. x[2] .. " s old")
		T.clean(w)
	end
end)

test("closed 303: the same for a driver's X", function()
	local w, r, key = rider()
	says(w, r, WHO, "X~1")
	w:advance(320)
	opens(w, r, TELLER)
	w:advance(1)
	tells(r, 400)
	w:advance(40)
	eq(r.W.drivers[key], nil, "a word from before the X")
	T.clean(w)
end)

test("closed 303: a newer word brings the driver back: their own at once, a table's as ever", function()
	local w, r, key = rider()
	refused(w, r, key)
	opens(w, r, WHO)
	w:advance(0.5)
	ok(r.W.drivers[key] and not r.W.drivers[key].told, "their own word")
	r.W.ClearRide()
	ok(r.W.RequestRide(key), "and they can be asked")
	T.clean(w)

	w, r, key = rider()
	refused(w, r, key)
	r.W.ClearRide()
	w:advance(60)
	opens(w, r, TELLER)
	w:advance(1)
	tells(r, 10)
	w:advance(40)
	ok(r.W.drivers[key], "a table's newer word")
	T.clean(w)
end)

test("closed 303: a driver heard since the request, right before a late answer, stays listed", function()
	local w, r, key = rider()
	local id = asks(w, r, key)
	opens(w, r, WHO)
	w:advance(1)
	says(w, r, WHO, "N~1~" .. id .. "~closed")
	w:advance(1)
	eq(r.W.ride.state, "declined", "control: refused")
	ok(r.W.drivers[key], "their opening may be the newer word")
	T.clean(w)
end)

test("closed 303: the driver is asked, once more when nothing comes of it and never a third time; not when their X came", function()
	local w, r, key = rider()
	local from = #w.addonLog
	refused(w, r, key)
	w:advance(10)
	eq(questions(w, from), 1, "no X: one question")
	w:advance(14)
	eq(questions(w, from), 2, "no answer: once more within 25 s")
	w:advance(200)
	eq(questions(w, from), 2, "and that was the last one")
	T.clean(w)

	w, r, key = rider()
	from = #w.addonLog
	refused(w, r, key)
	w:advance(5)
	opens(w, r, WHO)
	w:advance(40)
	eq(questions(w, from), 1, "answered: not asked again")
	T.clean(w)

	w, r, key = rider()
	from = #w.addonLog
	refused(w, r, key)
	says(w, r, WHO, "X~1")
	w:advance(30)
	eq(questions(w, from), 0, "with their X: none")
	eq(r.W.drivers[key], nil, "off the list")
	T.clean(w)
end)

test("closed 303: only that driver's answer to that request counts", function()
	local w, r, key = rider()
	local id = asks(w, r, key)
	says(w, r, THIRD, "N~1~" .. id .. "~closed")
	w:advance(1)
	ok(r.W.drivers[key], "another player's word takes nobody off")
	ok(r.W.drivers[r.W.Key(THIRD)], "nor themselves")
	eq(r.W.ride.state, "requesting", "nor ends the ride")
	says(w, r, WHO, "N~1~zz9~closed")
	w:advance(1)
	ok(r.W.drivers[key], "nor does the answer to another request")
	for _, reason in ipairs({ "busy", "full", "price", "paused" }) do
		local w2, r2, key2 = rider()
		says(w2, r2, WHO, "N~1~" .. asks(w2, r2, key2) .. "~" .. reason)
		w2:advance(1)
		ok(r2.W.drivers[key2], reason .. ": stays listed")
		T.clean(w2)
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A driver and a rider, both with Wuber
---------------------------------------------------------------------------
local function dir(version) return version and { Wuber = assert(release("v" .. version)) } or nil end
local function pair(oldRider, oldDriver)
	local w = T.newWorld({ seed = 7 })
	local d = T.driver(w, T.ANITA, { spot = SPOT, addonDirs = dir(oldDriver), version = oldDriver and oldDriver:gsub("^v", "") or nil })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", addonDirs = dir(oldRider) })
	T.settle(w)
	T.goOnline(d, { price = 16000 }) -- (an older driver starts under 1g, which 3.0.1 riders are not shown)
	r.W.UI.Show("home")
	w:advance(20)
	local key = r.W.Key(T.ANITA)
	ok(r.W.drivers[key] and r.W.drivers[key].state == "open", "control: listed")
	return w, d, r, key
end
-- the driver closes and none of it reaches the rider
local function closesUnheard(w, d)
	w.drop = { X = 99 }
	T.goOffline(d)
	w:advance(20)
	w.drop = nil
end
local function said(w, kind, from, chat, since)
	local n = 0
	for i = since + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.text:match("^%w+") == kind and (e.chatType == "WHISPER") == (chat == "WHISPER") then n = n + 1 end
	end
	return n
end

for _, x in ipairs({ { "both new" }, { "a rider on 2.9.31", "2.9.31" }, { "a driver on 2.9.31", nil, "2.9.31" } }) do
	test("closed 303: a rider who missed the closing asks once, and the driver is gone: " .. x[1], function()
		local w, d, r, key = pair(x[2], x[3])
		closesUnheard(w, d)
		ok(r.W.drivers[key], "control: still listed")
		local from = #w.addonLog
		ok(r.W.RequestRide(key), "control: asked")
		w:advance(3)
		eq(r.W.ride.state, "declined", "refused")
		eq(r.W.drivers[key], nil, "off the list")
		w:advance(60)
		eq(r.W.drivers[key], nil, "and stays off")
		eq(said(w, "N", T.ANITA, "WHISPER", from), 1, "one answer")
		eq(said(w, "X", T.ANITA, "WHISPER", from), x[3] and 0 or 1, "with the X behind it")
		eq(said(w, "X", T.ANITA, "CHANNEL", from) + said(w, "N", T.ANITA, "CHANNEL", from), 0, "nothing on a channel")
		T.goOnline(d)
		w:advance(15)
		ok(r.W.drivers[key], "open again: listed again")
		T.clean(w)
	end)
end

test("closed 303: a driver who opens again is seen as soon by a refused rider as by one who heard the closing", function()
	for _, wait in ipairs({ 0, 1, 3, 10 }) do
		local took = {}
		for i, heard in ipairs({ true, false }) do
			local w, d, r, key = pair()
			if heard then T.goOffline(d) w:advance(20) else closesUnheard(w, d) end
			if not heard then
				ok(r.W.RequestRide(key), "control: asked")
				w:advance(1)
				eq(r.W.ride.state, "declined", "control: refused")
			else
				w:advance(1)
			end
			w:advance(wait)
			ok(d.W.Driver.SetOnline(true) ~= false, "control: open")
			local s = 0
			while not r.W.drivers[key] and s < 120 do w:advance(1) s = s + 1 end
			took[i] = s
			w:advance(30)
			ok(r.W.drivers[key], "and stays listed")
			T.clean(w)
		end
		ok(took[2] <= took[1] + 1, "opened " .. wait .. " s later: " .. took[2] .. " s, the other rider " .. took[1])
	end
end)

test("closed 303: closed, asked and open again with whispers out of order: listed in the end", function()
	for seed = 1, 12 do
		local w, d, r, key = pair()
		closesUnheard(w, d)
		w:reorderWhispers(seed, 3)
		ok(r.W.RequestRide(key), "control: asked")
		w:advance(seed % 4)
		ok(d.W.Driver.SetOnline(true) ~= false, "control: open")
		w:advance(25)
		ok(r.W.drivers[key] and r.W.drivers[key].state == "open", "seed " .. seed)
		T.clean(w)
	end
end)

test("closed 303: a driver who is open but refuses that place, or is paused, is on the list again within seconds", function()
	for _, state in ipairs({ "open", "paused" }) do
		local w, d, r, key = pair()
		local from = #w.addonLog
		if state == "paused" then
			w.drop = { D = 99 }
			d.W.Drive.SetPaused(true)
			w:advance(5)
			w.drop = nil
		else
			r.W.drivers[key].dest, r.W.drivers[key].destWire = "Gadgetzan", "Gadgetzan"
		end
		ok(r.W.RequestRide(key), "control: asked")
		w:advance(2)
		eq(r.W.ride.state, "declined", "control: refused")
		eq(r.W.ride.reason, "closed", "control: with the same word")
		w:advance(10)
		local row = r.W.drivers[key]
		eq(row and row.state, state, "listed as they are")
		eq(row.dest, SPOT, "and where they are")
		eq(said(w, "X", T.ANITA, "WHISPER", from), 0, "they said no X")
		T.clean(w)
	end
end)

test("closed 303: a ride under way goes on when the driver closes, and the driver stays listed for it", function()
	for _, state in ipairs({ "invited", "ingroup" }) do
		local w, d, r, key = pair()
		r.W.db.autoAccept = state == "ingroup"
		ok(r.W.RequestRide(key), "control: asked")
		w:advance(1)
		T.take(d)
		w:advance(6)
		eq(r.W.ride.state, state, "control")
		local row = r.W.drivers[key]
		d.W.SendTo(T.TESTCHAR, "N", r.W.ride.id, "closed")
		w:advance(3)
		eq(r.W.ride.state, state, "the ride goes on")
		eq(r.W.drivers[key] ~= nil, row ~= nil, "the row is as it was")
		T.clean(w)
	end
end)

test("closed 303: the table question of a rider who missed the closing is answered with the X as long as a row can live", function()
	local w, d, r = pair()
	d.W.Mod("Net.Base").fb.riders[d.W.Key(T.TESTCHAR)] = nil -- (a rider who only listened: no X by whisper when the driver closes)
	closesUnheard(w, d)
	w:advance(500)
	local from = #w.addonLog
	w:inject(T.TESTCHAR, "Q~1~0~~~~l~~" .. r.W.VERSION, "WHISPER", d)
	w:advance(5)
	eq(said(w, "X", T.ANITA, "WHISPER", from), 1, "520 s after closing")
	T.clean(w)
end)

test("closed 303: a driver who is paused comes back on the list though the first question, or its answer, is lost", function()
	for _, lost in ipairs({ "Q", "D" }) do
		local w, d, r, key = pair(nil, "2.9.31") -- (their "closed" comes alone)
		w.drop = { D = 99 }
		d.W.Drive.SetPaused(true)
		w:advance(5)
		w.drop = nil
		ok(r.W.RequestRide(key), "control: asked")
		w:advance(1)
		eq(r.W.ride.state, "declined", "control: refused")
		eq(r.W.drivers[key], nil, "control: off the list")
		w.drop = { [lost] = 1 }
		w:advance(8)
		eq((w.drop[lost] or 0), 0, "control: " .. lost .. " was lost")
		w.drop = nil
		eq(r.W.drivers[key], nil, "control: not back by the first question")
		w:advance(20)
		eq(r.W.drivers[key] and r.W.drivers[key].state, "paused", "back by the second, " .. lost .. " lost")
		T.clean(w)
	end
end)

test("closed 303: a word of closing still waiting in the outbox when the driver opens again is not the last one", function()
	for _, wait in ipairs({ 0, 1, 2, 4 }) do
		local w, d, r, key = pair()
		d.W.Mod("Net.Base").fb.riders[d.W.Key(T.TESTCHAR)] = nil -- (a rider who only listened)
		closesUnheard(w, d)
		-- a busy outbox: the words of other rides go first
		for i = 1, 25 do d.W.SendTo("Busy Person" .. string.char(96 + i), "P", "id" .. string.char(96 + i), 1, 60) end
		ok(r.W.RequestRide(key), "control: asked")
		w:advance(wait)
		ok(d.W.Driver.SetOnline(true) ~= false, "control: open")
		w:advance(45)
		local row = r.W.drivers[key]
		ok(row and row.state == "open", "opened " .. wait .. " s after the request: listed")
		T.clean(w)
	end
end)

test("closed 303: a refused rider hears of the opening by whisper too: the channel may not reach them", function()
	local w, d, r, key = pair()
	d.W.Mod("Net.Base").fb.riders[d.W.Key(T.TESTCHAR)] = nil
	closesUnheard(w, d)
	w.drop = { Q = 99 } -- (nor does a question of the rider's reach them)
	ok(r.W.RequestRide(key), "control: asked")
	w:advance(30)
	eq(r.W.drivers[key], nil, "control: off the list")
	local from = #w.addonLog
	ok(d.W.Driver.SetOnline(true) ~= false, "control: open")
	w:advance(10)
	eq(said(w, "D", T.ANITA, "WHISPER", from), 1, "one whisper")
	T.clean(w)
end)

test("closed 303: a driver who answered closed and then asks less than 1g is kept off the list, and is on it again from 1g", function()
	local w, d, r, key = pair()
	closesUnheard(w, d)
	ok(r.W.RequestRide(key), "control: asked")
	w:advance(8)
	eq(r.W.drivers[key], nil, "control: off the list")
	eq(r.W.hiddenDrivers[key], nil, "and not kept aside: their last word was closed")
	r.W.ClearRide() -- (the driver of one's own ride is listed at any fare)
	d.W.Drive.SetPrice(16000)
	ok(d.W.Drive.SetOpen(true), "control: open")
	w:advance(20)
	eq(r.W.drivers[key] and r.W.drivers[key].state, "open", "control: listed")
	local low = d.W.Encode("D", SPOT, 1413, 627, 370, 6000, T.ANITA, "open", 1, 4, "H", "2.9.31")
	d.W.Drive.SetOpen(false)
	w:advance(20)
	eq(r.W.drivers[key], nil, "control: closed again")
	w:inject(T.ANITA, low, "WHISPER", r)
	w:advance(2)
	eq(r.W.drivers[key], nil, "60s: not listed")
	ok(r.W.hiddenDrivers[key], "but known")
	ok(d.W.Drive.SetOpen(true), "control: open at 1g 60s")
	w:advance(20)
	eq(r.W.drivers[key] and r.W.drivers[key].price, 16000, "listed again")
	eq(r.W.hiddenDrivers[key], nil, "and not kept aside")
	T.clean(w)
end)
