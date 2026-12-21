-- Speed & memory proof for Many Drivers (Design 2):
--   Seeds 80 open drivers in Orgrimmar + 3 other places, runs 200 refreshes
--   (including open place, expand, collapse, back), and asserts fast refresh
--   and bounded memory / pool size (no growth over a long session).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function seed80(env)
	local now = env.GetTime()
	local map = {}
	for i = 1, 77 do
		local key = string.format("org%02d", i)
		map[key] = {
			name = string.format("Orgdrv%02d", i),
			key = key,
			dest = "Orgrimmar",
			price = (i == 1) and 100000 or (5000 + (i % 10) * 500),
			wuberHour = (i == 1),
			state = "open",
			team = 3,
			service = "Orgrimmar Express",
			heard = now,
			avgSummon = 35 + (i % 20),
			queue = i % 3,
			seats = 4,
		}
	end
	local others = { "Undercity", "Thunder Bluff", "Ratchet" }
	for j = 1, 3 do
		local key = string.format("oth%02d", j)
		map[key] = {
			name = string.format("Othdrv%02d", j),
			key = key,
			dest = others[j],
			price = 6000 + j * 1000,
			state = "open",
			team = 3,
			service = others[j] .. " Ride",
			heard = now,
			avgSummon = 45 + j * 10,
			queue = 0,
			seats = 4,
		}
	end
	return map
end

test("many_drivers_perf: 80 drivers x 200 refreshes (open/expand/collapse/back) keeps bounded pools and memory", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {
		spot = "Orgrimmar",
		screenW = 1920,
		screenH = 1080,
		saved = { Wuber = { coach = true, advanced = true, suggestions = false, groupFinder = false, stowOff = true, flightMapCard = false, newsCard = false, weeklyRecap = false, tipsOn = false, whatsNewSeen = "9.9.9" } },
	})
	T.settle(w)
	local W, UI = r.W, r.W.UI
	W.MANY_DRIVERS_ON = true
	W.Usual = function() return nil end
	W.ForYou = function() return {} end
	W.drivers = seed80(r.env)

	UI.Toggle(true)
	w:advance(3)
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if UI.Fold and UI.Fold.Apply then UI.Fold.Apply() end
	w:advance(2)
	UI.Show("home")
	w:advance(2)
	UI.RefreshNow()
	w:advance(1)

	local Kit = W.Mod("UI.Kit")
	local kui = Kit and Kit.ui
	local s = UI.state and UI.state.screens and UI.state.screens.home
	ok(kui ~= nil and s ~= nil, "home UI and Kit.ui exist")

	-- Warm up one full open/expand/collapse/back cycle so pools reach steady state
	local function scrollToToggle()
		local sm = kui.scrollMax or 0
		local pos = math.min(sm, 180)
		if pos > 0 and s.content and s.clip then
			kui.scroll = pos
			kui.scrollTarget = pos
			s.content:ClearAllPoints()
			s.content:SetPoint("TOPLEFT", s.clip, "TOPLEFT", 0, pos)
		end
	end

	local function doCycle()
		local pRow = s.placeRows and s.placeRows.rows and s.placeRows.rows[1]
		if pRow and pRow:IsShown() then r:clickOn(pRow) end
		UI.RefreshNow()
		if s.toggleRow and s.toggleRow:IsShown() then scrollToToggle(); r:clickOn(s.toggleRow) end
		UI.RefreshNow()
		if s.toggleRow and s.toggleRow:IsShown() then scrollToToggle(); r:clickOn(s.toggleRow) end
		UI.RefreshNow()
		if s.back and s.back:IsShown() then r:clickOn(s.back) end
		UI.RefreshNow()
	end

	doCycle()
	collectgarbage("collect")
	collectgarbage("collect")
	local memStart = collectgarbage("count")
	local placeCap = #(kui.placePool or {})
	local compactCap = #(kui.compactPool or {})

	local t0 = os.clock()
	for i = 1, 200 do
		if i % 25 == 0 then
			doCycle()
		else
			UI.RefreshNow()
		end
	end
	local elapsed = os.clock() - t0

	collectgarbage("collect")
	collectgarbage("collect")
	local memEnd = collectgarbage("count")
	local memGrowth = memEnd - memStart
	local placeCapEnd = #(kui.placePool or {})
	local compactCapEnd = #(kui.compactPool or {})

	print(string.format("many_drivers_perf: 200 refreshes in %.3fs, mem %.1fKB -> %.1fKB (delta %.1fKB), placePool %d->%d, compactPool %d->%d",
		elapsed, memStart, memEnd, memGrowth, placeCap, placeCapEnd, compactCap, compactCapEnd))

	eq(placeCapEnd, placeCap, "placePool size did not grow over 200 refreshes")
	eq(compactCapEnd, compactCap, "compactPool size did not grow over 200 refreshes")
	ok(placeCapEnd <= 16, "placePool bounded (<= 16, got " .. placeCapEnd .. ")")
	ok(compactCapEnd <= 100, "compactPool bounded (<= 100, got " .. compactCapEnd .. ")")
	ok(memGrowth <= 512, "memory growth bounded (<= 512KB, got " .. string.format("%.1fKB", memGrowth) .. ")")
	ok(elapsed <= 10.0, "200 refreshes fast (<= 10s wall, got " .. string.format("%.3fs", elapsed) .. ")")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
