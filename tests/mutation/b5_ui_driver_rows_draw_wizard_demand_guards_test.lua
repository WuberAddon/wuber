-- Mutation run guards for Wuber/UI/Driver/{Rows,Draw,Wizard,Demand}.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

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
-- Wuber/UI/Driver/Rows.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Rows.lua:56 (return -> nil: due() returns nil instead of remaining fare)
-- guards Wuber/UI/Driver/Rows.lua:191 (if cond negated: RowAction 'next' skips DR.SetPriority)
-- guards Wuber/UI/Driver/Rows.lua:198 (cmp ==->~=: RowAction 'paid' skips DR.MarkPaid)
-- guards Wuber/UI/Driver/Rows.lua:205 (drop statement: RowAction 'block' omits blocked toast)
-- guards Wuber/UI/Driver/Rows.lua:209 (return false->true: RowAction returns true for unknown action)
-- guards Wuber/UI/Driver/Rows.lua:211 (drop statement: RowAction omits DR.Changed)
test("mutation b5 ui driver rows: Due and RowAction handle next, paid, block, and unknown actions", function()
	local w, a, W, D, DR, getToast = setupDriver()
	local origDue = DR.Due
	DR.Due = nil
	local _, right = D.Describe({ state = "arrived", price = 5000, paid = 2000 })
	DR.Due = origDue
	eq(right, "owes 30s", "Describe uses due() for remaining fare")
	local c = { name = "Dan Miller", key = "dan miller", state = "joined" }
	DR.customers = DR.customers or {}
	DR.customers[c.key] = c
	eq(D.RowAction(c, "bogus"), false, "unknown RowAction returns false")
	local prioCalled, paidCalled, changedCalled = false, false, false
	local origPrio, origPaid, origChanged = DR.SetPriority, DR.MarkPaid, DR.Changed
	local origBlack = DR.Blacklist
	DR.SetPriority = nil
	ok(D.RowAction(c, "next"), "RowAction next succeeds without SetPriority")
	eq(c.priority, true, "else branch sets c.priority when SetPriority is nil")
	local blockReason
	DR.SetPriority = function() prioCalled = true end
	DR.MarkPaid = function() paidCalled = true end
	DR.Changed = function() changedCalled = true end
	DR.Blacklist = function(_, why)
		blockReason = why
		return "dan miller"
	end
	ok(D.RowAction(c, "next"), "RowAction next succeeds")
	eq(prioCalled, true, "SetPriority called")
	eq(changedCalled, true, "DR.Changed called")
	ok(D.RowAction(c, "paid"), "RowAction paid succeeds")
	eq(paidCalled, true, "MarkPaid called")
	ok(D.RowAction(c, "block"), "RowAction block succeeds")
	eq(blockReason, "blocked by hand", "default block reason passed")
	ok(getToast() and tostring(getToast()):find("won't be served again", 1, true) ~= nil, "block toast shown")
	DR.SetPriority, DR.MarkPaid, DR.Changed, DR.Blacklist = origPrio, origPaid, origChanged, origBlack
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Rows.lua:229 (cmp ==->~=: RowClick skips invite for queued rider when ClickInvites is true)
test("mutation b5 ui driver rows: RowClick invites queued rider when ClickInvites is true", function()
	local w, a, W, D, DR = setupDriver()
	local c = { name = "Dan Miller", key = "dan miller", state = "queued" }
	DR.customers = DR.customers or {}
	DR.customers[c.key] = c
	local origClickInv, origInv = DR.ClickInvites, DR.Invite
	local invited = false
	DR.ClickInvites = function() return true end
	DR.Invite = function() invited = true end
	ok(D.RowClick(c, "LeftButton"), "RowClick returns true")
	eq(invited, true, "queued rider invited")
	DR.ClickInvites, DR.Invite = origClickInv, origInv
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Rows.lua:250 (drop statement: GiveRaincheck omits ineligible toast)
-- guards Wuber/UI/Driver/Rows.lua:251 (return false->true: GiveRaincheck returns true when ineligible)
-- guards Wuber/UI/Driver/Rows.lua:255 (return -> nil: GiveRaincheck returns nil when DR.GiveRaincheck fails)
-- guards Wuber/UI/Driver/Rows.lua:274 (return -> nil: ToggleGetApp returns nil instead of boolean)
-- guards Wuber/UI/Driver/Rows.lua:306 (return -> nil: RaidAction returns nil instead of true)
test("mutation b5 ui driver rows: GiveRaincheck, ToggleGetApp, and RaidAction return expected booleans and toasts", function()
	local w, a, W, D, DR, getToast = setupDriver()
	local c = { name = "Dan Miller", key = "dan miller", state = "joined", wuberRide = "abcdef" }
	DR.customers = DR.customers or {}
	DR.customers[c.key] = c
	local origElig, origGive = DR.RaincheckEligible, DR.GiveRaincheck
	DR.RaincheckEligible = function() return false, "not paid" end
	eq(D.GiveRaincheck(c), false, "ineligible GiveRaincheck returns false")
	ok(getToast() and tostring(getToast()):find("No raincheck for this ride", 1, true) ~= nil, "ineligible toast shown")
	DR.RaincheckEligible = function() return true end
	DR.GiveRaincheck = function() return false end
	eq(D.GiveRaincheck(c), false, "failed GiveRaincheck returns false (not nil)")
	DR.GiveRaincheck = function() return true end
	eq(D.GiveRaincheck(c), true, "successful GiveRaincheck returns true (not nil)")
	DR.RaincheckEligible, DR.GiveRaincheck = origElig, origGive

	local origAsk = DR.AskGetApp
	DR.AskGetApp = function() return false end
	eq(D.ToggleGetApp(c), false, "ToggleGetApp returns false when unchanged")
	DR.AskGetApp = origAsk

	local origTop = DR.RaidTop
	DR.RaidTop = function() end
	eq(D.RaidAction({ name = "Dan Miller" }, "top"), true, "RaidAction returns true")
	DR.RaidTop = origTop
	T.clean(w)
end)
