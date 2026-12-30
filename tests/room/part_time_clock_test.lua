-- Step 09a: Part-time clock beside Open (15, 30, 60 minutes, or until I close).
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

test("part-time clock: defaults to until I close, cycles 15/30/60/off, hidden in raid and helper", function()
	local w, a, W, DR, D = makeConsole()
	local v = D.ui.console
	ok(v.clock and v.clock:IsVisible(), "clock pill visible in sell mode")
	eq(W.Char().shiftMinutes, 0, "default is 0 (until I close)")
	eq(plain(v.clock.label.wuberText or ""), "--", "default label is --")

	a:clickOn(v.clock)
	w:advance(0.5)
	eq(W.Char().shiftMinutes, 15, "first click sets 15 minutes")
	eq(plain(v.clock.label.wuberText or ""), "15m", "label is 15m")

	a:clickOn(v.clock)
	w:advance(0.5)
	eq(W.Char().shiftMinutes, 30, "second click sets 30 minutes")
	eq(plain(v.clock.label.wuberText or ""), "30m", "label is 30m")

	a:clickOn(v.clock)
	w:advance(0.5)
	eq(W.Char().shiftMinutes, 60, "third click sets 60 minutes")
	eq(plain(v.clock.label.wuberText or ""), "60m", "label is 60m")

	a:clickOn(v.clock)
	w:advance(0.5)
	eq(W.Char().shiftMinutes, 0, "fourth click returns to 0 (until I close)")
	eq(plain(v.clock.label.wuberText or ""), "--", "label returns to --")

	-- Raid mode hides the clock pill
	DR.SetMode("raid")
	w:advance(1)
	D.RefreshNow()
	w:advance(0.5)
	ok(not v.clock:IsVisible(), "clock pill hidden in raid mode")

	-- Sell mode shows it again
	DR.SetMode("sell")
	w:advance(1)
	D.RefreshNow()
	w:advance(0.5)
	ok(v.clock:IsVisible(), "clock pill visible again in sell mode")

	-- Helper role hides the clock pill
	local origRole = D.Role
	D.Role = function() return "helper" end
	D.RefreshNow()
	w:advance(0.5)
	ok(not v.clock:IsVisible(), "clock pill hidden for helper")
	D.Role = origRole

	T.clean(w)
end)

test("part-time clock: until I close never closes by itself", function()
	local w, a, W, DR, D = makeConsole()
	eq(W.Char().shiftMinutes, 0, "default 0")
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

test("part-time clock: 30-minute shift counts down and closes when no riders wait", function()
	local w, a, W, DR, D = makeConsole()
	local v = D.ui.console
	a:clickOn(v.clock) -- 15
	a:clickOn(v.clock) -- 30
	eq(W.Char().shiftMinutes, 30, "30m selected")

	local t0 = 1700000000
	a.env.time = function() return t0 end
	D.SetOnline(true)
	w:advance(1)
	ok(DR.IsOpen(), "driver is open")
	eq(W.Char().shiftEndsAt, t0 + 1800, "shiftEndsAt set to +30m")
	ok(hasText(a, "Open for 30 more minutes"), "console shows 30 more minutes")

	-- Advance 6 minutes -> 24 minutes left
	a.env.time = function() return t0 + 360 end
	w:advance(1.5)
	ok(hasText(a, "Open for 24 more minutes"), "console shows 24 more minutes")

	-- Advance to 30 minutes with no riders -> closes immediately
	a.env.time = function() return t0 + 1800 end
	w:advance(2)
	ok(not DR.IsOpen(), "closed at 30 minutes when no riders waiting")
	eq(W.Char().shiftEndsAt, 0, "shiftEndsAt cleared on close")
	T.clean(w)
end)

test("part-time clock: 30-minute shift switches Last ride on with riders waiting, never closes early, closes when served", function()
	local w, a, W, DR, D = makeConsole()
	local v = D.ui.console
	a:clickOn(v.clock) -- 15
	a:clickOn(v.clock) -- 30

	local t0 = 1700000000
	a.env.time = function() return t0 end
	D.SetOnline(true)
	w:advance(1)

	-- Add an unfinished rider via real manual request
	w:addBot(T.TESTCHAR, { spot = "Orgrimmar", acceptsInvites = true })
	local c = DR.Request(T.TESTCHAR, "manual", "summon")
	ok(c ~= nil, "rider queued")
	local key = c.key

	-- Advance to 30 minutes
	a.env.time = function() return t0 + 1800 end
	w:advance(2)
	ok(DR.IsOpen(), "still open with rider waiting")
	ok(DR.LastRide(), "Last ride switched on automatically")
	ok(hasText(a, "Your 30 minutes are up: finishing the riders waiting."), "quiet line shown while finishing riders")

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

test("part-time clock: /reload keeps the end time", function()
	local w, a, W, DR, D = makeConsole()
	local v = D.ui.console
	a:clickOn(v.clock) -- 15
	a:clickOn(v.clock) -- 30

	local t0 = 1700000000
	a.env.time = function() return t0 end
	D.SetOnline(true)
	w:advance(1)
	eq(W.Char().shiftEndsAt, t0 + 1800, "end time saved")

	-- Reload 10 minutes later
	a = w:reload(a)
	a.env.time = function() return t0 + 600 end
	w:advance(5)
	W, DR, D = a.W, a.W.Drive, a.W.Driver
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	D.RefreshNow()
	w:advance(1)

	eq(W.Char().shiftMinutes, 30, "shiftMinutes kept across reload")
	eq(W.Char().shiftEndsAt, t0 + 1800, "shiftEndsAt kept across reload")
	ok(hasText(a, "Open for 20 more minutes"), "console shows 20 more minutes after reload")

	-- Advance to end time -> closes
	a.env.time = function() return t0 + 1800 end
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

test("part-time clock: slash command open starts timer and DR.SetOpen(false) clears shiftEndsAt", function()
	local w, a, W, DR, D = makeConsole()
	local v = D.ui.console
	a:clickOn(v.clock) -- 15
	a:clickOn(v.clock) -- 30

	local t0 = 1700000000
	a.env.time = function() return t0 end
	a:slash("/wuber drive on")
	w:advance(1)
	ok(DR.IsOpen(), "driver opened via slash command")
	eq(W.Char().shiftEndsAt, t0 + 1800, "slash open sets shiftEndsAt")
	ok(hasText(a, "Open for 30 more minutes"), "console shows 30 more minutes after slash open")

	-- Direct DR.SetOpen(false) (e.g. Drive/Net.lua provider takeover) clears shiftEndsAt
	DR.SetOpen(false)
	w:advance(1)
	ok(not DR.IsOpen(), "driver closed via DR.SetOpen(false)")
	eq(W.Char().shiftEndsAt, 0, "DR.SetOpen(false) clears shiftEndsAt")

	-- Reopen later via slash command gets fresh end time, then slash close clears it
	a.env.time = function() return t0 + 2000 end
	a:slash("/wuber drive on")
	w:advance(1)
	ok(DR.IsOpen(), "driver reopened via slash command")
	eq(W.Char().shiftEndsAt, t0 + 2000 + 1800, "reopen sets fresh shiftEndsAt")

	a:slash("/wuber drive off")
	w:advance(1)
	ok(not DR.IsOpen(), "driver closed via slash command")
	eq(W.Char().shiftEndsAt, 0, "slash close clears shiftEndsAt")
	T.clean(w)
end)

test("part-time clock: manual Last ride hides Open for N more minutes countdown", function()
	local w, a, W, DR, D = makeConsole()
	local v = D.ui.console
	a:clickOn(v.clock) -- 15
	a:clickOn(v.clock) -- 30

	local t0 = 1700000000
	a.env.time = function() return t0 end
	D.SetOnline(true)
	w:advance(1)
	ok(hasText(a, "Open for 30 more minutes"), "shows 30 more minutes before Last ride")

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
