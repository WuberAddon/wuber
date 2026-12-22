-- Cases taken out of tests/mutation/google_b3_driver_build_guards_test.lua when version 3 was split up: they look at the screens of the part "consolebody" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openConsole(w, a, raid)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	if raid then
		a.W.Drive.SetMode("raid")
		w:advance(1)
	end
	a.W.Driver.RefreshNow()
	w:advance(1)
	return a.W.Driver.ui.console
end

-- guards Wuber/UI/Driver/Build.lua:554 (== to ~= on m.app == false in crewChip tooltip)
test("mutation b3 driver build: crew chip tooltip does not claim a Wuber crewmate lacks Wuber", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANA, { spot = "Orgrimmar" })
	local b = T.driver(w, T.BEA, { spot = "Orgrimmar" })
	T.settle(w)
	w:group({ T.ANA, T.BEA })
	w:advance(2)
	ok(a.W.Drive.OfferCrew(T.BEA), "setup: Ana offers crew")
	w:advance(2)
	b.W.Drive.AnswerOffer(T.ANA, true)
	w:advance(2)
	local v = openConsole(w, a)
	local chip = v.chips and v.chips[1]
	ok(chip and chip:IsShown(), "control: crew chip is shown")
	local st = (T.H and T.H.state) or T.state
	st[chip].scripts.OnEnter(chip)
	eq(#a:findText("Doesn't have Wuber", false, true), 0, "Wuber crewmate tooltip does not say Doesn't have Wuber")
	T.clean(w)
end)
