-- (2.8.2) The Drive welcome's link under Set up driving ("Just open the console" for a Warlock in Advanced, "Just help a
-- friend's summons" for any other class) is sized once for the wider of its two words, at build, before the page has a
-- width. German's longer words made it 405 px on the 360 px page: it stuck out past both edges. It stays inside the
-- page now (its sides as the main button's), and both words still fit in it, in every language.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "welcome skip fit"
local T = ...
local H, test, ok = T.H, T.test, T.ok

-- the shipped fonts' real metrics, as the layout check measures (the plain harness counts bytes: Cyrillic twice as wide)
local TL = dofile("tools/preview/textlayout.lua")

local function welcome(loc)
	local w = T.newWorld()
	local c = w:addClient("Anita", { spot = "Orgrimmar", class = "WARLOCK", locale = loc, languageOn = loc ~= "enUS", simple = false })
	T.settle(w)
	c.W.SetAdvanced(true) -- (Advanced: the link shows for a Warlock too)
	local ch = c.W.Char()
	ch.wizard, ch.welcomed = false, false
	c.W.UI.Toggle(true)
	w:advance(2.5)
	c.W.UI.SelectTab("Drive")
	w:advance(3)
	return w, c, c.W.Driver.ui.welcome
end

for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("welcome skip fit: " .. loc .. " the link under Set up driving stays inside the page and both its words fit", function()
		local old = H.textMetrics
		H.textMetrics = TL
		local good, err = pcall(function()
			local w, c, v = welcome(loc)
			ok(v and v:IsVisible() and v.skip:IsVisible(), "the welcome and its link show")
			local vl, vr, sl, sr = v:GetLeft(), v:GetRight(), v.skip:GetLeft(), v.skip:GetRight()
			ok(sl >= vl + 1 and sr <= vr - 1, ("the link (%d px wide) stays inside the %d px page: %.1f px from its left, %.1f from its right")
				:format(v.skip:GetWidth(), vr - vl, sl - vl, vr - sr))
			for _, key in ipairs({ "Just open the console", "Just help a friend's summons" }) do
				v.skip:SetLabel(c.W.L[key])
				ok(not v.skip.label:IsTruncated(), "'" .. tostring(c.W.L[key]) .. "' fits the link, not cut")
			end
			T.clean(w)
		end)
		H.textMetrics = old
		if not good then error(err, 0) end
	end)
end
