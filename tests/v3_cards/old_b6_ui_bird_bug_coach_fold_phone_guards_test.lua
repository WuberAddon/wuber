-- Cases taken out of tests/mutation/b6_ui_bird_bug_coach_fold_phone_guards_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Undercity", class = "WARLOCK" })
	w:advance(2)
	return w, c
end

---------------------------------------------------------------------------
-- Wuber/UI/Coach.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Coach.lua:220 (cmp ==->~=: MaybeCoach starts even when W.db.coach is true)
test("mutation b6 ui: MaybeCoach does not start when coach is already completed", function()
	local w, c = setupClient()
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.db.coach = true
	c.W.Mod("UI.Kit").ui.coaching = false
	c.W.Mod("UI.Kit").ui.coachTried = false
	c.W.UI.MaybeCoach()
	eq(c.W.Mod("UI.Kit").ui.coaching, false, "coaching stays false when db.coach is true")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/WhatsNew.lua
---------------------------------------------------------------------------
