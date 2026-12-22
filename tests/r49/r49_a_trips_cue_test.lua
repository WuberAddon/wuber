-- r49 group A (E1-10, E3b-02): the Trips scroll cue and the Wrapped card, after the Wrapped story and without it.
-- Promise: the cue shows whenever trips lie below the view and never lies across the Wrapped card, a row, a heading or a medal, at
-- every scroll step, folded and narrow. Since version 3 the cue has a strip of its own under the page.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local PAGE_FOOT = 18 -- (the page's own room under its last row)

-- true when the player sees some of part under the cue (a part is cut at the clip's edges, the cue is not)
local function crosses(cue, part, clip)
	if not (part and cue:IsShown() and H.visible(part)) then return false end
	return cue:GetTop() > math.max(part:GetBottom(), clip:GetBottom()) + 0.5 and cue:GetBottom() < math.min(part:GetTop(), clip:GetTop()) - 0.5
end

-- a narrow (folded) rider, by default on the first visit of November with last month's trips
local function setup(trips, afterStory)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W, env = r.W, r.env
	local realDate = env.date
	env.date = function(fmt, t)
		if fmt == "*t" and t == nil then return { year = 2026, month = 11, day = 3, hour = 12, min = 0, sec = 0, wday = 3 } end
		return realDate(fmt, t)
	end
	local oct = os.time({ year = 2026, month = 10, day = 10, hour = 12, min = 0, sec = 0 })
	W.db.rides = {}
	for i = 1, trips do
		W.db.rides[i] = { at = oct + i * 3600, dest = "Ratchet", driver = "Mia Runner", driverKey = "mia runner", price = 5000, saved = 600 }
	end
	W.db.fold = { v = 1, pages = {}, narrow = true }
	W.RebuildTotals()
	W.UI.Toggle(true) w:advance(1)
	W.UI.SelectTab("Trips") w:advance(1)
	local tr = W.UI.trips
	if afterStory then
		local WR = W.Mod("UI.Rider.Wrapped")
		WR.Open(tr.wrapCard.year, tr.wrapCard.month)
		w:advance(8)
		WR.Close()
		w:advance(1)
	end
	return w, r, tr
end

-- every scroll step to the end, by the wheel's way of scrolling; says at how many steps the Wrapped card was whole in view
local function sweep(w, tr, what)
	local view, whole, saw = tr.column.scroll, 0, 0
	for y = 0, math.floor(view.max) + 4, 4 do
		view:ScrollTo(y, true)
		w:advance(0.05)
		local tag = what .. " (y=" .. y .. ")"
		if view.max - y > PAGE_FOOT then
			saw = saw + 1
			ok(tr.cue:IsShown(), "the cue shows while trips lie below: " .. tag)
		end
		for i, part in ipairs({ tr.wrapCard or false, tr.shelfBtn, tr.hCount, tr.level, tr.hero }) do
			if part then ok(not crosses(tr.cue, part, tr.view), "the cue is not across part " .. i .. ": " .. tag) end
		end
		for i, row in ipairs(tr.rows) do ok(not crosses(tr.cue, row, tr.view), "the cue is not across row " .. i .. ": " .. tag) end
		for i, cell in ipairs(tr.cells) do ok(not cell:IsShown() or not crosses(tr.cue, cell, tr.view), "the cue is not across medal " .. i .. ": " .. tag) end
		local card = tr.wrapCard
		if card and H.visible(card) and card:GetTop() <= tr.view:GetTop() + 0.5 and card:GetBottom() >= tr.view:GetBottom() - 0.5 then whole = whole + 1 end
	end
	ok(not tr.cue:IsShown(), "no cue at the end: " .. what)
	ok(saw > 0, what .. ": the sweep saw the cue")
	return whole
end

for _, afterStory in ipairs({ false, true }) do
	local when = afterStory and "after the story" or "first visit"
	test("r49 a: the Trips cue lies across no card, row or heading at any scroll step, " .. when, function()
		local w, _, tr = setup(14, afterStory)
		ok(tr.wrapCard and tr.wrapCard:IsShown(), "the Wrapped card is offered")
		ok(sweep(w, tr, when) > 0, "the card shows whole once it fits")
		ok(tr.wrapCard:IsMouseEnabled(), "the card stays clickable")
		T.clean(w)
	end)
end

-- Moved from p242/r3e_trips_cue_test.lua: Trips narrow, no trips, turned with the wheel: the end is reachable, the cue hides there and
-- every medal comes into view.
for _, step in ipairs({ 1, 5 }) do
	test("r49 a: Trips narrow, no trips: every medal scrolls into view with the wheel, the cue goes at the end (" .. step .. " s steps)", function()
		local w, r, tr = setup(0)
		local sawCue, seen, all = false, {}, {}
		-- (3.0.0: the narrow page has two rows of medals; the trophy shelf has them all, tests/v3_trips/shelf_test.lua)
		for i, cell in ipairs(tr.cells) do if cell:IsShown() then all[i] = cell end end
		ok(#all >= 6, "two rows of medals: " .. #all)
		for _ = 1, 30 do
			if tr.cue:IsShown() then sawCue = true end
			for i, cell in ipairs(all) do
				if cell:GetTop() <= tr.view:GetTop() + 0.5 and cell:GetBottom() >= tr.view:GetBottom() - 0.5 then seen[i] = true end
				ok(not crosses(tr.cue, cell, tr.view), "the cue lies over medal " .. i)
			end
			r:wheelOn(tr.view, -1)
			w:advance(step)
		end
		ok(sawCue, "control: the cue showed on the way")
		ok(tr.column.scroll.offset >= tr.column.scroll.max - 0.5, "scrolled to the end")
		ok(not tr.cue:IsShown(), "no cue at the end")
		for i in ipairs(all) do ok(seen[i], "medal " .. i .. " can scroll into view") end
		T.clean(w)
	end)
end
