-- Another theme: the minimap button takes its colours at once, not at its next redraw.
local T = ...
local test, eq = T.test, T.eq

local function colour(t)
	local r, g, b = t:GetVertexColor()
	return ("%.2f %.2f %.2f"):format(r, g, b)
end
local function token(c, name)
	local r, g, b = c.W.Theme.RGB(name)
	return ("%.2f %.2f %.2f"):format(r, g, b)
end
local PARTS = { hover = "glow", badge = "glow", wantedDot = "gold", face = "accent" }

test("v300 minimap theme: rim, ring and dots change with the theme, without a redraw", function()
	local w = T.newWorld()
	local c = T.rider(w, "Pat Rider", {})
	w:advance(5)
	local b = c.env.WuberMinimapButton
	T.ok(b.portal, "control: the button is the small portal")
	local Th = c.W.Theme
	local changed = 0
	for _, id in ipairs({ "daylight", "classic", "daylight" }) do
		local was = {}
		for part in pairs(PARTS) do was[part] = colour(b[part]) end
		Th.SetTheme(id)
		for part, name in pairs(PARTS) do
			eq(colour(b[part]), token(c, name), part .. " in " .. id)
			if was[part] ~= colour(b[part]) then changed = changed + 1 end
		end
	end
	T.ok(changed >= 4, "control: the themes differ")
	T.clean(w)
end)

test("v300 minimap theme: while it calls the player it keeps the calling colour", function()
	local w, c = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T).scene("portal", { shut = true })
	local b = c.env.WuberMinimapButton
	T.ok(b.pulse.running, "control: the summon is up and the window is shut: it calls")
	c.W.Theme.SetTheme("daylight")
	eq(colour(b.face), token(c, "magenta"))
	T.ok(b.pulse.running, "still calling")
	T.clean(w)
end)
