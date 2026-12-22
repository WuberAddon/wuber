-- Cases taken out of tests/mutation/b5_ui_driver_rows_draw_wizard_demand_guards_test.lua when version 3 was split up: they look at the screens of the part "places" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function tipText(a, region)
	local enter = region and region:GetScript("OnEnter")
	if enter then enter(region) end
	local gt = a.env.GameTooltip
	local lines = gt and H and H.state[gt] and H.state[gt].tipLines or {}
	local out = table.concat(lines, "\n")
	local leave = region and region:GetScript("OnLeave")
	if leave then leave(region) end
	return out
end

local function setupDriver(opts)
	opts = opts or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = opts.spot or "Orgrimmar", class = opts.class or "WARLOCK" })
	T.settle(w)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	a.W.Driver.RefreshNow()
	local lastToast
	local origToast = a.W.UI.Toast
	a.W.UI.Toast = function(msg, kind, onClick)
		lastToast = msg
		if origToast then return origToast(msg, kind, onClick) end
	end
	return w, a, a.W, a.W.Driver, a.W.Drive, function() return lastToast end
end

---------------------------------------------------------------------------
-- Wuber/UI/Driver/Demand.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Demand.lua:64 (return -> nil: Demand list breaks alphabetical tie when riders and newest match)
-- guards Wuber/UI/Driver/Demand.lua:94 (cmp ==->~=: Here() skips W.SamePlace)
-- guards Wuber/UI/Driver/Demand.lua:110 (drop statement: Serve it when away omits toast)
-- guards Wuber/UI/Driver/Demand.lua:111 (return -> nil: Serve it when away returns nil instead of false)
-- guards Wuber/UI/Driver/Demand.lua:113 (return -> nil: Serve it when here returns nil)
-- guards Wuber/UI/Driver/Demand.lua:139 (swap and->or: Serve it tooltip omits go-there hint when away)
-- guards Wuber/UI/Driver/Demand.lua:140 (swap and->or: Serve it tooltip breaks when here)
-- guards Wuber/UI/Driver/Demand.lua:144 (return -> nil: Demand row tooltip body is nil)
-- guards Wuber/UI/Driver/Demand.lua:214 (drop statement: Demand sheet note text omitted)
-- guards Wuber/UI/Driver/Demand.lua:237 (cmp ==->~=: Demand empty note offset wrong)
-- guards Wuber/UI/Driver/Demand.lua:243 (drop statement: Demand sheet subtitle omitted)
test("mutation b5 ui driver demand: Demand sheet sorts ties, sets title/note, and Serve it checks Here", function()
	local w, a, W, D, DR, getToast = setupDriver({ spot = "Orgrimmar" })
	local origBounty, origRole, origMode, origSame, origHere = W.Bounty, DR.Role, DR.Mode, W.SamePlace, W.DestHere
	local demandList = {}
	W.Bounty = { Demand = function() return demandList end }
	DR.Role = function() return "driver" end
	DR.Mode = function() return "sell" end
	W.DestHere = function() return "HereAlias" end
	W.SamePlace = function(h, p) return h == "HereAlias" and p == "Orgrimmar" end
	if DR.opts then DR.opts().watchBounty = true end
	-- 1. Empty demand list
	D.ShowSheet("demand")
	local ds = D.ui.sheets and D.ui.sheets.demand
	ok(ds ~= nil, "demand sheet built")
	eq(ds.note:GetText(), "A bounty is a wish, not a payment: riders still pay your fare. Wuber never moves gold.", "demand note text set")
	eq(ds.frame.sub:GetText(), "Places nobody summons to right now", "demand subtitle set")
	w:advance(1)
	ok(ds.empty:IsShown() and ds.empty:GetText() ~= "", "it says that nobody asks")
	ok(ds.note:GetTop() <= ds.empty:GetBottom(), "the note stands under that line, not on it")
	-- 2. Populated list with 6 equal-rider places (MAX_PLACES=5 keeps top 5 alphabetically)
	demandList = {
		{ place = "Zul'Farrak", riders = 1 },
		{ place = "Ratchet", riders = 1 },
		{ place = "Ashenvale", riders = 1 },
		{ place = "Orgrimmar", riders = 1 },
		{ place = "Booty Bay", riders = 1 },
		{ place = "Desolace", riders = 1 },
	}
	D.ShowSheet("demand")
	w:advance(1)
	eq(ds.rows[1].wuberShown.place, "Ashenvale", "sorted alphabetically 1")
	eq(ds.rows[5].wuberShown.place, "Ratchet", "sorted alphabetically 5")
	-- Check row tooltip (line 144) and Serve it tooltip when away (line 139) vs here (line 140)
	local rTip = tipText(a, ds.rows[1])
	ok(rTip:find("A bounty is a wish", 1, true) ~= nil, "demand row tooltip set")
	local awayServe = ds.rows[1].serve
	local sTip = tipText(a, awayServe)
	ok(sTip:find("Go there to serve them", 1, true) ~= nil, "away Serve it tooltip explains Go there")
	-- Click Serve it on away row -> toast and stays on demand sheet; Mod.serve returns false (not nil)
	eq(W.Mod("UI.Driver.Demand").serve("Ashenvale"), false, "Mod.serve returns false when away")
	a:clickOn(awayServe)
	ok(getToast() and tostring(getToast()):find("Go to Ashenvale to serve them", 1, true) ~= nil, "away Serve it toast shown")
	-- Click Serve it on Orgrimmar row (index 4) -> opens price/place sheet
	local hereRow = ds.rows[4]
	eq(hereRow.wuberShown.place, "Orgrimmar", "Orgrimmar row at index 4")
	local hTip = tipText(a, hereRow.serve)
	ok(hTip:find("Opens your price and place with Orgrimmar chosen", 1, true) ~= nil, "here Serve it tooltip names place")
	a:clickOn(hereRow.serve)
	ok(D.ui.sheets.sheet and D.ui.sheets.sheet.frame:IsShown(), "Serve it at current place opens sheet")
	W.SamePlace = nil
	W.DestHere = function() return "Orgrimmar" end
	eq(W.Mod("UI.Driver.Demand").Here("orgrimmar"), true, "Here falls back to case-insensitive match without SamePlace")
	W.Bounty, DR.Role, DR.Mode, W.SamePlace, W.DestHere = origBounty, origRole, origMode, origSame, origHere
	T.clean(w)
end)
