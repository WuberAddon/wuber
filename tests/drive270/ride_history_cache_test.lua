-- #837 follow-up: the ride history tooltip keeps its answer until the log changes, so a hover does not read
-- the whole log again. A new ride must still show on the next hover.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local DAY = 86400

local function driver()
	local w = T.newWorld()
	local a = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK", allowMissing = true })
	w:addBot("Zed Return", { spot = "Undercity" })
	w:advance(1)
	a.W.Drive.SetOpt("autoTrade", false)
	a.W.Drive.SetOpen(true)
	w:advance(2)
	return w, a, a.W.Drive, a.W.Driver
end

local function noon(a, ago)
	local t = a.env.date("*t", a.env.time() - ago * DAY)
	return a.env.time({ year = t.year, month = t.month, day = t.day, hour = 12, min = 0, sec = 0 })
end

local function add(list, ...) list[#list + 1] = table.concat({ ... }, ",") end

local function queueZed(w, a)
	a:chatEvent("CHAT_MSG_WHISPER", "summon", "Zed Return")
	w:advance(1)
	ok(a.W.Drive.customers["zed return"], "Zed is in the queue")
end

-- the card the ride count shows under the mouse, as one text
local function hover(a, D)
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(400, 200)
	parent:SetPoint("CENTER")
	parent:Show()
	local r = D.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	r:Show()
	D.PaintRow(r, a.W.Drive.customers["zed return"], a.env.time())
	local tt = a.env.GameTooltip
	local enter = r.again:GetScript("OnEnter")
	ok(enter, "the ride count has a tooltip")
	enter(r.again)
	local text = {}
	if tt:IsShown() then
		for i = 1, 4 do
			local fs = a.env["GameTooltipTextLeft" .. i]
			if fs and fs:IsShown() and fs:GetText() then text[#text + 1] = fs:GetText() end
		end
	end
	return table.concat(text, "\n")
end

test("ride history cache: the same answer comes back until the log changes", function()
	local w, a, DR = driver()
	local l = DR.Log()
	add(l.rides, noon(a, 3), 5000, "Zed Return", "Orgrimmar", "t", 5000)
	add(l.rides, noon(a, 2), 5000, "Zed Return", "Undercity", "t", 5000)
	queueZed(w, a)

	local h1 = DR.RecentRides("Zed Return")
	eq(h1.total, 2, "two rides")
	ok(rawequal(h1, DR.RecentRides("Zed Return")), "nothing logged since: the kept answer, not a second read of the log")
	ok(rawequal(DR.RecentRides("zed return"), DR.RecentRides("ZED RETURN")), "any spelling of the name is the same rider")
	ok(not rawequal(h1, DR.RecentRides("Zed Return", 1)), "another limit is another answer")
	eq(#DR.RecentRides("Zed Return", 1).rides, 1, "the limit still counts")
	eq(#DR.RecentRides("Zed Return").rides, 2, "and the first answer is not spoiled by it")
	T.clean(w)
end)

test("ride history cache: a ride logged after the first look shows on the next one", function()
	local w, a, DR = driver()
	local l = DR.Log()
	add(l.rides, noon(a, 3), 5000, "Zed Return", "Orgrimmar", "t", 5000)
	queueZed(w, a)
	local h1 = DR.RecentRides("Zed Return")
	eq(h1.total, 1, "one ride")

	-- a line written straight into the log (no event)
	add(l.rides, noon(a, 2), 8000, "Zed Return", "Undercity", "t", 5000)
	local h2 = DR.RecentRides("Zed Return")
	eq(h2.total, 2, "the new line is counted")
	eq(h2.rides[1].dest, "Undercity", "newest first")

	-- a ride logged the real way
	local before = h2
	DR.LogRide(9000, "Zed Return", "t", 5000)
	local h3 = DR.RecentRides("Zed Return")
	ok(not rawequal(before, h3), "a logged ride throws the kept answer away")
	T.clean(w)
end)

test("ride history cache: a full log that drops its oldest line is read again", function()
	local w, a, DR = driver()
	local l = DR.Log()
	add(l.rides, noon(a, 9), 1111, "Zed Return", "Orgrimmar", "t", 1000)
	add(l.rides, noon(a, 8), 2222, "Zed Return", "Undercity", "t", 1000)
	queueZed(w, a)
	local h1 = DR.RecentRides("Zed Return")
	eq(h1.rides[#h1.rides].paid, 1111, "the oldest ride is listed last")
	-- the log's list is replaced (same length) and the event fires
	l.rides[1] = noon(a, 7) .. ",3333,Zed Return,Orgrimmar,t,1000"
	a.W.Fire("DRIVE_LOG")
	local h2 = DR.RecentRides("Zed Return")
	ok(not rawequal(h1, h2), "an event drops the kept answer")
	eq(h2.rides[1].paid, 3333, "and the replaced line shows")
	T.clean(w)
end)

test("ride history cache: the tooltip shows a new ride on the next hover", function()
	local w, a, DR, D = driver()
	local l = DR.Log()
	add(l.rides, noon(a, 3), 5000, "Zed Return", "Orgrimmar", "t", 5000)
	queueZed(w, a)
	local t1 = hover(a, D)
	ok(t1:find("Recent rides (1 of 1)", 1, true), t1)
	local t1b = hover(a, D)
	eq(t1b, t1, "the same card while the log is the same")

	-- (a ride logged now would be the one going on: the rider joined the queue after it, so write an earlier day)
	add(l.rides, noon(a, 1), 12000, "Zed Return", "Undercity", "t", 5000)
	a.W.Fire("DRIVE_LOG")
	local t2 = hover(a, D)
	ok(t2:find("Recent rides (2 of 2)", 1, true), "the new ride is on the next hover: " .. t2)
	ok(t2:find("(70s Tip)", 1, true), "with its tip: " .. t2)
	T.clean(w)
end)
