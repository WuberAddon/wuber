-- Cases taken out of tests/round8_d.lua when version 3 was split up: they look at the screens of the part "queue" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean

local DAN, EVE = "Dan Rider", "Eve Night"

local function key(n) return n:lower() end

-- a driver with the console open; o.queue = the customers, o.shards = my shards (nil: unknown)
local function console(o)
	o = o or {}
	local w = newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local cs = o.queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return o.closed ~= true end
	DR.Shards = function() return o.shards end
	if o.crew then DR.Crew = function() return o.crew end end
	if o.prepare then o.prepare(a, W, DR) end
	-- (2.3) the harness screen is 1920 wide: the console unfolds by itself unless told not to
	if o.wide then
		a.wide = true -- the harness keeps old tests folded unless they opt in
		W.db.coach = true
		W.UI.WindowWide(true)
	elseif W.UI and W.UI.WindowWide then
		W.UI.WindowWide(false)
	end
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, DR
end

local function texts(c) return table.concat(c:visibleTexts(), " | ") end

---------------------------------------------------------------------------
-- 5.8 iou: the row menu's Give raincheck, the alert, Earnings' counts
---------------------------------------------------------------------------

test("r8 driver: iou - Give raincheck in the row menu only for an eligible ride; the click asks the book", function()
	local t0 = 0
	local dan = { name = DAN, key = key(DAN), state = "done", at = t0, source = "wuber", wuberRide = "r123", wuberBuyer = DAN, paid = 5000 }
	local eve = { name = EVE, key = key(EVE), state = "queued", at = t0, source = "whisper" }
	local given = {}
	local w, a, W, DR = console({ queue = { dan, eve }, prepare = function(_, W2, DR2)
		DR2.RaincheckEligible = function(id) if id == "r123" then return true end return false, "not paid by trade" end
		DR2.GiveRaincheck = function(id) given[#given + 1] = id return true end
	end })
	local D = W.Driver
	D.OpenMenu(dan)
	w:advance(1)
	local m = W.UI.drive.menu
	ok(m.items.raincheck and T.H.visible(m.items.raincheck), "Give raincheck shows")
	a:clickOn(m.items.raincheck)
	w:advance(1)
	eq(given[1], "r123", "the book was asked for that ride")
	ok(texts(a):find("Raincheck offered to Dan", 1, true), texts(a))
	-- a whisper rider (no ride id): no raincheck
	D.OpenMenu(eve)
	w:advance(1)
	ok(not m.items.raincheck:IsShown(), "not for a ride without an id")
	-- not eligible: not offered
	DR.RaincheckEligible = function() return false, "arrived" end
	D.OpenMenu(dan)
	w:advance(1)
	ok(not m.items.raincheck:IsShown(), "not when the book says no")
	clean(w)
end)
