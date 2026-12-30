-- What the driver's own pages say and keep: money that came in, the shift clock, blocking, the crew setup, the crew's lines in a report.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local function driver()
	return C.driver({ crew = { { "Dan Pike", "helper", false }, { "Eve Moss", "helper", false } }, group = { "Dan Pike", "Eve Moss" } })
end

test("driver words: a shift that brought nothing says 0g, never \"free\"", function()
	local w, _, W = driver()
	local D = W.Driver
	local said
	local was = W.UI.Toast
	W.UI.Toast = function(text, ...) said = text return was(text, ...) end
	D.ShiftEnded({ rides = 2, copper = 0, open = 3600, bestHour = 20, bestCopper = 0 }, { rows = { { key = W.myKey, name = W.Me(), share = 0, casts = 2, clicks = 0 } } })
	W.UI.Toast = was
	ok(said and said:find("0g", 1, true) and not said:find("free", 1, true), "the message: " .. tostring(said))
	local d = W.Mod("UI.Driver.Sheets").Data({ view = "shift" }, {})
	local seen = 0
	local function look(v, at)
		if type(v) == "table" then for k, x in pairs(v) do look(x, at .. "." .. tostring(k)) end return end
		if type(v) == "string" then
			ok(not v:lower():find("free", 1, true), at .. ": " .. v)
			if v:find("0g", 1, true) then seen = seen + 1 end
		end
	end
	look(d, "shift")
	eq(d.gold, "0g")
	ok(seen >= 2, "0g is said: " .. seen)
	T.clean(w)
end)

test("driver words: open for fifteen minutes this once, whatever an earlier version saved", function()
	local w, _, W, DR = driver()
	local D = W.Driver
	W.Char().shiftMinutes = 60 -- (3.0.2: the shift timer is gone)
	DR.raidEnded = true
	ok(D.ShowRaidCard(), "setup: the card")
	ok(D.OpenFromRaidCard())
	w:advance(5)
	eq(W.Char().shiftOnce, 15, "the card's own")
	eq(D.ShiftTimerText(), "Open for 15 more minutes")
	eq(D.SetShiftMinutes, nil, "nothing sets another time")
	T.clean(w)
end)

test("driver words: open for fifteen minutes: with a rider still to go the line says fifteen, not what an earlier version saved", function()
	local w, _, W = driver()
	local D, c = W.Driver, W.Char()
	ok(W.Drive.SetOpen(true) ~= false)
	c.shiftMinutes, c.shiftOnce, c.shiftEndsAt = 60, 15, 1 -- (long over)
	W.Drive.LastRide = function() return true end
	ok(D.ShiftTimerText():find("15", 1, true), D.ShiftTimerText())
	T.clean(w)
end)

test("driver words: nobody is told that a player is blocked who is not", function()
	local w, _, W, DR = driver()
	local D = W.Driver
	eq(D.RowAction({ name = "Dan Pike", state = "joined" }, "block", "didn't pay"), false, "one of the crew")
	eq(DR.BlockEntry("dan pike"), nil)
	ok(D.RowAction({ name = "Hal Reed", state = "joined" }, "block", "didn't pay") ~= false, "anybody else")
	ok(DR.BlockEntry("hal reed"), "blocked")
	T.clean(w)
end)

test("driver words: Block about a past customer opens the customer's menu while raid summons run", function()
	local w, _, W = driver()
	local Sheets = W.Mod("UI.Driver.Sheets")
	W.Mod("UI.Driver.Crew") -- (the kit is loaded)
	local K = W.Driver.kit
	local was = K.RaidMode
	K.RaidMode = function() return true end
	Sheets.Acts.openMenu({ name = "Hal Reed", raid = false })
	eq(Sheets.Kept.menu.raid, false, "a customer")
	Sheets.Acts.openMenu({ name = "Lou Raider", key = "lou raider" })
	eq(Sheets.Kept.menu.raid, true, "a raider's row")
	K.RaidMode = was
	T.clean(w)
end)

test("driver words: a Start or Done that did nothing leaves the setup as it was", function()
	local w, a, W, DR = driver()
	local Mod, D = C.wizardMod(a), W.Driver
	W.Char().wizard = nil
	Mod.Acts.open()
	w:advance(1)
	local was = D.SetOnline
	D.SetOnline = function() return false end
	local keys = Mod.Data({ page = Mod.page }).main
	local yes, why = C.click(Mod, keys)
	D.SetOnline = was
	eq(yes, false)
	if keys.act == "start" then eq(why, "refused") end
	ok(not W.Char().wizard, "Start refused: not set up")
	DR.SetOpt("chooseCaster", true)
	Mod.Acts.open(3)
	w:advance(1)
	D.settingUp = true
	yes, why = Mod.Acts.done("somebody else,and another")
	eq(yes, false) eq(why, "changed")
	ok(not W.Char().wizard, "Done refused: not set up")
	eq(D.settingUp, true, "and still at it")
	D.settingUp = nil
	T.clean(w)
end)

test("driver words: a crew member's class in the report is a class word or \"?\"", function()
	local w, _, W, DR = driver()
	DR.OfferCrew("Dan Pike")
	DR.AddPlainHelper("Dan Pike")
	local e = DR.CrewEntry("dan pike")
	e.app = true
	DR.peers["dan pike"] = { name = "Dan Pike", version = "3.0.0", class = "Hal Reed owes", shards = 3, at = 0 }
	local text = W.UI.Bug.Report()
	ok(text:find("Wuber 3.0.0, ?, 3 shards", 1, true), "said as ?")
	ok(not text:find("owes", 1, true))
	DR.peers["dan pike"].class = "MAGE"
	ok(W.UI.Bug.Report():find("Wuber 3.0.0, MAGE, 3 shards", 1, true), "a class as it is")
	T.clean(w)
end)
