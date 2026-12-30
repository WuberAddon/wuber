-- Regression test for deDE/esES/esMX raid row truncation (Rows.lua layRow):
-- When r.what would be cut short beside the Options button at a given window scale
-- (e.g. deDE " · bat um Beschwörung" at x0.6, x1.15, x1.6; esES/esMX " · pidió una invocación" at x0.6),
-- layRow drops Options to the second line so r.what gets full width without shortening player text
-- or overlapping Options / chips / right text.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local root = T.root or H.root or ((T.dir or "tests"):gsub("/+$", "") .. "/..")
local TL = dofile(root .. "/tools/preview/textlayout.lua")

local function rect(f)
	return { l = f:GetLeft(), r = f:GetRight(), t = f:GetTop(), b = f:GetBottom() }
end

local function apart(a, b)
	return a.r <= b.l + 0.01 or b.r <= a.l + 0.01 or a.t <= b.b + 0.01 or b.t <= a.b + 0.01
end

local function inside(a, b)
	return a.l >= b.l - 0.01 and a.r <= b.r + 0.01 and a.t <= b.t + 0.01 and a.b >= b.b - 0.01
end

local function withMetrics(fn)
	local saved = {
		metrics = H.textMetrics,
		px = TL.PX,
		snap = TL.SNAP,
		sizeSnap = TL.SIZE_SNAP,
		stretch = TL.STRETCH,
	}
	local cfg = { w = 1920, h = 1080, ui = 0.71 }
	local unitH = 768 / cfg.ui
	local unitW = cfg.w / cfg.h * unitH
	H.textMetrics = TL
	TL.PX = cfg.h / unitH
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	TL.STRETCH = 1
	local ran, err = pcall(fn, unitW, unitH, cfg)
	H.textMetrics = saved.metrics
	TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = saved.px, saved.snap, saved.sizeSnap, saved.stretch
	if not ran then error(err, 0) end
end

local function makeRow(unitW, unitH, cfg, locale, scale, wdt)
	local w = T.newWorld({})
	local c = w:addClient("Anita Lift", {
		spot = "Undercity", class = "WARLOCK", money = 100000,
		locale = locale, languageOn = locale ~= nil,
		addons = { "Wuber" }, screenW = unitW, screenH = unitH, physW = cfg.w, physH = cfg.h,
	})
	w:advance(15)
	local W = c.W
	W.db.scale = scale
	if W.Drive and W.Drive.SetScale then W.Drive.SetScale(scale) end
	if W.UI and W.UI.ApplyScale then W.UI.ApplyScale() end
	W.UI.Toggle(true)
	w:advance(1)
	local D = W.Driver
	local parent = (W.UI.state and W.UI.state.win) or c.env.UIParent
	local r = D.Row(parent, wdt or 340)
	r:SetHeight(52)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -10)
	return w, c, W, D, r
end

test("raid_dede: deDE/esES/esMX raid row status fits without truncation across scales", function()
	withMetrics(function(unitW, unitH, cfg)
		local cases = {
			{ locale = "deDE", scales = { 0.6, 0.85, 1.15, 1.6 } },
			{ locale = "esES", scales = { 0.6, 1.6 } },
			{ locale = "esMX", scales = { 0.6, 1.6 } },
		}
		for _, spec in ipairs(cases) do
			for _, scale in ipairs(spec.scales) do
				local w, _, W, D, r = makeRow(unitW, unitH, cfg, spec.locale, scale, 340)
				local expected = W.L["asked for a summon"]
				for pass = 1, 2 do
					D.PaintRaidRow(r, { name = "Dan Rider", asked = 970, state = "queued", tries = 0 }, 1000)
					local tag = spec.locale .. " x" .. tostring(scale) .. " pass " .. pass
					eq(r.what:GetText(), expected, tag .. ": keeps full localized status words")
					ok(not r.what:IsTruncated(), tag .. ": status text must not be cut short")
					eq(r:GetHeight(), 52, tag .. ": raid row keeps 52 px base height")
					local rr = rect(r)
					local nr, wr, rightR, moreR = rect(r.name), rect(r.what), rect(r.right), rect(r.more)
					ok(inside(nr, rr), tag .. ": name inside row")
					ok(inside(wr, rr), tag .. ": what inside row")
					ok(inside(rightR, rr), tag .. ": right inside row")
					ok(inside(moreR, rr), tag .. ": Options inside row")
					ok(apart(wr, moreR), tag .. ": what clear of Options")
					ok(apart(wr, rightR), tag .. ": what clear of right text")
					ok(apart(rightR, moreR), tag .. ": right text clear of Options")
				end
				T.clean(w)
			end
		end
	end)
end)

test("raid_dede: short status that fits beside Options stays unstacked and chips stay clear when stacked", function()
	withMetrics(function(unitW, unitH, cfg)
		-- Yes/no opposite side: a short status that fits beside Options keeps Options centered (y = 0)
		local w1, _, _, D1, r1 = makeRow(unitW, unitH, cfg, nil, 1.0, 340)
		D1.PaintRaidRow(r1, { name = "Dan Rider", asked = 970, state = "queued", tries = 0 }, 1000)
		ok(not r1.what:IsTruncated(), "enUS raid row not truncated")
		local rr, mr = rect(r1), rect(r1.more)
		ok(math.abs((mr.t + mr.b) - (rr.t + rr.b)) < 0.1, "enUS raid row keeps Options centered beside short status")
		ok(apart(rect(r1.what), rect(r1.more)), "enUS what clear of Options")
		T.clean(w1)

		-- Stacked deDE queue row with a chip: chip stays clear of Options and r.what is not truncated
		local w2, _, W2, D2, r2 = makeRow(unitW, unitH, cfg, "deDE", 0.6, 340)
		W2.Drive.GetAppState = function() return "queued" end
		W2.Drive.RideCount = function() return 2 end
		D2.PaintRow(r2, { name = "Dan Rider", state = "lead", source = "public", at = 970 }, 1000)
		ok(not r2.what:IsTruncated(), "deDE lead row status not truncated")
		ok(r2.getapp and r2.getapp:IsShown(), "setup: Next click sends chip shown")
		ok(apart(rect(r2.getapp), rect(r2.more)), "chip clear of Options")
		ok(apart(rect(r2.what), rect(r2.more)), "what clear of Options")
		T.clean(w2)
	end)
end)
