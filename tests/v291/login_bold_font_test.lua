-- (2.9.1 RC, the maintainer's login) A card at login showed its gold main button with no words. Each Inter weight
-- is its own file and the game loads each by itself; text set before its file has arrived keeps a wrong layout until it
-- is set again (Theme/Tokens.lua, T.WatchFont). 2.9.1 builds the window on its first open, so that card's main button
-- became the first Bold words at login, set while Bold was still loading, and only Regular was watched: nothing set it
-- again. Here Bold arrives after Regular (world.fontLoadOnUse, tests/harness.lua) and, for every living skin and the
-- default look, the main button of the first card (3.0.0: the weekly recap, which a click opens) and every other shown Wuber string have words, a font, alpha and a fresh layout once every file is there.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local THEMES = { "wuber", "arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost", "shadow", "daylight_deluxe",
	"midnight_neon", "colorblind_safe" }
-- a made-up week for the card
local WEEK = { week = { rides = 12, saved = 5400, spent = 20000, topDriver = "Anita Lift", topCount = 3, medals = { "first" }, summons = 0, riders = 0, earned = 0, about = true }, rank = {} }
local LATE_BOLD = { ["inter-bold.ttf"] = 8, default = 2 }

local function lum(r, g, b)
	local function ch(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)
end
local function contrast(a, b)
	local la, lb = lum(a[1], a[2], a[3]), lum(b[1], b[2], b[3])
	if la < lb then la, lb = lb, la end
	return (la + 0.05) / (lb + 0.05)
end
-- the colour of the button's own fill: its first shown BACKGROUND texture
local function fillColour(btn)
	for _, r in ipairs({ btn:GetRegions() }) do
		if r:GetObjectType() == "Texture" and r:IsShown() and r:GetDrawLayer() == "BACKGROUND" then
			local cr, cg, cb = r:GetVertexColor()
			return { cr, cg, cb }
		end
	end
end
-- a label the player can read: shown, words, a font, alpha, laid out in its own font (not stale), and (on a fill) contrast
local function readable(fs, what, fill)
	ok(H.visible(fs), what .. " is shown")
	local text = fs:GetText()
	ok(type(text) == "string" and text:match("%S") ~= nil, what .. " has words (got " .. tostring(text) .. ")")
	local path, size = fs:GetFont()
	ok(path ~= nil and (tonumber(size) or 0) > 0, what .. " has a font")
	local r, g, b, a = fs:GetTextColor()
	ok((a or 0) * fs:GetEffectiveAlpha() > 0.5, what .. " is not see-through")
	local tr = H.truncation(fs)
	ok(not (tr and tr.stale), what .. " is laid out in its own font (set again once its file arrived)")
	if fill then
		local c = contrast({ r, g, b }, fill)
		ok(c >= 3, string.format("%s stands out from its fill (contrast %.1f)", what, c))
	end
end

local function login(theme)
	local w = T.newWorld()
	w.fontLoadOnUse = LATE_BOLD
	local t0 = w.time
	local saved = { coach = true, quickSetupDone = true, glass = 1 }
	if theme ~= "wuber" then saved.theme = theme end
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = saved } })
	w:advance(t0 + 3 - w.time)
	ok(c.W.Mod("UI.Weekly").Show("last", WEEK, false), "the weekly recap card opens")
	w:advance(t0 + 12 - w.time) -- the card is opened at login + 3 s, Bold at + 8 s
	return w, c
end

for _, theme in ipairs(THEMES) do
	test("2.9.1 login, Bold after Regular (" .. theme .. "): the weekly card's main button and every shown string can be read", function()
		local w, c = login(theme)
		local card = c.W.Mod("UI.Weekly").Card()
		ok(card and H.visible(card), "the weekly recap card shows")
		if card and H.visible(card) then
			readable(card.got.label, "the main button's label", fillColour(card.got))
			local shown = 0
			for fs in pairs(c.W.Theme.allText) do
				if H.visible(fs) then
					shown = shown + 1
					local tr = H.truncation(fs)
					ok(not (tr and tr.stale), "a shown Wuber string is laid out in its own font: " .. tostring(fs:GetText()))
				end
			end
			ok(shown > 0, "some Wuber strings are shown")
		end
		T.clean(w)
	end)
end
