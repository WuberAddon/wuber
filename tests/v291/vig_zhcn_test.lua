-- (2.9.1 zhCN x0.6) VIG driver card chips below the words:
--   When a recycled driver card switches c.below between two different 18 px frames with the same
--   titleText/subText (e.g. from c.rankChip alone to c.belowBox holding vig.chip + rankChip after a
--   theme switch in zhCN at x0.6), c.belowBox kept its stale Y anchor from an earlier taller card
--   because rowLayout's cache key saw the same height and tostring(frame) while anchored(row.below)
--   was still true. That dropped vig.chip and rankChip down onto the next row's title ("Golden Hour").
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function rectOf(f)
	local r = f and H.rect(f)
	return r
end

local function overlapArea(a, b)
	if not (a and b) then return 0 end
	local ar, at = a.l + a.w, a.b + a.h
	local br, bt = b.l + b.w, b.b + b.h
	local x = math.min(ar, br) - math.max(a.l, b.l)
	local y = math.min(at, bt) - math.max(a.b, b.b)
	if x <= 0.5 or y <= 0.5 then return 0 end
	return x * y
end

local function withZhMetrics(fn)
	local root = T.dir .. "/.."
	local TL = dofile(root .. "/tools/preview/textlayout.lua")
	local prevMetrics = H.textMetrics
	local prevPX, prevSnap, prevSizeSnap = TL.PX, TL.SNAP, TL.SIZE_SNAP
	local unitH = 768 / 0.71
	local unitW = 1920 / 1080 * unitH
	H.textMetrics = TL
	TL.PX = 1080 / unitH
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	TL.LF.installCaseModel()
	local okRun, err = pcall(fn, unitW, unitH, TL)
	TL.LF.removeCaseModel()
	TL.PX, TL.SNAP, TL.SIZE_SNAP = prevPX, prevSnap, prevSizeSnap
	H.textMetrics = prevMetrics
	if not okRun then error(err, 0) end
end

local function makeClient(unitW, unitH)
	local w = T.newWorld()
	local r = w:addClient("Anita Lift", {
		spot = "Undercity", class = "WARLOCK", money = 100000,
		locale = "zhCN", languageOn = true,
		screenW = unitW, screenH = unitH, physW = 1920, physH = 1080,
	})
	w:advance(15)
	local W = r.W
	W.db.coach = true
	W.db.scale = 0.6
	if W.UI and type(W.UI.Toggle) == "function" then W.UI.Toggle(true) end
	w:advance(1)
	if W.UI and type(W.UI.ApplyScale) == "function" then W.UI.ApplyScale() end
	local Th = W.Theme
	local CM = W.Mod("UI.Rider.Cards")
	local host = r.env.CreateFrame("Frame", nil, W.UI.state.win)
	host:SetSize(360, 500)
	host:SetPoint("TOPLEFT", W.UI.state.win, "TOPLEFT", 0, 0)
	local group = Th.FlatCard(Th.RowGroup(host, 324))
	group:SetPoint("TOPLEFT", host, "TOPLEFT", 18, -18)
	return w, r, W, Th, CM, group
end

local function vigGoldDriver(now, extra)
	local d = {
		key = "vig gold", name = "Vig Gold", short = "Vig Gold",
		service = "Gold Express", dest = "Undercity", price = 5000,
		state = "open", team = 3, queue = 0, avgSummon = 45, heard = now,
		badge = "star", rank = 35, vig = true,
	}
	for k, v in pairs(extra or {}) do d[k] = v end
	return d
end

local function vigRushDriver(now)
	return {
		key = "vig rush", name = "Vig Rush", short = "Vig Rush",
		service = "Golden Hour", dest = "Booty Bay", price = 6700,
		state = "open", team = 3, queue = 0, avgSummon = 40, heard = now,
		badge = "flame", vig = true, wuberHour = true,
	}
end

test("vig_zhcn: recycled VIG card belowBox re-anchors cleanly above next row at x0.6 across daylight and colorblind", function()
	withZhMetrics(function(unitW, unitH)
		local w, _, W, Th, CM, group = makeClient(unitW, unitH)
		local now = W.Now and W.Now() or 100
		local row1 = CM.buildCard(group)
		local row2 = CM.buildCard(group)

		-- 1) Prime row1's belowBox on a tall multi-line card so belowBox receives a deep anchor (y ~ -82),
		-- matching a card recycled from Home's cardPool after earlier wrapped rows in the tour.
		Th.SetTheme("arcane_plasma")
		local tall = vigGoldDriver(now, {
			service = "A Very Long Service Name That Wraps Onto Multiple Lines For Pooling",
			creator = true,
		})
		CM.fillCard(row1, tall, 0, true)
		CM.fillCard(row2, vigRushDriver(now), 0, true)
		group:Layout()
		ok(row1.belowBox ~= nil and row1.below == row1.belowBox, "primed row1 must have belowBox anchored")
		local _, _, _, _, primedY = row1.belowBox:GetPoint(1)
		ok(primedY and primedY <= -65, "primed belowBox should sit deeper than a 1-line row, got y=" .. tostring(primedY))

		-- 2) Reuse row1 for vig gold ("Gold Express") while vig.chip is narrow enough (35 px, as on dark themes)
		-- to fit on the name line so only rankChip goes below (row1.below == row1.rankChip, height 18).
		-- row1.belowBox is hidden but retains its stale primedY anchor.
		local d1 = vigGoldDriver(now)
		local d2 = vigRushDriver(now)
		CM.fillCard(row1, d1, 0, true)
		if row1.vig and row1.vig.chip then row1.vig.chip:SetWidth(35) end
		CM.fillCard(row1, d1, 0, true)
		CM.fillCard(row2, d2, 0, true)
		group:Layout()
		eq(row1.below, row1.rankChip, "when vchip fits on the name line, only rankChip sits in row1.below")
		ok(row1.belowBox:IsShown() == false, "belowBox is hidden while only rankChip sits below")

		-- 3) Switch to Daylight Deluxe then Colorblind Safe: widen vchip to 39 px (the exact zhCN x0.6 width
		-- SetBadge produces in the tour), moving vchip + rankChip into belowBox (same 18 px height, same titleText/subText).
		for _, theme in ipairs({ "daylight_deluxe", "colorblind_safe" }) do
			if Th.Skins and Th.Skins.SetColorblind then Th.Skins.SetColorblind(theme == "colorblind_safe") end
			Th.SetTheme(theme)
			if row1.vig and row1.vig.chip then row1.vig.chip:SetWidth(39) end
			CM.fillCard(row1, d1, 0, true)
			CM.fillCard(row2, d2, 0, true)
			group:Layout()

			eq(row1.below, row1.belowBox, theme .. ": both VIG and rank chips should sit in belowBox")
			ok(row1.belowBox:IsShown() == true, theme .. ": belowBox must be shown")
			local _, _, _, _, curY = row1.belowBox:GetPoint(1)
			ok(curY and curY > primedY + 5, theme .. ": belowBox kept stale anchor y=" .. tostring(curY) .. " (primed " .. tostring(primedY) .. ")")

			local r1 = rectOf(row1)
			local vr1 = rectOf(row1.vig.chip)
			local rk1 = rectOf(row1.rankChip)
			local t2 = rectOf(row2.title)
			local vr2 = rectOf(row2.vig.chip)

			ok(vr1.b >= r1.b - 0.5, theme .. ": row1 vig.chip must stay inside row1 (chip.b=" .. tostring(vr1.b) .. " row1.b=" .. tostring(r1.b) .. ")")
			ok(rk1.b >= r1.b - 0.5, theme .. ": row1 rankChip must stay inside row1 (chip.b=" .. tostring(rk1.b) .. " row1.b=" .. tostring(r1.b) .. ")")
			eq(overlapArea(vr1, rk1), 0, theme .. ": row1 vig.chip must not overlap row1 rankChip")
			eq(overlapArea(vr1, t2), 0, theme .. ": row1 vig.chip must not overlap row2 title Golden Hour")
			eq(overlapArea(rk1, t2), 0, theme .. ": row1 rankChip must not overlap row2 title Golden Hour")
			eq(overlapArea(rk1, vr2), 0, theme .. ": row1 rankChip must not overlap row2 vig.chip")
		end
		T.clean(w)
	end)
end)

test("vig_zhcn: pooled dark VIG card updates chip token before cardMarks on daylight and clears stale below on reverse switch", function()
	withZhMetrics(function(unitW, unitH)
		local w, _, W, Th, CM, group = makeClient(unitW, unitH)
		local now = W.Now and W.Now() or 100
		local row1 = CM.buildCard(group)
		local row2 = CM.buildCard(group)

		-- Create vig.chip on dark theme, then turn VIG off so OnTheme skips this card while pooled.
		Th.SetTheme("arcane_plasma")
		CM.fillCard(row1, vigGoldDriver(now), 0, true)
		group:Layout()
		eq(row1.vig.chipTok, "amber", "dark theme VIG chip starts amber")
		CM.fillCard(row1, {
			key = "mia runner", name = "Mia Runner", short = "Mia Runner",
			service = "Mia's Rides", dest = "Orgrimmar", price = 5000,
			state = "open", team = 3, heard = now, badge = "bolt",
		}, 0, true)
		group:Layout()

		-- Switch to Daylight Deluxe while row1 is non-VIG, then reuse row1 for a VIG driver.
		Th.SetTheme("daylight_deluxe")
		CM.fillCard(row1, vigGoldDriver(now), 0, true)
		CM.fillCard(row2, vigRushDriver(now), 0, true)
		group:Layout()
		eq(row1.vig.chipTok, "goldPress", "light theme VIG chip token updates to goldPress on fillCard")

		-- Reverse switch: row1 goes from belowBox (height 18) back to rankChip alone (height 18) with same titleText/subText.
		if row1.vig and row1.vig.chip then row1.vig.chip:SetWidth(30) end
		CM.fillCard(row1, vigGoldDriver(now), 0, true)
		CM.fillCard(row2, vigRushDriver(now), 0, true)
		group:Layout()
		eq(row1.below, row1.rankChip, "reverse switch places rankChip alone in row1.below")
		local r1 = rectOf(row1)
		local rk1 = rectOf(row1.rankChip)
		local t2 = rectOf(row2.title)
		ok(rk1.b >= r1.b - 0.5, "rankChip stays inside row1 after reverse switch")
		eq(overlapArea(rk1, t2), 0, "rankChip does not overlap row2 title after reverse switch")
		T.clean(w)
	end)
end)
