-- 2.9.15: a driver known from another driver's word alone (their D for the other channel name, their table, the old list) stands
-- in the list only once a whisper got there (Net/Beacons.lua Mod.list, Reach.admit). Such a word says no server type, so drivers
-- no whisper gets to stood there as open for up to a minute and a half, and every request to them came back.
-- What must hold: nobody stays off the list for want of a question; who can be reached is there within seconds; an empty list
-- never says "nobody" while they are being asked; whoever is heard first-hand is asked first.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ME, SPOT, TELLER = T.TESTCHAR, "Ratchet", "Tia Teller"

local function names(what, n)
	local out = {}
	for i = 1, n do out[i] = what .. " " .. string.char(65 + math.floor((i - 1) / 26)) .. string.char(97 + (i - 1) % 26) .. "x" end
	return out
end
-- One rider with the window open who hears one driver, the teller. The game's "No player named" takes its way to the server.
-- Whoever is no bot of the world is out of reach.
local function rider(o)
	o = o or {}
	local w = T.newWorld({ seed = o.seed or 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20 -- (both channel names, as in the game)
	local say = w.whisper
	function w.whisper(self, client, target, text, how)
		local p = self:player(target)
		if p and p.online then return say(self, client, target, text, how) end
		self:after(self:whisperDelay(), function() client:chatEvent("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(target)) end, client, "whisper bounce")
		return false
	end
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true, reach = true, saved = o.saved })
	-- (days: so many drivers of an earlier day in the saved list, none of them online now; soon: the window opens so long after the login)
	for i, x in ipairs(names("Olden", o.days or 0)) do r.W.db.seenDrivers[r.W.Key(x)] = { name = x, addr = x, at = r.env.time() - 10000 - i, place = SPOT } end
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	if o.soon then w:advance(o.soon) else T.settle(w) end
	-- (whatever puts a new name into the table of the listed ones, by whatever name it calls the table: it has to be Mod.list)
	local gate = r.W.Mod("Net.Beacons").list
	setmetatable(r.W.drivers, { __newindex = function(list, key, d)
		local by = debug.getinfo(2, "fSl")
		if by.func ~= gate and #w.errors < 5 then w.errors[#w.errors + 1] = "listed past Mod.list: " .. by.short_src .. ":" .. by.currentline end
		rawset(list, key, d)
	end })
	if o.teller ~= false then w:addBot(TELLER, { spot = SPOT }) end
	r.W.UI.Toggle(true)
	w:advance(o.wait or 3)
	return w, r
end
-- A D of one driver on the channel. pass: names passed on in it (field 35), at most five
local function say(w, r, name, pass, o)
	o = o or {}
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[7] = SPOT, "1413", "500", "500", tostring(o.price or 9000), "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", r.W.VERSION, "0", "1", "1"
	local RL, rows = r.W.Mod("Net.RingList"), {}
	for i, n in ipairs(pass or {}) do
		rows[#rows + 1] = RL.packRow({ name = n, state = o.state or "o", price = 7000 + i, age = 5, mark = 1 }, 1) .. "@" .. RL.placeWire(SPOT)
	end
	if #rows > 0 then f[35] = table.concat(rows, ";") end
	w:inject(name, "D~1~" .. table.concat(f, "~"), o.chat or "CHANNEL", r, "WUBER", r.W.CHANNEL)
end
-- The same names in as many beacons as they need, each from a teller of its own (one word names five at most)
local function tellAll(w, r, list, state)
	for i = 1, #list, 5 do
		local five, who = {}, i == 1 and TELLER or names("Teller", 20)[(i - 1) / 5]
		for k = i, math.min(i + 4, #list) do five[#five + 1] = list[k] end
		if not w:player(who) then w:addBot(who, { spot = SPOT }) end
		say(w, r, who, five, { state = state })
	end
end
local function row(r, name) return r.W.drivers[r.W.Key(name)] end
local function listed(r, list) local n = 0 for _, x in ipairs(list) do if row(r, x) then n = n + 1 end end return n end
local function questions(w, name)
	local n = 0
	for _, e in ipairs(T.msgs(w, "Q", ME, "WHISPER")) do if H.key(e.target) == H.key(name) then n = n + 1 end end
	return n
end
local function asked(w, list) local n = 0 for _, x in ipairs(list) do n = n + questions(w, x) end return n end
-- Lets the time pass second by second: the seconds in which one of these stood in the list as open, and the last one.
local function watch(w, r, list, seconds, each)
	local n, last = 0, nil
	for s = 1, seconds do
		w:advance(1)
		for _, x in ipairs(list) do local d = row(r, x) if d and d.state == "open" then n, last = n + 1, x end end
		if each then each(s) end
	end
	return n, last
end

for _, road in ipairs({
	{ "in a beacon for the other channel name", function(w, r, list) say(w, r, TELLER, list) end },
	{ "in a table I asked for", function(w, r, list)
		local rows = {}
		for i, n in ipairs(list) do rows[i] = { name = n, state = "o", price = 7000 + i, age = 5, mark = 1 } end
		r.W.Mod("Net.RingTurn").TT.asked[r.W.Key(TELLER)] = { at = r.env.GetTime(), rec = {}, why = "poll" }
		w:inject(TELLER, r.W.Encode("Z", unpack((r.W.Mod("Net.RingList").buildZ("f", rows, nil, SPOT)))), "WHISPER", r)
	end },
}) do
	test("told 2915: a driver told " .. road[1] .. " whom no whisper gets to never stands in the list, and is left alone after it", function()
		local w, r = rider()
		local far = names("Far", 5)
		say(w, r, TELLER)
		w:advance(3)
		ok(row(r, TELLER), "setup: the teller is listed")
		local stood, who = 0, nil
		for _ = 1, 14 do -- (told again and again, 45 s apart, as drivers do)
			road[2](w, r, far)
			local n, x = watch(w, r, far, 45)
			stood, who = stood + n, x or who
		end
		eq(stood, 0, "seconds one of them stood there as open (" .. tostring(who) .. ")")
		for _, n in ipairs(far) do
			ok(questions(w, n) >= 1, n .. " was asked")
			ok(questions(w, n) <= 3, n .. " was asked " .. questions(w, n) .. " times in ten minutes")
		end
		eq(#w.errors, 0, "no Lua error: " .. tostring(w.errors[1]))
		T.clean(w)
	end)
end

test("told 2915: whoever a whisper gets to is listed within 5 s at 15, 40 and 60 (as many as Wuber keeps), whatever their Wuber answers, with one question each", function()
	for _, n in ipairs({ 15, 40, 60 }) do
		local w, r = rider({ wait = 4 }) -- (2.9.17: the rider listens a second before the first question, so the room it took is back a second later)
		local near = names("Near", n)
		for _, x in ipairs(near) do w:addBot(x, { spot = SPOT }) end -- (they never answer a word: a whisper that does not come back is enough)
		tellAll(w, r, near)
		w:advance(5)
		eq(listed(r, near), n, "listed after 5 s of " .. n)
		for _ = 1, 6 do
			w:advance(20)
			tellAll(w, r, near) -- (they are told of again and again)
			eq(listed(r, near), n, "and they stay")
		end
		for _, x in ipairs(near) do ok(questions(w, x) <= 3, x .. ": " .. questions(w, x) .. " questions in two minutes") end -- (one of ours; the turns go on as before)
		T.clean(w)
	end
end)

test("told 2915: a driver whose own word comes meanwhile stands there at once as heard first-hand", function()
	local w, r = rider()
	w:addBot("Near Aax", { spot = SPOT })
	say(w, r, TELLER, { "Near Aax" })
	w:advance(0.5)
	eq(row(r, "Near Aax"), nil, "setup: asked, not listed yet")
	say(w, r, "Near Aax", nil, { chat = "WHISPER", price = 8000 })
	w:advance(0.2)
	local d = row(r, "Near Aax")
	ok(d and not d.told and d.price == 8000, "their own word")
	w:advance(10)
	ok(row(r, "Near Aax") and not row(r, "Near Aax").told, "and it stays")
	T.clean(w)
end)

test("told 2915: nobody stays off the list for want of a question: listed after half a minute below the others, asked when there is room", function()
	local w, r = rider({ wait = 70 }) -- (the opening round is over)
	local fb = r.W.fallback
	local near = names("Near", 2)
	for _, x in ipairs(near) do w:addBot(x, { spot = SPOT }) end
	say(w, r, TELLER, { near[1] })
	w:advance(5)
	ok(row(r, near[1]), "setup: one checked")
	local full = true
	local function fill() if full then for i = 1, 40 do fb.toldSent[i] = r.env.GetTime() end end end
	fill()
	say(w, r, TELLER, { near[2], "Far Aax" })
	local at
	for s = 1, 40 do fill() w:advance(1) if row(r, near[2]) and not at then at = s end end
	ok(at and at >= 25 and at <= 32, "listed after " .. tostring(at) .. " s")
	ok(row(r, "Far Aax"), "the other one too: nobody knows yet")
	eq(r.W.Unchecked(r.W.Key(near[2])), true, "and counts as not asked yet")
	eq(r.W.Unchecked(r.W.Key(near[1])), false, "unlike the checked one")
	local order = {}
	for _, d in ipairs(r.W.UI.Drivers()) do order[#order + 1] = d.name end
	eq(order[1], TELLER, "whoever was heard first-hand is first, though dearer: " .. table.concat(order, ", "))
	eq(order[2], near[1], "then the checked one")
	full = false
	for i = #fb.toldSent, 1, -1 do fb.toldSent[i] = nil end
	w:advance(6)
	eq(questions(w, near[2]), 1, "asked once there is room")
	ok(row(r, near[2]), "still listed")
	eq(r.W.Unchecked(r.W.Key(near[2])), false, "and checked now")
	eq(row(r, "Far Aax"), nil, "and the one out of reach is gone")
	T.clean(w)
end)

test("told 2915: a name that bounced is not listed again for want of a question, nor because most others can be reached: only a whisper that got there lists it", function()
	local w, r = rider({ wait = 70 })
	local fb = r.W.fallback
	local near, back = names("Near", 5), "Far Aax"
	for _, x in ipairs(near) do w:addBot(x, { spot = SPOT }) end
	say(w, r, TELLER, { back })
	w:advance(5)
	eq(row(r, back), nil, "setup: bounced")
	w:advance(400) -- (long enough for a new question)
	local function fill() for i = 1, 40 do fb.toldSent[i] = r.env.GetTime() end end
	fill()
	say(w, r, TELLER, { back })
	local stood = 0
	for _ = 1, 45 do fill() w:advance(1) if row(r, back) then stood = stood + 1 end end
	eq(stood, 0, "seconds in the list while no question found room")
	for i = #fb.toldSent, 1, -1 do fb.toldSent[i] = nil end
	w:advance(5)
	say(w, r, TELLER, near)
	w:advance(8)
	eq(listed(r, near), 5, "setup: five whispers got there, one bounced")
	w:advance(1900)
	say(w, r, TELLER, near)
	w:advance(8)
	say(w, r, TELLER, { back })
	eq(watch(w, r, { back }, 20), 0, "nor while whispers get to most of them")
	w:advance(3700) -- (after the third bounce an hour, NETK.OFFLINE_AGAIN)
	w:addBot(back, { spot = SPOT })
	w:addBot("Tom Teller", { spot = SPOT }) -- (another one: the first gave a name out of reach again and again)
	say(w, r, "Tom Teller", { back })
	w:advance(6)
	ok(row(r, back), "back in the game: the whisper got there, and the driver is listed")
	T.clean(w)
end)

test("told 2915: a player who cannot whisper at all, or stops being able to, sees them at once", function()
	local w, r = rider()
	r.W.net.cantSend = true
	say(w, r, TELLER, { "Far Aax" })
	w:advance(1)
	ok(row(r, "Far Aax"), "listed at once")
	r.W.net.cantSend = nil
	T.clean(w)
	w, r = rider({ wait = 70 })
	for i = 1, 40 do r.W.fallback.toldSent[i] = r.env.GetTime() end
	say(w, r, TELLER, { "Far Aax" })
	w:advance(2)
	eq(row(r, "Far Aax"), nil, "setup: waits")
	r.W.net.cantSend = true
	w:advance(2)
	ok(row(r, "Far Aax"), "listed within 2 s")
	r.W.net.cantSend = nil
	T.clean(w)
end)

test("told 2915: an open driver whose window is closed has no such rows, and nobody is asked for them", function()
	local w, r = rider({ wait = 70 })
	for i = 1, 40 do r.W.fallback.toldSent[i] = r.env.GetTime() end
	say(w, r, TELLER, { "Far Aax" })
	w:advance(2)
	r.W.SetLocalDriver(function() return { dest = SPOT, mapID = 1413, x = 0.5, y = 0.5, price = 9000, service = r.W.Me(), state = "open", team = 3, seats = 4 } end)
	if r.W.Mod("Net.RingRider").looks() then r.W.UI.Toggle(false) end -- (3.0.0: with it shown they are asked for as by a rider: tests/v300/driver_sees_list_test.lua)
	for i = 1, 40 do r.W.fallback.toldSent[i] = nil end
	w:advance(45)
	eq(questions(w, "Far Aax"), 0, "not asked")
	eq(row(r, "Far Aax"), nil, "not listed")
	eq(r.W.AskingDrivers(), false, "nobody is waited for")
	T.clean(w)
end)

test("told 2915: whoever is heard first-hand is asked as if there were no told ones", function()
	local w, r = rider({ wait = 70 })
	local fb, far = r.W.fallback, names("Far", 30)
	tellAll(w, r, far)
	w:advance(15)
	ok(asked(w, far) >= 8, "setup: told ones were asked: " .. asked(w, far))
	ok(asked(w, far) <= 12, "at most 12 of them in a minute: " .. asked(w, far))
	ok(r.W.SetRuleset("EU-RPPvP"), "setup: my type is known, so a driver who says none is asked")
	local own = names("Own", 8)
	for i, x in ipairs(own) do w:addBot(x, { spot = SPOT }) say(w, r, x, nil, { price = 10000 + i }) end
	w:advance(8) -- (one message a second leaves)
	eq(asked(w, own), 8, "all eight are asked at once")
	for _ = 1, 40 do
		w:advance(5)
		ok(#fb.toldSent <= 12, "never more than 12 in 70 s: " .. #fb.toldSent)
	end
	T.clean(w)
end)

test("told 2915: an empty list says that Wuber is searching, never that nobody is there, until the questions are through", function()
	local w, r = rider({ wait = 70 })
	local sent = r.W.fallback.toldSent
	r.W.Mod("Net.RingRider").want(SPOT)
	local home = r.W.UI.state.screens.home
	local function texts() return home.data and home.data.empty and home.data.empty.title end -- (3.0.0: the words the page draws)
	r.W.UI.Refresh(true) w:advance(1)
	ok(texts() ~= "Searching...", "setup: nobody is asked: " .. tostring(texts()))
	-- (the teller tells and closes: nobody is left in the list; the questions wait for room)
	for i = 1, 40 do sent[i] = r.env.GetTime() end
	say(w, r, TELLER, { "Far Aax", "Far Abx" })
	w:inject(TELLER, "X~1~", "CHANNEL", r, "WUBER", r.W.CHANNEL)
	w:advance(1)
	eq(next(r.W.drivers), nil, "setup: an empty list")
	eq(r.W.AskingDrivers(), true, "two are being asked")
	eq(texts(), "Searching...")
	ok(r.W.UI.SignalBars() ~= 3, "the signal bars do not say that nobody is online")
	for i = #sent, 1, -1 do sent[i] = nil end
	w:advance(6)
	eq(r.W.AskingDrivers(), false, "both came back")
	ok(texts() ~= "Searching...", "and the list says so by itself: " .. tostring(texts()))
	T.clean(w)
end)

test("told 2915: after a /reload whoever was out of reach stays out, and whoever can be reached is there within 6 s", function()
	local w, r = rider()
	local far, near = names("Far", 5), names("Near", 5)
	for _, x in ipairs(near) do w:addBot(x, { spot = SPOT }) end
	say(w, r, TELLER, far)
	say(w, r, TELLER, near)
	w:advance(12) -- (one message a second leaves)
	eq(listed(r, near), 5, "setup: five listed")
	local before = asked(w, far)
	r = w:reload(r) or r
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(3)
	say(w, r, TELLER, far)
	say(w, r, TELLER, near)
	eq(watch(w, r, far, 6), 0, "nobody out of reach is listed")
	eq(listed(r, near), 5, "the others are")
	eq(asked(w, far), before, "and those out of reach were not asked again")
	T.clean(w)
end)

test("told 2915: a driver whose own word names another server type is not listed on somebody else's word", function()
	local w, r = rider()
	ok(r.W.SetRuleset("EU-RPPvP"), "setup: my type")
	local f = {}
	for i = 1, 32 do f[i] = "" end
	f[1], f[2], f[5], f[7], f[11], f[29] = SPOT, "1413", "7000", "open", r.W.VERSION, "A"
	w:inject("Far Aax", "D~1~" .. table.concat(f, "~"), "CHANNEL", r, "WUBER", r.W.CHANNEL)
	w:advance(1)
	eq(row(r, "Far Aax"), nil, "setup: another type")
	w:addBot("Far Aax", { spot = SPOT })
	say(w, r, TELLER, { "Far Aax" })
	w:advance(40)
	eq(row(r, "Far Aax"), nil, "not listed")
	eq(questions(w, "Far Aax"), 0, "nor asked")
	T.clean(w)
end)

-- (On a server where whispers cross, nobody waits; the one name that does not come through is taken away again.)
test("told 2915: once whispers got to three of them and nobody bounced, the next ones stand there at once, below the checked ones, and are asked all the same", function()
	local w, r = rider({ wait = 70 })
	local near = names("Near", 4)
	for _, x in ipairs(near) do w:addBot(x, { spot = SPOT }) end
	say(w, r, TELLER, { near[1], near[2], near[3] })
	w:advance(8)
	eq(listed(r, near), 3, "setup: three checked")
	say(w, r, TELLER, { near[4], "Far Aax" })
	w:advance(0.05)
	ok(row(r, near[4]) and row(r, "Far Aax"), "listed at once")
	eq(r.W.Unchecked(r.W.Key("Far Aax")), true, "marked as not checked")
	-- (a driver heard first-hand bounces meanwhile: who waits for a question goes on waiting for it)
	say(w, r, "Far Abx") r.W.SendTo("Far Abx", "Q", "1")
	w:advance(6)
	eq(row(r, "Far Aax"), nil, "gone with the bounce")
	ok(row(r, near[4]), "the other one stays")
	eq(r.W.Unchecked(r.W.Key(near[4])), false, "and is checked")
	-- (two of six bounced: from now on a new one waits again)
	say(w, r, TELLER, { "Far Acx" })
	eq(watch(w, r, { "Far Acx" }, 20), 0, "never listed")
	T.clean(w)
end)

-- (2.9.18) One message a second leaves. All questions went into the outbox at once and were counted again each second they waited there.
test("told 2918: a question that waits in the outbox counts once, and who speaks up on the channel meanwhile is not asked", function()
	local w, r = rider({ wait = 70 })
	local near = names("Near", 12)
	for _, x in ipairs(near) do w:addBot(x, { spot = SPOT }) end
	tellAll(w, r, near)
	w:advance(1.5)
	local own = {}
	for _, x in ipairs(near) do if questions(w, x) == 0 then own[#own + 1] = x end end
	ok(#own >= 8, "setup: not asked yet: " .. #own)
	for _, x in ipairs(own) do say(w, r, x, nil, { price = 9100 }) end
	w:advance(12)
	eq(listed(r, near), 12, "all are listed")
	ok(asked(w, own) <= 4, "asked although they had spoken: " .. asked(w, own) .. " of " .. #own)
	T.clean(w)
	w, r = rider({ wait = 70 })
	for _, x in ipairs(near) do w:addBot(x, { spot = SPOT }) end
	tellAll(w, r, near)
	w:advance(8)
	local n = 0
	for _, x in ipairs(near) do if r.W.fallback.reachPingAt[r.W.Key(x)] then n = n + 1 end end
	eq(#r.W.fallback.toldSent, n, "counted as often as asked")
	T.clean(w)
end)

-- (2.9.21) A rider with a saved list: the questions to those of earlier days, one a second, went first, so the rows of the tables that
-- came in the first two seconds stood in the list after 10 s. Nobody is asked more often for it.
test("told 2921: the first drivers I am told of are asked ahead of those of other days, so all of them are listed 6 s after the word", function()
	-- (3.0.0: a rider asks everybody on the channel a second sooner than 2.9.21, and that question takes a turn of its own: it is out before
	-- the word comes)
	local w, r = rider({ soon = 5, wait = 3, days = 14, teller = false })
	local near, old = names("Near", 12), names("Olden", 14)
	for _, x in ipairs(near) do w:addBot(x, { spot = SPOT }) end
	ok(asked(w, old) >= 2, "setup: those of other days are being asked: " .. asked(w, old))
	tellAll(w, r, near)
	w:advance(6.2)
	ok(listed(r, near) >= 11, "listed 6 s after the word: " .. listed(r, near) .. " of 12")
	-- (only the first few go ahead: the others are asked as well, and nobody twice)
	w:advance(20)
	ok(asked(w, old) >= 12, "those of other days are asked all the same: " .. asked(w, old))
	for _, x in ipairs(old) do ok(questions(w, x) <= 1, x .. ": " .. questions(w, x)) end
	T.clean(w)
end)

test("told 2921: such a question goes ahead of nobody but drivers of other days: not of a favourite, or anybody I heard", function()
	local w, r = rider({ wait = 70, days = 6 })
	local B, key = r.W.Mod("Net.Beacons"), r.W.Key
	say(w, r, TELLER, { "Near Aax" })
	r.W.IsFav = function(k) return k == key("Olden Abx") end
	local function q(name) return { kind = "Q", chan = "WHISPER", target = name } end
	local function place(...) local queue = { ... } return B.toldFirst("Near Aax", queue, #queue + 1) end
	eq(place(q("Olden Aax"), q("Olden Acx")), 1, "ahead of both")
	eq(place(q("Olden Aax"), q("Olden Abx"), q("Olden Acx")), 3, "behind a favourite")
	eq(place(q("Olden Aax"), q(TELLER), q("Olden Acx")), 3, "behind somebody heard")
	eq(place(q("Olden Aax"), { kind = "D", chan = "WHISPER", target = "Olden Acx" }), 3, "behind an answer")
	eq(B.toldFirst("Olden Aex", { q("Olden Aax") }, 2), 2, "a driver nobody told of: at the end, as before")
	-- (somebody who bounced and is heard on the channel again: listed by that question alone)
	say(w, r, "Late Aax") r.W.SendTo("Late Aax", "Q", "1")
	w:advance(60)
	eq(row(r, "Late Aax"), nil, "setup: bounced")
	eq(B.toldFirst("Late Aax", { q("Olden Aax") }, 2), 2, "not heard again: at the end")
	say(w, r, "Late Aax")
	eq(B.toldFirst("Late Aax", { q("Olden Aax") }, 2), 1, "heard again: ahead")
	T.clean(w)
end)

test("told 2915: a driver told as closed meanwhile is not listed", function()
	local w, r = rider()
	w:addBot("Near Aax", { spot = SPOT })
	say(w, r, TELLER, { "Near Aax" })
	w:advance(1)
	say(w, r, TELLER, { "Near Aax" }, { state = "g" })
	w:advance(10)
	eq(row(r, "Near Aax"), nil)
	T.clean(w)
end)

test("told 2915: a driver nobody vouches for who was hidden and is shown again is asked like any other", function()
	local w, r = rider()
	ok(r.W.SetRuleset("EU-RPPvP"), "setup: my type")
	r.W.HideDriver(r.W.Key("Far Aax"))
	say(w, r, "Far Aax")
	w:advance(3)
	eq(row(r, "Far Aax"), nil, "setup: hidden")
	r.W.HideDriver(r.W.Key("Far Aax"), false)
	w:advance(3)
	eq(questions(w, "Far Aax"), 1, "asked")
	eq(row(r, "Far Aax"), nil, "and gone")
	T.clean(w)
end)

-- (Hearsay of a hidden driver is not kept aside: Net.RingRider drops it within a second. Shown again before that, the row is back.)
test("told 2915: a told driver listed unasked who is hidden and shown again at once is back at once, asked, and holds up nobody", function()
	for _, x in ipairs({ 0.05, 0.25, 0.65 }) do -- (before and after the next look at those who wait)
		local w, r = rider({ wait = 70 })
		local sent, key = r.W.fallback.toldSent, r.W.Key("Near Aax")
		w:addBot("Near Aax", { spot = SPOT }) w:addBot("Near Abx", { spot = SPOT })
		local function fill() for i = 1, 40 do sent[i] = r.env.GetTime() end end
		fill() w:advance(0.2)
		say(w, r, TELLER, { "Near Aax" })
		for _ = 1, 32 do fill() w:advance(1) end
		ok(row(r, "Near Aax") and r.W.Unchecked(key), "setup: listed unasked")
		w:advance(0.9)
		r.W.HideDriver(key)
		eq(row(r, "Near Aax"), nil, "hidden")
		w:advance(x)
		r.W.HideDriver(key, false)
		ok(row(r, "Near Aax"), x .. " s later: back at once")
		eq(r.W.Unchecked(key), true, "and still not checked")
		say(w, r, TELLER, { "Near Abx" })
		for i = #sent, 1, -1 do sent[i] = nil end
		w:advance(6)
		ok(row(r, "Near Aax"), "still listed")
		eq(questions(w, "Near Aax"), 1, "asked")
		eq(r.W.Unchecked(key), false, "and checked now")
		ok(row(r, "Near Abx"), "and whoever waited meanwhile is listed as well")
		eq(r.W.lastError, nil, "no error")
		T.clean(w)
	end
end)

test("told 2915: a word that fails when it is taken holds up nobody else, and that driver can be listed by the next one", function()
	local w, r = rider()
	local B, tries = r.W.Mod("Net.Beacons"), 0
	for _, x in ipairs({ "Near Aax", "Near Abx" }) do w:addBot(x, { spot = SPOT }) end
	eq(B.list(r.W.Key("Near Aax"), { key = r.W.Key("Near Aax"), name = "Near Aax", addr = "Near Aax", told = true }, r.W.Key(TELLER),
		function() tries = tries + 1 error("test") end), false, "setup: waits")
	say(w, r, TELLER, { "Near Abx" })
	w:advance(6)
	eq(tries, 1, "setup: it was taken once and failed")
	ok(tostring(r.W.lastError):find("test", 1, true), "and said so")
	r.W.lastError = nil
	ok(row(r, "Near Abx"), "the other one is listed")
	say(w, r, TELLER, { "Near Aax" })
	w:advance(1)
	ok(row(r, "Near Aax"), "and the next word lists this one")
	T.clean(w)
end)

-- (Whoever is left out because their D fits no version lies aside too, unasked: Net/Update.lua settle puts them back.)
test("told 2915: a driver left out by their version who comes back into the list is asked like any other", function()
	local w, r = rider({ wait = 70 })
	ok(r.W.SetRuleset("EU-RPPvP"), "setup: my type")
	w:advance(3)
	local key, V = r.W.Key("Far Aax"), r.W.Mod("Net.Update")
	local out, hides = {}, r.W.LeftOut
	for _, x in ipairs({ "Far Aax", "Near Aax" }) do out[r.W.Key(x)] = true end
	r.W.LeftOut = function(k) return out[k] or hides(k) end -- (what two D that fit no version do)
	r.W.Mod("Net.Beacons").anyLeftOut = true
	w:addBot("Near Aax", { spot = SPOT })
	say(w, r, "Far Aax") say(w, r, "Near Aax")
	w:advance(3)
	eq(row(r, "Far Aax"), nil, "setup: left out")
	ok(r.W.hiddenDrivers[key], "setup: kept aside")
	eq(questions(w, "Far Aax"), 0, "setup: not asked")
	for k in pairs(out) do V.unfit()[k] = { n = 1, first = -math.huge, at = -math.huge, out = true } end -- (long ago: it counts no more)
	out = {}
	ok(r.W.SetRuleset("EU-PvE"), "setup: another type, so nothing vouches for them")
	w:advance(1.2)
	ok(row(r, "Near Aax"), "back in the list")
	w:advance(5)
	eq(questions(w, "Far Aax"), 1, "asked")
	eq(row(r, "Far Aax"), nil, "and gone: no whisper gets there")
	ok(row(r, "Near Aax"), "the other one stays")
	T.clean(w)
end)

-- (Every road onto the list goes one way, so that the next one cannot forget the question. This reads the plain writes; one
-- through another name of the table is found by rider() above, in every scene of this file.)
test("told 2915: one place in all of Wuber puts a driver on the list", function()
	local found = {}
	local files, root = R.wuberFiles()
	for _, path in ipairs(files) do
		local file = assert(io.open(root .. "/" .. path, "rb"))
		local n = 0
		for line in file:lines() do
			n = n + 1
			local code = line:gsub("%-%-.*$", "")
			local value = code:match("W%.drivers%b[]%s*=%s*([^=].*)$")
			if value and not value:match("^nil") then found[#found + 1] = path:gsub("\\", "/"):match("[^/]+$") .. ": " .. line:gsub("^%s+", ""):gsub("%s+$", "") end
		end
		file:close()
	end
	eq(table.concat(found, " | "), "Beacons.lua: W.drivers[key] = d")
end)
