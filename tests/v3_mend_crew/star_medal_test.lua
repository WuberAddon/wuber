-- 3.0.0: riders give no stars any more, so the medal for them is not shown to who cannot earn it. Who has it keeps it, and an older
-- rider's stars still earn it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world(milestones, locale)
	local w = T.newWorld()
	local opts = { saved = { Wuber = { progressReady = true, milestones = milestones, driveMedalsFor = "2.6.4" } } }
	if locale then opts.locale, opts.languageOn = locale, true end
	local d = T.driver(w, T.TESTCHAR, opts)
	T.settle(w)
	return w, d
end
local function listed(d)
	for _, m in ipairs(d.W.MILESTONES) do if m.id == "fivestars" then return m end end
	return nil
end
local function onPages(d)
	local trips, shelf = d.W.Mod("UI.Rider.Trips").Data(nil, {}), d.W.Mod("UI.Rider.Shelf").Data(nil, {})
	local n = 0
	for _, g in ipairs(shelf.groups) do for _, it in ipairs(g.items) do if it.title == "First Five Stars" then n = n + 1 end end end
	for _, it in ipairs(trips.medals or {}) do if it.title == "First Five Stars" then n = n + 1 end end
	return n, #(trips.medals or {})
end

test("mend crew: the medal for five stars is in no list and no count of a driver who does not have it", function()
	local w, d = world({})
	eq(listed(d), nil)
	d.W.db.advanced = true
	local n, all = onPages(d)
	eq(n, 0)
	eq(all, #d.W.MILESTONES, "the count is the one of the list")
	eq((d.W.MilestoneInfo("fivestars") or {}).name, "First Five Stars", "it still has its name")
	T.clean(w)
end)

test("mend crew: who has it keeps it, in every language; the others stand where they stood", function()
	local w, d = world({ fivestars = 1700000000 })
	ok(listed(d), "listed")
	d.W.db.advanced = true
	eq((onPages(d)), 2, "on the Trips page and on the shelf")
	local ids = {}
	for i, m in ipairs(d.W.MILESTONES) do ids[m.id] = i end
	eq(ids.fivestars, ids.firsttip + 1)
	eq(ids.tenriders, ids.fivestars + 1)
	T.clean(w)
	w, d = world({ fivestars = 0 }, "deDE")
	ok(listed(d) and listed(d).name ~= "First Five Stars", "in German too")
	T.clean(w)
end)

test("mend crew: five stars from a rider with an older Wuber earn it, and it is listed from then on", function()
	local w, d = world({})
	local told
	d.W.Listen("MILESTONE", function(_, ids) for _, id in ipairs(ids) do if id == "fivestars" then told = listed(d) ~= nil end end end)
	d.W.Drive.LogRating("abc123", "Rik Rider", 5)
	w:advance(1)
	ok(d.W.db.milestones.fivestars, "earned")
	eq(told, true, "listed when the news of it goes out")
	eq(d.W.CheckMilestones()[1], nil, "once")
	T.clean(w)
end)
