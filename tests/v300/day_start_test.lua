-- 3.0.0: "today" starts at the real start of the day, also on the two days a year on which the clocks change. It was worked out as now
-- minus the hours, minutes and seconds on the clock, so on those days it began an hour early or late. One function (Drive.Log
-- DR.DayStart) asks the game for it, and the log, the Drive page and Earnings all use it. The clock here is that of Berlin in 2026.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SPRING, AUTUMN, DAY = 1774746000, 1792890000, 1782856800 -- (29 March and 25 October 2026, 01:00 UTC; 1 July 2026, the first second)
local function offset(t) return t >= SPRING and t < AUTUMN and 7200 or 3600 end
local function utc(d) -- (the date as if it were UTC)
	local y, m = d.year, d.month
	if m <= 2 then y, m = y - 1, m + 12 end
	local days = 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) + math.floor((153 * (m - 3) + 2) / 5) + d.day - 719469
	return days * 86400 + (d.hour or 12) * 3600 + (d.min or 0) * 60 + (d.sec or 0)
end
local function clock(a, t)
	a.env.time = function(d)
		if not d then return t end
		local s = utc(d)
		return s - offset(s - 7200)
	end
	a.env.date = function(f, at)
		at = at or t
		return os.date("!" .. f:gsub("^!", ""), at + (f:sub(1, 1) == "!" and 0 or offset(at)))
	end
end
-- the start of today as the three places have it
local function starts(a)
	local W = a.W
	local DR, out = W.Drive, { log = W.Drive.LogSince("today") }
	local was, which = DR.LogTotals, nil
	DR.LogTotals = function(since, ...) if which then out[which] = since end return was(since, ...) end
	which = "page" W.Driver.Today()
	which = "earnings" W.Mod("UI.Driver.Earnings").Data({ range = "today", scope = "me" })
	DR.LogTotals = was
	return out
end
local function all(a, want, why)
	local got = starts(a)
	for _, where in ipairs({ "log", "page", "earnings" }) do
		ok(got[where], why .. where .. " was asked") eq(got[where] - want, 0, why .. where .. ": s from the real start of the day")
	end
end

for _, c in ipairs({
	{ "the spring day, before the clocks change", SPRING - 1800, SPRING - 7200 },
	{ "the spring day, just after", SPRING + 60, SPRING - 7200 },
	{ "the spring day, in the evening", SPRING + 18 * 3600, SPRING - 7200 },
	{ "the autumn day, before the clocks change", AUTUMN - 1800, AUTUMN - 10800 },
	{ "the autumn day, in the hour that comes twice", AUTUMN + 60, AUTUMN - 10800 },
	{ "the autumn day, in the evening", AUTUMN + 20 * 3600, AUTUMN - 10800 },
	{ "an ordinary day", DAY + 45000, DAY },
	{ "the first second of an ordinary day", DAY, DAY },
}) do
	test("day start 300: " .. c[1], function()
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA)
		clock(a, c[2])
		eq(a.env.date("%H:%M:%S", c[3]), "00:00:00", "the scene: that is a midnight")
		all(a, c[3], "")
	end)
end

test("day start 300: a game that can't say when a day began: now less the hours on the clock, as before", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA)
	for i, bad in ipairs({ function() return nil end, function() error("no") end, function() return 5 end }) do
		clock(a, DAY + 5000)
		local time = a.env.time
		a.env.time = function(d) if d then return bad() end return time() end
		all(a, DAY, i .. ": ")
	end
end)
