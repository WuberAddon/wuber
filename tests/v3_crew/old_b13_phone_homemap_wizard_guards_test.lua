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
test("mutation b13 phone Wizard solo skips step 2, backs to step 1, and Done saves wizard and opens console", function()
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

	-- Pick "friends" -> Next goes to step 2 -> Skip goes to step 3 -> onBack goes to step 2
	d:clickOn(wiz.choices[2]) w:advance(0.1)
	d:clickOn(wiz.next)
	w:advance(1)
	eq(wiz.step, 2, "friends goes to step 2")
	d:clickOn(wiz.skip)
	w:advance(1)
	eq(wiz.step, 3, "step 2 Skip goes to step 3")
	wiz.onBack()
	w:advance(1)
	eq(wiz.step, 2, "onBack from step 3 with friends returns to step 2")

	-- Back to step 1, pick "solo" -> Next opens Find two clickers (step 2) -> Next goes to step 3 -> onBack returns to step 2 -> step 1
	wiz.onBack()
	w:advance(1)
	eq(wiz.step, 1, "onBack from step 2 returns to step 1")
	d:clickOn(wiz.choices[1]) w:advance(0.1)
	d:clickOn(wiz.next)
	w:advance(1)
	eq(wiz.step, 2, "solo opens Find two clickers on step 2")
	d:clickOn(wiz.next)
	w:advance(1)
	eq(wiz.step, 3, "step 2 Next goes to step 3")
	wiz.onBack()
	w:advance(1)
	eq(wiz.step, 2, "onBack from step 3 with solo returns to step 2")
	wiz.onBack()
	w:advance(1)
	eq(wiz.step, 1, "onBack from step 2 with solo returns to step 1")

	-- Finish wizard as solo
	d:clickOn(wiz.next)
	w:advance(1)
	d:clickOn(wiz.next)
	w:advance(1)
	eq(wiz.step, 3, "back to step 3")
	local clearedCaster = false
	local origSetCaster = DR.SetCaster
	DR.SetCaster = function(v) if v == "" then clearedCaster = true end end
	d:clickOn(wiz.next)
	w:advance(1)
	eq(W.Char().wizard, true, "Char().wizard marked true")
	ok(clearedCaster, "solo clears caster on Done")
	eq(D.sub, nil, "Done returns from wizard to console")

	DR.SetCaster = origSetCaster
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
