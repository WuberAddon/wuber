-- 2.9.9: who answers a public ask when the driver whose turn it is has a ride on the way: the next open driver in line, and still
-- one whisper per asker in all. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, ANA = T.ANITA, T.BOB, T.ANA
local PLACE, LINE = "Orgrimmar", "WTB summon to Orgrimmar"
local NEW = "2.9.9"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- open drivers in one city; vers: the version each says (NEW when left out)
local function drivers(names, vers)
	local w = T.newWorld({ seed = 297 })
	local cs = {}
	for i, name in ipairs(names) do cs[i] = T.driver(w, name, { spot = PLACE, version = vers and vers[i] or NEW }) end
	T.settle(w)
	for _, c in ipairs(cs) do
		local DR = c.W.Drive
		DR.opts().autoInvite, DR.opts().watchPublic = true, true
		ok(DR.SetOpen(true), c.player.name .. " opens")
	end
	w:advance(35)
	for _, c in ipairs(cs) do for _, o in ipairs(cs) do
		if o ~= c then ok(c.W.drivers[o.W.myKey] and c.W.drivers[o.W.myKey].state == "open", c.player.name .. " sees " .. o.player.name .. " open") end
	end end
	return w, cs
end

-- a rider whispers this driver, joins and waits for the summon
local function takesRider(w, d, name)
	w:addBot(name, { spot = "Ratchet", faction = d.player.faction })
	w:botWhisper(name, d, "summon Orgrimmar")
	w:advance(3)
	ok(d.W.Drive.Busy(), d.player.name .. " has a ride on the way")
end
local function rideOver(d, name)
	d.W.Drive.MarkPaid(d.W.Drive.customers[key(name)])
	ok(not d.W.Drive.Busy(), "the ride of " .. d.player.name .. " is over")
end

local function say(w, d, name)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = d.player.faction }) end
	w:chatFrom(name, LINE, "CHANNEL", "Trade", d.player.faction)
end
local function replies(w, name)
	local r = w:whispersTo(name, "reply")
	return #r, r[1] and r[1].from
end

-- askers whose turn is this driver's while nobody has a ride on the way (not: whose turn is somebody else's)
local serial = 0
local function askersOf(d, n, no)
	local out = {}
	for _ = 1, 400 do
		serial = serial + 1
		local name = "Asker" .. string.char(97 + serial % 26, 97 + math.floor(serial / 26) % 26) .. " Test"
		if d.W.Drive.ReplyTurn(key(name), PLACE) ~= (no or false) then out[#out + 1] = name end
		if #out == n then return unpack(out) end
	end
	error("not enough askers")
end

test("turns: a driver with a ride on the way: the next open driver answers, one whisper for each asker", function()
	local w, cs = drivers({ ANITA, BOB, ANA })
	local a = cs[1]
	local names = { askersOf(a, 6) }
	takesRider(w, a, "Rita Rider")
	w:advance(15)
	eq(cs[2].W.drivers[a.W.myKey].state, "open", "the others still read her as open")
	local from = {}
	for _, name in ipairs(names) do
		w:advance(9)
		say(w, a, name)
		w:advance(1)
		local n, who = replies(w, name)
		eq(n, 1, name .. ": whispers")
		ok(who ~= a.player.name, name .. " is not answered during a ride")
		from[who] = (from[who] or 0) + 1
	end
	ok(from[BOB] and from[ANA], "the two others share the turns")
	T.clean(w)
end)

test("turns: everybody has a ride on the way: nobody whispers, the asker stays a lead", function()
	local w, cs = drivers({ ANITA, BOB })
	local name = askersOf(cs[1], 1)
	takesRider(w, cs[1], "Rita Rider")
	takesRider(w, cs[2], "Rolf Rider")
	w:advance(15)
	say(w, cs[1], name)
	w:advance(3)
	eq((replies(w, name)), 0, "whispers")
	for _, c in ipairs(cs) do
		local lead = c.W.Drive.customers[key(name)]
		ok(lead and lead.state == "lead", c.player.name .. " has the asker as a lead")
	end
	T.clean(w)
end)

test("turns: nobody stands in for a driver on an older Wuber, and an older one stands in for nobody", function()
	-- (every window here runs this build: "older" is the version its beacon names, which is all the others know)
	for _, old in ipairs({ "2.9.8", "2.9.7", "2.9.6", "2.9.5" }) do
		local w, cs = drivers({ ANITA, BOB }, { old, NEW })
		local name = askersOf(cs[2], 1, true)
		takesRider(w, cs[1], "Rita Rider")
		w:advance(15)
		eq((cs[2].W.Drive.ReplyTurn(key(name), PLACE)), false, old .. " with a ride on the way keeps the turn")
		say(w, cs[1], name)
		w:advance(2)
		eq((replies(w, name)), 0, old .. " on a ride: whispers")
		T.clean(w)

		w, cs = drivers({ ANITA, BOB }, { NEW, old })
		name = askersOf(cs[1], 1)
		takesRider(w, cs[1], "Rita Rider")
		w:advance(15)
		eq((cs[1].W.Drive.ReplyTurn(key(name), PLACE)), true, "nobody counts on " .. old .. ": the turn stays")
		T.clean(w)
	end
end)

test("turns: a 2.9.8 window beside two 2.9.9 ones is as one on 2.9.6: stood in for by nobody, and standing in for nobody", function()
	for _, old in ipairs({ "2.9.8", "2.9.7" }) do
		local w, cs = drivers({ ANITA, BOB, ANA }, { NEW, old, NEW })
		local a, b = cs[1], cs[2]
		local his, hers = { askersOf(b, 3) }, { askersOf(a, 6) }
		say(w, a, his[1])
		w:advance(2)
		local first, who = replies(w, his[1])
		eq(first, 1, old .. ", no ride: whispers") eq(who, BOB, old .. ", no ride: his turn")
		takesRider(w, a, "Rita Rider")
		w:advance(15)
		for _, name in ipairs(hers) do
			w:advance(9)
			say(w, a, name)
			w:advance(1)
			local n, by = replies(w, name)
			eq(n, 1, old .. ", a 2.9.9 driver's ride, " .. name .. ": whispers")
			eq(by, ANA, old .. ", a 2.9.9 driver's ride, " .. name .. ": the other 2.9.9 window")
		end
		rideOver(a, "Rita Rider")
		w:advance(30)
		takesRider(w, b, "Rolf Rider")
		w:advance(15)
		for _, name in ipairs({ his[2], his[3] }) do
			w:advance(9)
			say(w, a, name)
			w:advance(1)
			eq((replies(w, name)), 0, old .. "'s own ride, " .. name .. ": whispers")
		end
		T.clean(w)
	end
end)

test("turns: one whisper per asker in all: whoever was whispered before the ride is not whispered by the next in line", function()
	local w, cs = drivers({ ANITA, BOB })
	local a, b = cs[1], cs[2]
	local name = askersOf(a, 1)
	say(w, a, name)
	w:advance(2)
	eq(select(2, replies(w, name)), ANITA, "she answers, it is her turn")
	takesRider(w, a, "Rita Rider")
	w:advance(60)
	say(w, a, name)
	w:advance(2)
	eq((replies(w, name)), 1, "asked again during her ride")
	-- the other window forgets nothing over a /reload
	b = w:reload(b)
	w:advance(20)
	b.W.Drive.SetOpen(true)
	w:advance(40)
	ok(b.W.drivers[a.W.myKey], "he sees her again")
	say(w, a, name)
	w:advance(2)
	eq((replies(w, name)), 1, "asked again after his /reload")
	T.clean(w)
end)

test("turns: one whisper per asker in all: after somebody stood in, the driver back from the ride does not whisper too", function()
	local w, cs = drivers({ ANITA, BOB })
	local a = cs[1]
	local name, other = askersOf(a, 2)
	takesRider(w, a, "Rita Rider")
	w:advance(15)
	say(w, a, name)
	w:advance(2)
	eq(select(2, replies(w, name)), BOB, "he stood in")
	rideOver(a, "Rita Rider")
	w:advance(30)
	say(w, a, name)
	w:advance(2)
	eq((replies(w, name)), 1, "asked again after her ride")
	w:advance(9)
	say(w, a, other)
	w:advance(2)
	eq(select(2, replies(w, other)), ANITA, "her turns are hers again")
	T.clean(w)
end)

test("turns: right after a ride, while the others still read of it, exactly one answers", function()
	local w, cs = drivers({ ANITA, BOB })
	local a = cs[1]
	local first, second = askersOf(a, 2)
	takesRider(w, a, "Rita Rider")
	w:advance(15)
	rideOver(a, "Rita Rider")
	say(w, a, first) -- (before her beacon says so)
	w:advance(1)
	eq((replies(w, first)), 1, "asked in the same moment: whispers")
	w:advance(20)
	say(w, a, second)
	w:advance(1)
	local n, who = replies(w, second)
	eq(n, 1, "asked 20 s later: whispers")
	eq(who, ANITA, "asked 20 s later: her turn")
	T.clean(w)
end)

test("turns: with nobody to stand in, the driver back from a ride answers at once", function()
	local w, cs = drivers({ ANITA, BOB }, { NEW, "2.9.6" })
	local a = cs[1]
	local name = askersOf(a, 1)
	takesRider(w, a, "Rita Rider")
	w:advance(15)
	rideOver(a, "Rita Rider")
	say(w, a, name)
	w:advance(1)
	eq((replies(w, name)), 1, "whispers")
	T.clean(w)
end)

test("turns: the next in line keeps every limit: the 8 seconds, a fight", function()
	local w, cs = drivers({ ANITA, BOB })
	local a, b = cs[1], cs[2]
	local one, two, three = askersOf(a, 3)
	takesRider(w, a, "Rita Rider")
	w:advance(15)
	say(w, a, one)
	w:advance(3)
	eq((replies(w, one)), 1, "the first is answered")
	say(w, a, two)
	w:advance(1)
	eq((replies(w, two)), 0, "3 s after the last whisper")
	w:advance(10)
	w:enterCombat(b)
	say(w, a, three)
	w:advance(1)
	eq((replies(w, three)), 0, "in a fight")
	w:leaveCombat(b)
	T.clean(w)
end)

test("turns: whoever stood in and had to keep a limit answers that asker when they ask again, also after the ride", function()
	local w, cs = drivers({ ANITA, BOB, ANA })
	local a = cs[1]
	takesRider(w, a, "Rita Rider")
	w:advance(15)
	local one, two
	for _, name in ipairs({ askersOf(cs[2], 40) }) do -- two askers he stands in for
		local _, _, _, second = cs[2].W.Drive.ReplyTurn(key(name), PLACE)
		if second then
			if one then two = two or name else one = name end
		end
	end
	ok(one and two, "two askers he stands in for")
	say(w, a, one)
	w:advance(3)
	eq(select(2, replies(w, one)), BOB, "he stood in")
	say(w, a, two)
	w:advance(2)
	eq((replies(w, two)), 0, "3 s after his last whisper")
	rideOver(a, "Rita Rider")
	w:advance(30)
	say(w, a, two)
	w:advance(2)
	local n, by = replies(w, two)
	eq(n, 1, "asked again after her ride: whispers")
	eq(by, BOB, "asked again after her ride")
	w:advance(30)
	say(w, a, two)
	w:advance(2)
	eq((replies(w, two)), 1, "asked a third time")
	T.clean(w)
end)

test("turns: a rider who only waits in the queue is no ride on the way", function()
	local w, cs = drivers({ ANITA })
	local Riding = cs[1].W.Mod("Net.Beacons").Riding
	eq(Riding({ state = "open", queue = 1, ahead = 1 }), false, "one waits")
	eq(Riding({ state = "open", queue = 0, ahead = 1 }), true, "one on the way")
	eq(Riding({ state = "open", queue = 1, ahead = 2 }), true, "one waits, one on the way")
	eq(Riding({ state = "open" }), false, "nobody")
	eq(Riding({ state = "busy", ahead = 2 }), false, "busy says it by itself")
	T.clean(w)
end)

test("turns: the reply button answers by hand whoever's turn it is", function()
	local w, cs = drivers({ ANITA, BOB })
	local a, b = cs[1], cs[2]
	local name = askersOf(a, 1)
	takesRider(w, a, "Rita Rider")
	w:advance(15)
	say(w, a, name)
	w:advance(2)
	eq(select(2, replies(w, name)), BOB, "he stood in")
	local lead = a.W.Drive.customers[key(name)]
	ok(lead and lead.state == "lead", "her lead too")
	eq((a.W.Drive.CanManualReply(lead)), true, "her Reply button is live")
	T.clean(w)
end)

test("turns: what is remembered of other drivers' turns lasts an hour and stays small", function()
	local w, cs = drivers({ ANITA, BOB })
	local a, b = cs[1], cs[2]
	local DR = b.W.Drive
	local name = askersOf(a, 1)
	DR.TryReply(name, LINE, "invite")
	local t = DR.db.replyTurns
	ok(t and t[key(name)], "her turn is remembered")
	for i = 1, 3 * DR.REPLY_MAX do DR.TryReply("Many" .. i .. " Test", LINE, "invite") w:advance(9) if i % 50 == 0 then DR.db.replied = {} end end
	local n = 0
	for _ in pairs(DR.db.replyTurns) do n = n + 1 end
	ok(n <= DR.REPLY_MAX, n .. " remembered")
	eq(DR.db.replyTurns[key(name)], nil, "after more than an hour it is gone")
	T.clean(w, { violations = true })
end)

test("turns: 2.9.5, 2.9.7, 2.9.8 and 2.9.9 windows together: never two answer, and a ride on the way on 2.9.9 leaves nobody waiting", function()
	local w, cs = drivers({ ANITA })
	local c = cs[1]
	local W, DR, B = c.W, c.W.Drive, c.W.Mod("Net.Beacons")
	local function sum(ask, k) -- the number 2.9.5 makes
		local h, s = 7, ask .. "|" .. k
		for i = 1, #s do h = (h * 31 + s:byte(i)) % 2147483647 end
		return h
	end
	local VERS = { "2.9.5", "2.9.7", "2.9.8", NEW }
	local rows, keys = {}, {}
	for i = 1, 24 do
		local k = ("%s%s driver"):format(string.char(96 + i), string.char(122 - i):rep(3))
		keys[i] = k
		-- (a third of them has a ride on the way: two of each version)
		rows[k] = { key = k, name = k, state = "open", dest = PLACE, ver = VERS[(i - 1) % 4 + 1], queue = 0, ahead = math.floor((i - 1) / 4) % 3 == 0 and 1 or nil }
	end
	local realKey, realDrivers, realSaid, realVer = W.myKey, W.drivers, B.LastSaid, W.VERSION
	local function others(k)
		local o = {}
		for i, x in pairs(rows) do if i ~= k then o[i] = x end end
		return o
	end
	-- whose window answers (a ride on the way: that window never does)
	local function answers(ask, k)
		local me = rows[k]
		if me.ahead then return false end
		if me.ver == "2.9.5" then
			for _, o in ipairs(keys) do if o ~= k and sum(ask, o) < sum(ask, k) then return false end end
			return true
		elseif me.ver ~= NEW then -- (2.9.7 and 2.9.8 have the rule of 2.9.6)
			local older, newer = {}, {}
			for _, o in ipairs(keys) do if o ~= k then table.insert(rows[o].ver == "2.9.5" and older or newer, o) end end
			return (DR.ReplyTurnAmong(ask, k, older, newer))
		end
		W.myKey, W.drivers, W.VERSION = k, others(k), me.ver -- (4.2.1: a window of 2.9.9, by its own version too)
		B.LastSaid = function() return me end
		return (DR.ReplyTurn(ask, PLACE))
	end
	local two, one, stoodIn = 0, 0, 0
	for a = 1, 400 do
		local ask, n, holderRides = "asker" .. a .. " somebody", 0, false
		-- whose turn it is by the rule of 2.9.6, as a window that runs it reads the list
		local older, newer = {}, {}
		for _, k in ipairs(keys) do table.insert(rows[k].ver == "2.9.5" and older or newer, k) end
		local me = table.remove(newer, 1)
		local mine, whose = DR.ReplyTurnAmong(ask, me, older, newer)
		local holder = rows[mine and me or whose]
		holderRides = holder.ahead ~= nil
		for _, k in ipairs(keys) do if answers(ask, k) then n = n + 1 end end
		if n > 1 then two = two + 1 elseif n == 1 then one = one + 1 end
		if holderRides and holder.ver == NEW then
			stoodIn = stoodIn + 1
			if n ~= 1 then error(ask .. ": " .. n .. " answer while the 2.9.9 driver whose turn it is has a ride on the way") end
		elseif holderRides then
			eq(n, 0, ask .. ": an older driver's ride: as ever nobody")
		else
			eq(n, 1, ask .. ": no ride on the way")
		end
	end
	W.myKey, W.drivers, B.LastSaid, W.VERSION = realKey, realDrivers, realSaid, realVer
	eq(two, 0, "asks two answer")
	ok(stoodIn > 20 and one > 200, stoodIn .. " asks somebody stood in for, " .. one .. " answered by one")
	T.clean(w)
end)
