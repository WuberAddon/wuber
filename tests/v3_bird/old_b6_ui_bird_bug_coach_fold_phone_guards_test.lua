-- Cases taken out of tests/mutation/b6_ui_bird_bug_coach_fold_phone_guards_test.lua when version 3 was split up: they look at the screens of the part "bird" and nothing else,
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
-- Wuber/UI/Bird.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Bird.lua:310 (swap and->or: Mod.Show blocks when no ride is active)
test("mutation b6 ui: Bird.Show does not block on ride when no ride is active", function()
	local w, c = setupClient()
	local Bird = c.W.Mod("UI.Bird")
	c.W.db.birdTip = true
	c.W.UI.MayOpen = function() return true end
	c.W.Mod("UI.Kit").rideView = function() return nil end
	c.env.TaxiFrame = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	c.env.TaxiFrame:Show()
	Bird.Pick = function() return nil end
	local shown = Bird.Show()
	c.env.TaxiFrame:Hide()
	c.env.TaxiFrame = nil
	eq(shown, false, "returns false only because Pick is nil, not ride-blocked")
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:292 (local value -> nil: Bird.Message errors or miscalculates diff)
-- guards Wuber/UI/Bird.lua:294 (drop statement: Bird.Message omits extra cost breakdown when summon > flight)
test("mutation b6 ui: Bird.Message reports extra cost when summon costs more than flying", function()
	local w, c = setupClient()
	local Bird = c.W.Mod("UI.Bird")
	local msg = Bird.Message(
		{ short = "Bea", dest = "Orgrimmar", price = 5000 },
		{ cost = 2000, secs = 180, back = 150, about = false }
	)
	ok(msg:find("= really ", 1, true) ~= nil, "includes net extra cost breakdown")
	ok(msg:find("Skip the bird: Bea summons to Orgrimmar", 1, true) ~= nil, "includes driver and destination")
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:356 (if cond negated: Bird.Why claims no room when Pick is nil)
test("mutation b6 ui: Bird.Why reports no driver open when map is open and Pick is nil", function()
	local w, c = setupClient()
	local Bird = c.W.Mod("UI.Bird")
	c.W.db.birdTip = true
	c.W.UI.MayOpen = function() return true end
	c.W.UI.Drivers = function() return {} end
	c.env.TaxiFrame = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	c.env.TaxiFrame:Show()
	local why = Bird.Why()
	c.env.TaxiFrame:Hide()
	c.env.TaxiFrame = nil
	eq(why, "Skip the bird: no driver is open.", "reports no driver is open")
	T.clean(w)
end)
