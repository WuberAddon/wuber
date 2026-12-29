-- (2.9.1 zhCN x0.6) Driver card chips below the words:
--   When a recycled driver card switches c.below between two different 18 px frames with the same
--   titleText/subText (e.g. from c.rankChip alone to c.belowBox holding the Founder chip + rankChip after a
--   theme switch in zhCN at x0.6), c.belowBox kept its stale Y anchor from an earlier taller card
--   because rowLayout's cache key saw the same height and tostring(frame) while anchored(row.below)
--   was still true. That dropped both chips down onto the next row's title ("Golden Hour").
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

-- a founder with a rank: the Founder chip and the rank chip stand after the name
local function expressDriver(now, extra)
	local d = {
		key = "ana gold", name = "Ana Gold", short = "Ana Gold",
		service = "Gold Express", dest = "Undercity", price = 5000,
		state = "open", team = 3, queue = 0, avgSummon = 45, heard = now,
		badge = "star", rank = 35, creator = true,
	}
	for k, v in pairs(extra or {}) do d[k] = v end
	return d
end

local function rushDriver(now)
	return {
		key = "ana rush", name = "Ana Rush", short = "Ana Rush",
		service = "Golden Hour", dest = "Booty Bay", price = 6700,
		state = "open", team = 3, queue = 0, avgSummon = 40, heard = now,
		badge = "flame", creator = true, wuberHour = true,
	}
end

test("chips_below_zhcn: recycled card belowBox re-anchors cleanly above next row at x0.6 across daylight and colorblind", function()
	withZhMetrics(function(unitW, unitH)
		local w, _, W, Th, CM, group = makeClient(unitW, unitH)
		local now = W.Now and W.Now() or 100
		local row1 = CM.buildCard(group)
		local row2 = CM.buildCard(group)

		-- 1) Prime row1's belowBox on a tall multi-line card so belowBox receives a deep anchor (y ~ -82),
		-- matching a card recycled from Home's cardPool after earlier wrapped rows in the tour.
		Th.SetTheme("arcane_plasma")
		local tall = expressDriver(now, {
			service = "A Very Long Service Name That Wraps Onto Multiple Lines For Pooling",
		})
		CM.fillCard(row1, tall, 0, true)
		CM.fillCard(row2, rushDriver(now), 0, true)
		group:Layout()
		ok(row1.belowBox ~= nil and row1.below == row1.belowBox, "primed row1 must have belowBox anchored")
		local _, _, _, _, primedY = row1.belowBox:GetPoint(1)
		ok(primedY and primedY <= -65, "primed belowBox should sit deeper than a 1-line row, got y=" .. tostring(primedY))

		-- 2) Reuse row1 for Ana Gold ("Gold Express") while the Founder chip is narrow enough (35 px, as on dark themes)
		-- to fit on the name line so only rankChip goes below (row1.below == row1.rankChip, height 18).
		-- row1.belowBox is hidden but retains its stale primedY anchor.
		local d1 = expressDriver(now)
		local d2 = rushDriver(now)
		CM.fillCard(row1, d1, 0, true)
		if row1.royal and row1.royal.chip then row1.royal.chip:SetWidth(35) end
		CM.fillCard(row1, d1, 0, true)
		CM.fillCard(row2, d2, 0, true)
		group:Layout()
		eq(row1.below, row1.rankChip, "when the Founder chip fits on the name line, only rankChip sits in row1.below")
		ok(row1.belowBox:IsShown() == false, "belowBox is hidden while only rankChip sits below")

		-- 3) Switch to Daylight Deluxe then Colorblind Safe: widen the Founder chip to 39 px (the exact zhCN x0.6 width
		-- SetBadge produces in the tour), moving the Founder chip + rankChip into belowBox (same 18 px height, same titleText/subText).
		for _, theme in ipairs({ "daylight_deluxe", "colorblind_safe" }) do
			if Th.Skins and Th.Skins.SetColorblind then Th.Skins.SetColorblind(theme == "colorblind_safe") end
			Th.SetTheme(theme)
			if row1.royal and row1.royal.chip then row1.royal.chip:SetWidth(39) end
			CM.fillCard(row1, d1, 0, true)
			CM.fillCard(row2, d2, 0, true)
			group:Layout()

			eq(row1.below, row1.belowBox, theme .. ": both the Founder and rank chips should sit in belowBox")
			ok(row1.belowBox:IsShown() == true, theme .. ": belowBox must be shown")
			local _, _, _, _, curY = row1.belowBox:GetPoint(1)
			ok(curY and curY > primedY + 5, theme .. ": belowBox kept stale anchor y=" .. tostring(curY) .. " (primed " .. tostring(primedY) .. ")")

			local r1 = rectOf(row1)
			local vr1 = rectOf(row1.royal.chip)
			local rk1 = rectOf(row1.rankChip)
			local t2 = rectOf(row2.title)
			local vr2 = rectOf(row2.royal.chip)

			ok(vr1.b >= r1.b - 0.5, theme .. ": row1 Founder chip must stay inside row1 (chip.b=" .. tostring(vr1.b) .. " row1.b=" .. tostring(r1.b) .. ")")
			ok(rk1.b >= r1.b - 0.5, theme .. ": row1 rankChip must stay inside row1 (chip.b=" .. tostring(rk1.b) .. " row1.b=" .. tostring(r1.b) .. ")")
			eq(overlapArea(vr1, rk1), 0, theme .. ": row1 Founder chip must not overlap row1 rankChip")
			eq(overlapArea(vr1, t2), 0, theme .. ": row1 Founder chip must not overlap row2 title Golden Hour")
			eq(overlapArea(rk1, t2), 0, theme .. ": row1 rankChip must not overlap row2 title Golden Hour")
			eq(overlapArea(rk1, vr2), 0, theme .. ": row1 rankChip must not overlap row2 Founder chip")
		end
		T.clean(w)
	end)
end)

test("chips_below_zhcn: a pooled card clears its stale box when the rank chip goes back to standing alone", function()
	withZhMetrics(function(unitW, unitH)
		local w, _, W, Th, CM, group = makeClient(unitW, unitH)
		local now = W.Now and W.Now() or 100
		local row1 = CM.buildCard(group)
		local row2 = CM.buildCard(group)

		-- The Founder chip is made on a dark theme; then the card is pooled for a driver without one.
		Th.SetTheme("arcane_plasma")
		CM.fillCard(row1, expressDriver(now), 0, true)
		group:Layout()
		CM.fillCard(row1, {
			key = "mia runner", name = "Mia Runner", short = "Mia Runner",
			service = "Mia's Rides", dest = "Orgrimmar", price = 5000,
			state = "open", team = 3, heard = now, badge = "bolt",
		}, 0, true)
		group:Layout()

		-- Switch to Daylight Deluxe meanwhile, then reuse row1 for the founder: both chips go below.
		Th.SetTheme("daylight_deluxe")
		CM.fillCard(row1, expressDriver(now), 0, true)
		CM.fillCard(row2, rushDriver(now), 0, true)
		group:Layout()
		if row1.royal then row1.royal.chip:SetWidth(60) end
		CM.fillCard(row1, expressDriver(now), 0, true)
		CM.fillCard(row2, rushDriver(now), 0, true)
		group:Layout()
		eq(row1.below, row1.belowBox, "both chips sit in belowBox")

		-- Reverse switch: row1 goes from belowBox (height 18) back to rankChip alone (height 18) with same titleText/subText.
		if row1.royal and row1.royal.chip then row1.royal.chip:SetWidth(30) end
		CM.fillCard(row1, expressDriver(now), 0, true)
		CM.fillCard(row2, rushDriver(now), 0, true)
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
