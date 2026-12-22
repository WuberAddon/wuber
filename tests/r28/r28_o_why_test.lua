-- Round 28, group O (REC-01 part 2): /wuber why for four surfaces. Each Why function returns nil while
-- its surface shows, else one line naming the first rule that hides it; each rule is checked against
-- the real screen (the surface is not shown AND the line names that rule).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local clean = T.clean

test("r28 REC-01: /wuber why says the driver's bounties are off in Settings; a rider who is not open never hears it", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local Demand, Home = W.Mod("UI.Driver.Demand"), W.Mod("UI.Rider.Home")
	DR.Sorted = function() return {} end
	W.Bounty.Demand = function() return { { place = "Gadgetzan", riders = 2, low = 5000, high = 5000, newest = 30 } } end
	DR.IsOpen = function() return true end
	ok(#Demand.List() > 0, "control: the console lists what riders want")
	ok(Home.WhyBounty() ~= "Bounties (driving): off in Settings.", "on: no driving line")
	DR.opts().watchBounty = false
	eq(#Demand.List(), 0, "off: the console lists nothing")
	eq(Home.WhyBounty(), "Bounties (driving): off in Settings.", "off: the line")
	DR.IsOpen = function() return false end
	ok(Home.WhyBounty() ~= "Bounties (driving): off in Settings.", "not driving: not this line")
	clean(w)
end)
