-- The driver's screens: "Open for 15 minutes" after a raid, Pause in the small console, half a place name in the price sheet, and the line
-- test. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local function driver()
	return C.driver({ crew = { { "Dan Pike", "helper", false }, { "Eve Moss", "helper", false } }, group = { "Dan Pike", "Eve Moss" } })
end

for _, chosen in ipairs({ 0, 60 }) do
	test("v300 screens: open for 15 minutes after a raid is for once, whatever an earlier version saved (" .. chosen .. ")", function()
		local w, _, W, DR = driver()
		local D = W.Driver
		W.Char().shiftMinutes = chosen -- (3.0.2: the shift timer is gone)
		DR.raidEnded = true
		ok(D.ShowRaidCard(), "control: the card")
		ok(D.OpenFromRaidCard())
		w:advance(5)
		eq(D.ShiftTimerText(), "Open for 15 more minutes")
		w:advance(15 * 60)
		eq(DR.IsOpen(), false, "closed after 15 minutes, with nobody waiting")
		ok(D.SetOnline(true))
		w:advance(16 * 60)
		eq(DR.IsOpen(), true, "the next Open goes on")
		T.clean(w)
	end)
end

for _, gap in ipairs({ 0.15, 0.3 }) do
	test("v300 screens: a double click on Pause pauses (" .. gap .. " s)", function()
		local w, a, W, DR = driver()
		W.db.dragTipSeen = true
		W.SetAdvanced(true)
		ok(DR.SetOpen(true) ~= false)
		w:advance(5)
		local m = a.env.WuberDriveMini
		m.dirty = true
		W.Driver.UpdateMini()
		local function press()
			H.runScript(m.pause, "OnMouseDown", "LeftButton")
			H.runScript(m.pause, "OnClick", "LeftButton")
		end
		press()
		w:advance(gap)
		press()
		w:advance(1)
		eq(DR.IsPaused(), true)
		press()
		w:advance(1)
		eq(DR.IsPaused(), false, "Resume a moment later works")
		T.clean(w)
	end)
end

test("v300 screens: only a place Wuber knows is saved as the place, and a name saved before does not stop a new price", function()
	local w, _, W = driver()
	local S = W.Mod("UI.Driver.Sheets")
	local function form(place, price) return { price = price or "1g", mode = "choose", place = place, query = place, name = W.Char().service or "", also = "" } end
	for place, good in pairs({ under = false, Undr = false, Ratchet = true, [""] = true }) do
		eq(S.Data({ view = "price", form = form(place) }, {}).ok, good, place)
	end
	W.UI.Act(S, "savePrice", form("under"))
	eq(W.Char().dest or "", "", "nothing saved")
	W.Char().dest = "My Tower"
	ok(S.Data({ view = "price", form = form("My Tower", "3g") }, {}).ok)
	T.clean(w)
end)

test("v300 screens: the line test follows the fare in Wuber's own line, as the whisper does", function()
	local w, a, W, DR = driver()
	W.Char().price = 20000
	ok(DR.SetOpen(true) ~= false)
	w:advance(5)
	local place = DR.Dest()
	eq(DR.WouldDo("WTB summon to " .. place .. " for 50s", "whisper").action, "skip")
	eq(DR.WouldDo("WTB summon to " .. place .. " for 2g", "whisper").action, "invite")
	w:addBot("Ben Walker", { spot = "Ratchet", class = "ROGUE" })
	w:botWhisper("Ben Walker", a, "WTB summon to " .. place .. " for 50s")
	w:advance(3)
	eq(DR.customers["ben walker"], nil, "the whisper itself")
	T.clean(w)
end)
