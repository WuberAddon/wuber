-- 3.0.0: whom a rider's client asks, and in which order, in the search for drivers (Net.Beacons Reach, Net.RingTurn): a told driver who is a
-- favourite first, nobody while there is no room, and everybody else alike, whatever they say of themselves. Releases 2.6.3 to 4.2.0
-- may say that they have a gold mark and a proof of it (fields 25 and 34 of a D): it changes nothing of whom a rider asks, when, how often, and
-- whom they list or keep.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/lib/strangers.lua")
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ME, TELLER = T.TESTCHAR, "Pop Teller"
local OLDER = "3.0.3" -- (the release the drivers here run)

local function letters(i) return string.char(65 + math.floor(i / 26), 97 + i % 26) .. "x" end
local function names(what, n)
	local out = {}
	for i = 1, n do out[i] = what .. " " .. letters(i - 1) end
	return out
end
-- a rider with the window open. The checks of told drivers are on (reach); quiet: the window's own rounds and turns ask nobody
local function rider(seed, quiet)
	local w = T.newWorld({ seed = seed or 1 })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true, reach = true })
	S.knows(r.W)
	w:splitChannel(r, "lonely")
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(3)
	if quiet then
		w:advance(75) -- (the opening is over: no room of its own any more)
		r.W.WhisperRound = function() end
		r.W.Mod("Net.Discovery").mapMay = function() return false end -- (no table question)
	end
	return w, r
end
-- a table of a teller's names these drivers, open
local function tell(w, r, list)
	local rows = {}
	for i, n in ipairs(list) do
		if not w:player(n) then w:addBot(n, { spot = "Ratchet" }) end
		rows[i] = { name = n, state = "o", price = 16000, age = 3, mark = 1 }
	end
	if not w:player(TELLER) then w:addBot(TELLER, { spot = "Ratchet" }) end
	r.W.Mod("Net.RingTurn").TT.asked[r.W.Key(TELLER)] = { at = r.env.GetTime(), rec = {}, why = "poll" }
	w:inject(TELLER, r.W.Encode("Z", unpack((r.W.Mod("Net.RingList").buildZ("f", rows, nil, "Ratchet")))), "WHISPER", r)
end
-- every question that is handed over from now on, in order
local function record(r)
	local log, real = {}, r.W.SendTo
	r.W.SendTo = function(name, kind, ...)
		local sent = real(name, kind, ...)
		if kind == "Q" and sent then log[#log + 1] = name end
		return sent
	end
	return log
end
local function fill(r, n) -- so many questions to told drivers have just gone
	local sent = r.W.fallback.toldSent
	while #sent < n do sent[#sent + 1] = r.env.GetTime() end
end

test("3.0 ask order: of two told drivers the favourite is asked first", function()
	for i = 1, 4 do -- (either name may come first in this player's own order)
		local w, r = rider(i, true)
		local A, B = "Fav " .. letters(i), "Gold " .. letters(i + 7)
		r.W.db.favs[r.W.Key(A)] = true
		fill(r, r.W.Mod("Net.Base").NETK.REACH_TOLD) -- (both wait together until there is room)
		tell(w, r, { B, A })
		w:advance(2)
		local log = record(r)
		for k in pairs(r.W.fallback.toldSent) do r.W.fallback.toldSent[k] = nil end
		w:advance(4)
		eq(table.concat(log, ", "), A .. ", " .. B, "rider " .. i)
		T.clean(w)
	end
end)

test("3.0 ask order: with the questions of the minute used up told drivers wait and are not listed; with room again they are asked", function()
	local w, r = rider(2, true)
	local list = names("Told", 5)
	fill(r, r.W.Mod("Net.Base").NETK.REACH_TOLD)
	local log = record(r)
	tell(w, r, list)
	w:advance(20)
	eq(#log, 0, "asked while there is no room")
	for _, n in ipairs(list) do eq(r.W.drivers[r.W.Key(n)], nil, n .. " is not listed yet") end
	for k in pairs(r.W.fallback.toldSent) do r.W.fallback.toldSent[k] = nil end
	w:advance(20)
	table.sort(log)
	eq(table.concat(log, ", "), table.concat(list, ", "), "each of them once")
	T.clean(w)
end)

test("3.0 ask order: four checks that wait in the outbox hold the next driver back until they have gone", function()
	local w, r = rider(3, true)
	local first, late = names("Told", 4), "Gold Zed"
	local flush, log = r.W.FlushQueue, record(r)
	r.W.FlushQueue = function() end -- (nothing leaves)
	tell(w, r, first)
	w:advance(1.5)
	eq(#log, r.W.Mod("Net.Base").NETK.REACH_QUEUE, "setup: four wait")
	tell(w, r, { late })
	w:advance(5)
	for _, n in ipairs(log) do ok(n ~= late, "asked beside the four") end
	r.W.FlushQueue = flush
	flush()
	w:advance(8)
	eq(log[#log], late, "asked once they have gone")
	T.clean(w)
end)

-- drivers heard on the channel whom nothing vouches for (another server type, mine in doubt): in which order they are checked. mark: two of them
-- say that they have the gold mark of an older release
local function checked(mark)
	local w, r = rider(4, true)
	local W = r.W
	local list, fav = names("Near", 5), "Fav One"
	for _, n in ipairs(list) do S.online(w, n) end
	S.online(w, fav)
	W.db.favs[W.Key(fav)] = true
	local fb, room = W.fallback, W.Mod("Net.Discovery").capLeft
	W.Mod("Net.Discovery").capLeft = function() return 0 end -- (no room: they wait together)
	W.RulesetSure = function() end
	local says = mark and { [list[3]] = "1", [list[5]] = "1" } or {}
	for _, n in ipairs({ list[1], list[2], list[3], fav, list[4], list[5] }) do S.hear(w, r, n, { ver = OLDER, price = 15000, flag = says[n], held = says[n] }) end
	for _, n in ipairs(list) do ok(W.Unchecked(W.Key(n)), "setup: " .. n .. " waits to be checked") end
	local log = record(r)
	fb.qSent = {}
	W.Mod("Net.Discovery").capLeft = room
	w:advance(6)
	T.clean(w)
	local out, had = {}, {} -- (one that still waits in the outbox is handed over again a second later: the same question)
	for _, n in ipairs(log) do if not had[n] then had[n], out[#out + 1] = true, n end end
	return out, fav, list
end
test("3.0 ask order: among the drivers to be checked only a favourite goes first, who says they have a gold mark goes with the others", function()
	local with, fav, list = checked(true)
	local without = checked(false)
	eq(with[1], fav, "the favourite")
	eq(#with, #list + 1, "everybody is checked")
	eq(table.concat(with, ", "), table.concat(without, ", "), "the same order with marks and without")
end)

test("3.0 ask order: a question to a told driver goes ahead of one to a driver of another day", function()
	local w, r = rider(5, true)
	local W, day = r.W, "Olden Aax"
	S.online(w, day)
	local flush = W.FlushQueue
	W.FlushQueue = function() end
	W.SendTo(TELLER, "D", "a") -- (the head)
	W.SendTo(day, "Q", "1", "", "", "", "", "", W.VERSION)
	tell(w, r, { "Told Aax" })
	w:advance(1.5)
	local from = #w.addonLog
	W.FlushQueue = flush
	flush()
	w:advance(6)
	local out = {}
	for i = from + 1, #w.addonLog do
		local m = w.addonLog[i]
		if m.from == ME and m.text:match("^Q~") then out[#out + 1] = m.target end
	end
	eq(table.concat(out, ", "), "Told Aax, Olden Aax")
	T.clean(w)
end)

-- The same scene twice: some drivers heard first-hand, some from a table, over ten minutes with the window open. marked: some of them say that they
-- have the gold mark and a proof of it, others only that they have the mark. Returns every question, and who is listed.
local function twin(seed, marked)
	local w, r = rider(seed)
	local W = r.W
	local near, told = names("Near", 7), names("Told", 9)
	local all = {}
	for _, n in ipairs(near) do S.online(w, n) end
	for i, n in ipairs(near) do if i % 2 == 1 then all[n] = i % 4 == 1 and "held" or "claim" end end
	local log, real = {}, W.SendTo
	W.SendTo = function(name, kind, ...)
		local sent = real(name, kind, ...)
		if kind == "Q" and sent then log[#log + 1] = ("%d %s %s"):format(w.time, name, table.concat({ ... }, "~")) end
		return sent
	end
	local lists = {}
	for s = 0, 600, 10 do
		if s <= 300 and s % 60 == 0 then -- (they fall silent then, and the rows lapse)
			for _, n in ipairs(near) do
				local m = marked and all[n]
				S.hear(w, r, n, { ver = OLDER, price = 15000, flag = m and "1" or "", held = m == "held" and "1" or "" })
			end
		end
		if s % 90 == 30 then tell(w, r, told) end
		w:advance(s <= 300 and s % 60 == 0 and 10 - 0.5 * #near or 10)
		local on = {}
		for key, d in pairs(W.drivers) do on[#on + 1] = key .. (d.told and "*" or "") .. (W.Unchecked(key) and "?" or "") end
		table.sort(on)
		lists[#lists + 1] = s .. ": " .. table.concat(on, ", ")
	end
	T.clean(w)
	return log, lists
end
test("3.0 ask order: the same scene with drivers who say they have a gold mark and without gives the same questions at the same moments, and the same lists", function()
	for seed = 1, 4 do
		local a, listA = twin(seed, false)
		local b, listB = twin(seed, true)
		ok(#a >= 10, "setup: questions went: " .. #a)
		for i = 1, math.max(#a, #b) do eq(b[i], a[i], "seed " .. seed .. ": question " .. i) end
		for i = 1, #listA do eq(listB[i], listA[i], "seed " .. seed .. ": the list") end
	end
end)

test("3.0 ask order: a driver whom nothing vouches for is listed but not checked while there is no room, and checked later", function()
	local w, r = rider(9, true)
	local W, NEW = r.W, "Gold Lock"
	local room = W.Mod("Net.Discovery").capLeft
	local sure = W.RulesetSure
	W.RulesetSure = function() end
	W.Mod("Net.Discovery").capLeft = function(list, ...) if list == W.fallback.qSent then return 0 end return room(list, ...) end
	S.hear(w, r, NEW, { ver = OLDER, price = 15000, flag = "1", held = "1" })
	ok(W.drivers[W.Key(NEW)] and W.Unchecked(W.Key(NEW)), "setup: listed, not checked yet")
	local log = record(r)
	w:advance(15)
	eq(#log, 0, "no question of any kind")
	eq(W.Unchecked(W.Key(NEW)), true, "and still not checked")
	W.Mod("Net.Discovery").capLeft, W.RulesetSure = room, sure
	w:advance(20)
	eq(W.Unchecked(W.Key(NEW)), false, "checked")
	eq(table.concat(log, ", "), NEW, "by one question")
	T.clean(w)
end)

test("3.0 ask order: a driver whose row has lapsed is listed again on their own whisper: as an answer to a question to them, to everybody, or unasked", function()
	for _, how in ipairs({ "to them", "to everybody", "unasked" }) do
		local w, r = rider(10, true)
		local W, NEW = r.W, "Gold Lock"
		local key = W.Key(NEW)
		local says = { ver = OLDER, price = 15000, flag = "1", held = "1" }
		S.hear(w, r, NEW, says)
		w:advance(4)
		ok(W.drivers[key], "setup: listed")
		W.drivers[key] = nil
		if how == "to them" then W.fallback.qAt[key] = r.env.GetTime() end
		if how == "to everybody" then W.fallback.askedAll = r.env.GetTime() end
		says.chat = "WHISPER"
		S.hear(w, r, NEW, says)
		ok(W.drivers[key] and W.drivers[key].whisperAt, how .. ": listed on their own word")
		T.clean(w)
	end
end)
