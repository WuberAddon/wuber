local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- the knob's lowest edge against the verdict's top edge on the screen
local function gap(dial)
	if not H.visible(dial.scale) then return H.visible(dial.knob) and -1 or 0 end -- (>= 0 means clear; 3.0.0: the short form has no scale and so no knob)
	local k, v = H.rect(dial.knob), H.rect(dial.verdict)
	return k.b - (v.b + v.h)
end

test("r30 fc: dial: the knob clears the verdict and the small line ends inside the card, at every size", function()
	local w = T.newWorld()
	local wub = w:addClient("Wuber Rocks", { spot = "Orgrimmar", class = "MAGE" })
	w:advance(5)
	local Booking = wub.W.Mod("UI.Rider.Booking")
	for _, size in ipairs({ { 324, 88 }, { 324, 96 }, { 324, 62 }, { 280, 88 } }) do
		local dial = Booking.Dial(wub.env.UIParent, size[1], size[2])
		dial:SetSize(size[1], size[2])
		dial:SetPoint("CENTER", wub.env.UIParent, "CENTER", 0, 0)
		dial:Set({ fare = 5000, wait = 30, waitKnown = true, flySecs = 270, timeSaved = 240, flyAbout = true, line = "about 1 min back" })
		eq(dial.verdict.wuberText, "Summon wins by about 4 min", "setup")
		w:advance(0.5)
		local tag = size[1] .. "x" .. size[2]
		for _, p in ipairs({ 0, 0.25, 0.5, 0.75, 1 }) do
			dial.p = p
			dial:SetSize(size[1], size[2])
			ok(gap(dial) >= 0, "knob clear of the verdict at " .. tag .. " p=" .. p .. " gap " .. gap(dial))
		end
		local db, lb = H.rect(dial), H.rect(dial.line)
		ok(db and lb, "rects exist at " .. tag)
		ok(dial.line:IsShown() or size[2] == 62, "the small line shows, but for the flattest card, at " .. tag)
		ok(not dial.line:IsShown() or lb.b >= db.b - 0.5, "line bottom " .. tostring(lb.b) .. " is below the dial bottom " .. tostring(db.b) .. " at " .. tag)
	end
end)
