-- (2.6.0, text fit group 6) The driver's status strip (the word, the shard count, the fare, the take) is planned, then placed:
-- Build.lua's statusMeasures (widths from the words alone), planStatus (numbers in, the layout out) and placeStatus (sets what
-- the plan says). The plan is a ladder: row one gives way rung by rung to keep the fare whole beside the take, and the fare takes
-- a row of its own under the strip exactly when no rung holds it. These tests hold the plan to its rules with typed widths
-- (boundary widths, a hidden fare, a fight), then the real strip to the same rules in English and German.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- the plan alone: typed widths
---------------------------------------------------------------------------

local function planner()
	local w = T.newWorld()
	local c = w:addClient("Anita", { spot = "Ratchet", class = "WARLOCK", shards = 20 })
	T.settle(w)
	return w, c.W.Mod("UI.Driver.Build").planStatus
end

-- typed widths: the shard count 36 wide, 60 with its crystal (o.crystal == false: no crystal), "today (16)" 70 and "(16)" 30 (24 at the
-- smallest size), the take 60, 50, 44 and 40 down the sizes, the fare 150 at its own size (159 with the first rung's spare),
-- 120 at its smallest and 90 on two lines
local function widths(room, o)
	o = o or {}
	local m = { strip = 340, wordW = 50, room = room, fuel = o.crystal == false and 36 or 60, crystal = o.crystal == false and 0 or 24,
		rides = { full = 70, short = 30, small = 24 }, gold = { 60, 50, 44, 40 } }
	if o.noShort then m.rides.short, m.rides.small = nil, 56 end
	if o.fare ~= false then m.fare = { w = 150, own = 159, min = 120, two = 90, cut = o.cut } end
	return m
end
-- a plan in a line: crystal, the take's words, its size, the fare's lines, the take on two lines, the fare's own row
local function line(p)
	return table.concat({ p.crystal and "crystal" or "bare", p.rides, tostring(p.gold), tostring(p.fareLines or "-"),
		p.stacked and "stacked" or "flat", p.fareRow and "row" or "strip" }, " ")
end
-- the room the plan leaves the fare in row one
local function fareRoom(m, p)
	return m.room - (m.fuel + 8) + (p.crystal and 0 or m.crystal) - p.take
end

test("f6 status plan 1: the ladder: at each boundary width the strip gives way by one rung, and a pixel more keeps the rung before", function()
	local w, plan = planner()
	eq(type(plan), "function", "Build.planStatus is shared")
	if type(plan) ~= "function" then T.clean(w) return end
	-- { the least room for the rung, the rung }: by the widths above
	local rungs = {
		{ 363, "crystal full 1 1 flat strip" },  -- nothing gives way
		{ 284, "crystal short 1 1 flat strip" }, -- "(16)" for "today (16)"
		{ 274, "crystal short 2 1 flat strip" }, -- the take a size smaller
		{ 268, "crystal short 3 1 flat strip" },
		{ 264, "crystal short 4 1 flat strip" },
		{ 260, "bare short 1 1 flat strip" },    -- the crystal gone, the take its own size again
		{ 250, "bare short 2 1 flat strip" },
		{ 244, "bare short 3 1 flat strip" },
		{ 240, "bare short 4 1 flat strip" },
		{ 210, "bare short 4 2 flat strip" },    -- the fare on two lines
		{ 177, "bare short 4 2 stacked strip" }, -- the take on two lines too
	}
	for i, r in ipairs(rungs) do
		local m = widths(r[1])
		local p = plan(m, nil, false)
		eq(line(p), r[2], "room " .. r[1] .. ": the least room for rung " .. i)
		ok(p.fareW <= fareRoom(m, p), "room " .. r[1] .. ": the fare (" .. tostring(p.fareW) .. ") is no wider than the room the take leaves (" .. fareRoom(m, p) .. ")")
		ok(p.fareW >= (p.fareLines == 2 and m.fare.two or m.fare.min), "room " .. r[1] .. ": the fare has the room its lines need: " .. tostring(p.fareW))
		local below = plan(widths(r[1] - 1), nil, false)
		eq(line(below), rungs[i + 1] and rungs[i + 1][2] or "crystal short 1 1 flat row", "room " .. (r[1] - 1) .. ": a pixel less is the next rung")
	end
	-- no rung holds it: its own row, one line at its own size, and row one keeps only what it must give (the take's "(16)")
	local p = plan(widths(176), nil, false)
	eq(p.fareRow, true, "room 176: no rung holds the fare: its own row")
	eq(p.fareLines, 1, "in its own row: one line")
	eq(p.fareW, 150, "in its own row: as wide as its words")
	T.clean(w)
end)

test("f6 status plan 2: the fare's row follows the widths alone: the same plan whatever the last paint had and however often it is asked, one edge", function()
	local w, plan = planner()
	if type(plan) ~= "function" then eq(type(plan), "function", "Build.planStatus is shared") T.clean(w) return end
	for _, o in ipairs({ {}, { crystal = false }, { noShort = true }, { crystal = false, noShort = true } }) do
		local what = (o.crystal == false and "no crystal" or "crystal") .. (o.noShort and ", no short form" or "")
		local edge
		for room = 0, 420 do
			local m = widths(room, o)
			local fresh = plan(m, nil, false)
			for _, was in ipairs({ false, true }) do
				-- out of a fight the last paint decides nothing: no width can send the fare down and back
				local p = plan(m, { fareRow = was }, false)
				eq(line(p), line(fresh), what .. ", room " .. room .. ", the fare was " .. (was and "in its row" or "in the strip") .. ": the same plan as a fresh strip")
				eq(p.fareW, fresh.fareW, what .. ", room " .. room .. ": the same fare width")
			end
			-- asked again with its own answer, nothing changes
			eq(line(plan(m, fresh, false)), line(fresh), what .. ", room " .. room .. ": asked twice, the same plan")
			-- one edge: from the first room that holds the fare in the strip, every wider room does
			if not fresh.fareRow then edge = edge or room end
			if edge then eq(fresh.fareRow, false, what .. ", room " .. room .. ": wider than the edge (" .. edge .. "), in the strip") end
		end
		ok(edge ~= nil and edge > 0, what .. ": the fare has its own row under " .. tostring(edge) .. " and the strip from there")
		-- crystal or not, the edge is the same: the crystal gives way long before the row does
		if o.crystal == false then
			local with = { noShort = o.noShort }
			eq(plan(widths(edge, with), nil, false).fareRow, false, what .. ": with the crystal the edge is the same (in the strip at " .. edge .. ")")
			eq(plan(widths(edge - 1, with), nil, false).fareRow, true, what .. ": with the crystal the edge is the same (its row at " .. (edge - 1) .. ")")
		end
	end
	T.clean(w)
end)

test("f6 status plan 3: a fight moves nothing, a hidden fare has no row, and words the game drew cut go to their own row", function()
	local w, plan = planner()
	if type(plan) ~= "function" then eq(type(plan), "function", "Build.planStatus is shared") T.clean(w) return end
	for room = 0, 420, 7 do
		-- in a fight the row stays whatever the widths say; the strip is still laid out (squeezed) for the row it has
		eq(plan(widths(room), { fareRow = false }, true).fareRow, false, "a fight, room " .. room .. ": the fare stays in the strip")
		eq(plan(widths(room), { fareRow = true }, true).fareRow, true, "a fight, room " .. room .. ": the fare stays in its row")
		eq(plan(widths(room), nil, true).fareRow, false, "a fight, room " .. room .. ", the first paint: the strip")
		-- a hidden fare (a crew helper's strip): no row out of a fight, whatever the last paint had; no fare width planned
		local hidden = plan(widths(room, { fare = false }), { fareRow = true }, false)
		eq(hidden.fareRow, false, "a hidden fare, room " .. room .. ": the row is given back")
		eq(hidden.fareW, nil, "a hidden fare, room " .. room .. ": no fare width")
		eq(plan(widths(room, { fare = false }), { fareRow = true }, true).fareRow, true, "a hidden fare in a fight, room " .. room .. ": nothing moves until the fight ends")
		-- the game's own answer (the words drawn cut in row one): no rung holds them
		eq(plan(widths(room, { cut = true }), { fareRow = false }, false).fareRow, true, "cut words, room " .. room .. ": their own row")
		eq(plan(widths(room, { cut = true }), { fareRow = false }, true).fareRow, false, "cut words in a fight, room " .. room .. ": nothing moves")
	end
	-- a hidden fare asks nothing of row one: the take keeps its words and its size at every width
	for room = 0, 420, 7 do
		eq(line(plan(widths(room, { fare = false }), nil, false)), "crystal full 1 - flat strip", "a hidden fare, room " .. room .. ": nothing gives way")
	end
	-- with the fare in its own row, row one gives way only as far as its own parts need, by the same ladder
	eq(line(plan(widths(300, { cut = true }), nil, false)), "crystal full 1 1 flat row", "its own row, room for all of row one: nothing gives way")
	eq(line(plan(widths(204, { cut = true }), nil, false)), "crystal full 1 1 flat row", "its own row, the least room for all of row one")
	eq(line(plan(widths(203, { cut = true }), nil, false)), "crystal short 1 1 flat row", "its own row, a pixel short: '(16)' first")
	eq(line(plan(widths(86, { cut = true }), nil, false)), "bare short 4 1 stacked row", "its own row, very narrow: the last rung")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- the real strip, English and German
---------------------------------------------------------------------------

local function strip(locale)
	local w = T.newWorld()
	local opts = { spot = "Ratchet", class = "WARLOCK", shards = 20 }
	if locale then opts.locale, opts.languageOn = locale, true end
	local c = w:addClient("Anita", opts)
	local W = c.W
	local now = { place = "Ratchet", rides = 3, copper = 0 }
	W.Drive.Dest = function() return now.place end
	W.Drive.Today = function() return now.rides, now.copper end
	W.Driver.Today = W.Drive.Today
	T.openDrive(c)
	W.UI.ShowDrive("console")
	w:advance(2)
	-- the place, the price and the day's take (rides, copper) the strip shows from the next paint on
	local function put(place, price, rides, copper)
		now.place, now.rides, now.copper = place, rides, copper
		W.Drive.char().price = price
	end
	-- short: "50s to Ratchet" and an empty day; long: a long place, a long price and a full day
	local function set(long)
		if long then put("Feathermoon Stronghold", 999999999, 9999, 999999999) else put("Ratchet", 5000, 3, 0) end
	end
	set(false)
	W.Driver.RefreshNow()
	return w, c, W.Driver.ui.console, set, put
end
-- the row under the strip, as Draw.lua's drawControls reads it
local function extra(v) return tonumber(v.stripExtra) or 0 end
local function near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.01 end
-- where things stand: the console under the strip, the list under that, the big button's slot, the strip and the fare
local function stands(c, v)
	local D = c.W.Driver
	local function at(f, edge) return ("%.1f"):format(tonumber(f["Get" .. edge](f)) or -1) end
	return table.concat({ "console " .. at(v.up, "Top"), "list " .. at(v.scroll, "Top"), "slot " .. at(v.slot, "Top") .. "/" .. at(v.slot, "Left"),
		"strip " .. at(v.status, "Top"), "fare " .. at(v.fare, "Top") .. "/" .. at(v.fare, "Left"), "dock " .. tostring(D.dockSig) }, ", ")
end

for _, locale in ipairs({ false, "deDE" }) do
	local name = locale or "enUS"

	test("f6 status plan 4: one paint moves the fare to its own row and everything under it, and one paint brings it back (" .. name .. ")", function()
		local w, c, v, set = strip(locale)
		local D = c.W.Driver
		local s = v.status
		eq(extra(v), 0, name .. ": setup: a short fare is in the strip")
		local upTop, stripTop = v.up:GetTop(), s:GetTop()
		ok(v.fare:GetLeft() >= s.fuel:GetRight(), name .. ": in the strip the fare stands after the shard count")
		-- a long fare beside a full day's take: its own row, in the one paint
		set(true)
		D.RefreshNow()
		eq(extra(v), 30, name .. ": the long fare has a row of its own: " .. tostring(v.fare.text.wuberText))
		local one = stands(c, v)
		ok(near(s:GetTop(), stripTop), name .. ": the strip stays where it was")
		ok(near(v.up:GetTop(), upTop - 30), name .. ": the console under it starts lower by the row: " .. tostring(v.up:GetTop()) .. " from " .. tostring(upTop))
		ok(v.fare:GetTop() <= s:GetBottom() + 0.01, name .. ": the fare is under the strip")
		ok(v.fare:GetBottom() >= v.up:GetTop() - 34 - 4 - 0.01, name .. ": and above the strip's rule")
		ok(v.fare.text:IsTruncated() ~= true, name .. ": the fare is whole in its row")
		ok(s.gold:IsTruncated() ~= true and s.rides:IsTruncated() ~= true, name .. ": the take is whole")
		-- nothing was left to a later paint: the console's own ticks and another paint change nothing
		w:advance(3)
		D.RefreshNow()
		eq(stands(c, v), one, name .. ": after more paints everything stands where the one paint put it")
		-- a short fare again: back in the strip, in the one paint
		set(false)
		D.RefreshNow()
		eq(extra(v), 0, name .. ": the short fare is back in the strip: " .. tostring(v.fare.text.wuberText))
		local back = stands(c, v)
		ok(near(v.up:GetTop(), upTop), name .. ": the console is back where it was")
		ok(near(s:GetTop(), stripTop), name .. ": the strip never moved")
		ok(v.fare:GetLeft() >= s.fuel:GetRight() and v.fare:GetBottom() >= s:GetBottom() - 0.01, name .. ": the fare stands after the shard count again")
		w:advance(3)
		D.RefreshNow()
		eq(stands(c, v), back, name .. ": after more paints everything stands where the one paint put it")
		eq(#w.errors, 0, name .. ": no Lua errors")
		T.clean(w)
	end)

	test("f6 status plan 5: a hidden fare gives its row back (" .. name .. ")", function()
		local w, c, v, set = strip(locale)
		local W, D = c.W, c.W.Driver
		-- where a crew helper's console starts (no fare pill), then the driver's again
		local role = W.Drive.Role
		W.Drive.Role = function() return "helper" end
		D.RefreshNow()
		ok(not v.fare:IsShown(), name .. ": setup: a helper's strip has no fare pill")
		local helperTop = v.up:GetTop()
		W.Drive.Role = role
		set(true)
		D.RefreshNow()
		eq(extra(v), 30, name .. ": setup: the driver's long fare has a row of its own")
		-- the window becomes a crew helper's while the fare is in its row
		W.Drive.Role = function() return "helper" end
		D.RefreshNow()
		ok(not v.fare:IsShown(), name .. ": the fare pill is hidden")
		eq(extra(v), 0, name .. ": the hidden fare keeps no row")
		ok(near(v.up:GetTop(), helperTop), name .. ": no gap is left under the strip: " .. tostring(v.up:GetTop()) .. ", a helper's console starts at " .. tostring(helperTop))
		ok(near(v.status:GetTop(), v.up:GetTop() - 2), name .. ": the strip is at the console's top")
		eq(#w.errors, 0, name .. ": no Lua errors")
		T.clean(w)
	end)

	test("f6 status plan 6: a fight moves nothing under the strip; the row follows when the fight ends (" .. name .. ")", function()
		local w, c, v, set = strip(locale)
		local D = c.W.Driver
		local upTop, slotTop = v.up:GetTop(), v.slot:GetTop()
		-- the fare grows long in a fight: it stays in the strip (squeezed), nothing under the strip moves
		w:enterCombat(c)
		set(true)
		D.RefreshNow()
		eq(extra(v), 0, name .. ": in a fight the long fare stays in the strip")
		ok(near(v.up:GetTop(), upTop), name .. ": in a fight the console does not move")
		ok(near(v.slot:GetTop(), slotTop), name .. ": in a fight the big button's slot does not move")
		w:leaveCombat(c)
		D.RefreshNow()
		eq(extra(v), 30, name .. ": after the fight the long fare takes its row")
		ok(near(v.slot:GetTop(), slotTop - 30), name .. ": and the slot moves with the rows")
		-- and the other way: the fare gets short in a fight, the row stays until the fight ends
		w:enterCombat(c)
		set(false)
		D.RefreshNow()
		eq(extra(v), 30, name .. ": in a fight the short fare keeps its row")
		ok(near(v.slot:GetTop(), slotTop - 30), name .. ": in a fight the slot does not move back")
		w:leaveCombat(c)
		D.RefreshNow()
		eq(extra(v), 0, name .. ": after the fight the short fare is back in the strip")
		ok(near(v.slot:GetTop(), slotTop), name .. ": and the slot is back")
		eq(#w.errors, 0, name .. ": no Lua errors")
		T.clean(w)
	end)

	test("f6 status plan 7: the widths come from the words alone: a strip laid out twice, or after another layout, measures the same (" .. name .. ")", function()
		local w, c, v, set, put = strip(locale)
		local D = c.W.Driver
		local s = v.status
		local function look()
			return table.concat({ "take " .. tostring(s.gold.wuberPx), "rides '" .. tostring(s.rides:GetText()) .. "' " .. tostring(s.rides.wuberPx),
				"fare " .. tostring(v.fare.text.wuberLines or 1) .. " line(s) " .. tostring(v.fare:GetWidth()), "row " .. extra(v),
				s.stacked and "stacked" or "flat" }, ", ")
		end
		-- every mix of a long or short place, price and take: the layout after a paint is the same whichever layout stood before
		local cases = {}
		for _, place in ipairs({ "Ratchet", "Thunder Bluff", "Feathermoon Stronghold" }) do
			for _, price in ipairs({ 5000, 999999999 }) do
				for _, take in ipairs({ { 3, 0 }, { 16, 46055 }, { 9999, 999999999 } }) do cases[#cases + 1] = { place, price, take } end
			end
		end
		local function paint(k)
			put(k[1], k[2], k[3][1], k[3][2])
			D.RefreshNow()
			return look()
		end
		for i, k in ipairs(cases) do
			local what = name .. ": " .. k[1] .. ", price " .. k[2] .. ", take " .. k[3][2]
			-- from the roomiest layout, then from the tightest: the same strip, row and all
			set(false) D.RefreshNow()
			local fromShort = paint(k)
			eq(paint(k), fromShort, what .. ": painted twice, the same strip")
			local rowShort = extra(v)
			set(true) D.RefreshNow()
			local fromLong = paint(k)
			eq(paint(k), fromLong, what .. ": painted twice after the long one, the same strip")
			eq(fromLong, fromShort, what .. ": the same strip whatever stood before")
			eq(extra(v), rowShort, what .. ": the same row whatever stood before")
			ok(v.fare.text:IsTruncated() ~= true, what .. ": the fare is not cut: " .. tostring(v.fare.text:GetText()))
			ok(s.gold:IsTruncated() ~= true, what .. ": the take is not cut")
		end
		eq(#w.errors, 0, name .. ": no Lua errors")
		T.clean(w)
	end)
end
