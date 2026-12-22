-- tests/v3_engine/has_wuber_mark_test.lua: the driver's book remembers that a rider runs Wuber (rec.wuber) when Wuber learns it,
-- not when the driver opens a menu or points at a row.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local BOB, CAL, DAN = "Bob Jones", "Cal Brown", "Dan Miller"

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	local DR = d.W.Drive
	-- no screen may ask: the mark has to come by itself
	local real, asked = DR.GetAppState, 0
	DR.GetAppState = function(...) asked = asked + 1 return real(...) end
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

test("v3 engine: a rider in the queue with the Wuber request line is marked; one who only chats is not", function()
	local w, d, DR, asked = driverWorld()
	w:botWhisper(CAL, d, "WTB summon to Orgrimmar for 50s")
	w:botWhisper(DAN, d, "summon pls")
	w:advance(2)
	local cal, dan = DR.customers[d.W.Key(CAL)], DR.customers[d.W.Key(DAN)]
	ok(cal and dan, "control: both are in the queue")
	eq(DR.HasWuber(cal), "line", "control: known by the line alone") eq(DR.HasWuber(dan), nil, "control: nothing known")
	eq(DR.BookEntry(CAL), nil, "no record was made for the mark")
	DR.SetNote(CAL, "slow") DR.SetNote(DAN, "slow")
	d.W.Fire("DRIVE_STATE", cal, cal.state) -- (the engine's own word that a ride moved on)
	d.W.Fire("DRIVE_STATE", dan, dan.state)
	ok(DR.BookEntry(CAL).wuber, "marked when the ride moves on")
	eq(DR.BookEntry(DAN).wuber, nil, "Dan is not")
	asked()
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
