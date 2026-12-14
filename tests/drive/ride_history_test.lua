-- #837: the tooltip on a queue row's ride count shows that rider's last rides. DR.RecentRides reads the log
-- (the lines every earlier version wrote), UI.Driver.Rows draws it on hover.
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

-- noon `ago` days ago, so every line of a test stays on its own day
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

-- the row of Zed, painted, and the card its ride count shows under the mouse: the lines, or {}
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
	local out = {}
	if tt:IsShown() then
		-- the card's text is one string with line breaks
		for i = 1, 4 do
			local fs = a.env["GameTooltipTextLeft" .. i]
			local text = fs and fs:IsShown() and fs:GetText()
			if text then for line in (text .. "\n"):gmatch("([^\n]*)\n") do out[#out + 1] = line end end
		end
	end
	return out, r
end

test("ride history: five newest rides, tips over the fare, short places and the average tip", function()
	local w, a, DR, D = driver()
	local l = DR.Log()
	-- "time,copper,name,dest,how,price"
	for ago = 12, 6, -1 do add(l.rides, noon(a, ago), 5000, "Zed Return", "Orgrimmar", "t", 5000) end
	add(l.rides, noon(a, 5), 5000, "Zed Return", "Orgrimmar", "t", 5000)
	add(l.rides, noon(a, 4), 20000, "Zed Return", "Undercity", "t", 5000) -- 1g 50s tip
	-- one ride paid in two trades (a short one, then the rest): one ride, one tip
	add(l.rides, noon(a, 3), 2500, "Zed Return", "Undercity", "t", 5000)
	add(l.rides, noon(a, 3) + 60, 5000, "Zed Return", "Undercity", "t", 5000) -- 25s tip
	add(l.rides, noon(a, 2), 5000, "Zed Return", "Orgrimmar", "t", 5000)
	add(l.rides, noon(a, 1), 10000, "Zed Return", "Undercity", "t", 5000) -- 50s tip
	add(l.rides, noon(a, 1) + 5, 777, "Someone Else", "Undercity", "t", 500)
	queueZed(w, a)

	local h = DR.RecentRides("Zed Return")
	eq(h.total, DR.RideCount("Zed Return"), "the same rides the row counts")
	eq(h.total, 12, "rides in all")
	eq(#h.rides, 5, "the last five")
	eq(h.rides[3].paid, 7500, "the two trades of one ride are added")
	eq(h.rides[3].tip, 2500, "and tipped once")
	eq(h.avgTip, 4500, "(50s + 0 + 25s + 1g 50s + 0) / 5")

	local lines = hover(a, D)
	local function day(ago) return (a.env.date("%b %d", noon(a, ago)):gsub(" 0", " ")) end
	eq(table.concat(lines, "|"), table.concat({
		"Recent rides (5 of 12)",
		day(1) .. " · UC · 1g (50s Tip)",
		day(2) .. " · Org · 50s",
		day(3) .. " · UC · 75s (25s Tip)",
		day(4) .. " · UC · 2g (1g 50s Tip)",
		day(5) .. " · Org · 50s",
		" ",
		"Average tip: 45s",
	}, "|"), "the tooltip")
	T.clean(w)
end)

test("ride history: old lines and crew lines have no tip and no average, one ride reads 1 of 1", function()
	local w, a, DR, D = driver()
	local l = DR.Log()
	add(l.rides, noon(a, 9), 5000, "Zed Return", "Undercity", "t") -- before the fare was logged
	queueZed(w, a)
	local lines = hover(a, D)
	eq(lines[1], "Recent rides (1 of 1)", "one ride")
	eq(#lines, 2, "no average without a fare: " .. table.concat(lines, "|"))
	ok(lines[2]:find(" · UC · 50s", 1, true) and not lines[2]:find("Tip", 1, true), lines[2])

	add(l.rides, noon(a, 8), 7000, "Zed Return") -- the shortest line that still reads
	add(l.team, noon(a, 7), 6000, "Zed Return", "Thunder Bluff", "bob jones", "bob jones")
	a.W.Fire("DRIVE_LOG")
	local h = DR.RecentRides("Zed Return")
	eq(h.total, 3, "old, shortest and crew lines")
	eq(h.rides[1].dest, "Thunder Bluff", "the crew's ride, newest")
	eq(h.rides[1].tip, nil, "a crew line says no fare")
	eq(h.rides[2].dest, "", "no place on the shortest line")
	eq(h.avgTip, nil, "no fare anywhere")
	lines = hover(a, D)
	ok(lines[2]:find(" · TB · 60s", 1, true), lines[2])
	ok(lines[3]:find(" · 70s", 1, true), lines[3])
	T.clean(w)
end)

test("ride history: gold marked by hand then traded is counted once; the ride going on is left out", function()
	local w, a, DR = driver()
	local l = DR.Log()
	add(l.rides, noon(a, 2), 5000, "Zed Return", "Undercity", "m", 5000)
	add(l.rides, noon(a, 2) + 90, 6000, "Zed Return", "Undercity", "t", 5000)
	queueZed(w, a)
	add(l.rides, a.env.time() + 1, 5000, "Zed Return", "Undercity", "t", 5000)
	a.W.Fire("DRIVE_LOG")
	local h = DR.RecentRides("Zed Return")
	eq(h.total, 1, "not the ride going on")
	eq(h.rides[1].paid, 6000, "not 110s")
	eq(h.avgTip, 1000, "10s over the fare")
	T.clean(w)
end)

test("ride history: an empty log, or no rider, shows no tooltip and raises nothing", function()
	local w, a, DR, D = driver()
	queueZed(w, a)
	eq(#DR.RecentRides("Zed Return").rides, 0, "empty log")
	eq(#DR.RecentRides(nil).rides, 0, "no name")
	local lines, r = hover(a, D)
	eq(#lines, 0, "no card: " .. table.concat(lines, "|"))
	r.c = nil
	r.again:GetScript("OnEnter")(r.again)
	eq(a.W.Theme.TipOwner(), nil, "a row with no rider")
	T.clean(w)
end)
