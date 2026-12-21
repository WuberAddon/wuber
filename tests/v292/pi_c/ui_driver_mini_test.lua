local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261219-121750-H-Wuber-UI-Driver-Mini-lua.lua
test("v292 pi UI.Driver.Mini: newer DRIVE_OFFER during MAYOPEN_CLOSED delay is not overwritten by older offer", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)

	c.W.UI.CrewOffer("Anita Lift", "Stormwind")
	w:advance(0.25)
	local offer = c.env.WuberCrewOffer
	T.ok(offer and offer:IsShown(), "initial crew offer is shown")
	T.eq(offer.from, "Anita Lift", "initial offer is from Anita Lift")

	-- Combat closes the active offer and schedules its 0.3s resume registration.
	c.W.InCombat = function() return true end
	c.W.Fire("MAYOPEN_CLOSED")
	T.ok(not offer:IsShown(), "MAYOPEN_CLOSED hides the active offer")

	-- A newer offer arrives before the 0.3s timer fires.
	w:advance(0.1)
	c.W.Fire("DRIVE_OFFER", "Testchar", "Orgrimmar")

	-- Let the 0.3s resume timer fire, then leave combat so WhenMayOpen opens the queued offer.
	w:advance(0.3)
	c.W.InCombat = function() return false end
	w:advance(2)

	T.ok(offer:IsShown(), "queued offer opens once combat ends")
	T.eq(offer.from, "Testchar", "newer DRIVE_OFFER should not be overwritten by older paused offer")

	T.clean(w)
end)
