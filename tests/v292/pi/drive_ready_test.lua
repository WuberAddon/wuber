local T = ...
local test = T.test

test("pitrickle Drive.Ready: Readiness ignores absent crew peers when checking heard count", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)

	local W = c.W
	local DR = W.Drive
	local now = c.env.GetTime()
	local origCrew = DR.Crew
	local origOffline = DR.CrewOffline
	local origPeers = DR.peers

	DR.Crew = function()
		return {
			{ key = W.Key("Testchar"), name = "Testchar", here = true, app = true },
			{ key = "anita lift", name = "Anita Lift", here = true, app = true },
			{ key = "berta ride", name = "Berta Ride", here = false, app = true },
		}
	end
	DR.CrewOffline = function() return false end
	DR.peers = {
		["berta ride"] = { at = now },
	}

	local lines = DR.Readiness()
	DR.Crew = origCrew
	DR.CrewOffline = origOffline
	DR.peers = origPeers

	local found
	for _, line in ipairs(lines) do
		if type(line.text) == "string" and (line.text:find("Hearing Wuber", 1, true) or line.text:find("Heard Wuber", 1, true)) then
			found = line
			break
		end
	end

	T.ok(found ~= nil, "readiness includes Wuber heartbeat status line")
	T.eq(found.ok, false, "silent in-group crew member must fail the heartbeat check")
	T.ok(found.text:find("0 of 1", 1, true) ~= nil, "should report 0 of 1 present crew members heard, got: " .. tostring(found.text))

	T.clean(w)
end)
