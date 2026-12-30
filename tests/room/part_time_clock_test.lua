-- Step 09a: the Part-time clock beside Open (15, 30, 60 minutes, or until I close) is gone (3.0.2): no button, no text, and what an earlier
-- version saved is cleared at login. What it shared with the raid end card (09b) stays: that card's 15 minutes count down on the page,
-- survive a /reload, and end with Last ride. The card itself: part_time_raid_card_test.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(a, needle)
	for _, t in ipairs(a:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function makeConsole()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	a.W.Driver.RefreshNow()
	w:advance(1)
	return w, a, a.W, a.W.Drive, a.W.Driver
end

-- the same, with a crew in the group and raid summons just over: the card that offers 15 minutes is up
local function raidOver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:addBot(T.BEA, { spot = "Undercity", class = "WARLOCK" })
	w:addBot(T.CAL, { spot = "Undercity", class = "MAGE" })
	a.W.Char().crew = { { name = T.BEA, role = "lock", app = false }, { name = T.CAL, role = "helper", app = false } }
	w:group({ T.ANITA, T.BEA, T.CAL })
	T.settle(w)
	local DR, D = a.W.Drive, a.W.Driver
	DR.SyncRoster()
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	DR.SetMode("raid")
	ok(DR.SetRaidRun(true), "control: raid summons run")
	w:advance(1)
	ok(DR.SetRaidRun(false), "control: and stop")
	w:advance(1)
	D.RefreshNow()
	w:advance(0.5)
	return w, a, a.W, DR, D
end
local T0 = 1700000000
local function at(a, secs) a.env.time = function() return T0 + secs end end
-- a click on the card's "Open for 15 minutes", at T0
local function fifteen(w, a, D)
	at(a, 0)
	a:clickOn(D.ui.console.raidCard.openBtn)
	w:advance(1)
	D.RefreshNow()
	ok(a.W.Drive.IsOpen(), "control: open to everyone")
	eq(a.W.Char().shiftEndsAt, T0 + 900, "the end, 15 minutes on")
end

test("part-time clock: gone: no button, nothing to set, in sell mode, raid mode and a clicker's window", function()
	local w, a, W, DR, D = makeConsole()
	local v = D.ui.console
	local function none(how)
		D.RefreshNow()
		w:advance(0.5)
		eq(v.clock, nil, how .. ": no clock pill")
		for _, word in ipairs({ "--", "15m", "30m", "60m" }) do eq(a:button(word), nil, how .. ": " .. word) end
		eq((W.Mod("UI.Driver.State").Data({ view = "row" }) or {}).clock, nil, how .. ": not among the row's buttons")
	end
	ok(a:button("Advertise"), "control: the row's buttons are found by their words")
	none("sell")
	D.SetOnline(true)
	w:advance(1)
	none("sell, open")
	D.SetOnline(false)
	DR.SetMode("raid")
	w:advance(1)
	none("raid")
	DR.SetMode("sell")
	w:advance(1)
	local origRole = D.Role
	D.Role = function() return "helper" end
	none("a clicker")
	D.Role = origRole
	for _, name in ipairs({ "ShiftMinutes", "SetShiftMinutes", "CycleShiftMinutes" }) do eq(D[name], nil, name) end
	eq(W.Mod("UI.Driver.State").Acts.clock, nil, "no click for it")
	T.clean(w)
end)

test("part-time clock: until I close never closes by itself", function()
	local w, a, W, DR, D = makeConsole()
	eq(W.Char().shiftMinutes, nil, "no minutes to choose")
	D.SetOnline(true)
	w:advance(1)
	ok(DR.IsOpen(), "driver is open")
	eq(W.Char().shiftEndsAt, 0, "no end time for until I close")

	local baseT = a.env.time()
	a.env.time = function() return baseT + 7200 end
	w:advance(5)
	ok(DR.IsOpen(), "still open after 2 hours when until I close")
	ok(not DR.LastRide(), "Last ride not turned on")
	T.clean(w)
end)

test("part-time clock: what an earlier version saved is cleared at login: a driver who was open stays open past that end", function()
	for _, mins in ipairs({ 0, 15, 30, 60 }) do
		local w, a, W, DR, D = makeConsole()
		local how = mins .. " saved: "
		at(a, 0)
		D.SetOnline(true)
		w:advance(1)
		local c = W.Char()
		c.shiftMinutes, c.shiftEndsAt, c.shiftOnce = mins, mins > 0 and T0 + mins * 60 or 0, nil -- as 3.0.1 left them
		a = w:reload(a)
		at(a, 60)
		w:advance(5)
		W, DR, D = a.W, a.W.Drive, a.W.Driver
		eq(W.Char().shiftMinutes, nil, how .. "the minutes")
		eq(W.Char().shiftEndsAt, 0, how .. "the end")
		T.openDrive(a)
		W.UI.ShowDrive("console")
		w:advance(1)
		D.RefreshNow()
		w:advance(1)
		ok(DR.IsOpen(), how .. "control: open after the /reload")
		ok(not hasText(a, "more minute"), how .. "nothing counts down")
		at(a, 7200)
		w:advance(5)
		ok(DR.IsOpen() and not DR.LastRide(), how .. "still open two hours on, no Last ride")
		D.SetOnline(false)
		w:advance(1)
		D.SetOnline(true)
		w:advance(1)
		eq(W.Char().shiftEndsAt, 0, how .. "the next Open has no end either")
		T.clean(w)
	end
end)

test("part-time clock: the raid card's 15 minutes count down and close when no riders wait", function()
	local w, a, W, DR, D = raidOver()
	fifteen(w, a, D)
	ok(hasText(a, "Open for 15 more minutes"), "console shows 15 more minutes")
	at(a, 360)
	w:advance(1.5)
	ok(hasText(a, "Open for 9 more minutes"), "console shows 9 more minutes")
	at(a, 900)
	w:advance(2)
	ok(not DR.IsOpen(), "closed at 15 minutes when no riders waiting")
	eq(W.Char().shiftEndsAt, 0, "shiftEndsAt cleared on close")
	eq(W.Char().shiftOnce, nil, "and shiftOnce")
	T.clean(w)
end)

test("part-time clock: the raid card's 15 minutes switch Last ride on with riders waiting, never close early, close when served", function()
	local w, a, W, DR, D = raidOver()
	fifteen(w, a, D)

	-- Add an unfinished rider via real manual request
	w:addBot(T.TESTCHAR, { spot = "Orgrimmar", acceptsInvites = true })
	local c = DR.Request(T.TESTCHAR, "manual", "summon")
	ok(c ~= nil, "rider queued")
	local key = c.key

	at(a, 900)
	w:advance(2)
	ok(DR.IsOpen(), "still open with rider waiting")
	ok(DR.LastRide(), "Last ride switched on automatically")
	ok(hasText(a, "Your 15 minutes are up: finishing the riders waiting."), "quiet line shown while finishing riders")

	-- Finish the rider -> closes automatically
	DR.customers[key].state = "done"
	W.Fire("DRIVE_STATE")
	w:advance(1)
	if w:player(T.TESTCHAR).group then -- (3.0.0) still in the group: the big button's click takes them out first
		ok(DR.IsOpen(), "open until the rider is out of the group")
		D.RefreshNow()
		DR.Button.Refresh()
		a:clickOn(a.env.WuberDriveButton)
		w:advance(1)
		eq(w:player(T.TESTCHAR).group, nil, "one click took them out")
	end
	ok(not DR.IsOpen(), "closed automatically once waiting rider finished")
	T.clean(w)
end)

test("part-time clock: /reload keeps the end of the raid card's 15 minutes", function()
	local w, a, W, DR, D = raidOver()
	fifteen(w, a, D)

	-- Reload 10 minutes later
	at(a, 600)
	a = w:reload(a)
	at(a, 600)
	w:advance(5)
	W, DR, D = a.W, a.W.Drive, a.W.Driver
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	D.RefreshNow()
	w:advance(1)

	eq(W.Char().shiftOnce, 15, "shiftOnce kept across reload")
	eq(W.Char().shiftEndsAt, T0 + 900, "shiftEndsAt kept across reload")
	ok(hasText(a, "Open for 5 more minutes"), "console shows 5 more minutes after reload")

	-- Advance to end time -> closes
	at(a, 900)
	w:advance(2)
	ok(not DR.IsOpen(), "closes at saved end time after reload")
	T.clean(w)
end)

test("part-time clock: plural forms for n = 1, 2, 5, 21", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W = a.W
	eq(W.Plural(1, "Open for %d more minute", "Open for %d more minutes"), "Open for 1 more minute", "1 minute")
	eq(W.Plural(2, "Open for %d more minute", "Open for %d more minutes"), "Open for 2 more minutes", "2 minutes")
	eq(W.Plural(5, "Open for %d more minute", "Open for %d more minutes"), "Open for 5 more minutes", "5 minutes")
	eq(W.Plural(21, "Open for %d more minute", "Open for %d more minutes"), "Open for 21 more minutes", "21 minutes")

	eq(W.Plural(1, "Your %d minute is up: finishing the riders waiting.", "Your %d minutes are up: finishing the riders waiting."), "Your 1 minute is up: finishing the riders waiting.", "1 minute up")
	eq(W.Plural(2, "Your %d minute is up: finishing the riders waiting.", "Your %d minutes are up: finishing the riders waiting."), "Your 2 minutes are up: finishing the riders waiting.", "2 minutes up")
	eq(W.Plural(5, "Your %d minute is up: finishing the riders waiting.", "Your %d minutes are up: finishing the riders waiting."), "Your 5 minutes are up: finishing the riders waiting.", "5 minutes up")
	eq(W.Plural(21, "Your %d minute is up: finishing the riders waiting.", "Your %d minutes are up: finishing the riders waiting."), "Your 21 minutes are up: finishing the riders waiting.", "21 minutes up")
	T.clean(w)
end)

test("part-time clock: slash command open sets no end, and DR.SetOpen(false) clears the raid card's", function()
	local w, a, W, DR, D = raidOver()
	fifteen(w, a, D)

	-- Direct DR.SetOpen(false) (e.g. Drive/Net.lua provider takeover) clears shiftEndsAt
	DR.SetOpen(false)
	w:advance(1)
	ok(not DR.IsOpen(), "driver closed via DR.SetOpen(false)")
	eq(W.Char().shiftEndsAt, 0, "DR.SetOpen(false) clears shiftEndsAt")
	eq(W.Char().shiftOnce, nil, "and shiftOnce")

	-- Reopen later via slash command: no end; nor after the slash close
	at(a, 2000)
	a:slash("/wuber drive on")
	w:advance(1)
	ok(DR.IsOpen(), "driver reopened via slash command")
	eq(W.Char().shiftEndsAt, 0, "slash open sets no end")
	ok(not hasText(a, "more minute"), "nothing counts down")

	a:slash("/wuber drive off")
	w:advance(1)
	ok(not DR.IsOpen(), "driver closed via slash command")
	eq(W.Char().shiftEndsAt, 0, "none after the slash close")
	T.clean(w)
end)

test("part-time clock: manual Last ride hides Open for N more minutes countdown", function()
	local w, a, W, DR, D = raidOver()
	fifteen(w, a, D)
	ok(hasText(a, "Open for 15 more minutes"), "shows 15 more minutes before Last ride")

	w:addBot(T.TESTCHAR, { spot = "Orgrimmar", acceptsInvites = true })
	local c = DR.Request(T.TESTCHAR, "manual", "summon")
	ok(c ~= nil, "rider queued")

	DR.SetLastRide(true)
	w:advance(1)
	D.RefreshNow()
	w:advance(0.5)
	ok(DR.IsOpen(), "still open with rider waiting")
	ok(DR.LastRide(), "Last ride is active")
	eq(D.ShiftTimerText(), nil, "ShiftTimerText hidden when Last ride chosen before time expires")
	ok(not hasText(a, "more minute"), "console hides Open for N more minutes when Last ride active")
	T.clean(w)
end)
