-- 3.0.0: a VIG mark is only a look, in the search for drivers too. Whether a driver has a mark, says so or has a proof saved here
-- changes nothing of whom a rider's client asks, when, how often, and whom it lists or keeps (Net.Beacons Reach, Net.RingTurn); a
-- question for a proof alone makes nobody known, checked or kept longer (Net.Vig answers, Net.Transport proofAsk).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/vig.lua")
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ME, TELLER = T.TESTCHAR, "Pop Teller"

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
	V.use(r.W)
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
-- the proofs of these drivers are saved, as after an earlier session
local function save(r, list)
	local of = {}
	for _, n in ipairs(list) do of[r.W.Key(n)] = { p = (V.proof("Vig Lock")), by = n, at = r.env.time() } end
	r.W.db.vigKept = { [r.W.RulesetKnown()] = of }
end
-- a table of a teller's names these drivers, open
local function tell(w, r, list)
	local rows = {}
	for i, n in ipairs(list) do
		if not w:player(n) then w:addBot(n, { spot = "Ratchet" }) end
		rows[i] = { name = n, state = "o", price = 6000, age = 3, mark = 1 }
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

test("vig only a look: of two told drivers the favourite is asked first, also when the other one's proof is saved", function()
	for _, saved in ipairs({ false, true }) do
		for i = 1, 4 do -- (either name may come first in this player's own order)
			local w, r = rider(i, true)
			local A, B = "Fav " .. letters(i), "Gold " .. letters(i + 7)
			r.W.db.favs[r.W.Key(A)] = true
			if saved then save(r, { B }) end
			fill(r, r.W.Mod("Net.Base").NETK.REACH_TOLD) -- (both wait together until there is room)
			tell(w, r, { B, A })
			w:advance(2)
			local log = record(r)
			for k in pairs(r.W.fallback.toldSent) do r.W.fallback.toldSent[k] = nil end
			w:advance(4)
			eq(table.concat(log, ", "), A .. ", " .. B, (saved and "saved" or "not saved") .. ", " .. i)
			T.clean(w)
		end
	end
end)

test("vig only a look: with the questions of the minute used up, a driver whose proof is saved waits like any other", function()
	for _, saved in ipairs({ false, true }) do
		local w, r = rider(2, true)
		local list = names("Told", 5)
		if saved then save(r, list) end
		fill(r, r.W.Mod("Net.Base").NETK.REACH_TOLD)
		local log = record(r)
		tell(w, r, list)
		w:advance(20)
		eq(#log, 0, (saved and "saved" or "not saved") .. ": asked while there is no room")
		for _, n in ipairs(list) do eq(r.W.drivers[r.W.Key(n)], nil, n .. " is not listed yet") end
		T.clean(w)
	end
end)

test("vig only a look: four checks that wait in the outbox hold back a driver whose proof is saved too", function()
	for _, saved in ipairs({ false, true }) do
		local w, r = rider(3, true)
		local first, late = names("Told", 4), "Gold Zed"
		if saved then save(r, { late }) end
		local flush, log = r.W.FlushQueue, record(r)
		r.W.FlushQueue = function() end -- (nothing leaves)
		tell(w, r, first)
		w:advance(1.5)
		eq(#log, r.W.Mod("Net.Base").NETK.REACH_QUEUE, "setup: four wait")
		tell(w, r, { late })
		w:advance(5)
		for _, n in ipairs(log) do ok(n ~= late, (saved and "saved" or "not saved") .. ": asked beside the four") end
		r.W.FlushQueue = flush
		flush()
		w:advance(8)
		eq(log[#log], late, "asked once they have gone")
		T.clean(w)
	end
end)

-- drivers heard on the channel whom nothing vouches for (another server type, mine in doubt): in which order they are checked
local function checked(mark)
	local w, r = rider(4, true)
	local W = r.W
	local list, fav = names("Near", 5), "Fav One"
	for _, n in ipairs(list) do V.online(w, n) end
	V.online(w, fav)
	W.db.favs[W.Key(fav)] = true
	local fb, room = W.fallback, W.Mod("Net.Discovery").capLeft
	W.Mod("Net.Discovery").capLeft = function() return 0 end -- (no room: they wait together)
	W.RulesetSure = function() end
	for _, n in ipairs({ list[1], list[2], list[3], fav, list[4], list[5] }) do V.hear(w, r, n, { ver = W.VERSION }) end
	if mark then
		V.mark(W, list[3]) V.mark(W, list[5])
		ok(W.IsVig(list[3]) and W.IsVig(list[5]), "setup: two proven marks")
	end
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
test("vig only a look: among the drivers to be checked a proven mark goes with the others, only a favourite goes first", function()
	local with, fav, list = checked(true)
	local without = checked(false)
	eq(with[1], fav, "the favourite")
	eq(#with, #list + 1, "everybody is checked")
	eq(table.concat(with, ", "), table.concat(without, ", "), "the same order with marks and without")
end)

test("vig only a look: a question to a told driver goes ahead of one to a proven driver of another day as of any other", function()
	local function place(mark)
		local w, r = rider(5, true)
		local W, day = r.W, "Olden Aax"
		V.online(w, day)
		if mark then V.mark(W, day) ok(W.IsVig(day), "setup: proven") end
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
		T.clean(w)
		return table.concat(out, ", ")
	end
	eq(place(false), "Told Aax, Olden Aax", "setup: without a mark")
	eq(place(true), "Told Aax, Olden Aax", "with one")
end)

-- The same scene twice: some drivers heard first-hand, some from a table, over ten minutes with the window open. marks: some of them say that they
-- hold a proof and have it saved here, others are proven, others only claim it. Returns every question but those for a proof alone, and who is listed.
local function twin(seed, marked)
	local w, r = rider(seed)
	local W = r.W
	local near, told = names("Near", 7), names("Told", 9)
	local all = {}
	for _, n in ipairs(near) do V.online(w, n) end
	for i, n in ipairs(near) do if i % 2 == 1 then all[n] = i % 4 == 1 and "held" or "claim" end end
	if marked then save(r, { near[1], near[5], told[2], told[5], told[8] }) end
	local log, real = {}, W.SendTo
	W.SendTo = function(name, kind, ...)
		local alone = W.Mod("Net.Transport").proofAsk
		local sent = real(name, kind, ...)
		if kind == "Q" and sent and not alone then log[#log + 1] = ("%d %s %s"):format(w.time, name, tostring((select(5, ...)))) end
		return sent
	end
	local lists = {}
	for s = 0, 600, 10 do
		if s <= 300 and s % 60 == 0 then -- (they fall silent then, and the rows lapse)
			for _, n in ipairs(near) do
				local m = marked and all[n]
				V.hear(w, r, n, { ver = W.VERSION, flag = m and "1" or "", held = m == "held" and "1" or "" })
			end
		end
		if marked and s == 60 then V.mark(W, near[5]) end
		if s % 90 == 30 then tell(w, r, told) end
		w:advance(s <= 300 and s % 60 == 0 and 10 - 0.5 * #near or 10)
		local on = {}
		for key, d in pairs(W.drivers) do on[#on + 1] = key .. (d.told and "*" or "") .. (W.Unchecked(key) and "?" or "") end
		table.sort(on)
		lists[#lists + 1] = s .. ": " .. table.concat(on, ", ")
	end
	local proofs = 0
	for _, m in ipairs(T.msgs(w, "Q", ME, "WHISPER")) do if m.text:match("^Q~%d+~[^~]*~[^~]*~[^~]*~[^~]*~~[^~]*~[^~]*~[^~]*~[^~]*~[^~]*~1$") then proofs = proofs + 1 end end
	T.clean(w)
	return log, lists, proofs
end
test("vig only a look: the same scene with marks and saved proofs and without gives the same questions in the same order, and the same lists", function()
	for seed = 1, 4 do
		local a, listA, none = V.apart(seed, twin, seed, false)
		local b, listB, proofs = V.apart(seed, twin, seed, true)
		ok(#a >= 10, "setup: questions went: " .. #a)
		eq(none, 0, "setup: no mark, no question for a proof")
		ok(proofs >= 1, "setup: a proof was asked for")
		for i = 1, math.max(#a, #b) do eq(b[i], a[i], "seed " .. seed .. ": question " .. i) end
		for i = 1, #listA do eq(listB[i], listA[i], "seed " .. seed .. ": the list") end
	end
end)

test("vig only a look: a question for a proof goes behind the others, vouches for nobody, and its answer makes no newer row", function()
	local w, r = rider(7, true)
	local W, fb, TM = r.W, r.W.fallback, r.W.Mod("Net.Transport")
	local GOLD, key = "Vig Lock", r.W.Key("Vig Lock")
	V.hear(w, r, GOLD, { ver = W.VERSION, flag = "1", held = "1" })
	local d = W.drivers[key]
	local heard = d.heard
	-- it waits behind a question that came later
	local flush, from = W.FlushQueue, #w.addonLog
	W.FlushQueue = function() end
	w:advance(3)
	ok(TM.queuedFor("Q", key), "the proof is asked for")
	V.online(w, "Other Aax")
	W.SendTo("Other Aax", "Q", "1", "", "", "", "", "", W.VERSION)
	W.FlushQueue = flush
	flush()
	w:advance(4)
	local out = {}
	for i = from + 1, #w.addonLog do if w.addonLog[i].from == ME and w.addonLog[i].text:match("^Q~") then out[#out + 1] = w.addonLog[i].target end end
	eq(table.concat(out, ", "), "Other Aax, " .. GOLD, "the order they left in")
	eq(fb.qAt[key], nil, "not noted as a question for the offer")
	-- the answer: a new price
	V.hear(w, r, GOLD, { ver = W.VERSION, flag = "1", held = "1", chat = "WHISPER", price = 7000 })
	eq(W.drivers[key], d, "the same row") eq(d.price, 7000, "what they offer now")
	eq(d.heard, heard, "no newer word") eq(d.via, "CHANNEL") eq(d.whisperAt, nil) eq(fb.answeredAt[key], nil, "no answer to me")
	V.prove(w, r, GOLD, (V.proof(GOLD)))
	w:advance(4)
	eq(W.IsVig(GOLD), true, "and the gold")
	-- they tell whoever asked them of a change for a while: the same; asked for the offer as well, it is a word like any other
	w:advance(100)
	V.hear(w, r, GOLD, { ver = W.VERSION, flag = "1", held = "1", chat = "WHISPER", price = 8000 })
	eq(d.price, 8000) eq(d.heard, heard, "still no newer word") eq(fb.answeredAt[key], nil)
	fb.qAt[key] = r.env.GetTime()
	V.hear(w, r, GOLD, { ver = W.VERSION, flag = "1", held = "1", chat = "WHISPER" })
	eq(d.via, "WHISPER") ok(d.whisperAt and fb.answeredAt[key], "their own word")
	T.clean(w)
end)

test("vig only a look: an answer to a question for a proof lists nobody whose row has gone, an answer to any other question does", function()
	for _, asked in ipairs({ false, true }) do
		local w, r = rider(8, true)
		local W, GOLD = r.W, "Vig Lock"
		local key = W.Key(GOLD)
		V.hear(w, r, GOLD, { ver = W.VERSION, flag = "1", held = "1" })
		w:advance(4)
		ok(W.Mod("Net.Vig").marks()[key].alone, "setup: asked for the proof")
		W.drivers[key] = nil -- (the row has lapsed)
		if asked then W.fallback.qAt[key] = r.env.GetTime() end
		V.hear(w, r, GOLD, { ver = W.VERSION, flag = "1", held = "1", chat = "WHISPER" })
		eq(W.drivers[key] ~= nil, asked, asked and "asked for the offer as well: listed" or "for the proof alone: not listed")
		T.clean(w)
	end
end)

test("vig only a look: nobody is asked for a proof while a check of theirs is still to go or to settle", function()
	local w, r = rider(9, true)
	local W, GOLD = r.W, "Vig Lock"
	local room = W.Mod("Net.Discovery").capLeft
	local sure = W.RulesetSure
	W.RulesetSure = function() end
	W.Mod("Net.Discovery").capLeft = function(list, ...) if list == W.fallback.qSent then return 0 end return room(list, ...) end
	V.hear(w, r, GOLD, { ver = W.VERSION, flag = "1", held = "1" })
	ok(W.Unchecked(W.Key(GOLD)), "setup: listed, not checked yet")
	local log = record(r)
	w:advance(15)
	eq(#log, 0, "no question for the proof")
	eq(W.Unchecked(W.Key(GOLD)), true, "and still not checked")
	W.Mod("Net.Discovery").capLeft, W.RulesetSure = room, sure
	w:advance(20)
	eq(W.Unchecked(W.Key(GOLD)), false, "checked")
	ok(#log >= 1, "by a question")
	T.clean(w)
end)

test("vig only a look: a whispered offer after a newer question of mine to everybody is an answer to that one, and lists the driver", function()
	local w, r = rider(10, true)
	local W, GOLD = r.W, "Vig Lock"
	local key = W.Key(GOLD)
	V.hear(w, r, GOLD, { ver = W.VERSION, flag = "1", held = "1" })
	w:advance(4)
	ok(W.Mod("Net.Vig").marks()[key].alone, "setup: asked for the proof")
	W.drivers[key] = nil
	W.fallback.askedAll = r.env.GetTime()
	V.hear(w, r, GOLD, { ver = W.VERSION, flag = "1", held = "1", chat = "WHISPER" })
	ok(W.drivers[key] and W.drivers[key].whisperAt, "listed on their own word")
	T.clean(w)
end)
