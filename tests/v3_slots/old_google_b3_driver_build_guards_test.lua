-- Cases taken out of tests/mutation/google_b3_driver_build_guards_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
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

-- guards Wuber/UI/Driver/Build.lua:348 (and to or in v.slot tooltip)
test("mutation b3 driver build: big button tooltip handles missing plan say and includes it when present", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local v = openConsole(w, a)
	a.W.Drive.button = { plan = {} }
	v.slot:GetScript("OnEnter")(v.slot)
	ok(#a:findText("Its words always say", false, true) > 0, "tooltip shows base explanation when plan has no say")
	a.W.Drive.button = { plan = { say = "Summon Bob Jones to Orgrimmar" } }
	v.slot:GetScript("OnEnter")(v.slot)
	ok(#a:findText("Summon Bob Jones to Orgrimmar", false, true) > 0, "tooltip shows the current plan say line")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Build.lua:415 (and to or in v.open raid tooltip title)
test("mutation b3 driver build: closed raid Start button tooltip title says Start", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local v = openConsole(w, a, true)
	a.W.Drive.SetOpen(false)
	w:advance(1)
	local st = (T.H and T.H.state) or T.state
	st[v.open].scripts.OnEnter(v.open)
	local tip = a.env.WuberTip
	ok(tip and tip:IsShown(), "tooltip card is shown")
	eq(tip.title:GetText(), "Start", "tooltip title says Start when raid summons are stopped")
	T.clean(w)
end)
