-- Step 09b: Raid card: "Raid summons are done. Open to everyone for 15 minutes?"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(a, needle)
	for _, t in ipairs(a:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function makeRaidDriver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:addBot(T.BEA, { spot = "Undercity", class = "WARLOCK" })
	w:addBot(T.CAL, { spot = "Undercity", class = "MAGE" })
	a.W.Char().crew = {
		{ name = T.BEA, role = "lock", app = false },
		{ name = T.CAL, role = "helper", app = false },
	}
	w:group({ T.ANITA, T.BEA, T.CAL })
	T.settle(w)
	a.W.Drive.SyncRoster()
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	a.W.Driver.RefreshNow()
	w:advance(1)
	return w, a, a.W, a.W.Drive, a.W.Driver
end

test("part-time raid card: shows after raid summons stop, opens for 15 minutes", function()
	local w, a, W, DR, D = makeRaidDriver()
	-- Enter raid mode and start raid summons
	DR.SetMode("raid")
	ok(DR.SetRaidRun(true), "raid summons started")
	w:advance(1)
	D.RefreshNow()
	ok(not hasText(a, "Raid summons are done."), "card not shown while raid summons running")

	-- Stop raid summons (staying in raid mode)
	ok(DR.SetRaidRun(false), "raid summons stopped")
	w:advance(1)
	D.RefreshNow()
	w:advance(0.5)
	ok(hasText(a, "Raid summons are done. Open to everyone for 15 minutes?"), "card shown after raid summons stop")

	local v = D.ui.console
	ok(v.raidCard and v.raidCard:IsShown(), "raidCard frame is shown")
	ok(v.raidCard.openBtn and v.raidCard.openBtn:IsShown(), "Open for 15 minutes button shown")
	ok(v.raidCard.skipBtn and v.raidCard.skipBtn:IsShown(), "Not now button shown")

	-- Click [Open for 15 minutes]
	a:clickOn(v.raidCard.openBtn)
	w:advance(1)
	D.RefreshNow()
	eq(DR.Mode(), "sell", "switched to sell mode")
	eq(DR.IsOpen(), true, "opened to everyone")
	eq(W.Char().shiftMinutes, nil, "no minutes to choose (3.0.2: the part-time clock is gone)")
	eq(W.Char().shiftOnce, 15, "for this once")
	ok(not v.raidCard:IsShown(), "raidCard hidden after clicking Open")
	ok(hasText(a, "Open for 15 more minutes"), "console counts down from 15")
end)

test("part-time raid card: Not now dismisses and shows at most once per server day", function()
	local w, a, W, DR, D = makeRaidDriver()
	DR.SetMode("raid")
	DR.SetRaidRun(true)
	w:advance(1)
	-- Switch back to sell mode while raid summons were running
	DR.SetMode("sell")
	w:advance(1)
	D.RefreshNow()
	ok(hasText(a, "Raid summons are done. Open to everyone for 15 minutes?"), "card shown when leaving raid summons to sell")

	local v = D.ui.console
	a:clickOn(v.raidCard.skipBtn)
	w:advance(0.5)
	D.RefreshNow()
	eq(DR.IsOpen(), false, "stays closed on Not now")
	ok(not v.raidCard:IsShown(), "raidCard hidden after Not now")

	-- Start and stop raid summons again on the same server day: must NOT show again
	DR.SetMode("raid")
	DR.SetRaidRun(true)
	w:advance(1)
	DR.SetRaidRun(false)
	w:advance(1)
	D.RefreshNow()
	ok(not (v.raidCard and v.raidCard:IsShown()), "card does not show twice on same server day")

	-- Next server day: shows again
	local baseTime = a.env.GetServerTime()
	a.env.GetServerTime = function() return baseTime + 86400 end
	DR.SetRaidRun(true)
	w:advance(1)
	DR.SetRaidRun(false)
	w:advance(1)
	D.RefreshNow()
	ok(v.raidCard and v.raidCard:IsShown(), "card shows again on next server day")
end)

test("part-time raid card: hidden in combat, in an instance, when crew short, or when open", function()
	local w, a, W, DR, D = makeRaidDriver()
	local v = D.ui.console
	local dayOffset = 0
	local baseTime = a.env.GetServerTime()
	a.env.GetServerTime = function() return baseTime + dayOffset end

	-- Combat blocks the card
	DR.SetMode("raid")
	DR.SetRaidRun(true)
	w:advance(1)
	a.env.InCombatLockdown = function() return true end
	DR.SetRaidRun(false)
	w:advance(1)
	D.RefreshNow()
	ok(not (v.raidCard and v.raidCard:IsShown()), "hidden in combat")
	a.env.InCombatLockdown = function() return false end
	w:advance(1)
	D.RefreshNow()
	ok(v.raidCard and v.raidCard:IsShown(), "shows once out of combat")
	a:clickOn(v.raidCard.skipBtn)
	w:advance(0.5)

	-- Next day: instance blocks the card
	dayOffset = dayOffset + 86400
	a.env.IsInInstance = function() return true, "raid" end
	DR.SetRaidRun(true)
	w:advance(1)
	DR.SetRaidRun(false)
	w:advance(1)
	D.RefreshNow()
	ok(not (v.raidCard and v.raidCard:IsShown()), "hidden in an instance")
	a.env.IsInInstance = function() return false, "none" end
	w:advance(1)
	D.RefreshNow()
	ok(v.raidCard and v.raidCard:IsShown(), "shows once outside instance")
	a:clickOn(v.raidCard.skipBtn)
	w:advance(0.5)

	-- Next day: crew not in group (solo) hides the card
	dayOffset = dayOffset + 86400
	DR.SetRaidRun(true)
	w:advance(1)
	DR.SetRaidRun(false)
	w:group({ T.ANITA })
	w:advance(1)
	D.RefreshNow()
	ok(not (v.raidCard and v.raidCard:IsShown()), "hidden when crew left group")
end)

test("part-time raid card: GROUP_LEFT clears DR.raidEnded so fresh group does not show stale card", function()
	local w, a, W, DR, D = makeRaidDriver()
	local v = D.ui.console
	DR.SetMode("raid")
	DR.SetRaidRun(true)
	w:advance(1)

	-- Raid summons stop while inside an instance, then the raid disbands (GROUP_LEFT)
	a.env.IsInInstance = function() return true, "raid" end
	DR.SetRaidRun(false)
	w:advance(1)
	D.RefreshNow()
	ok(not (v.raidCard and v.raidCard:IsShown()), "hidden while in instance")

	w:group({ T.ANITA })
	T.settle(w)
	D.RefreshNow()
	eq(DR.raidEnded, false, "GROUP_LEFT clears DR.raidEnded")

	-- Leave instance and form a fresh selling crew group later in the same session
	a.env.IsInInstance = function() return false, "none" end
	DR.SetMode("sell")
	w:group({ T.ANITA, T.BEA, T.CAL })
	T.settle(w)
	DR.SyncRoster()
	w:advance(1)
	D.RefreshNow()
	ok(not (v.raidCard and v.raidCard:IsShown()), "stale raid card does not show for fresh group")
end)
