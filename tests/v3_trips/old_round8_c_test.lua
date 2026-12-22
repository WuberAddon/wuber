-- Cases taken out of tests/round8_c.lua when version 3 was split up: they look at the screens of the part "trips" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean

local MIA = "Mia Runner"
local function R(f) return H.rect(f) end

---------------------------------------------------------------------------
-- Unfolded pages (2.9 page tests)
---------------------------------------------------------------------------

-- a rider on a wide screen (1920 x 1080), every page free to unfold; the pages' starting
-- choices can be given ("closed" keeps one folded until the button is clicked)
local function wideWorld(pages)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	r.W.FlightCost = function() return 2300, 1 end
	r.W.TravelSaved = function() return 540 end
	-- past the first-open tips (the Fold keeps every page folded while they run)
	r.W.db.coach = true
	r.W.db.fold = { v = 1, pages = pages or {}, narrow = false }
	r.W.UI.Toggle(true)
	w:advance(3)
	-- (the window's first open starts the driver list afresh: Mia comes after it)
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	r.W.Fire("DRIVERS")
	w:advance(0.5)
	return w, r
end

-- screen units per window unit (the window's scale), and the side pane's left edge on screen
local function unit(r) return R(r.env.WuberFrame).w / r.env.WuberFrame:GetWidth() end
local function sideLeft(r) return R(r.env.WuberFrame).l + 360 * unit(r) end
local function errs(w, r)
	return " [errors: " .. table.concat(w.errors or {}, " / ") .. ((r and r.W.lastError) and (" / last: " .. r.W.lastError) or "") .. "]"
end

-- the left (primary) pane of the window: x from its left edge to 360
local function inLeft(r, f)
	local win = R(r.env.WuberFrame)
	local a = R(f)
	return a.l >= win.l - 0.5 and a.l + a.w <= sideLeft(r) + 0.5
end

local function toggleTwice(w, UI)
	UI.Fold.Toggle() w:advance(1)
	UI.Fold.Toggle() w:advance(1)
end

test("r8 c: unfolded trips - the milestones three to a row on the right; folded, four in the one column", function()
	local w, r = wideWorld()
	local UI = r.W.UI
	UI.Toggle(true)
	w:advance(3)
	UI.SelectTab("Trips")
	w:advance(1.5)
	eq(UI.Fold.Page(), "trips", "the trips page")
	ok(UI.Fold.IsUnfolded(), "unfolded")
	local tr = UI.trips
	ok(tr.side and tr.tray:GetParent() == tr.side.content, "the milestones in the side pane")
	local c1, c4 = R(tr.cells[1]), R(tr.cells[4])
	ok(math.abs(c1.l - c4.l) < 0.5 and c4.b < c1.b, "three to a row (the 4th starts row 2)")
	ok(c1.l >= sideLeft(r) - 0.5, "on the right")
	ok(inLeft(r, tr.level) and inLeft(r, tr.hero), "level and time saved stay left" .. errs(w, r))
	ok(#r:findText("Milestones", true, true) > 0, "Milestones")
	UI.Fold.Toggle()
	w:advance(1)
	ok(not UI.Fold.IsUnfolded() and tr.tray:GetParent() == tr.content, "back in the one column")
	c1, c4 = R(tr.cells[1]), R(tr.cells[4])
	ok(math.abs(c1.b - c4.b) < 0.5 and c4.l > c1.l, "four to a row again")
	toggleTwice(w, UI)
	local n = #r.widgets
	toggleTwice(w, UI)
	eq(#r.widgets, n, "no new frames the second time")
	clean(w)
end)
