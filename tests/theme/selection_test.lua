-- (2.6.5) Selected text stays readable. The game paints its own selection near-white, over our white text: the copy
-- boxes (Network report, name, address) showed solid white blocks. Every edit box Wuber makes sets its own colour.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function lum(r, g, b)
	local function lin(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end
local function contrast(a, b)
	local x, y = lum(a[1], a[2], a[3]), lum(b[1], b[2], b[3])
	if x < y then x, y = y, x end
	return (x + 0.05) / (y + 0.05)
end

-- the box's selection colour is the theme's accent, and the box's text reads on it over the well, in every theme
local function readable(W, env, eb, what)
	local Th = W.Theme
	local s = T.H.state[eb].selectionColor
	ok(s, what .. ": sets its selection colour")
	if not s then return end
	local r, g, b = Th.RGB("accent")
	eq(table.concat({ s[1], s[2], s[3] }, " "), table.concat({ r, g, b }, " "), what .. ": the accent of this theme")
	eq(s[4], Th.SELECTION_ALPHA, what .. ": see-through")
	ok(math.min(s[1], s[2], s[3]) < 0.85, what .. ": not white or near-white")
	local under, mixed = { Th.RGB("well") }, {}
	for i = 1, 3 do mixed[i] = under[i] + (s[i] - under[i]) * s[4] end
	ok(contrast({ Th.RGB("white") }, mixed) >= 4.5, what .. ": the text reads on it")
end

local function themes(W, env, eb, what)
	local Th = W.Theme
	for _, id in ipairs(Th.THEME_ORDER) do
		Th.ApplyTheme(id, true)
		readable(W, env, eb, what .. " (" .. id .. ")")
	end
	Th.ApplyTheme(Th.DEFAULT_THEME, true)
end

test("Theme.Forms: every T.Field box paints selected text in a readable colour, in every theme", function()
	local w = T.newWorld()
	local a = T.rider(w, T.BOB)
	local W, env = a.W, a.env
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(300, 200)
	themes(W, env, W.Theme.Field(host, 200, 30, {}).edit, "one line")
	themes(W, env, W.Theme.Field(host, 200, 90, { multi = true }).edit, "several lines")
	T.clean(w)
end)

test("Theme.Forms: each copy box sets its selection colour (report, helper address, name, rider search)", function()
	local w = T.newWorld()
	local a = T.rider(w, T.BOB)
	local W, env = a.W, a.env
	W.UI.Bug.Open()
	w:advance(1)
	W.UI.ShowHelperCopy()
	W.Driver.CopyName({ name = "Zed" })
	w:advance(1)
	-- every edit box Wuber has made by now, the hand-made ones too
	local seen, all = 0, {}
	for o, s in pairs(T.H.state) do
		if s.otype == "EditBox" and s.client == T.H.state[env.UIParent].client and o ~= env.ChatFrame1EditBox then
			all[#all + 1] = o -- (the chat box is the game's own)
		end
	end
	for _, eb in ipairs(all) do
		readable(W, env, eb, "box " .. tostring(eb:GetName() or eb:GetText()):sub(1, 40))
		seen = seen + 1
	end
	ok(T.H.state[W.UI.HelperCopyBox().edit].selectionColor, "the helper address box")
	ok(seen >= 3, "the boxes were made: " .. seen)
	T.clean(w)
end)
