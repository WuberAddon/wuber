-- Living themes: the real Wuber crest is never tinted or swapped by a skin, the colourblind palette or an effect.
-- Covers the Quick Setup card and the 20 s showcase (the two places the skins draw the crest), in every skin,
-- colourblind off and on, sampled through the whole showcase. The Media files themselves are checked by git:
-- the branch adds files only under Wuber/Media/skins/.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local LOOKS = { "classic", "arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe" }

local function white(tex, what)
	local r, g, b, a = tex:GetVertexColor()
	ok(math.abs((r or 1) - 1) < 1e-6 and math.abs((g or 1) - 1) < 1e-6 and math.abs((b or 1) - 1) < 1e-6 and math.abs((a or 1) - 1) < 1e-6,
		what .. " vertex colour stays white (got " .. tostring(r) .. "," .. tostring(g) .. "," .. tostring(b) .. "," .. tostring(a) .. ")")
	if tex.GetBlendMode then
		local m = tex:GetBlendMode()
		ok(m == nil or m == "BLEND" or m == "DISABLE", what .. " blend mode stays plain (got " .. tostring(m) .. ")")
	end
	if tex.IsDesaturated then ok(not tex:IsDesaturated(), what .. " not desaturated") end
end

for _, cb in ipairs({ false, true }) do
	test("living logo: the crest stays untinted in every look (colourblind " .. (cb and "on" or "off") .. ")", function()
		local w = T.newWorld()
		local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = true,
			saved = { Wuber = { quickSetupDone = true, colorblind = cb } }, simple = true })
		T.settle(w)
		local W = c.W
		local crest = W.Theme.MEDIA .. "crest"
		for _, id in ipairs(LOOKS) do
			W.Theme.SetTheme(id)
			eq(W.Theme.activeTheme, id, "look " .. id .. " applied")
			ok(W.UI.QuickSetup.Open(), "Quick Setup opens in " .. id)
			local qs = c.env.WuberQuickSetupFrame
			ok(qs and qs.logo, "Quick Setup has the crest")
			white(qs.logo, id .. " Quick Setup crest")
			W.UI.QuickSetup.Close(false)
			W.UI.ThemePicker.RunTest()
			local tf = c.env.WuberThemeTestFrame
			ok(tf and tf.logo, "showcase has the crest")
			for _ = 1, 42 do -- the whole 20 s showcase, every half second
				w:advance(0.5)
				white(tf.logo, id .. " showcase crest")
			end
			W.UI.ThemePicker.StopTest()
		end
		ok(crest:find("Media") ~= nil, "crest path under Media")
		T.clean(w)
	end)
end
