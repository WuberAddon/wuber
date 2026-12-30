-- Round 26 group J: nothing about tips moves the player to another tab (3.0.0: no tip comes with the window); one that is asked for while
-- the first open's splash is up waits for the splash.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function login(w)
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } }, class = "WARLOCK" })
	w:advance(2)
	return c, c.W, c.W.Mod("UI.Tips")
end

test("r26 J: first open with Settings up, then Drive: a PAGE event does not move to Home", function()
	local w = T.newWorld()
	local _, W, Mod = login(w)
	local ui = W.Mod("UI.Kit").ui
	W.UI.Toggle(true)
	W.UI.OpenSettings()
	w:advance(1.2) -- the first look: Settings is up
	W.UI.CloseSettings(true)
	W.UI.SelectTab("Drive")
	W.Fire("PAGE")
	w:advance(3)
	eq(ui.tab, "Drive", "still on Drive")
	T.clean(w)
end)

test("r26 J: a tip asked for while the first open's splash runs comes on Home once it ends", function()
	local w = T.newWorld()
	local _, W, Mod = login(w)
	local ui = W.Mod("UI.Kit").ui
	W.UI.Toggle(true)
	W.UI.SelectTab("Drive")
	ui.splashing = true
	ok(Mod.ShowNow(), "asked for")
	w:advance(1.2)
	local card = Mod.Card()
	ok(not card:IsVisible(), "not over the splash")
	eq(next(W.db.tipsSeen), nil, "nor seen")
	ui.splashing = false
	W.Fire("PAGE") -- (the splash fires it as it goes)
	w:advance(1.5)
	eq(ui.tab, "Ride", "on the Ride tab")
	eq(ui.screen, "home", "on Home")
	ok(card:IsVisible(), "the tip shows")
	T.clean(w)
end)

test("r26 J: with no tip asked for, the splash on Drive ends on Drive", function()
	local w = T.newWorld()
	local _, W, Mod = login(w)
	local ui = W.Mod("UI.Kit").ui
	W.UI.Toggle(true)
	W.UI.SelectTab("Drive")
	ui.splashing = true
	w:advance(1.2)
	ui.splashing = false
	W.Fire("PAGE")
	w:advance(3)
	eq(ui.tab, "Drive", "still on Drive")
	ok(not Mod.Card():IsVisible(), "no tip")
	T.clean(w)
end)
