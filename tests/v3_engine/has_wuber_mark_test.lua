-- tests/v3_engine/has_wuber_mark_test.lua: the driver's book remembers that a rider runs Wuber (rec.wuber) when Wuber learns it,
-- not when the driver opens a menu or points at a row, and never for words that anybody can type.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local BOB, CAL, DAN = "Bob Jones", "Cal Brown", "Dan Miller"

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	local DR = d.W.Drive
	-- no screen may ask (a read with peek writes nothing): the mark has to come by itself
	local real, asked = DR.GetAppState, 0
	DR.GetAppState = function(c, peek) if not peek then asked = asked + 1 end return real(c, peek) end
	return w, d, DR, function() DR.GetAppState = real return asked end
end

test("v3 engine: a rider with a note is marked once a Wuber message of theirs arrives, and a /reload keeps it", function()
	local w, d, DR, asked = driverWorld()
	DR.SetNote(BOB, "regular")
	local rec = DR.BookEntry(BOB)
	eq(rec.wuber, nil, "nothing known yet")
	local seq, sent = rec.seq, #w.addonLog
	w:inject(BOB, "Q~1", "CHANNEL")
	ok(type(DR.BookEntry(BOB).wuber) == "number", "marked")
	eq(DR.BookEntry(BOB).seq, seq, "the crew's windows are not sent it")
	eq(asked(), 0, "no screen asked")
	ok(#w.addonLog >= sent, "(control)")
	d = w:reload(d)
	eq(d.W.Drive.HasWuber(BOB), "book", "known after the /reload by the book alone")
	T.clean(w)
end)

test("v3 engine: a note written after the message is marked at once", function()
	local w, _, DR = driverWorld()
	w:inject(BOB, "Q~1", "CHANNEL")
	eq(DR.BookEntry(BOB), nil, "hearing them made no record")
	DR.SetNote(BOB, "regular")
	ok(DR.BookEntry(BOB).wuber, "marked with the note")
	T.clean(w)
end)

test("v3 engine: a rider in the queue who booked with Wuber is marked when the ride moves on; one who only chats is not", function()
	local w, d, DR, asked = driverWorld()
	w:botWhisper(CAL, d, "need a summon")
	w:botWhisper(DAN, d, "summon pls")
	w:advance(2)
	local cal, dan = DR.customers[d.W.Key(CAL)], DR.customers[d.W.Key(DAN)]
	ok(cal and dan, "control: both are in the queue")
	DR.SetNote(CAL, "slow") DR.SetNote(DAN, "slow")
	eq(DR.BookEntry(CAL).wuber, nil, "control: nothing known yet")
	cal.rideId = "abcdef" -- (as Drive.Queue sets it when another window of the crew says which Wuber ride this is)
	d.W.Fire("DRIVE_STATE", cal, cal.state) -- (the engine's own word that a ride moved on)
	d.W.Fire("DRIVE_STATE", dan, dan.state)
	ok(DR.BookEntry(CAL).wuber, "marked when the ride moves on")
	eq(DR.BookEntry(DAN).wuber, nil, "Dan is not")
	eq(asked(), 0, "no screen asked")
	T.clean(w)
end)

-- The Wuber request line and the [Wuber] tag are only words: anybody can type them. They count while the row stands, but the book
-- keeps no mark for them: it would take "Get Wuber" from that player for good and let whispers meant for Wuber users reach them.
for _, said in ipairs({ "wtb summon to Ratchet for 5g pls", "summon pls, what is [Wuber]?" }) do
	test("v3 engine: words alone leave no mark in the book, whoever looks: " .. said, function()
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA)
		T.settle(w)
		T.goOnline(d)
		local DR = d.W.Drive
		DR.SetNote(CAL, "pays well")
		DR.SetOpt("busyWhisper", "wuber")
		w:botWhisper(CAL, d, said)
		w:advance(2)
		local cal = DR.customers[d.W.Key(CAL)]
		ok(cal, "control: in the queue")
		eq(DR.HasWuber(cal), "line", "the row alone says so")
		eq(DR.GetAppState(cal), "app", "and as long as it stands the answers are what they were (the row's menu opens)")
		d.W.Fire("DRIVE_STATE", cal, cal.state)
		DR.SetNote(CAL, "pays very well")
		eq(DR.BookEntry(CAL).wuber, nil, "no mark: not by the ride, the menu or the note")
		DR.Remove(cal, "drop")
		d = w:reload(d) or d
		w:advance(3)
		DR = d.W.Drive
		w:botWhisper(CAL, d, "summon pls")
		w:advance(2)
		cal = DR.customers[d.W.Key(CAL)]
		ok(cal, "control: in the queue again after the /reload")
		eq(DR.HasWuber(cal), nil, "nothing says that he runs Wuber")
		eq(DR.GetAppState(cal), "ok", "Get Wuber can be offered")
		eq(DR.WhisperAllowed("busyWhisper", cal), false, "a whisper for Wuber users only stays away")
		T.clean(w)
	end)
end

test("v3 engine: a rider who typed the request line and runs Wuber all the same is marked", function()
	local w, d, DR = driverWorld()
	w:botWhisper(CAL, d, "WTB summon to Orgrimmar for 50s")
	w:advance(2)
	local cal = DR.customers[d.W.Key(CAL)]
	eq(DR.HasWuber(cal), "line", "control: known by the line alone")
	DR.SetNote(CAL, "slow")
	eq(DR.BookEntry(CAL).wuber, nil, "not marked for it")
	d.W.db.peers = d.W.db.peers or {}
	d.W.db.peers[d.W.Key(CAL)] = { name = CAL, addr = CAL, at = d.env.time() } -- a saved Wuber contact
	eq(DR.HasWuber(cal), "line", "control: the line is still named first")
	d.W.Fire("DRIVE_STATE", cal, cal.state)
	ok(DR.BookEntry(CAL).wuber, "marked for what is behind it")
	T.clean(w)
end)

test("v3 engine: my own crew is not marked as riders with Wuber", function()
	local w, d, DR = driverWorld()
	local real = DR.IsCrewKey
	DR.IsCrewKey = function(k) return k == d.W.Key(BOB) or real(k) end -- stub: Bob is in my crew
	DR.SetNote(BOB, "my other window")
	w:inject(BOB, "Q~1", "CHANNEL")
	eq(DR.BookEntry(BOB).wuber, nil, "no mark, as before")
	DR.IsCrewKey = real
	T.clean(w)
end)
