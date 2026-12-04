-- Layout scene for the 2.5.2 rider wait line ("Keep driving with clickers offline": the driver holds the summon while
-- they log in a clicker, Drive.Kitchen's G phase w). Installed by tests/layout/extra_screens.lua (X.install calls this
-- file's install), so the scene works alone (--screen found_crew_wait) and inside a whole sweep; its words are then
-- drawn in the sweep (tests/locale/fit_coverage.txt).
--   found_crew_wait  the rider's ride screen in the driver's group, first in line, the summon held: under the title
--                    "<driver> is relogging a clicker, so there is a short wait. Your summon starts when they're ready."
-- It builds on the lab's tracker screen (a demo ride from Mia); the ride is the tour's own stub (W.ride), which the tour
-- puts back before the next screen.
-- Returns install(L, W): adds the screen, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS or {}) do if s.id == "tracker" then base = s end end
	if not (base and type(base.run) == "function") then return added end
	local at = #L.PHOTO_SCREENS
	for i, s in ipairs(L.PHOTO_SCREENS) do if s == base then at = i end end
	table.insert(L.PHOTO_SCREENS, at + 1, { id = "found_crew_wait", side = "rider",
		title = "Driver found, in the group: the summon waits while the driver relogs a clicker (2.5.2)",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local ride = w.ride
			if type(ride) ~= "table" then return "no demo ride" end
			local t = type(GetTime) == "function" and GetTime() or 0
			ride.state, ride.position, ride.eta, ride.etaAt = "ingroup", 1, 0, t
			ride.ritual = { phase = "w", tapped = 0, need = 2, at = t }
			w.Fire("RIDE")
			if type(w.UI.Refresh) == "function" then w.UI.Refresh(true) end
			local s = type(w.UI.state) == "table" and type(w.UI.state.screens) == "table" and w.UI.state.screens.found
			-- (the screen redraws on the next frame: drawn now, as the shot sees it)
			if type(s) == "table" and type(s.update) == "function" then s.update() end
			if type(s) == "table" and type(s.queueTick) == "function" then s.queueTick() end
			-- the scene checks itself: the line is up with the right words (a shot without it would prove nothing)
			local sub = type(s) == "table" and s.sub
			local want = w.Lf("%s is relogging a clicker, so there is a short wait. Your summon starts when they're ready.", "Mia")
			if not (sub and sub:IsShown()) then return "the ride screen shows no line under the title" end
			if sub:GetText() ~= want then return "the line under the title reads: " .. tostring(sub:GetText()) end
			return true
		end })
	added[#added + 1] = "found_crew_wait"
	return added
end

return X
