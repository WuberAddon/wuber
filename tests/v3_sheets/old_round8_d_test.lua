-- Cases taken out of tests/round8_d.lua when version 3 was split up: they look at the screens of the part "sheets" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean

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

local function pages(W)
	local list = {}
	W.Listen("PAGE", function() list[#list + 1] = tostring(W.UI.Fold.Page()) end)
	return list
end

test("r8 driver: fold - PAGE from D.ShowScreen, D.ShowSheet (open and close) and DRIVE_MODE", function()
	local w, a, W, DR = console({ wide = true })
	local D, UI = W.Driver, W.UI
	local seen = pages(W)
	D.ShowScreen("earnings")
	eq(seen[#seen], "earnings", "ShowScreen")
	D.ShowScreen("console")
	eq(seen[#seen], "console", "back to the console")
	local n = #seen
	D.ShowSheet("sheet")
	eq(#seen, n + 1, "the sheet's open fired PAGE")
	eq(seen[#seen], "nil", "a sheet has no page")
	w:advance(1)
	ok(not UI.Fold.IsUnfolded(), "folded under the sheet")
	n = #seen
	W.UI.drive.screens.sheet.frame:Close(true)
	eq(#seen, n + 1, "its close fired PAGE")
	eq(seen[#seen], "console", "the console again")
	w:advance(1)
	ok(UI.Fold.IsUnfolded(), "unfolded again")
	n = #seen
	W.Fire("DRIVE_MODE", "sell")
	eq(#seen, n + 1, "DRIVE_MODE fired PAGE")
	clean(w)
end)
