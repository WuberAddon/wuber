-- Tests for 2.6.3 fix step 02: a driver who goes open tells every rider who asked,
-- newest first (repeat askers first), paced to a watermark of 2.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, ANA, BEA = T.ANITA, T.BOB, T.ANA, T.BEA
local ringsOff = dofile(T.dir .. "/lib/rings_off.lua")(T) -- these pin the unbudgeted pace (Leylines: 30 whispers a minute)

local function whispered(w, from, kind, since)
	local out = {}
	local pat = "^" .. kind .. "~"
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.text and e.text:find(pat) then
			out[#out + 1] = e
		end
	end
	return out
end

local function isOpenD(text)
	local f = {}
	for part in (text .. "~"):gmatch("([^~]*)~") do f[#f + 1] = part end
	return f[1] == "D" and f[9] == "open"
end

test("hotfix 02: 130 askers while offline all get open D within 140 s when driver opens, newest first, watermark <= 2", function()
	local w = ringsOff(T.newWorld())
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	local TM = d.W.Mod("Net.Transport")
	local askAt = {}
	for i = 1, 130 do
		local name = string.format("Asker%03d", i)
		w:addBot(name)
		askAt[name] = w.time
		w:inject(name, "Q~1~0", "WHISPER", d)
		w:advance(1.15)
	end
	local mark = #w.addonLog
	local tOpen = w.time
	local maxWaiting = 0
	T.goOnline(d, { wait = 0 })
	for _ = 1, 140 do
		local fw = TM.fallbackWaiting()
		if fw > maxWaiting then maxWaiting = fw end
		ok(fw <= 2, "fallbackWaiting <= 2 during 130-asker drain (got " .. fw .. ")")
		w:advance(1)
	end
	local ds = whispered(w, ANITA, "D", mark)
	local got = {}
	for _, e in ipairs(ds) do
		if isOpenD(e.text) and not got[e.target] then
			got[e.target] = e.at
		end
	end
	local count = 0
	for i = 1, 130 do
		local name = string.format("Asker%03d", i)
		if got[name] then count = count + 1 end
	end
	eq(count, 130, "all 130 askers got open D within 140 s")
	ok(got["Asker001"] ~= nil, "first asker (129 askers ago) got open D")
	ok(got["Asker130"] ~= nil and (got["Asker130"] - tOpen) <= 5, "last asker got open D within 5 s")
	ok(maxWaiting <= 2, "watermark never exceeded 2")
	T.clean(w)
end)

test("hotfix 02: 3 new askers/s for 2 min then 4 min quiet has 0 drops, >= 100 fast answers, >= 300 total, watermark <= 2", function()
	local w = ringsOff(T.newWorld())
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	w:advance(2)
	local TM = d.W.Mod("Net.Transport")
	local droppedBefore = d.W.net.dropped or 0
	local mark = #w.addonLog
	local askAt = {}
	local id = 0
	for _ = 1, 120 do
		for _ = 1, 3 do
			id = id + 1
			local name = string.format("Crowd%03d", id)
			w:addBot(name)
			askAt[name] = w.time
			w:inject(name, "Q~1~0", "WHISPER", d)
		end
		ok(TM.fallbackWaiting() <= 2, "fallbackWaiting <= 2 during 3 Q/s flood")
		w:advance(1)
	end
	for _ = 1, 240 do
		ok(TM.fallbackWaiting() <= 2, "fallbackWaiting <= 2 during quiet drain")
		w:advance(1)
	end
	local droppedAfter = d.W.net.dropped or 0
	eq(droppedAfter, droppedBefore, "W.net.dropped did not rise")
	local ds = whispered(w, ANITA, "D", mark)
	local got = {}
	for _, e in ipairs(ds) do
		if not got[e.target] then got[e.target] = e.at end
	end
	local total, fast = 0, 0
	for i = 1, 360 do
		local name = string.format("Crowd%03d", i)
		if got[name] then
			total = total + 1
			if got[name] - askAt[name] <= 5 then fast = fast + 1 end
		end
	end
	ok(fast >= 100, "at least 100 riders answered within 5 s (got " .. fast .. ")")
	ok(total >= 300, "at least 300 of 360 riders answered (got " .. total .. ")")
	T.clean(w)
end)

test("hotfix 02: order serves untold before already-told, and newer untold before older untold", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	w:addBot(BOB)
	w:addBot(ANA)
	w:addBot(BEA)
	T.settle(w)
	T.goOnline(d)
	w:advance(2)

	-- BOB already knows the current signature from 20 s ago
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(20)

	-- Lock chat and fill the 2-slot watermark so ANA (untold, older), BEA (untold, newer), and BOB (already told, newest) stay in owed
	w:addBot("Filler1")
	w:addBot("Filler2")
	d.chatLock = true
	w:inject("Filler1", "Q~1~0", "WHISPER", d)
	w:inject("Filler2", "Q~1~0", "WHISPER", d)
	w:advance(1)
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:advance(1)
	w:inject(BEA, "Q~1~0", "WHISPER", d)
	w:advance(1)
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	local mark = #w.addonLog
	d.chatLock = false
	for _ = 1, 8 do w:advance(1) end

	local ds = {}
	for _, e in ipairs(whispered(w, ANITA, "D", mark)) do
		if e.target ~= "Filler1" and e.target ~= "Filler2" then ds[#ds + 1] = e end
	end
	eq(#ds, 3, "all three answered")
	eq(ds[1].target, BEA, "newer untold asker (BEA) served first")
	eq(ds[2].target, ANA, "older untold asker (ANA) served second")
	eq(ds[3].target, BOB, "already-told asker (BOB) served last")
	T.clean(w)
end)

test("hotfix 02: going offline with 60 askers sends X to all 60", function()
	local w = ringsOff(T.newWorld())
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	w:advance(2)
	-- Queue 60 askers while chat is locked (or ask while offline/locked, then go offline)
	d.chatLock = true
	for i = 1, 60 do
		local name = string.format("Off%02d", i)
		w:addBot(name)
		w:inject(name, "Q~1~0", "WHISPER", d)
	end
	local mark = #w.addonLog
	d.W.SetDriving(false)
	-- Rider still owed X sends a Q while driver is offline: must NOT clear their pending X
	w:inject("Off01", "Q~1~0", "WHISPER", d)
	d.chatLock = false
	for _ = 1, 70 do w:advance(1) end
	local xs = whispered(w, ANITA, "X", mark)
	local got = {}
	for _, e in ipairs(xs) do got[e.target] = true end
	local count = 0
	for i = 1, 60 do
		if got[string.format("Off%02d", i)] then count = count + 1 end
	end
	eq(count, 60, "all 60 askers got X when driver went offline")
	T.clean(w)
end)

test("hotfix 02: kept rules (booked, 15s quiet, guild noPush, ride prio, 330s keep)", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	w:addBot(BOB)
	w:addBot(ANA)
	w:addBot(BEA)
	T.settle(w)
	T.goOnline(d)
	w:advance(2)

	-- 1. Booked rider gets nothing; unbooked gets D
	d.W.incoming = { { buyerKey = d.W.Key(BOB), state = "accepted" } }
	local mark = #w.addonLog
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:advance(3)
	local ds = whispered(w, ANITA, "D", mark)
	eq(#ds, 1, "only unbooked rider gets D")
	eq(ds[1].target, ANA, "ANA got D, booked BOB got none")
	d.W.incoming = {}

	-- 2. Same rider asking twice in 15 s gets one answer
	w:advance(20)
	mark = #w.addonLog
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:advance(2)
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:advance(2)
	eq(#whispered(w, ANITA, "D", mark), 1, "same signature within 15 s gives one D")

	-- 3. Guild Q (noPush) is answered once and not pushed on state change
	w:advance(20)
	mark = #w.addonLog
	d.W.Mod("Net.Beacons").heardWhisperPing(BEA, d.W.Key(BEA), true)
	w:advance(2)
	eq(#whispered(w, ANITA, "D", mark), 1, "guild/group Q answered once")
	mark = #w.addonLog
	d.W.SetDriving(false)
	w:advance(5)
	local gotBeaX = false
	for _, e in ipairs(whispered(w, ANITA, "X", mark)) do
		if e.target == BEA then gotBeaX = true end
	end
	eq(gotBeaX, false, "noPush asker is not pushed X on state change")

	-- 4. Ride whisper queued during drain goes out before next owed rider
	T.goOnline(d)
	w:advance(2)
	local TM = d.W.Mod("Net.Transport")
	d.chatLock = true
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:advance(1)
	-- Queue a ride whisper (priority 1) while owed riders wait
	d.W.SendTo(BOB, "S", "ride1", "1")
	mark = #w.addonLog
	d.chatLock = false
	w:advance(3)
	local order = {}
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ANITA and e.chatType == "WHISPER" then order[#order + 1] = e end
	end
	ok(#order >= 1 and order[1].text:find("^S~"), "ride whisper S went out before next owed rider")

	-- 5. Rider whose Q is older than 330 s is not whispered
	d.W.SetDriving(false)
	w:advance(2)
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:advance(331)
	mark = #w.addonLog
	T.goOnline(d)
	w:advance(5)
	eq(#whispered(w, ANITA, "D", mark), 0, "asker older than 330 s is not whispered")
	T.clean(w)
end)

test("hotfix 02: driver's own Q queued during drain goes out within 3 s", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	for i = 1, 20 do
		local name = string.format("Busy%02d", i)
		w:addBot(name)
		w:inject(name, "Q~1~0", "WHISPER", d)
	end
	T.goOnline(d, { wait = 0 })
	w:advance(1)
	local mark = #w.addonLog
	local tQ = w.time
	d.W.SendTo(BOB, "Q", "1", "0")
	w:advance(3)
	local qs = whispered(w, ANITA, "Q", mark)
	eq(#qs, 1, "driver's own Q went out during drain")
	if qs[1] then
		ok(qs[1].at - tQ <= 3, "driver's own Q sent within 3 s (got " .. string.format("%.2f", qs[1].at - tQ) .. " s)")
	end
	T.clean(w)
end)

test("hotfix 02: state flips (open then stop 3s later -> X, changed sig: no push, asking again within 15s -> 2nd D)", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	w:addBot(BOB)
	w:addBot(ANA)
	T.settle(w)
	-- BOB and ANA ask while offline
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(1)
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:advance(1)

	-- Go open (ANA gets D first, BOB waits or lock holds BOB), then stop 3 s later
	d.chatLock = true
	T.goOnline(d, { wait = 0 })
	w:advance(1)
	-- Unlock for 1 s so ANA gets open D (2 s before stop)
	d.chatLock = false
	w:advance(1)
	d.chatLock = true
	w:advance(2)
	local markStop = #w.addonLog
	d.W.SetDriving(false)
	d.chatLock = false
	w:advance(5)
	local xs = whispered(w, ANITA, "X", markStop)
	local gotX = {}
	for _, e in ipairs(xs) do gotX[e.target] = true end
	ok(gotX[BOB] and gotX[ANA], "both still-owed BOB and recently-told ANA get X on stop")

	-- Changed signature within 15 s gives a second D to BOB
	T.goOnline(d, { price = 50000 })
	w:advance(16)
	local markSig = #w.addonLog
	local function bobDs()
		local n = 0
		for _, e in ipairs(whispered(w, ANITA, "D", markSig)) do
			if e.target == BOB then n = n + 1 end
		end
		return n
	end
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(2)
	eq(bobDs(), 1, "first sig answered for BOB")
	d.W.Char().price = 70000
	w:advance(2)
	eq(bobDs(), 1, "a changed signature is not pushed to BOB (2.6.5)")
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(2)
	eq(bobDs(), 2, "he asks again within 15 s of the old answer: the changed signature gives a second D")
	-- Same signature within 15 s gives no third D
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(2)
	eq(bobDs(), 2, "same signature within 15 s gives no third D")
	T.clean(w)
end)

test("hotfix 02: fallbackWaiting includes held whispers and fb.riders caps at 600 oldest-first", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	local TM = d.W.Mod("Net.Transport")
	T.settle(w)
	T.goOnline(d)
	w:advance(2)

	-- Held whisper in ask.held is counted by fallbackWaiting()
	TM.ask.held["heldkey"] = {
		guid = "Player-1-0001",
		target = "HeldRider",
		items = { { target = "HeldRider", kind = "D", text = "D~1~x", coalesce = "wD:heldkey" } },
	}
	TM.ask.heldN = TM.ask.heldN + 1
	eq(TM.fallbackWaiting(), 1, "fallbackWaiting counts held priority-2 whisper")
	TM.ask.held["heldkey"] = nil
	TM.ask.heldN = TM.ask.heldN - 1
	eq(TM.fallbackWaiting(), 0, "fallbackWaiting returns to 0 after held cleared")

	-- fb.riders caps at NETK.PUSH_MAX (600), dropping oldest first
	local fb = d.W.Mod("Net.Base").fb
	local beacons = d.W.Mod("Net.Beacons")
	local t0 = d.env.GetTime()
	for i = 1, 610 do
		local name = string.format("Cap%03d", i)
		local k = d.W.Key(name)
		fb.riders[k] = { key = k, addr = name, at = t0 - (610 - i) * 0.1 }
	end
	beacons.tickBeacon()
	local count = 0
	for _ in pairs(fb.riders) do count = count + 1 end
	eq(count, 600, "fb.riders capped at NETK.PUSH_MAX (600)")
	eq(fb.riders[d.W.Key("Cap001")], nil, "oldest rider Cap001 evicted")
	ok(fb.riders[d.W.Key("Cap610")] ~= nil, "newest rider Cap610 kept")
	T.clean(w)
end)

test("hotfix 02: repeat askers while owed and untold go before single askers who asked later", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	w:addBot(BOB)
	w:addBot(ANA)
	T.settle(w)
	T.goOnline(d)
	w:advance(2)

	-- Lock chat and fill the 2-slot watermark so both BOB and ANA stay in owed
	w:addBot("Filler1")
	w:addBot("Filler2")
	d.chatLock = true
	w:inject("Filler1", "Q~1~0", "WHISPER", d)
	w:inject("Filler2", "Q~1~0", "WHISPER", d)
	w:advance(1)
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(1)
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:advance(1)
	-- BOB asks again while still owed and untold -> becomes repeat asker
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	local mark = #w.addonLog
	d.chatLock = false
	w:advance(6)
	local ds = {}
	for _, e in ipairs(whispered(w, ANITA, "D", mark)) do
		if e.target ~= "Filler1" and e.target ~= "Filler2" then ds[#ds + 1] = e end
	end
	eq(#ds, 2, "both answered")
	eq(ds[1].target, BOB, "repeat asker BOB goes before single asker ANA")
	eq(ds[2].target, ANA, "single asker ANA goes second")
	T.clean(w)
end)

test("hotfix 02: 330 s at send time drops asker who expired while outbox was full", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	w:addBot(BOB)
	w:addBot(ANA)
	w:addBot(BEA)
	T.settle(w)
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(329)
	-- ANA and BEA ask right before she opens so they are newer than BOB
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:inject(BEA, "Q~1~0", "WHISPER", d)
	local mark = #w.addonLog
	T.goOnline(d, { wait = 0 })
	-- Advance 5 s: ANA and BEA go first (at 329-330 s), by the time BOB's turn comes > 330 s has elapsed
	for _ = 1, 5 do w:advance(1) end
	local ds = whispered(w, ANITA, "D", mark)
	local gotBob = false
	for _, e in ipairs(ds) do
		if e.target == BOB then gotBob = true end
	end
	eq(gotBob, false, "asker older than 330 s at send time is dropped, not whispered")
	T.clean(w)
end)
