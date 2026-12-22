local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- the gold knob's lowest edge against the verdict's top edge on the screen
local function gap(dial)
	if not H.visible(dial.scale) then return H.visible(dial.knob) and -1 or 0 end -- (>= 0 means clear; 3.0.0: the short form has no scale and so no knob)
	local k, v = H.rect(dial.knob), H.rect(dial.verdict)
	return k.b - (v.b + v.h)
end

test("fly or summon dial: the knob never sits on the verdict, at any knob position or dial size", function()
	local w = T.newWorld()
	local wub = w:addClient("Wuber Rocks", { spot = "Orgrimmar", class = "MAGE" })
	w:advance(5)
	local Booking = wub.W.Mod("UI.Rider.Booking")
	for _, size in ipairs({ { 324, 88 }, { 324, 96 }, { 324, 62 }, { 280, 88 } }) do
		local dial = Booking.Dial(wub.env.UIParent, size[1], size[2])
		dial:SetPoint("CENTER", wub.env.UIParent, "CENTER", 0, 0)
		dial:Set({ fare = 5000, wait = 30, waitKnown = true, flySecs = 270, timeSaved = 240, flyAbout = true, line = "about 1 min back" })
		w:advance(0.5)
		eq(dial.scale:IsShown(), size[2] == 96, "setup: the scale at " .. size[2])
		for _, p in ipairs({ 0, 0.25, 0.5, 0.75, 1 }) do
			dial.p = p
			dial:SetSize(size[1], size[2])
			ok(gap(dial) >= 0, "knob clear of the verdict, size " .. size[1] .. "x" .. size[2] .. " p=" .. p .. " gap " .. gap(dial))
		end
	end
end)
