-- Cases taken out of tests/mutation/b5_ui_driver_rows_draw_wizard_demand_guards_test.lua when version 3 was split up: they look at the screens of the part "crew" and nothing else,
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
-- Wuber/UI/Driver/Wizard.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Wizard.lua:227 (drop statement: Send offers failure omits toast)
-- guards Wuber/UI/Driver/Wizard.lua:451 (local value -> nil: step 3 ignores DR.Summoners order)
-- guards Wuber/UI/Driver/Wizard.lua:805 (swap and->or: Done tooltip warns Warlock with 0 summoners)
-- guards Wuber/UI/Driver/Wizard.lua:825 (swap and->or: Send offers keeps ghost style on step 3/before sent)
-- guards Wuber/UI/Driver/Wizard.lua:827 (drop statement: Send offers stays primary style after sent)
-- (3.0.0: one page; a failed offer is told on the Crew page, where a name from elsewhere is asked)
test("mutation b5 ui driver wizard: the failed offer's toast, the class read from the unit, and Who summons? with its tooltip", function()
	local w, a, W, D, DR, getToast = setupDriver()
	local origOffer, origSum, origRoster, origCrew, origUnitClass = DR.OfferCrew, DR.Summoners, DR.Roster, DR.Crew, a.env.UnitClass
	DR.OfferCrew = function() return false end
	a.env.UnitClass = function(u)
		if u == "party1" then return "Warlock", "WARLOCK" end
		return origUnitClass(u)
	end
	DR.Roster = function() return { { name = "Bea Jones", key = "bea jones", unit = "party1" } } end
	D.ShowScreen("wizard")
	w:advance(1)
	local ws = D.ui.subs and D.ui.subs.wizard
	ok(ws ~= nil, "wizard screen built")
	eq(ws.data.people[1].icon, "summon", "rosterNotCrew resolves class via unitClass: the row shows the Warlock's sign")
	eq(ws.next.style, "primary", "the page's button is the main one")
	D.ShowScreen("console") w:advance(1)
	D.ShowScreen("crew") w:advance(1)
	local cr = D.ui.subs.crew
	cr.column:Reveal(cr.adder) w:advance(1)
	a:type(cr.adder.field.edit, "Cal Brown", false)
	a:clickOn(cr.adder.add) w:advance(0.1)
	ok(getToast() and tostring(getToast()):find("Couldn't send the offer", 1, true) ~= nil, "failed offer toast shown")
	D.ShowScreen("console") w:advance(1)
	-- "Who summons?": DR.Summoners order is loaded
	DR.SetOpt("chooseCaster", true)
	DR.Summoners = function() return { "bea jones", "anita lift" } end
	DR.Crew = function() return { { name = "Bea Jones", key = "bea jones", role = "lock", class = "WARLOCK" } } end
	D.ShowScreen("wizard", 3)
	w:advance(1)
	eq(ws.step, 3, "Who summons?")
	eq(ws.order[1], "bea jones", "it loaded DR.Summoners order")
	-- Clear order on Warlock: Done tooltip should NOT warn about non-Warlock missing summoner
	ws.order = {}
	local txt = tipText(a, ws.next)
	eq(txt:find("Nobody is ticked to summon yet", 1, true), nil, "Warlock with 0 summoners does not get non-Warlock warning")
	DR.OfferCrew, DR.Summoners, DR.Roster, DR.Crew, a.env.UnitClass = origOffer, origSum, origRoster, origCrew, origUnitClass
	T.clean(w)
end)
