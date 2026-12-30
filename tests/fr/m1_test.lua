-- Fix round 2.4, group m1: HUNT-127 (the Skip the bird card stays above
-- the Wuber window). Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, ok = T.H, T.test, T.ok

test("fr m1 HUNT-127: the Skip the bird card is in a strata above the window, so a click in the window cannot cover it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local Bird = r.W.Mod("UI.Bird")
	local function box(l, b, wd, h, strata, level)
		local f = { l = l, b = b, w = wd, h = h, strata = strata, level = level, shown = true }
		function f.GetLeft() return f.l end
		function f.GetRight() return f.l + f.w end
		function f.GetBottom() return f.b end
		function f.GetTop() return f.b + f.h end
		function f.GetEffectiveScale() return 1 end
		function f.IsShown() return f.shown end
		function f.GetFrameStrata() return f.strata end
		function f.GetFrameLevel() return f.level end
		function f.SetFrameStrata(_, s) f.strata = s end
		function f.SetFrameLevel(_, n) f.level = n end
		function f.ClearAllPoints() end
		function f.SetPoint() end
		return f
	end
	r.W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3, service = "Mia", heard = r.env.GetTime() }
	r.W.FlightCost = function() return 2300, 1 end
	r.W.FlightTime = function() return 540, "est" end
	w:openTaxiMap(r, { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 } })
	w:advance(0.5)
	local card = Bird.Card() -- (3.0.0: the card itself, UI.Float finds its place)
	ok(card and H.visible(card), "the card shows beside the map")
	local UI = r.W.UI
	UI.state = UI.state or {}
	local old = UI.state.win
	local win = box(0, 0, 1365, 768, "HIGH", 10)
	UI.state.win = win
	ok(Bird.Place(card), "placed")
	UI.state.win = old
	-- the window is Toplevel: a click raises its level a long way; the card's strata still wins
	win.level = 9000
	ok(H.STRATA_RANK(card:GetFrameStrata()) > H.STRATA_RANK(win.strata), "card strata " .. tostring(card:GetFrameStrata()) .. " is above the window's HIGH")
	T.clean(w)
end)
