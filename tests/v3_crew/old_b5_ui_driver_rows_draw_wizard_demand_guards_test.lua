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
test("mutation b5 ui driver wizard: wizard step 2 send failure toast, ghost style, and step 3 summoners/tooltip", function()
	local w, a, W, D, DR, getToast = setupDriver()
	local origOffer, origSum, origRoster, origCrew, origUnitClass = DR.OfferCrew, DR.Summoners, DR.Roster, DR.Crew, a.env.UnitClass
	DR.OfferCrew = function() return false end
	DR.Summoners = function() return { "bea jones", "anita lift" } end
	a.env.UnitClass = function(u)
		if u == "party1" then return "Warlock", "WARLOCK" end
		return origUnitClass(u)
	end
	DR.Roster = function() return { { name = "Bea Jones", key = "bea jones", unit = "party1" } } end
	D.ShowScreen("wizard")
	w:advance(1)
	local ws = D.ui.subs and D.ui.subs.wizard
	ok(ws ~= nil, "wizard screen built")
	-- Step 1 -> Step 2
	a:clickOn(ws.choices[2]) w:advance(0.1)
	a:clickOn(ws.next)
	w:advance(1)
	eq(ws.step, 2, "moved to step 2")
	-- Pick candidate on step 2 (class resolved via unitClass) and click Send offers
	eq(ws.data.people[1].icon, "summon", "rosterNotCrew resolves class via unitClass: the row shows the Warlock's sign")
	eq(ws.send.style, "primary", "send stays primary before sent")
	a:clickOn(ws.people.list[1])
	a:clickOn(ws.send) w:advance(0.1)
	ok(getToast() and tostring(getToast()):find("Couldn't send the offer", 1, true) ~= nil, "failed offer toast shown")
	eq(ws.sent, true, "ws.sent set after send")
	eq(ws.send.style, "ghost", "send switches to ghost style after sent")
	-- Advance to step 3 via Next: DR.Summoners order is loaded (sooner than half a second it would be a double click on Send offers)
	w:advance(0.5)
	DR.Crew = function() return { { name = "Bea Jones", key = "bea jones", role = "lock", class = "WARLOCK" } } end
	a:clickOn(ws.next)
	w:advance(1)
	eq(ws.step, 3, "moved to step 3")
	eq(ws.order[1], "bea jones", "step 3 loaded DR.Summoners order")
	-- Clear order on Warlock: Done tooltip should NOT warn about non-Warlock missing summoner
	ws.order = {}
	local txt = tipText(a, ws.next)
	eq(txt:find("Nobody is ticked to summon yet", 1, true), nil, "Warlock with 0 summoners does not get non-Warlock warning")
	DR.OfferCrew, DR.Summoners, DR.Roster, DR.Crew, a.env.UnitClass = origOffer, origSum, origRoster, origCrew, origUnitClass
	T.clean(w)
end)
