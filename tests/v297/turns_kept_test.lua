-- 2.9.9: whose an asker is when they ask more than once: nobody is left without an answer, and nobody is whispered twice in an
-- hour, when a ride begins between two asks; and every driver reads themselves as the others read them: at a flight master's
-- town, which travels as its zone, in a test build, in a crew with one beacon.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, ANA = T.ANITA, T.BOB, T.ANA
local NEW = "2.9.9"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function drivers(names, spot, faction, vers)
	local w = T.newWorld({ seed = 297 })
	local cs = {}
	for i, name in ipairs(names) do cs[i] = T.driver(w, name, { spot = spot or "Orgrimmar", faction = faction, version = vers and vers[i] or NEW }) end
	T.settle(w)
	for _, c in ipairs(cs) do
		c.W.Drive.opts().autoInvite, c.W.Drive.opts().watchPublic = true, true
		ok(c.W.Drive.SetOpen(true), c.player.name .. " opens")
	end
	w:advance(35)
	return w, cs
end

local function takesRider(w, d, name, place)
	w:addBot(name, { spot = "Ratchet", faction = d.player.faction })
	w:botWhisper(name, d, "summon " .. place)
	w:advance(20)
	ok(d.W.Drive.Busy(), d.player.name .. " has a ride on the way")
end
local function rideOver(w, d, name)
	d.W.Drive.MarkPaid(d.W.Drive.customers[key(name)])
	w:advance(30)
	ok(not d.W.Drive.Busy(), "the ride of " .. d.player.name .. " is over")
end

local function ask(w, d, name, place, price)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = d.player.faction }) end
	w:chatFrom(name, "WTB summon to " .. place .. (price and " " .. price or ""), "CHANNEL", "Trade", d.player.faction)
	w:advance(2)
	local r = w:whispersTo(name, "reply")
	return #r, r[#r] and r[#r].from
end

-- n askers whose turn is this driver's
local serial = 0
local function askersOf(d, n, place)
	local out = {}
	for _ = 1, 400 do
		serial = serial + 1
		local name = "Kept" .. string.char(97 + serial % 26, 97 + math.floor(serial / 26) % 26) .. " Test"
		if d.W.Drive.ReplyTurn(key(name), place) then out[#out + 1] = name end
		if #out == n then return unpack(out) end
	end
	error("not enough askers")
end

for _, names in ipairs({ { ANITA, BOB }, { ANITA, BOB, ANA } }) do
	test("turns kept: " .. #names .. " drivers: asked before the ride without a whisper, asked again: the driver whose turn it is answers after the ride", function()
		local w, cs = drivers(names)
		local a = cs[1]
		local other, name = askersOf(a, 2, "Orgrimmar")
		eq(ask(w, a, other, "Orgrimmar"), 1, "somebody else is answered")
		eq(ask(w, a, name, "Orgrimmar"), 0, "2 s after her last whisper")
		takesRider(w, a, "Rita Rider", "Orgrimmar")
		eq(ask(w, a, name, "Orgrimmar"), 0, "during the ride: she may have whispered them, for all the others know")
		rideOver(w, a, "Rita Rider")
		local n, by = ask(w, a, name, "Orgrimmar")
		eq(n, 1, "after the ride: whispers")
		eq(by, ANITA, "after the ride")
		T.clean(w)
	end)
end

test("turns kept: asked over a long time, answered late: nobody stands in within the hour after that whisper", function()
	local w, cs = drivers({ ANITA, BOB })
	local a = cs[1]
	local other, name = askersOf(a, 2, "Orgrimmar")
	ask(w, a, other, "Orgrimmar")
	eq(ask(w, a, name, "Orgrimmar"), 0, "2 s after her last whisper")
	w:advance(3000)
	eq(ask(w, a, name, "Orgrimmar"), 1, "50 minutes later she answers")
	w:advance(600)
	takesRider(w, a, "Rita Rider", "Orgrimmar")
	eq(ask(w, a, name, "Orgrimmar"), 1, "10 minutes after her whisper, during a ride: whispers in all")
	T.clean(w)
end)

test("turns kept: somebody stands in at a flight master's town too, and after the ride nobody whispers again", function()
	local PLACE = "Flame Crest"
	local w0 = T.newWorld()
	local W0 = T.rider(w0, T.TESTCHAR, { faction = "Horde" }).W
	local n = W0.TAXI.nodes[70]
	local map = ({ [0] = 1415, [1] = 1414 })[n[2]]
	local x, y = T.H.fromWorld(n[2], n[3], n[4], map)
	local w, cs = drivers({ ANITA, BOB, ANA }, { mapID = map, x = x, y = y, zone = "Burning Steppes", sub = PLACE }, "Horde")
	local a = cs[1]
	eq(cs[2].W.drivers[a.W.myKey].destWire, "Burning Steppes", "the town travels as its zone")
	eq(cs[2].W.drivers[a.W.myKey].dest, PLACE, "he reads the town")
	eq(a.W.Mod("Net.Beacons").LastSaid().dest, PLACE, "she reads her own beacon as he does")
	local names = { askersOf(a, 5, PLACE) }
	takesRider(w, a, "Rita Rider", PLACE)
	for _, name in ipairs(names) do
		w:advance(9)
		local count, by = ask(w, a, name, PLACE)
		eq(count, 1, name .. ": whispers during the ride")
		ok(by ~= ANITA, name .. ": not from her")
	end
	rideOver(w, a, "Rita Rider")
	for _, name in ipairs(names) do
		w:advance(9)
		eq(ask(w, a, name, PLACE), 1, name .. ": whispers in all, asked again after the ride")
	end
	T.clean(w)
end)

test("turns kept: a line whose price one driver skips is remembered by them too: no second whisper when they ask again for more", function()
	local w, cs = drivers({ ANITA, BOB })
	local a, b = cs[1], cs[2]
	a.W.Drive.char().price, b.W.Drive.char().price = 10000, 30000
	w:advance(20)
	local name = askersOf(a, 1, "Orgrimmar")
	eq(ask(w, a, name, "Orgrimmar", "1g"), 1, "she whispers at her price")
	eq((b.W.Drive.lastLowSkip or {}).offered, 10000, "he skipped the line")
	takesRider(w, a, "Rita Rider", "Orgrimmar")
	eq(ask(w, a, name, "Orgrimmar", "3g"), 1, "asked again for more during her ride: whispers in all")
	T.clean(w)
end)

test("turns kept: a driver reads of themselves what the others read: place, state, version, riders", function()
	local w, cs = drivers({ ANITA, BOB }, nil, nil, { "2.9.9-dev", NEW })
	local a, b = cs[1], cs[2]
	local function same(tag)
		for _, p in ipairs({ { a, b }, { b, a } }) do
			local row, own = p[1].W.drivers[p[2].W.myKey], p[2].W.Mod("Net.Beacons").LastSaid()
			for _, field in ipairs({ "state", "dest", "destWire", "mapID", "x", "y", "ver", "queue", "ahead" }) do
				eq(own[field], row[field], tag .. ", " .. p[2].player.name .. ": " .. field)
			end
		end
	end
	same("both open")
	eq(b.W.drivers[a.W.myKey].ver, NEW, "a test build counts as its number")
	takesRider(w, a, "Rita Rider", "Orgrimmar")
	same("a ride on the way")
	local name
	repeat name = askersOf(b, 1, "Orgrimmar") until not a.W.Drive.ReplyTurn(key(name), "Orgrimmar")
	eq(ask(w, a, name, "Orgrimmar"), 1, "whispers during her ride")
	a.W.Drive.char().paused = true
	w:advance(20)
	same("paused")
	T.clean(w)
end)

test("turns kept: a crew of two windows with one beacon: whoever stood in during their ride keeps the asker, for both windows", function()
	local w, cs = drivers({ ANITA, ANA, BOB })
	local a, second, b = cs[1], cs[2], cs[3]
	w:group({ ANITA, ANA })
	w:advance(3)
	ok(a.W.Drive.OfferCrew(ANA), "crew offer")
	w:advance(3)
	second.W.Drive.AnswerOffer(ANITA, true)
	w:advance(3)
	for _, c in ipairs({ a, second }) do c.W.Drive.opts().autoInvite, c.W.Drive.opts().watchPublic = true, true end
	w:advance(200)
	eq(b.W.drivers[second.W.myKey], nil, "the second window has no beacon of its own")
	local names = { askersOf(second, 5, "Orgrimmar") } -- the second window's turns, as the crew sees it
	takesRider(w, a, "Rita Rider", "Orgrimmar")
	for _, name in ipairs(names) do
		w:advance(9)
		local n, by = ask(w, a, name, "Orgrimmar")
		eq(n, 1, name .. ": whispers during the ride")
		eq(by, BOB, name .. ": from")
	end
	rideOver(w, a, "Rita Rider")
	for _, name in ipairs(names) do
		for _, c in ipairs({ a, second }) do
			eq((c.W.Drive.ReplyTurn(key(name), "Orgrimmar")), false, name .. ": not " .. c.player.name .. "'s after the ride")
		end
	end
	T.clean(w)
end)
