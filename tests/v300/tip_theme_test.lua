-- The tooltip under the mouse while another theme is chosen: its words are readable on its new ground at once.
local T = ...
local test, eq = T.test, T.eq

test("v300 tip theme: the words of the open tooltip take the new theme's colours", function()
	local w = T.newWorld()
	local c = T.rider(w, "Pat Rider", {})
	w:advance(5)
	local Th = c.W.Theme
	local card = Th.TipShow(c.env.WuberMinimapButton, "Daylight", { "A light theme.", { "New", "gold" } })
	local function reads(where)
		for i, name in ipairs({ "white", "muted", "gold" }) do
			local fs = card.shown[i]
			local r, g, b = fs:GetTextColor()
			local r2, g2, b2 = Th.RGB(name)
			eq(("%.2f %.2f %.2f"):format(r, g, b), ("%.2f %.2f %.2f"):format(r2, g2, b2), name .. " in " .. where)
		end
	end
	Th.SetTheme("classic")
	reads("classic")
	Th.SetTheme("daylight")
	reads("daylight")
	T.clean(w)
end)
