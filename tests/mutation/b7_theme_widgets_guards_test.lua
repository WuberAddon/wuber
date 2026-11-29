-- Mutation run guards for Wuber/Theme/Widgets.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function setupClient()
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W, c.W.Theme
end

-- guards Wuber/Theme/Widgets.lua:73 (cmp ==->~=: pressedOf "line" falls through instead of shading line)
-- guards Wuber/Theme/Widgets.lua:75 (drop statement: pressedOf token lookup leaves string and returns raised)
-- guards Wuber/Theme/Widgets.lua:167 (drop statement: press release tween skips intermediate fill interpolation)
test("mutation b7 theme.widgets: T.Press shades line and token rests on click and eases back on release", function()
	local w, c, _, Th = setupClient()
	local function makePressedButton(restToken, yOff)
		local b = c.env.CreateFrame("Button", nil, c.env.UIParent)
		b:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, yOff)
		b:SetSize(80, 30)
		b:Show()
		local fill = b:CreateTexture(nil, "BACKGROUND")
		fill:SetAllPoints(b)
		fill:SetVertexColor(Th.RGB(restToken))
		local seen = {}
		local origSet = fill.SetVertexColor
		fill.SetVertexColor = function(self, r, g, bl, a)
			seen[#seen + 1] = { r, g, bl, a }
			return origSet(self, r, g, bl, a)
		end
		Th.Press(b, { fill = fill, rest = restToken })
		return b, fill, seen
	end

	local bLine, _, seenLine = makePressedButton("line", 40)
	c:clickOn(bLine)
	ok(#seenLine >= 1, "line button repainted on press")
	local lr, lg, lb = Th.RGB("line")
	local pLine = seenLine[1]
	ok(math.abs(pLine[1] - lr) > 0.01 or math.abs(pLine[2] - lg) > 0.01 or math.abs(pLine[3] - lb) > 0.01,
		"line rest is shaded on press, not unchanged")

	local bMuted, _, seenMuted = makePressedButton("muted", -40)
	c:clickOn(bMuted)
	ok(#seenMuted >= 1, "muted button repainted on press")
	local rr, rg, rb = Th.RGB("raised")
	local mr, mg, mb = Th.RGB("muted")
	local pMuted = seenMuted[1]
	ok(math.abs(pMuted[1] - rr) > 0.01 or math.abs(pMuted[2] - rg) > 0.01 or math.abs(pMuted[3] - rb) > 0.01,
		"muted token resolves via T.C instead of falling back to raised")
	ok(math.abs(pMuted[1] - mr) < 0.08 and math.abs(pMuted[2] - mg) < 0.08 and math.abs(pMuted[3] - mb) < 0.08,
		"muted pressed colour stays near muted, not line")

	local origStep = w.frameStep
	w.frameStep = 0.02
	w:advance(0.5)
	w.frameStep = origStep
	ok(#seenMuted >= 3, "release tween paints intermediate colour(s) before resting")
	T.clean(w)
end)

-- guards Wuber/Theme/Widgets.lua:557 (drop statement: ANCHOR_TOPRIGHT tip placement drops o.r - w)
test("mutation b7 theme.widgets: ANCHOR_TOPRIGHT aligns tooltip right edge with owner right edge", function()
	local w, c, _, Th = setupClient()
	local owner = c.env.CreateFrame("Button", nil, c.env.UIParent)
	owner:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
	owner:SetSize(120, 30)
	owner:Show()
	Th.TipShow(owner, "Title", "Short tip", "ANCHOR_TOPRIGHT")
	local card = c.env.WuberTip
	ok(card and H.visible(card), "tooltip card is shown")
	local orr = H.rect(owner)
	local crr = H.rect(card)
	ok(math.abs((crr.l + crr.w) - (orr.l + orr.w)) < 2, "tooltip right edge aligns with owner right edge")
	Th.TipHide(owner)
	T.clean(w)
end)

-- guards Wuber/Theme/Widgets.lua:844 (return -> nil: litText returns nil on non-violet fill)
test("mutation b7 theme.widgets: Segmented preserves custom onText colour on non-violet fill", function()
	local w, c, _, Th = setupClient()
	local parent = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	parent:SetSize(200, 40)
	local seg = Th.Segmented(parent, {
		{ value = "a", label = "One" },
		{ value = "b", label = "Two" },
	}, "a", function() end, 180, 28)
	seg.onStyle = "primary"
	seg.litFor = function() return "gold" end
	seg.onText = "teal"
	seg:Paint()
	local r, g, b = seg.buttons[1].label:GetTextColor()
	local tr, tg, tb = Th.RGB("teal")
	ok(math.abs(r - tr) < 0.02 and math.abs(g - tg) < 0.02 and math.abs(b - tb) < 0.02,
		"non-violet lit segment uses onText colour")
	T.clean(w)
end)

-- guards Wuber/Theme/Widgets.lua:1173 (drop statement: T.FxFrame skips W.Error when FX helper throws)
test("mutation b7 theme.widgets: T.FxFrame reports W.Error and returns nil when FX helper errors", function()
	local w, c, W, Th = setupClient()
	local errs = {}
	local origErr, origFX = W.Error, W.FX
	W.Error = function(ctx, msg) errs[#errs + 1] = { ctx, msg } end
	W.FX = { Crown = function() error("fx boom") end }
	local res = Th.FxFrame("Crown", c.env.UIParent, 16, 1)
	W.Error, W.FX = origErr, origFX
	eq(res, nil, "FxFrame returns nil on error")
	eq(#errs, 1, "W.Error called once")
	eq(errs[1][1], "FX.Crown", "error context names FX.Crown")
	T.clean(w)
end)

-- guards Wuber/Theme/Widgets.lua:1186 (drop statement: T.Crown fallback skips CreateFrame)
-- guards Wuber/Theme/Widgets.lua:1187 (drop statement: T.Crown fallback skips SetSize)
-- guards Wuber/Theme/Widgets.lua:1188 (drop statement: T.Crown fallback skips T.Icon)
-- guards Wuber/Theme/Widgets.lua:1189 (drop statement: T.Crown fallback skips SetPoint)
-- guards Wuber/Theme/Widgets.lua:1190 (drop statement: T.Crown fallback skips f.plain = true)
-- guards Wuber/Theme/Widgets.lua:1191 (return -> nil: T.Crown fallback returns nil)
test("mutation b7 theme.widgets: T.Crown builds plain gold crown frame when W.FX.Crown is unavailable", function()
	local w, c, W, Th = setupClient()
	local origFX = W.FX
	W.FX = nil
	local f = Th.Crown(c.env.UIParent, 18, 1)
	W.FX = origFX
	ok(f ~= nil, "plain crown frame returned")
	eq(f.plain, true, "plain flag set")
	eq(f:GetWidth(), 18, "crown width matches size")
	eq(f:GetHeight(), 18, "crown height matches size")
	ok(f.icon ~= nil, "crown icon created")
	local p = f.icon:GetPoint(1)
	eq(p, "CENTER", "crown icon centred")
	T.clean(w)
end)

-- guards Wuber/Theme/Widgets.lua:1222 (drop statement: T.DriverBadge fallback skips CreateFrame)
-- guards Wuber/Theme/Widgets.lua:1223 (drop statement: T.DriverBadge fallback skips SetSize)
-- guards Wuber/Theme/Widgets.lua:1224 (drop statement: T.DriverBadge fallback skips T.Circle)
-- guards Wuber/Theme/Widgets.lua:1225 (drop statement: T.DriverBadge fallback skips disc SetPoint)
-- guards Wuber/Theme/Widgets.lua:1226 (drop statement: T.DriverBadge fallback skips T.Icon)
-- guards Wuber/Theme/Widgets.lua:1227 (drop statement: T.DriverBadge fallback skips icon SetPoint)
-- guards Wuber/Theme/Widgets.lua:1228 (drop statement: T.DriverBadge fallback skips f.plain = true)
-- guards Wuber/Theme/Widgets.lua:1229 (return -> nil: T.DriverBadge fallback returns nil)
test("mutation b7 theme.widgets: T.DriverBadge builds plain star token for unknown badge id", function()
	local w, c, W, Th = setupClient()
	local origFX = W.FX
	W.FX = nil
	local f = Th.DriverBadge(c.env.UIParent, "unknown_badge_xyz", 20, true)
	W.FX = origFX
	ok(f ~= nil, "plain badge frame returned")
	eq(f.plain, true, "plain flag set")
	eq(f:GetWidth(), 20, "badge width matches size")
	eq(f:GetHeight(), 20, "badge height matches size")
	ok(f.disc ~= nil, "badge disc created")
	eq(f.disc:GetPoint(1), "CENTER", "badge disc centred")
	ok(f.icon ~= nil, "badge star icon created")
	eq(f.icon:GetPoint(1), "CENTER", "badge icon centred")
	T.clean(w)
end)

-- guards Wuber/Theme/Widgets.lua:1292 (drop statement: T.ShowPioneer skips b:SetKind when kind changes)
test("mutation b7 theme.widgets: T.ShowPioneer repaints existing badge when kind changes", function()
	local w, c, _, Th = setupClient()
	local owner = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local b1 = Th.ShowPioneer(owner, "pio", "rider", 16, owner, false)
	eq(b1.kind, "rider", "initial kind is rider")
	local b2 = Th.ShowPioneer(owner, "pio", "driver", 16, owner, false)
	eq(b2, b1, "reuses existing badge frame")
	eq(b2.kind, "driver", "kind updated to driver")
	eq(b2.tipText, Th.PIONEER.driver.tip, "tooltip updated to driver tip")
	T.clean(w)
end)
