-- Tests of Theme.Tokens (round 9, S12: secondary text a notch larger and brighter, in the tokens;
-- disabled button text readable). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- WCAG contrast of two { r, g, b } colours (0..1)
local function lum(c)
	local function ch(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * ch(c[1]) + 0.7152 * ch(c[2]) + 0.0722 * ch(c[3])
end
local function contrast(a, b)
	local x, y = lum(a), lum(b)
	if x < y then x, y = y, x end
	return (x + 0.05) / (y + 0.05)
end

test("Theme.Tokens: nothing is drawn under 11, sizes on the scale stay as asked, T.READABLE adds nothing (design 3)", function()
	local W, w = T.contract("Theme.Tokens", "tests/theme/tokens_test.lua", {
		["W.Theme"] = "table", ["T.SIZE"] = "table", ["T.C"] = "table", ["T.RGB"] = "function", ["T.Text"] = "function",
		["T.SetFont"] = "function", ["T.MeasureText"] = "function", ["T.Fit"] = "function", ["T.READABLE"] = "table",
		["T.DrawnSize"] = "function", ["T.Card"] = "function",
	})
	local Th = W.Theme
	eq(Th.DrawnSize(9), 11, "9 px is drawn at the floor, 11")
	eq(Th.DrawnSize(10), 11, "10 px is drawn at the floor, 11")
	eq(Th.DrawnSize(11), 11, "11 px as asked")
	eq(Th.DrawnSize("caption"), 11, "caption is 11")
	eq(Th.DrawnSize("small"), 12, "small is sub, 12")
	eq(Th.DrawnSize("sub"), 12, "sub is 12")
	eq(Th.DrawnSize("body"), 14, "body is 14")
	eq(Th.DrawnSize(17), 17, "headings as asked")
	eq(Th.DrawnSize("hero"), 40, "hero is 40")
	ok(type(Th.READABLE) == "table", "T.READABLE is still there")
	eq(Th.READABLE.under, 11, "T.READABLE.under is the floor")
	local env = w.clients[1].env
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	local fs = Th.Text(f, 10, "muted", "LEFT", "regular")
	local _, px = fs:GetFont()
	eq(px, 11, "a 10 px muted label is drawn at 11 (the floor)")
	-- fitting never goes under the floor
	local long = Th.Text(f, "caption", "muted", "LEFT", "regular")
	long:SetWidth(60)
	long:SetText("Gold per open hour, by hour of day, hollow bars are still counting")
	local _, lp = long:GetFont()
	ok(lp >= 11, "a long label never fits by drawing under 11 (got " .. tostring(lp) .. ")")
	-- measuring matches drawing: a 10 px string measures as 11 px text
	ok(math.abs(Th.MeasureText("Hello there", 10) - Th.MeasureText("Hello there", 11)) < 0.01, "measured at the drawn size")
	T.clean(w)
end)

test("Theme.Tokens: secondary text is brighter and a disabled button's label is readable on its card (S12)", function()
	local W, w = T.contract("Theme.Tokens", "tests/theme/tokens_test.lua", {})
	local Th = W.Theme
	local card = Th.C.card
	ok(contrast(Th.C.muted, card) >= 6.5, ("muted on a card: contrast %.2f (want 6.5 or more)"):format(contrast(Th.C.muted, card)))
	ok(lum(Th.C.muted) > lum(Th.Hex("9A93B8")), "muted is brighter than 2.3.0's 9A93B8")
	-- a disabled pill (Pause while closed): its label colour against its fill
	local env = w.clients[1].env
	local b = Th.Pill(env.UIParent, "Pause", "dark", 120, 40)
	b:SetActive(false)
	local r, g, bl = b.label:GetTextColor()
	local c = contrast({ r, g, bl }, card)
	ok(c >= 4.5, ("disabled label on its card: contrast %.2f (want 4.5 or more)"):format(c))
	ok(c < contrast(Th.C.white, card) * 0.6, "still clearly quieter than an active label")
	T.clean(w)
end)

-- Switching theme paints the registered backdrops (and runs the OnTheme repaints) in the order they were
-- registered, not in the order of the frames' memory addresses: a backdrop makes its fill texture the first time
-- it is painted, so address order gave two runs of the same test different widget lists (and a different digest).
test("Theme.Tokens: a theme switch paints backdrops and repaints in registration order, not address order", function()
	local W, w = T.contract("Theme.Tokens", "tests/theme/tokens_test.lua", { ["W.Theme"] = "table" })
	local Th = W.Theme
	local env = w.clients[1].env
	Th.ApplyTheme(Th.DEFAULT_THEME, true)
	local made, order, calls = {}, {}, {}
	-- the owners are held here: Th.OnTheme keeps them weakly, so a garbage collection during the test (more likely
	-- since the language files load) would drop unreferenced ones and their repaints
	local owners = {}
	local N = 60
	for i = 1, N do
		local f = env.CreateFrame("Frame", nil, env.UIParent)
		local mk = f.CreateTexture
		f.CreateTexture = function(self, ...) made[#made + 1] = i return mk(self, ...) end
		Th.RegisterBackdrop(f)
		local o = {}
		owners[i] = o
		Th.OnTheme(o, function() calls[#calls + 1] = i end)
		order[i] = i
	end
	Th.ApplyTheme("ember", true)
	eq(#made, N, "every backdrop made its fill once")
	eq(#calls, N, "every repaint ran once")
	for i = 1, N do
		eq(made[i], i, "fill " .. i .. " was made in registration order")
		eq(calls[i], i, "repaint " .. i .. " ran in registration order")
	end
	Th.ApplyTheme(Th.DEFAULT_THEME, true)
	T.clean(w)
end)

test("Theme.Tokens: rotated icons (radar, back) are standalone TGAs, not in T.ATLAS", function()
	local W, w = T.contract("Theme.Tokens", "tests/theme/tokens_test.lua", { ["W.Theme"] = "table" })
	local Th = W.Theme
	eq(Th.ATLAS.radar, nil, "radar must not be in T.ATLAS (SetRotation overwrites SetTexCoord)")
	eq(Th.ATLAS.back, nil, "back must not be in T.ATLAS (SetRotation overwrites SetTexCoord)")
	local env = w.clients[1].env
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	for _, name in ipairs({ "radar", "back" }) do
		local tex = Th.Icon(f, name, 16)
		local p = tex:GetTextureFilePath() or ""
		eq(p:sub(-#name), name, name .. " uses standalone TGA, got " .. p)
		local l, r, t, b = tex:GetTexCoord()
		eq(l, 0, name .. " texCoord left")
		eq(r, 1, name .. " texCoord right")
		eq(t, 0, name .. " texCoord top")
		eq(b, 1, name .. " texCoord bottom")
	end
	T.clean(w)
end)

test("Theme.Tokens: T.SetIcon returns SetTexture boolean on both atlas and standalone paths", function()
	local W, w = T.contract("Theme.Tokens", "tests/theme/tokens_test.lua", { ["W.Theme"] = "table" })
	local Th = W.Theme
	local env = w.clients[1].env
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	local tex = f:CreateTexture(nil, "ARTWORK")
	eq(Th.SetIcon(tex, "coin"), true, "atlas icon returns true when SetTexture succeeds")
	eq(Th.SetIcon(tex, "radar"), true, "standalone icon returns true when SetTexture succeeds")
	local failTex = { SetTexture = function() return false end, SetTexCoord = function() end }
	eq(Th.SetIcon(failTex, "coin"), false, "atlas icon returns false when SetTexture returns false")
	eq(Th.SetIcon(failTex, "radar"), false, "standalone icon returns false when SetTexture returns false")
	T.clean(w)
end)

test("Theme.Tokens: T.Fit and realFit step only to distinct snapped sizes with no redundant SetFont calls", function()
	local W, w = T.contract("Theme.Tokens", "tests/theme/tokens_test.lua", { ["W.Theme"] = "table", ["T.Fit"] = "function" })
	local Th = W.Theme
	local env = w.clients[1].env
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetSize(80, 30)
	local fs = Th.Text(f, 17, "text", "LEFT", "regular")
	fs:SetPoint("LEFT", f, "LEFT", 0, 0)
	fs:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	local fontCalls, seenSizes = 0, {}
	local origSetFont = fs.SetFont
	fs.SetFont = function(self, path, sz, flags)
		fontCalls = fontCalls + 1
		seenSizes[#seenSizes + 1] = sz
		return origSetFont(self, path, sz, flags)
	end
	-- Force realFit path via IsTruncated returning true until size <= 14
	fs.IsTruncated = function(self)
		local _, sz = self:GetFont()
		return (sz or 17) > 14
	end
	fontCalls = 0
	seenSizes = {}
	fs:SetText("A moderately long label")
	ok(fontCalls <= 3, "SetFont called at most once per distinct snapped step, got " .. fontCalls)
	local _, finalPx = fs:GetFont()
	eq(finalPx, 14, "final snapped size matches 14")
	T.clean(w)
end)
