-- tests/lib/old_ways.lua: two things a driver of version 3 has no setting for, for tests that need them all the same.
--
-- local Old = dofile(T.dir .. "/lib/old_ways.lua")
--   Old.switch(client, on)   this driver has a Wuber older than 3.0.0, with its "Take the next rider while one is on the way" on or off:
--                            obeyed at the portal, told to the crew (CFG field 15), and off, one ride makes the driver busy for riders
--   Old.oneRide(client)      the group is full as soon as one rider is on the way, so whoever asks next waits in the line
-- Both are stubs on this one window: a /reload makes a new window, which needs it again.
local Old = {}

local switch = setmetatable({}, { __mode = "k" }) -- [that window's W.Drive] = on

function Old.switch(client, on)
	local DR = client.W.Drive
	if switch[DR] == nil then
		local beacon = DR.NetBeacon
		DR.TakesNext = function() return switch[DR] end
		DR.NetBeacon = function(...)
			local b = beacon(...)
			if b and not switch[DR] then
				b.ahead = nil
				if b.state == "open" and DR.Busy() then b.state = "busy" end
			end
			return b
		end
	end
	switch[DR] = on == true
	DR.SendConfig()
	DR.Changed()
end

function Old.oneRide(client)
	local DR = client.W.Drive
	local most, seats = DR.MaxGroup, DR.FreeSeats
	DR.MaxGroup = function() return DR.Busy() and DR.GroupSize() or most() end
	DR.FreeSeats = function() return DR.Busy() and 0 or seats() end
end

return Old
