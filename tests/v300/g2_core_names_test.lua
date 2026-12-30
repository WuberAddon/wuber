-- 3.0.0: a report names nobody whose name Wuber keeps anywhere; a service name is checked as it is shown.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 names: Mages, private notes, kept proofs and the customer book are taken out of a report", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local W = d.W
	local text = "whisper from %s: hi"
	local list = { "Mira Frost", "Nora Quill", "Vera Stone", "Bodo Reed" }
	for _, name in ipairs(list) do eq(W.ScrubNames(text:format(name)), text:format(name), "setup: not held yet: " .. name) end
	W.db.eatsMages = { ["mira frost"] = { name = "Mira Frost", addr = "Mira Frost", at = 1 } }
	W.db.notes = { v = 1, list = { ["nora quill"] = { name = "Nora Quill" } } }
	W.db.vigKept = { world = { ["vera stone"] = { p = "x", by = "Vera Stone-Realm", at = 1 } } }
	W.Drive.db.book = { v = 1, seq = 1, list = { ["bodo reed"] = { name = "Bodo Reed" } } }
	for _, name in ipairs(list) do
		eq(W.ScrubNames(text:format(name)), "whisper from <name>: hi", name)
		eq(W.NameScrubber(nil, nil, true)(text:format(name:lower())), "whisper from player 1: hi", name .. ", small letters")
	end
	W.db.eatsMages, W.db.notes, W.db.vigKept, W.Drive.db.book = 1, { list = 2 }, { world = 3 }, { list = "x" }
	eq(W.ScrubNames("whisper from Mira Frost"), "whisper from Mira Frost", "damaged tables hold no names and make no error")
	W.db.eatsMages, W.db.notes, W.db.vigKept, W.Drive.db.book = nil, nil, nil, nil
	T.clean(w)
end)

test("v300 names: a service name is checked again after it was cut", function()
	local w = T.newWorld()
	local W = T.rider(w, "Pat Rider", {}).W
	T.settle(w)
	local s, why = W.CleanService("Quick Summons Today Goldx", "Dan Miller")
	eq(s, "Dan Miller", "the cut one is not shown")
	eq(why, "word", "and says why")
	eq((W.CleanService("Quick Summons Todays Taxi", "Dan Miller")), "Quick Summons Todays Tax", "a plain long name is cut as before")
	s, why = W.CleanService("Speedy B Summons Today Cabs", "Dan Miller")
	eq(s, "Speedy B Summons Today C", "one letter left by the cut is no fault of the name")
	eq(why, nil)
	eq((W.CleanService("Goldshire Cabs", "Dan Miller")), "Goldshire Cabs", "a place")
	T.clean(w)
end)
