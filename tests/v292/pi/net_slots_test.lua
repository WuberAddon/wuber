-- 20261220-110338-H-Wuber-Net-Slots-lua
local T = ...
local test, eq = T.test, T.eq

local function listOf(names)
	local out = {}
	for i, name in ipairs(names) do
		out[#out + 1], out[#out + 2], out[#out + 3] = i, name, false
	end
	return function() return unpack(out) end
end

test("pitrickle FreeChannelSlots counts a player channel starting with Wuber as used", function()
	local w = T.newWorld()
	local r = T.rider(w, "Testchar", { spot = "Orgrimmar", channels = 0 })
	local names = { "General - Orgrimmar", "Trade - City", "WuberFans" }
	r.env.GetChannelList = listOf(names)
	eq(r.W.FreeChannelSlots(), 17, "WuberFans is not Wuber's own channel, so 3 of 20 slots are used")
	T.clean(w)
end)
