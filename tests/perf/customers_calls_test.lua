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
	w:advance(1) -- (the rows beyond the first screen of them are made in the next frames)
	st.screens.customers.theme = d.W.Theme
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

-- the screen forgets what it remembered of the last paint: every row, the list
local function forget(s)
	local T2 = s.theme
	for _, row in ipairs(s.pool.list) do
		T2.Forget(row)
		row.high, row.broken = nil, nil
	end
	for _, part in ipairs({ s, s.seen, s.none }) do T2.Forget(part) end
	s.mark = nil
end

local function litOn(row)
	for _, part in pairs(row.lit.parts) do if part:IsShown() then return true end end
	return false
end
local function words(fs) return fs:IsVisible() and fs:GetText() or nil end
local function seeShown(s)
	local out = { CC.look(objects(s)) }
	for i, row in ipairs(s.pool.list) do out[#out + 1] = ("row%d shown=%s top=%s"):format(i, tostring(row:IsShown()), tostring(row:GetTop() and row:GetTop() - s.frame:GetTop())) end
	out[#out + 1] = "line " .. tostring(words(s.cue)) .. " empty " .. tostring(words(s.empty))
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
	-- (3.0.0: the words under the list are the shared list's: written when it moves or changes, no ticker)
	local tick = measure(s, w, "a second in which nothing happens", function() w:advance(1) end)
	ok(tick <= 2, "calls in a second of a list at rest: " .. tick)
	-- one row's note changes: only that row is written
	d.W.Drive.SetNote("Rider2", "a new note") -- (3.0.0: its first note is one more line: the row grows and those under it move)
	local grew = measure(s, w, "one row grew", function() s.update() end)
	ok(grew < 200, "calls when one row grew: " .. grew)
	d.W.Drive.SetNote("Rider2", "a next note")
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
	local key = d.W.Key("Rider6")
	DR.db.blocklist = DR.db.blocklist or {}
	DR.db.blocklist[key] = { name = "Rider6", reason = "blocked by hand", at = 1700000100 }
	s.update() check(s, "a rider blocked")
	DR.db.blocklist[key] = nil
	s.update() check(s, "and not blocked again")
	-- a hover or a press lights the row; when the mouse has left it nothing of that is there
	local row = s.pool.list[3]
	row:GetScript("OnEnter")(row)
	ok(row.lit and litOn(row), "lit under the mouse")
	s.update()
	row:GetScript("OnLeave")(row)
	ok(not litOn(row), "a hovered row is put right when the mouse leaves")
	check(s, "after a hover")
	-- the client's own font (no Inter): the rows are measured again
	local was = d.W.Theme.poppins
	d.W.Theme.poppins = false
	forget(s)
	s.update() check(s, "the client's own font")
	d.W.Theme.poppins = was
	forget(s)
	s.update() check(s, "Inter again")
	-- a row that serves another customer now keeps nothing of the one before
	DR.SetNote("Rider4", "words that only this one has")
	s.update()
	DR.LogRide(20000, "Rider4", "t", 20000)
	s.update()
	check(s, "a row that went to the top")
	-- more rows than the list draws: the "more" line
	for i = 21, 105 do DR.LogRide(10000 + i, "Rider" .. i, "t", 10000) end
	s.update() check(s, "more rows than the list draws")
	typeIn("rider2")
	check(s, "a search after that")
	T.clean(w)
end)
