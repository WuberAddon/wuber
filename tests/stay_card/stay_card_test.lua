-- Tests for 2.6.3 step 08a: Stay card (truth rule 263-D11, quiet card, Close line, Just 10 more minutes).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function findBtn(c, label)
	for _, obj in ipairs(c.widgets or {}) do
		if obj.label and obj.label.GetText and obj:IsVisible() and plain(obj.label:GetText()) == label then
			return obj
		end
	end
	return nil
end

local function hk(epoch) return os.date("%Y%m%d%H", epoch) end

-- Pick a base epoch on a Wednesday at XX:48:00 local time so curWday = 3 (Wed), nextHour is same weekday, mins = 12.
local function wednesdayAt(hour, min)
	return os.time({ year = 2026, month = 12, day = 9, hour = hour, min = min or 48, sec = 0 })
end

local function seedHour(c, epoch, minsWatched, asks, wreq)
	local l = c.W.db.drive.log
	local key = hk(epoch)
	l.seen[key] = minsWatched
	l.open[key] = minsWatched
	for i = 1, (asks or 0) do
		l.asks[#l.asks + 1] = (epoch + i) .. ",match,Rider" .. i .. ",m,Orgrimmar,summon"
	end
	if wreq and wreq > 0 then
		l.wreq[key] = (l.wreq[key] or 0) + wreq
	end
end

test("stay_card: truth rule (263-D11) enforces 3 days, 30 min, 2/hr, 1.5x rate, 28 days, weekday vs weekend", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local DR = d.W.Drive
	local nowEpoch = wednesdayAt(19, 48) -- Wed 19:48 -> coming hour 20:00 (Wed), 12 min
	local origTime = d.env.time
	d.env.time = function(tbl)
		if type(tbl) == "table" then return origTime(tbl) end
		return nowEpoch
	end

	-- 1. Empty log -> nil
	eq(DR.BusySoon(), nil, "no history -> nil")

	-- 2. Only 2 days of data in coming hour (20:00) -> nil
	seedHour(d, nowEpoch - 7 * 86400 + 3600, 60, 4, 0)
	seedHour(d, nowEpoch - 14 * 86400 + 3600, 60, 4, 0)
	eq(DR.BusySoon(), nil, "2 days of data -> nil")

	-- 3. 3rd day has only 29 min watched -> still only 2 qualifying days -> nil
	seedHour(d, nowEpoch - 21 * 86400 + 3600, 29, 4, 0)
	eq(DR.BusySoon(), nil, "3rd day < 30 min -> nil")

	-- 4. Fix 3rd day to 30 min, but add current-hour (19:00) rate of 4/hr so coming hour (~3.6/hr) is < 1.5x -> nil
	d.W.db.drive.log = { rides = {}, team = {}, asks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {}, raid = {}, ratings = {} }
	-- Current hour (19:00): 3 days x 60 min, 2 asks each = 2.0/hr
	for i = 1, 3 do seedHour(d, nowEpoch - i * 7 * 86400, 60, 2, 0) end
	-- Coming hour (20:00): 3 days x 60 min, 14 asks total? Let's do 3 days x 60 min: 2.8/hr (1.4x of 2.0) -> 14 asks over 5 hours = 2.8/hr
	-- Easier: 3 days x 60 min = 3 hours; 4 asks + 0 = 1.33/hr? Wait: 1.4x of 2.0 is 2.8/hr -> 5 days x 60 min = 5 hours, 14 asks = 2.8/hr!
	for i = 1, 3 do
		-- 60 min each, 2+3+3 = 8 asks in 3 hrs = 2.67/hr (< 1.5 * 2.0 = 3.0/hr, and >= 2/hr)
		seedHour(d, nowEpoch - i * 7 * 86400 + 3600, 60, i == 1 and 2 or 3, 0)
	end
	eq(DR.BusySoon(), nil, "3 days with < 1.5x current rate -> nil")

	-- 5. Bump coming hour to 3.0/hr (9 asks in 3 hours = 1.5x of 2.0/hr, >= 2/hr) via wreq -> returns 12 min
	local key1 = hk(nowEpoch - 7 * 86400 + 3600)
	d.W.db.drive.log.wreq[key1] = 1
	eq(DR.BusySoon(), 12, "3 days with >=30m, >=2/hr, >=1.5x -> 12 min")

	-- 6. Coming hour < 2/hr (even if > 1.5x of 0/hr) -> nil
	d.W.db.drive.log = { rides = {}, team = {}, asks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {}, raid = {}, ratings = {} }
	for i = 1, 3 do seedHour(d, nowEpoch - i * 7 * 86400 + 3600, 60, 1, 0) end -- 1 ask/hr
	eq(DR.BusySoon(), nil, "1 ask/hr < 2/hr -> nil")

	-- 7. Weekday vs weekend kept apart: 3 weekend days (Sat/Sun) do NOT trigger on Wednesday
	d.W.db.drive.log = { rides = {}, team = {}, asks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {}, raid = {}, ratings = {} }
	local sat = os.time({ year = 2026, month = 12, day = 5, hour = 20, min = 0, sec = 0 }) -- Saturday
	local sun = os.time({ year = 2026, month = 12, day = 6, hour = 20, min = 0, sec = 0 }) -- Sunday
	seedHour(d, sat, 60, 5, 0)
	seedHour(d, sun, 60, 5, 0)
	seedHour(d, sat - 7 * 86400, 60, 5, 0)
	eq(DR.BusySoon(), nil, "weekend data does not trigger on weekday")

	-- 8. Data older than 28 days is ignored
	d.W.db.drive.log = { rides = {}, team = {}, asks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {}, raid = {}, ratings = {} }
	seedHour(d, nowEpoch - 7 * 86400 + 3600, 60, 5, 0)
	seedHour(d, nowEpoch - 14 * 86400 + 3600, 60, 5, 0)
	seedHour(d, nowEpoch - 29 * 86400 + 3600, 60, 5, 0) -- > 28 days
	eq(DR.BusySoon(), nil, "> 28 days old ignored")

	T.clean(w)
end)

test("stay_card: quiet card picks strongest true line after 10 min and keeps one per quiet spell", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)

	-- Before 10 quiet minutes -> Waiting for riders
	ok(hasText(d, "Waiting for riders"), "before 10 min shows Waiting for riders")

	-- Advance 10 quiet minutes (600s) with nothing true -> fallback line
	w:advance(601)
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "It can take a while. That is normal."), "10 min quiet fallback line")
	ok(not hasText(d, "Waiting for riders"), "Waiting for riders replaced by stay card")

	-- Even if BusyZones now gets asks during the SAME quiet spell, line stays latched (at most one stay line per quiet spell)
	d.W.BusyZones.Summary = function() return { riders = 3, asking = 3, checking = 0, zones = {} } end
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "It can take a while. That is normal."), "at most one stay line per quiet spell")

	-- A rider arrives, resetting the quiet spell; then rider leaves
	d.W.Drive.customers["r1"] = { name = "Riderone", key = "r1", state = "joined", at = w.now }
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	d.W.Drive.customers["r1"] = nil
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "Waiting for riders"), "new quiet spell starts with Waiting for riders")

	-- Advance 10 min with live asks = 3 -> strongest line (1)
	w:advance(601)
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "3 riders asked for a summon in the last 10 minutes"), "live count line shown")

	T.clean(w)
end)

test("stay_card: Close shows busy hour line, closes on 1 click, Just 10 more minutes countdown and end summary", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local nowEpoch = wednesdayAt(19, 48)
	local origTime = d.env.time
	d.env.time = function(tbl)
		if type(tbl) == "table" then return origTime(tbl) end
		return nowEpoch
	end
	for i = 1, 3 do seedHour(d, nowEpoch - i * 7 * 86400 + 3600, 60, 4, 0) end

	T.goOnline(d)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)

	ok(hasText(d, "Busy hour in 12 min"), "Close pill second line shows Busy hour in 12 min")
	local tenBtn = findBtn(d, "Just 10 more minutes")
	ok(tenBtn and tenBtn:IsShown(), "Just 10 more minutes button shown")

	-- Click Just 10 more minutes -> starts countdown
	d:clickOn(tenBtn)
	w:advance(1)
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	local info = d.W.Driver.TenMoreInfo()
	eq(info and info.mode, "counting", "TenMoreInfo mode is counting after click")
	ok(hasText(d, "9:5"), "countdown running")

	-- Advance past 10 minutes with 0 riders -> Nobody this time
	w:advance(600)
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "Nobody this time. Thanks for staying."), "0-rider summary shown")
	local closeBtn = findBtn(d, "Close")
	ok(closeBtn and closeBtn:IsShown(), "Close button shown on summary")

	-- Click Another ten, log 2 rides for 1g 60s, advance 10 min -> 2-rider summary
	local anotherBtn = findBtn(d, "Another ten")
	ok(anotherBtn and anotherBtn:IsShown(), "Another ten button shown")
	d:clickOn(anotherBtn)
	w:advance(1)
	d.W.Drive.LogRide(8000, "Riderone", "t", 8000)
	d.W.Drive.LogRide(8000, "Ridertwo", "t", 8000)
	w:advance(600)
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "In those ten minutes: 2 riders, 1g 60s. Another ten?"), "2-rider summary with gold shown")

	-- Close still closes on one click
	d:clickOn(d.W.Driver.ui.console.open)
	w:advance(0.1)
	eq(d.W.Drive.IsOpen(), false, "Close still closes on one click")

	T.clean(w)
end)

test("stay_card: plurals for n = 1, 2, 5, 21", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	for _, n in ipairs({ 1, 2, 5, 21 }) do
		local s1 = d.W.Plural(n, "Don't leave now: it usually gets busy in %d minute.", "Don't leave now: it usually gets busy in %d minutes.")
		ok(s1:find(tostring(n), 1, true), "busy in minute plural n=" .. n)
		local s2 = d.W.Plural(n, "In those ten minutes: %d rider, %s. Another ten?", "In those ten minutes: %d riders, %s. Another ten?", "1g")
		ok(s2:find(tostring(n), 1, true), "ten minutes riders plural n=" .. n)
	end
	T.clean(w)
end)

test("stay_card: controls stay 1-row in English and switching to Raid mode hides stay card", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)

	local v = d.W.Driver.ui and d.W.Driver.ui.console
	ok(v ~= nil, "console exists")
	eq(v.rowExtra, nil, "English controls stay on 1 row (no rowExtra)")

	-- Trigger stay card after 10 quiet minutes, then switch to Raid mode -> stay card must hide
	w:advance(601)
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(v.stayCard and v.stayCard:IsShown(), "stayCard shown after 10 quiet minutes")

	local origMode = d.W.Drive.Mode
	d.W.Drive.Mode = function() return "raid" end
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(not v.stayCard:IsShown(), "stayCard hidden when switching to Raid mode")
	d.W.Drive.Mode = origMode

	T.clean(w)
end)
