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

-- guards Wuber/UI/Coach.lua:275 (cmp ~=->==: Coach.Why gives wrong reason on non-home screen)
test("mutation b6 ui: Coach.Why explains Ride home requirement when on another screen", function()
	local w, c = setupClient()
	local Coach = c.W.Mod("UI.Coach")
	local ui = c.W.Mod("UI.Kit").ui
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.db.coach = false
	ui.coaching = false
	ui.coachTried = false
	ui.tab = "Trips"
	ui.screen = "home"
	eq(Coach.Why(), "First-open guide: it shows on the Ride tab's first screen.", "reports Ride home screen requirement")
	T.clean(w)
end)

-- guards Wuber/UI/Coach.lua:88 (cmp >-><=: Next on last coach step loops instead of ending coach)
test("mutation b6 ui: Coach Next button on final step marks coach done", function()
	local w, c = setupClient()
	local ui = c.W.Mod("UI.Kit").ui
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.db.coach = false
	ui.coaching = false
	ui.coachTried = false
	w:advance(10)
	c.W.UI.MaybeCoach()
	w:advance(1)
	ok(ui.coach ~= nil, "coach frame built")
	c.W.UI.CoachStep(#c.W.UI.COACH)
	c:clickOn(ui.coach.next)
	eq(c.W.db.coach, true, "clicking Next on final step marks coach done")
	T.clean(w)
end)

-- guards Wuber/UI/Coach.lua:162 (cmp <->>=: CoachStep skips hidden target to next step)
test("mutation b6 ui: CoachStep skips step whose target is hidden", function()
	local w, c = setupClient()
	local ui = c.W.Mod("UI.Kit").ui
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.db.coach = false
	ui.coaching = false
	ui.coachTried = false
	w:advance(10)
	c.W.UI.MaybeCoach()
	w:advance(1)
	local origTarget = c.W.UI.COACH[1].target
	c.W.UI.COACH[1].target = function() return nil end
	c.W.UI.CoachStep(1)
	c.W.UI.COACH[1].target = origTarget
	eq(ui.coachStep, 2, "skipped step 1 with nil target and landed on step 2")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/WhatsNew.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/WhatsNew.lua:354 (if cond negated: WhatsNew.Show returns false when screen has no room)
test("mutation b6 ui: WhatsNew.Show returns false when screen is too small for the card", function()
	local w, c = setupClient()
	local WN = c.W.Mod("UI.WhatsNew")
	local v = WN.Version()
	local origGetWidth = c.env.UIParent.GetWidth
	c.env.UIParent.GetWidth = function() return 100 end
	local shown = WN.Show(v)
	c.env.UIParent.GetWidth = origGetWidth
	eq(shown, false, "Show returns false when screen is 100px wide")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:102 (cmp ==->~=: WhatsNew.Block misclassifies incoming summons)
test("mutation b6 ui: WhatsNew.Block returns summoning when incoming summons exist", function()
	local w, c = setupClient()
	local WN = c.W.Mod("UI.WhatsNew")
	c.W.UI.MayOpen = function() return true end
	c.W.incoming = { { name = "Dan Miller" } }
	eq(WN.Block(), "summoning", "blocks with summoning when incoming is non-empty")
	c.W.incoming = {}
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:275 (drop statement: closing WhatsNew leaves Pending set)
-- guards Wuber/UI/WhatsNew.lua:298 (drop statement: close button OnClick not wired)
test("mutation b6 ui: WhatsNew close button records newsSeen and clears Pending", function()
	local w, c = setupClient()
	local WN = c.W.Mod("UI.WhatsNew")
	local v = WN.Version()
	ok(WN.Show(v), "WhatsNew.Show succeeded for current version")
	eq(WN.Pending(), v, "Pending is set while shown")
	local card = WN.Card()
	c:clickOn(card.close)
	eq(WN.Pending(), nil, "Pending cleared after clicking close")
	eq(c.W.db.newsSeen, v, "newsSeen recorded after clicking close")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:134 (cmp >-><=: WhatsNew.Longest picks shortest entry instead of longest)
test("mutation b6 ui: WhatsNew.Longest returns the entry with the most text", function()
	local w, c = setupClient()
	local WN = c.W.Mod("UI.WhatsNew")
	local orig = WN.NOTES
	WN.NOTES = {
		["1.0.0"] = { title = "Short", "Hi." },
		["2.0.0"] = { title = "Long", "This is a much longer release note entry for testing." },
	}
	local v = WN.Longest()
	WN.NOTES = orig
	eq(v, "2.0.0", "picked the longest NOTES entry")
	T.clean(w)
end)
