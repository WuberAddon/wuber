-- Version 3, UI.Rider.Trips: what players once reported about this page, checked anew on the rebuilt one (retired.txt names the tests
-- this stands in for). At every scroll step, in both widths, from no trip to forty: the line at the foot covers nothing and shows
-- exactly while something lies below; every medal and every trip can be brought into view whole; no heading stands alone; no word is
-- cut short; the title touches nothing. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- a rider with n trips from last month, the Trips tab open. o: wide, driver, stars, recap (first visit of a new month), screenH, loc
local function rider(n, o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = o.screenH or 768 })
	w:advance(15)
	local W, env = r.W, r.env
	W.db.coach = true
	W.db.fold = { v = 1, pages = {}, narrow = not o.wide }
	W.db.rides, W.db.milestones, W.db.tierSeen, W.db.wrapped = {}, {}, nil, nil
	local first = os.time({ year = 2026, month = o.recap and 10 or 11, day = 2, hour = 12, min = 0, sec = 0 })
	for i = 1, n do
		W.db.rides[i] = { at = first + i * 3600, dest = i % 2 == 0 and "Thunder Bluff" or "Ratchet", driver = o.driver or "Mia Runner", price = 5000,
			saved = 600, stars = o.stars }
	end
	if o.recap then
		local real = env.date
		env.date = function(fmt, t)
			if fmt == "*t" and t == nil then return { year = 2026, month = 11, day = 3, hour = 12, min = 0, sec = 0, wday = 3 } end
			return real(fmt, t)
		end
	end
	W.RebuildTotals()
	W.CheckMilestones(true)
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Trips")
	w:advance(2.5)
	return w, r, W, W.UI.trips
end

local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function top(r) return r.b + r.h end
local function touch(a, b) return a.l < b.l + b.w - 0.5 and b.l < a.l + a.w - 0.5 and a.b < top(b) - 0.5 and b.b < top(a) - 0.5 end

-- every shown word under root: { fs, r }
local function said(root, out)
	out = out or {}
	for _, g in ipairs({ root:GetRegions() }) do
		if g.GetText and H.visible(g) and (g:GetText() or "") ~= "" then out[#out + 1] = { fs = g, r = H.rect(g) } end
	end
	for _, c in ipairs({ root:GetChildren() }) do if c:IsShown() then said(c, out) end end
	return out
end

local WIDTHS = { narrow = false, wide = true }

for name, wide in pairs(WIDTHS) do
	test("v3 trips players: at every scroll step the line at the foot covers nothing and shows exactly while more lies below" .. ", " .. name, function()
		for _, n in ipairs({ 0, 1, 3, 11, 40 }) do
			for _, recap in ipairs({ false, n > 0 or nil }) do
				local w, _, _, tr = rider(n, { wide = wide, recap = recap, screenH = 600 })
				local view = tr.column.scroll
				local lowest = n > 0 and tr.rows[n] or tr.hCount
				local y = 0
				repeat
					view:ScrollTo(y, true)
					w:advance(0.2)
					local at = name .. ", " .. n .. " trips" .. (recap and " and a recap" or "") .. ", at " .. y .. " of " .. view.max
					local clip, low = H.rect(tr.view), H.rect(lowest)
					if low.b < clip.b - 0.5 then ok(tr.cue:IsShown(), at .. ": something lies below and nothing says so") end
					if tr.cue:IsShown() then
						ok(top(H.rect(tr.cue)) <= clip.b + 0.5, at .. ": the line stands under the page, not on it")
						ok(view.max - view.offset > 1, at .. ": it shows at the end")
					end
					local last = y >= view.max
					y = math.min(y + 60, view.max)
				until last
				if n > 0 then ok(H.rect(lowest).b >= H.rect(tr.view).b - 0.5, name .. ", " .. n .. ": the last trip is whole at the end") end
				done(w)
			end
		end
	end)

	test("v3 trips players: every medal and the first and last trip can be seen whole, and no heading stands without what it heads, " .. name, function()
		for _, n in ipairs({ 1, 11 }) do
			local w, _, W, tr = rider(n, { wide = wide, screenH = 600 })
			local column, all = wide and tr.sideColumn or tr.column, 0
			eq(#tr.cells, #W.MILESTONES)
			local heading = H.rect(tr.shelfBtn)
			local first = H.rect(tr.cells[1])
			ok(top(first) <= heading.b + 0.5 and heading.b - top(first) < 24, "the medals begin right under their heading")
			for i, cell in ipairs(tr.cells) do
				ok(cell.m, "every milestone has its cell")
				if cell:IsShown() then
					all = all + 1
					column:Reveal(cell)
					w:advance(0.6)
					local c, v = H.rect(cell), H.rect(column.scroll)
					ok(c.b >= v.b - 0.5 and top(c) <= top(v) + 0.5, name .. ": medal " .. i .. " whole in view")
				end
			end
			-- (narrow: two rows; the trophy shelf beside the heading has every one, tests/v3_trips/shelf_test.lua)
			eq(all, wide and #W.MILESTONES or 8, name .. ": how many can be seen here")
			for _, row in ipairs({ tr.rows[1], tr.rows[n] }) do
				tr.column:Reveal(row)
				w:advance(0.6)
				local c, v = H.rect(row), H.rect(tr.column.scroll)
				ok(c.b >= v.b - 0.5 and top(c) <= top(v) + 0.5, name .. ": a trip whole in view")
			end
			done(w)
		end
	end)

	test("v3 trips players: no word on the page is cut short, with the longest driver's name too, " .. name, function()
		for _, driver in ipairs({ "Scrolllock", "Scrolllockwarlock-Mirage" }) do
			local w, _, _, tr = rider(3, { wide = wide, driver = driver, stars = 5 })
			local roots = { tr.body }
			if wide then roots[2] = tr.side.holder end
			local n = 0
			for _, root in ipairs(roots) do
				for _, s in ipairs(said(root)) do
					n = n + 1
					ok(s.fs:IsTruncated() ~= true, name .. ": cut short: " .. tostring(s.fs:GetText()))
				end
			end
			ok(n > 30, "the words were found: " .. n)
			local row = tr.rows[1]
			local box = H.rect(row)
			for _, s in ipairs(said(row)) do ok(s.r.b >= box.b - 0.5 and top(s.r) <= top(box) + 0.5, name .. ": in its row: " .. tostring(s.fs:GetText())) end
			done(w)
		end
	end)

	test("v3 trips players: the title stands beside the window's buttons and touches nothing, at the top and scrolled, " .. name, function()
		local w, _, W, tr = rider(11, { wide = wide })
		local win = H.rect(W.UI.state.win)
		for _, y in ipairs({ 0, 90, tr.column.scroll.max }) do
			tr.column.scroll:ScrollTo(y, true)
			w:advance(0.3)
			local t, clip = H.rect(tr.title), H.rect(tr.view)
			ok(H.visible(tr.title), "it stays")
			ok(t.b >= top(clip) - 0.5, "the page scrolls under it, never behind it")
			ok(t.l >= win.l and top(t) <= top(win), "in the window")
			local fold = W.UI.state.phone.fold -- (not there on a small screen)
			for _, b in ipairs({ W.UI.state.gear, W.UI.state.close, H.visible(fold) and fold or nil }) do
				ok(not touch(t, H.rect(b)), "clear of the window's buttons")
			end
		end
		done(w)
	end)
end

test("v3 trips players: a ride that was not paid is neither listed nor counted, and stays saved", function()
	local w, _, W, tr = rider(3)
	W.db.rides[2].unpaid = true
	W.RebuildTotals()
	W.UI.UpdateTrips()
	eq(#tr.rows, 2)
	eq(tr.hCount:GetText(), "2 trips")
	eq(#W.db.rides, 3, "the saved ride is left alone")
	done(w)
end)

test("v3 trips players: the habits stand apart from one another and keep their words when these grow", function()
	local w, _, W, tr = rider(11)
	W.db.rides[1].price = 987650000
	W.RebuildTotals()
	W.UI.UpdateTrips()
	w:advance(1)
	local shown = {}
	for _, habit in ipairs(tr.habits) do if habit:IsShown() then shown[#shown + 1] = habit end end
	ok(#shown >= 2, "the go-to driver and the money spent")
	for i, a in ipairs(shown) do
		for _, fs in ipairs({ a.value, a.label }) do ok(fs:IsTruncated() ~= true, "whole: " .. tostring(fs:GetText())) end
		for j = i + 1, #shown do ok(not touch(H.rect(a), H.rect(shown[j])), i .. " and " .. j .. " apart") end
	end
	done(w)
end)
