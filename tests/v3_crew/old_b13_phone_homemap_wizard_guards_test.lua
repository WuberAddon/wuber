-- Cases taken out of tests/mutation/b13_phone_homemap_wizard_guards_test.lua when version 3 was split up: they look at the screens of the part "crew" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/UI/Driver/Wizard.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Wizard.lua:464 (cmp ==->~=: SaveSummoners calls DR.SetSummoners when present)
-- guards Wuber/UI/Driver/Wizard.lua:467 (local value -> nil: SaveSummoners writes Char().summoners when SetSummoners absent)
test("mutation b13 phone Wizard SaveSummoners persists via DR.SetSummoners or Char().summoners fallback", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local W = d.W
	local D, DR = W.Driver, W.Drive

	D.ShowScreen("wizard")
	local calledWith
	local origSet = DR.SetSummoners
	DR.SetSummoners = function(list) calledWith = list end
	D.SaveSummoners({ "a", "b" })
	ok(type(calledWith) == "table" and calledWith[1] == "a" and calledWith[2] == "b", "DR.SetSummoners called with copy")

	DR.SetSummoners = nil
	D.SaveSummoners({ "x", "y" })
	local ch = W.Char()
	ok(type(ch.summoners) == "table" and ch.summoners[1] == "x" and ch.summoners[2] == "y", "falls back to Char().summoners")

	DR.SetSummoners = origSet
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Wizard.lua:779 (cmp ==->~=: onBack from step 3 returns to step 1 for solo and step 2 for friends)
-- guards Wuber/UI/Driver/Wizard.lua:788 (cmp ==->~=: Next on step 1 skips step 2 for solo)
-- guards Wuber/UI/Driver/Wizard.lua:792 (local value -> nil: Done sets Char().wizard = true)
-- guards Wuber/UI/Driver/Wizard.lua:794 (cmp ==->~=: Done clears caster when choice is solo)
-- guards Wuber/UI/Driver/Wizard.lua:800 (drop statement: Done switches to console screen)
-- (3.0.0: the three steps are one page; "Who summons?" is a page of its own, with "Choose who summons" on)
test("mutation b13 phone Wizard: back from either page opens the console, Start and Done save and open the console", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local W = d.W
	local D, DR = W.Driver, W.Drive

	W.UI.Toggle(true)
	w:advance(2)
	W.UI.SelectTab("Drive")
	D.ShowScreen("wizard")
	w:advance(1)
	local wiz = D.ui.subs.wizard
	eq(wiz.step, 1, "the setup")
	wiz.onBack()
	w:advance(1)
	eq(D.sub, nil, "back: the console")

	-- "Who summons?" only while this driver chooses
	D.ShowScreen("wizard", 3)
	w:advance(1)
	eq(wiz.step, 1, "nothing to choose: the setup")
	DR.SetOpt("chooseCaster", true)
	D.ShowScreen("console")
	w:advance(1)
	D.ShowScreen("wizard", 3)
	w:advance(1)
	eq(wiz.step, 3, "Who summons?")
	wiz.onBack()
	w:advance(1)
	eq(D.sub, nil, "back: the console")

	-- Done saves the order it showed and goes to the console
	D.ShowScreen("wizard", 3)
	w:advance(1)
	d:clickOn(wiz.next)
	w:advance(1)
	eq(table.concat(DR.Summoners(), ","), W.myKey, "Done saves the ticked one")
	eq(W.Char().wizard, true, "Char().wizard marked true")
	eq(D.sub, nil, "Done returns to the console")

	-- Start marks the setup as done and names no main caster
	DR.SetOpt("chooseCaster", false)
	local names = { d.player.name, "Mia Mage", "Wim Mage" }
	for i = 2, 3 do w:addBot(names[i], { spot = d.player.spot, class = "MAGE" }) end
	w:group(names)
	w:advance(2)
	W.Char().wizard = nil
	D.ShowScreen("wizard")
	w:advance(1)
	d:clickOn(wiz.next)
	w:advance(1)
	eq(W.Char().wizard, true, "Char().wizard marked true")
	eq(DR.MainCaster(), nil, "no main caster")
	eq(DR.IsOpen(), true, "open")
	eq(D.sub, nil, "Start returns to the console")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Wizard.lua:440 (cmp ==->~=: step 3 lists Warlock crew members and excludes non-Warlock helpers)
test("mutation b13 phone Wizard step 3 summoner list includes Warlock crew and excludes non-Warlocks", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local W = d.W
	local D, DR = W.Driver, W.Drive

	local origCrew = DR.Crew
	DR.Crew = function()
		return {
			{ key = "lockbuddy", name = "LockBuddy", role = "lock", app = true },
			{ key = "magehelper", name = "MageHelper", role = "helper", app = true },
		}
	end
	DR.SetOpt("chooseCaster", true)
	W.UI.Toggle(true)
	w:advance(2)
	W.UI.SelectTab("Drive")
	D.ShowScreen("wizard", 3)
	w:advance(1)
	local wiz = D.ui.subs.wizard

	local names = {}
	for _, r in ipairs(wiz.summoners and wiz.summoners.list or {}) do
		if r:IsShown() then names[r.name:GetText()] = true end
	end
	ok(names["LockBuddy"], "Warlock crew member listed")
	ok(not names["MageHelper"], "non-Warlock helper excluded")

	DR.Crew = origCrew
	T.clean(w)
end)
