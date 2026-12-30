local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
-- Skip the bird card: never under the Wuber window (HUNT-02). The card stands beside the
-- flight map and is placed again with a window over the whole screen.
local function box(l, b, w, h, strata, level)
	local f = { l = l, b = b, w = w, h = h, strata = strata, level = level or 1, shown = true }
	function f.GetLeft() return f.l end
	function f.GetRight() return f.l + f.w end
	function f.GetBottom() return f.b end
	function f.GetTop() return f.b + f.h end
	function f.GetEffectiveScale() return 1 end
	function f.IsShown() return f.shown end
	function f.GetFrameStrata() return f.strata end
	function f.GetFrameLevel() return f.level end
	function f.SetFrameStrata(self, s) f.strata = s end
	function f.SetFrameLevel(self, n) f.level = n end
	function f.ClearAllPoints() end
	function f.SetPoint(self, ...) f.pt = { ... } end
	return f
end
test("r30 d: the Skip the bird card is above the Wuber window when no spot is clear of it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local Bird = r.W.Mod("UI.Bird")
	r.W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3, service = "Mia", heard = r.env.GetTime() }
	r.W.FlightCost = function() return 2300, 1 end
	r.W.FlightTime = function() return 540, "est" end
	w:openTaxiMap(r, { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 } })
	w:advance(0.5)
	local card = Bird.Card() -- (3.0.0: the card itself, UI.Float finds its place)
	ok(card and H.visible(card), "the card shows beside the map")
	local sw, sh = 1365, 768
	-- the window covers the whole screen, so every spot hits it
	local win = box(0, 0, sw, sh, "FULLSCREEN_DIALOG", 10)
	local UI = r.W.UI
	UI.state = UI.state or {}
	local oldwin = UI.state.win
	UI.state.win = win
	local placed = Bird.Place(card)
	UI.state.win = oldwin
	ok(placed, "placed")
	ok(H.STRATA_RANK(card:GetFrameStrata()) > H.STRATA_RANK("FULLSCREEN_DIALOG"), "card strata " .. tostring(card:GetFrameStrata()) .. " above the window's (a click in the Toplevel window raises only its level)")
	ok(card:GetFrameLevel() > win.level, "card level " .. tostring(card:GetFrameLevel()) .. " above window " .. win.level)
end)
