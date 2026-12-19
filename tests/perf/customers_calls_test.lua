-- Customers screen (Wuber/UI/Driver/Customers.lua, s.update and the scroll cue): a refresh that changes nothing, and a
-- tick where only a timer text changes, leave every row alone, with fewer game calls. What must not change: the screen
-- after a change of data and back looks exactly like a screen painted fresh. What must change: the calls (and the
-- Lua garbage) a steady refresh of 20 rows makes.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")

local function setup(rows)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	for i = 1, rows do
		d.W.Drive.LogRide(10000 + i, "Rider" .. i, "t", 10000)
		if i % 4 == 0 then d.W.Drive.SetNote("Rider" .. i, "note number " .. i .. " that is long enough to take a second line in the list for sure") end
	end
	T.openDrive(d)
	d.W.UI.ShowDrive("customers")
	d.W.Driver.Refresh(true)
	local st = d.W.Mod("UI.Driver.Screens").st
	return w, d, st.screens.customers
end

-- every part of the screen and of its rows, named by path (rows by number)
local function objects(s)
	local all = CC.collect(s.frame)
	local seen = {}
	for _, x in ipairs(all) do seen[x] = true end
	for i, row in ipairs(s.pool.list) do
		local part = CC.collect(row, seen)
		for _, x in ipairs(part) do
			all[#all + 1] = x
			seen[x] = true
			all.path[x] = "row" .. i .. part.path[x]:gsub("^root", "")
		end
	end
	for _, extra in ipairs({ s.cue, s.newCard }) do
		if not seen[extra] then
			local part = CC.collect(extra, seen)
			for _, x in ipairs(part) do all[#all + 1] = x seen[x] = true all.path[x] = part.path[x] end
		end
	end
	return all
end

local function measure(s, w, what, fn)
	local objs = objects(s)
	local n = CC.count(objs)
	n.on = true
	fn()
	n.on = false
	print(("perf customers: %s: %d calls (SetText %d, SetPoint %d, ClearAllPoints %d, GetHeight %d, SetHeight %d, Show %d, SetWidth %d)"):format(what, n.all,
		n.SetText or 0, n.SetPoint or 0, n.ClearAllPoints or 0, n.GetHeight or 0, n.SetHeight or 0, n.Show or 0, n.SetWidth or 0))
	return n.all, n
end

-- the screen forgets what it remembered of the last paint: every row, the new-name card, the cue
local function forget(s)
	for _, row in ipairs(s.pool.list) do
		row.look, row.placed, row.top, row.h = nil, nil, nil, nil
		row.bg.colour = nil
	end
	s.cueOn, s.cueText, s.cueLevel, s.newOn, s.emptyOn, s.moreOn = nil, nil, nil, nil, nil, nil
	if s.newCard then s.newCard.atY = nil end
end

local function seeShown(s)
	local out = { CC.look(objects(s)) }
	for i, row in ipairs(s.pool.list) do out[#out + 1] = ("row%d shown=%s top=%s"):format(i, tostring(row:IsShown()), tostring(row:GetTop() and row:GetTop() - s.frame:GetTop())) end
	out[#out + 1] = "cue " .. tostring(s.cue:IsShown()) .. " new " .. tostring(s.newCard:IsShown()) .. " empty " .. tostring(s.empty:IsShown()) .. " more " .. tostring(s.more:IsShown())
	return table.concat(out, "\n")
end

test("perf customers: a refresh that changes nothing makes almost no game calls, and a tick of the cue none", function()
	local w, d, s = setup(20)
	local alloc = dofile(T.dir .. "/lib/alloc.lua")(T.H)
	s.update() s.update()
	-- before this change: 418 calls per refresh (SetText 60, SetPoint 20, ClearAllPoints 20, GetHeight 40, SetHeight 40, Show 46,
	-- SetWidth 40), 22 per cue tick, 61.3 KB of garbage per refresh
	local calls = measure(s, w, "steady refresh", function() s.update() end)
	ok(calls <= 4, "calls in a steady refresh of 20 rows: " .. calls)
	local kb = alloc(function() for _ = 1, 10 do s.update() end end) / 10
	print(("perf customers: KB per refresh %.1f"):format(kb))
	ok(kb < 40, "KB per refresh: " .. kb)
	local cue = s.cueTick:GetScript("OnUpdate")
	local tick = measure(s, w, "cue tick", function() s.cueTick.wait = 0 cue(s.cueTick, 1) end)
	ok(tick <= 2, "calls in a cue tick: " .. tick)
	-- one row's note changes: only that row is written
	d.W.Drive.SetNote("Rider2", "a new note")
	local one = measure(s, w, "one row changed", function() s.update() end)
	ok(one < 60, "calls when one row changed: " .. one)
	T.clean(w)
end)

local function check(s, what)
	local used = seeShown(s)
	forget(s)
	s.update()
	eq(used, seeShown(s), what)
end

test("perf customers: the screen after a change of data and back looks like a screen painted fresh", function()
	local w, d, s = setup(20)
	local D, DR = d.W.Driver, d.W.Drive
	local function typeIn(text) s.search:SetText(text) s.update() end
	s.update()
	check(s, "first paint")
	DR.SetNote("Rider2", "a new note that is long enough to wrap onto a second line in the list, and then some more words to go on")
	s.update() check(s, "a note")
	DR.SetNote("Rider2", "")
	s.update() check(s, "the note taken away")
	DR.LogRide(20000, "Rider3", "t", 20000)
	s.update() check(s, "one more ride")
	DR.LogRide(20000, "Rider3", "t", 20000)
	s.update() check(s, "and another")
	typeIn("rider1")
	check(s, "a search with fewer rows (the others hidden)")
	typeIn("")
	check(s, "the search emptied (the hidden rows shown again)")
	typeIn("nobody at all")
	check(s, "a search that finds nobody: the new-name card")
	typeIn("zz")
	check(s, "another")
	typeIn("")
	check(s, "back to the list")
	DR.IssueCoupon("Rider5")
	s.update() check(s, "a coupon on one rider")
	local key = d.W.Key("Rider6")
	DR.db.blocklist = DR.db.blocklist or {}
	DR.db.blocklist[key] = { name = "Rider6", reason = "blocked by hand", at = 1700000100 }
	s.update() check(s, "a rider blocked")
	DR.db.blocklist[key] = nil
	s.update() check(s, "and not blocked again")
	-- a hover or a press leaves the fill in another colour: the refresh puts it right
	local row = s.pool.list[3]
	row.bg:SetColor("hover")
	s.update()
	eq(row.bg.colour, "card", "a hovered row's fill is put right by the refresh")
	check(s, "after a hover")
	-- the client's own font (no Inter): the rows are measured again
	local was = d.W.Theme.poppins
	d.W.Theme.poppins = false
	s.update() check(s, "the client's own font")
	d.W.Theme.poppins = was
	s.update() check(s, "Inter again")
	-- the labels written from somewhere else are written right again
	s.pool.list[4].sub:SetText("somebody else wrote this")
	s.update()
	check(s, "a label written from outside")
	-- more rows than the list draws: the "more" line
	for i = 21, 105 do DR.LogRide(10000 + i, "Rider" .. i, "t", 10000) end
	s.update() check(s, "more rows than the list draws")
	typeIn("rider2")
	check(s, "a search after that")
	T.clean(w)
end)
