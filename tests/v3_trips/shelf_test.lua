-- Version 3, UI.Rider.Shelf: the Trophy shelf's data (without its sheet) and the sheet over the Trips tab. (What each medal, title
-- and level is called and how it is earned: tests/look260/trophy_shelf_test.lua.) Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider(n)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(true)
	W.db.coach = true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	W.db.rides, W.db.milestones, W.db.tierSeen = {}, {}, nil
	for i = 1, n do
		W.db.rides[i] = { at = r.env.GetServerTime() - (n - i) * 86400, dest = "Undercity", driver = "Mia Runner", price = 5000, saved = 600 }
	end
	W.RebuildTotals()
	W.CheckMilestones(true)
	return w, r, W, W.Mod("UI.Rider.Shelf")
end
local function words(fs) return fs.wuberText or fs:GetText() or "" end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 shelf data: every medal, title and level once, in its group, counted; without the page", function()
	local w, _, W, Mod = rider(12)
	W.Char().rank = { n = 60, seen = {} }
	local d = Mod.Data()
	local ids, seen, got, total = {}, {}, 0, 0
	for i, g in ipairs(d.groups) do
		ids[i] = g.id
		local mine = 0
		for _, it in ipairs(g.items) do
			ok(not seen[it.id], it.id .. " once")
			seen[it.id] = it
			ok(it.title ~= "" and it.how ~= "", it.id .. " has its words")
			if it.earned then mine = mine + 1 end
		end
		eq(g.count, mine .. " of " .. #g.items, g.id)
		-- (titles and levels have their own count beside their name; the one at the top is the milestones', as on the page)
		if g.id ~= "titles" and g.id ~= "levels" then got, total = got + mine, total + #g.items end
	end
	eq(table.concat(ids, " "), "rides places time extras driving titles levels")
	eq(total, #W.MILESTONES)
	eq(#d.groups[6].items + #d.groups[7].items, #W.RANKS + #W.TIERS, "and every title and level is there")
	eq(d.count, W.Mod("UI.Rider.Trips").Data().medalsCount .. " earned", "the page the shelf opens from says the same")
	eq(d.count, got .. " of " .. total .. " earned")
	ok(seen.title3.earned and not seen.title4.earned, "60 verified summons: the third title")
	ok(seen.tier2.earned and not seen.tier3.earned, "twelve rides: Silver")
	eq(seen.tier3.tip(), "How to earn: Take 25 rides.")
	eq(seen.tier2.tip(), "Earned. Take 10 rides.")
	eq(W.UI.trips.body, nil, "nothing was drawn for it")
	eq(W.UI.OpenShelf(), nil, "no page, no sheet")
	done(w)
end)

test("v3 shelf data: a second look makes no new item", function()
	local w, _, _, Mod = rider(5)
	local d = Mod.Data()
	local group, it = d.groups[1], d.groups[1].items[2]
	local tip = it.tip
	eq(Mod.Data(nil, d), d)
	ok(d.groups[1] == group and group.items[2] == it and it.tip == tip)
	done(w)
end)

test("v3 shelf: a medal earned while it is open is in colour at once, on the same row; it closes with the page", function()
	local w, _, W = rider(5)
	W.UI.Toggle(true)
	W.UI.SelectTab("Trips")
	w:advance(2)
	eq(W.UI.Act(W.Mod("UI.Rider.Trips"), "shelf"), true)
	w:advance(1)
	eq(W.UI.ShelfShown(), true)
	local sheet, rows, heads = W.UI.ShelfFrame()
	eq(#heads, 7)
	local function row(id) for i, one in ipairs(rows) do if one.item.id == id then return one, i end end end
	local mine, at = row("rides10")
	eq(mine.earned, false)
	eq(mine.name.wuberColor, "quiet")
	local count = words(sheet.sub)
	W.db.milestones.rides10 = 1
	W.Fire("MILESTONE", "rides10")
	eq(row("rides10"), mine)
	eq(select(2, row("rides10")), at, "where it was")
	eq(mine.earned, true)
	eq(mine.name.wuberColor, "white")
	ok(words(sheet.sub) ~= count, "and counted: " .. words(sheet.sub))
	W.UI.SelectTab("Ride")
	w:advance(1)
	eq(sheet.open, false, "never an open sheet nobody can see")
	done(w)
end)

test("v3 shelf: it leaves the window's buttons free, and its last row can be scrolled to whole", function()
	local w, _, W = rider(5)
	W.UI.Toggle(true)
	W.UI.SelectTab("Trips")
	w:advance(2)
	local sheet = W.UI.OpenShelf()
	w:advance(1)
	ok(sheet.card:GetTop() <= W.UI.trips.body:GetTop() - W.UI.HEAD_ROW, "under the header row")
	local _, rows = W.UI.ShelfFrame()
	local view, last = sheet.scroll, rows[#rows]
	view:ScrollTo(view.max, true)
	w:advance(1)
	ok(last:GetBottom() >= view:GetBottom() - 0.5 and last:GetTop() <= view:GetTop(), "the last row is whole at the end")
	done(w)
end)
