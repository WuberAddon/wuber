local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi FX.Living.Particles: detached layer stays dead when its old parent is shown again", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	local LP = c.W.LivingParticles
	LP.SetIntensity("medium")

	local parent = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	parent:SetSize(320, 420)
	parent:Show()

	local handle = LP.Attach(parent, { maxCount = 8 })
	ok(handle ~= nil, "attach returned a handle")
	ok(handle.activeCount > 0, "attached layer spawns ambient particles while parent is visible")

	ok(LP.Detach(handle), "detach succeeded")
	eq(handle.activeCount, 0, "detach clears active particles")
	eq(handle.visible, false, "detach marks handle hidden")

	parent:Hide()
	parent:Show()

	eq(handle.activeCount, 0, "re-showing the old parent must not respawn particles on a detached layer")
	eq(handle.visible, false, "re-showing the old parent must not mark a detached layer visible")
	T.clean(w)
end)
