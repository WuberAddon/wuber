local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle reach most-riders tie prefers fresher place from Sl.named", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	W.Drive.IsOpen = function() return true end
	W.Drive.Mode = function() return "solo" end
	W.CHANNEL_CYCLE_ON = true
	W.ChannelStatus = function() return { live = "WuberTest1" } end

	local C = W.Mod("Net.Channels")
	local Sl = W.Mod("Net.ChannelSlots")
	local names = { [1] = "WuberTest1", [2] = "WuberTest2", [3] = "WuberTest3" }
	C.isName = function(n) return n == "WuberTest1" or n == "WuberTest2" or n == "WuberTest3" end
	C.Name = function(i) return names[i] end
	Sl.placeOf = function(n)
		for i, nm in pairs(names) do if nm == n then return i end end
	end
	Sl.named = function()
		return { [1] = 0, [2] = 1, [3] = 1 }, 2, { [1] = 0, [2] = 100, [3] = 200 }
	end

	local f = W.Driver.ReachFacts(1000)
	ok(f.most ~= nil, "f.most is populated when another place leads mine")
	eq(f.most.place, 3, "tie picks place 3 (fresh=200) over place 2 (fresh=100)")
	eq(f.most.name, "WuberTest3", "f.most.name matches the fresher place")
	T.clean(w)
end)
