local T = ...
local test, eq = T.test, T.eq

test("pi292 Drive.Cast: PortalWhy reports shards when needShards is nil and shards is 0", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", shards = 0 })
	local DR = c.W.Drive
	DR.Mode = function() return "sell" end
	DR.TakesNext = function() return true end
	DR.CantSummon = function() return false end
	DR.Summoners = function() return {} end
	DR.PortalClickers = function() return 2 end
	DR.Shards = function() return 0 end
	DR.opts = function() return {} end
	local why = DR.PortalWhy("other")
	eq(why, "shards", "unset needShards should behave as enabled, matching line 210")
	-- Also check the false side of the condition: explicit needShards = false skips the check.
	DR.opts = function() return { needShards = false } end
	local whyOff = DR.PortalWhy("other")
	eq(whyOff, "turn", "explicit needShards = false skips the shard check")
	T.clean(w)
end)
