-- Tests from the Big Batch 3 mutation run: UI/Driver/Build.lua guards.
-- Each test guards one line that no other test noticed when it was broken. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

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
end

-- guards Wuber/UI/Driver/Build.lua:366 (== to ~= on IsShiftKeyDown in v.skip OnClick)
test("mutation b3 driver build: plain click on Skip removes rider without blocking", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:addBot(T.BOB, { spot = "Ratchet", class = "MAGE" })
	T.settle(w)
	a.W.Drive.Request(T.BOB, "whisper", "123")
	w:advance(1)
	openConsole(w, a)
	a.env.IsShiftKeyDown = function() return false end
	a:clickOn(P.button(a, "Skip") or error("no Skip button: " .. P.words(a)))
	w:advance(1)
	eq(a.W.Drive.db.blocklist[a.W.Key(T.BOB)], nil, "plain Skip does not add rider to blocklist")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Build.lua:369 (local list = nil in v.skip OnClick)
-- guards Wuber/UI/Driver/Build.lua:370 (and to or in target = block and dr("SkipTarget"))
test("mutation b3 driver build: shift-click on Skip toasts that the rider was skipped and blocked", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:addBot(T.BOB, { spot = "Ratchet", class = "MAGE" })
	T.settle(w)
	a.W.Drive.Request(T.BOB, "whisper", "123")
	w:advance(1)
	openConsole(w, a)
	a.env.IsShiftKeyDown = function() return true end
	a:clickOn(P.button(a, "Skip") or error("no Skip button: " .. P.words(a)))
	w:advance(1)
	ok(a.W.Drive.db.blocklist[a.W.Key(T.BOB)] ~= nil, "control: shift-Skip added rider to blocklist")
	ok(#a:findText("is skipped and blocked", false, true) > 0, "toast says rider is skipped and blocked")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Build.lua:626 (delete toast in D.SetMode when DR.SetMode missing)
-- guards Wuber/UI/Driver/Build.lua:627 (return nil instead of false in D.SetMode when DR.SetMode missing)
test("mutation b3 driver build: SetMode warns and returns false when Drive.SetMode is unavailable", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	openConsole(w, a)
	local orig = a.W.Drive.SetMode
	a.W.Drive.SetMode = nil
	local res = a.W.Driver.SetMode("raid")
	a.W.Drive.SetMode = orig
	eq(res, false, "SetMode returns false when Drive.SetMode is missing")
	ok(#a:findText("Raid summons aren't ready", false, true) > 0, "warning toast is shown")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Build.lua:633 (~= to == in D.SetMode return)
test("mutation b3 driver build: SetMode returns true when switching mode succeeds", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	openConsole(w, a)
	eq(a.W.Driver.SetMode("raid"), true, "SetMode returns true when switching to raid succeeds")
	eq(a.W.Drive.Mode(), "raid", "mode switched to raid")
	T.clean(w)
end)
