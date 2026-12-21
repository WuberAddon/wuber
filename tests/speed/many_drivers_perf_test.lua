-- Speed & memory proof for Many Drivers (Design 2 + Virtualization):
--   Seeds 80 open drivers (77 in Orgrimmar + 3 other places), runs 200 refreshes
--   (including open place, scroll through virtualized window, back), and asserts
--   compactPool <= 24, placePool <= 16, bounded memory, and fast refresh.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function seedN(env, orgN)
	local now = env.GetTime()
	local map = {}
	for i = 1, orgN do
		local key = string.format("org%03d", i)
		map[key] = {
			name = string.format("Orgdrv%03d", i),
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
			rank = (i <= 5) and 5000 or nil,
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

test("many_drivers_perf: 80 drivers virtualized x 200 refreshes keeps compactPool <= 24 and bounded memory", function()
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
	W.drivers = seedN(r.env, 77)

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
	local HomeMod = W.Mod("UI.Rider.Home")
	local kui = Kit and Kit.ui
	local s = UI.state and UI.state.screens and UI.state.screens.home
	ok(kui ~= nil and s ~= nil and HomeMod ~= nil, "home UI, Kit.ui, and HomeMod exist")

	local function scrollTo(pos)
		local sm = kui.scrollMax or 0
		local clamped = math.max(0, math.min(sm, pos))
		kui.scroll = clamped
		kui.scrollTarget = clamped
		s.content:ClearAllPoints()
		s.content:SetPoint("TOPLEFT", s.clip, "TOPLEFT", 0, clamped)
		HomeMod.homeFrame(s, 0.016)
	end

	local function totalCompactFrames()
		return #(kui.compactPool or {}) + #(s.compactRows and s.compactRows.rows or {})
	end

	local function doCycle()
		local pRow = s.placeRows and s.placeRows.rows and s.placeRows.rows[1]
		if pRow and pRow:IsShown() then r:clickOn(pRow) end
		UI.RefreshNow()
		scrollTo(800)
		local midIdx = s.compactFirst or 0
		ok(midIdx > 10, "virtualized window advanced on scroll (compactFirst=" .. tostring(midIdx) .. ")")
		scrollTo(kui.scrollMax or 2400)
		local endIdx = s.compactLast or 0
		eq(endIdx, 77, "virtualized window reached driver 77 at bottom")
		scrollTo(0)
		if s.back and s.back:IsShown() then r:clickOn(s.back) end
		UI.RefreshNow()
	end

	doCycle()
	collectgarbage("collect")
	collectgarbage("collect")
	local memStart = collectgarbage("count")
	local placeCap = #(kui.placePool or {})
	local compactCap = totalCompactFrames()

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
	local compactCapEnd = totalCompactFrames()

	print(string.format("many_drivers_perf: 200 refreshes in %.3fs, mem %.1fKB -> %.1fKB (delta %.1fKB), placePool %d->%d, compactPool %d->%d",
		elapsed, memStart, memEnd, memGrowth, placeCap, placeCapEnd, compactCap, compactCapEnd))

	eq(placeCapEnd, placeCap, "placePool size did not grow over 200 refreshes")
	eq(compactCapEnd, compactCap, "compactPool size did not grow over 200 refreshes")
	ok(placeCapEnd <= 16, "placePool bounded (<= 16, got " .. placeCapEnd .. ")")
	ok(#(kui.compactPool or {}) <= 24, "compactPool bounded (<= 24, got " .. #(kui.compactPool or {}) .. ")")
	ok(compactCapEnd <= 24, "total compact frames bounded (<= 24, got " .. compactCapEnd .. ")")
	ok(memGrowth <= 512, "memory growth bounded (<= 512KB, got " .. string.format("%.1fKB", memGrowth) .. ")")
	ok(elapsed <= 10.0, "200 refreshes fast (<= 10s wall, got " .. string.format("%.3fs", elapsed) .. ")")

	-- Also verify 200 drivers stays <= 24 frames even after scrolling through the entire list
	W.drivers = seedN(r.env, 197)
	UI.RefreshNow()
	local pRow = s.placeRows and s.placeRows.rows and s.placeRows.rows[1]
	if pRow and pRow:IsShown() then r:clickOn(pRow) end
	UI.RefreshNow()
	local maxPos = kui.scrollMax or 0
	for p = 0, maxPos, 300 do scrollTo(p) end
	scrollTo(maxPos)
	local total200 = totalCompactFrames()
	ok(total200 <= 24, "200 drivers virtualized compact frames <= 24 (got " .. total200 .. ")")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
